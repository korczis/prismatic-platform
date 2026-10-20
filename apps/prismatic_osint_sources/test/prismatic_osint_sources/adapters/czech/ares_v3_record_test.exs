defmodule PrismaticOsintSources.Adapters.Czech.AresV3RecordTest do
  @moduledoc """
  Regression tests for GitLab #2104: the ARES adapter read keys the ARES v3 base record never
  carries (`platceDph`, `datumZanikuCinnosti`, `cinnosti`/`ekonomickeAktivity`, `pravniForma`
  as a `{kod, nazev}` map). Every company came out as not a VAT payer, with no activities,
  and with "Unknown legal form" for every code but three.

  The records are captured ARES v3 responses (`test/support/fixtures/ares/`, byte-for-byte
  copies of `apps/prismatic/test/fixtures/ares/`), run through `Ares.format_record/1` and
  `Ares.format_vat_record/2`, the mapping `get_by_ico/1` and `get_vat_info/1` apply.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.Ares

  @fixtures Path.expand("../../../support/fixtures/ares", __DIR__)

  defp record(ico) do
    @fixtures |> Path.join("ekonomicke_subjekty_#{ico}.json") |> File.read!() |> Jason.decode!()
  end

  describe "positive control: the captured records have the v3 shape" do
    test "pravniForma is a code string and VAT is a register state" do
      skoda = record("00177041")

      assert skoda["pravniForma"] == "121"
      assert skoda["seznamRegistraci"]["stavZdrojeDph"] == "AKTIVNI"
      refute Map.has_key?(skoda, "platceDph")
      refute Map.has_key?(skoda, "cinnosti")
      assert is_list(skoda["czNace"]) and skoda["czNace"] != []
    end
  end

  describe "format_record/1" do
    test "legal form carries the code and the name from the code list" do
      assert Ares.format_record(record("00177041")).legal_form == %{
               code: "121",
               name: "Akciová společnost"
             }
    end

    test "a code outside the list has no name, never an invented one" do
      entity = Ares.format_record(Map.put(record("00177041"), "pravniForma", "999"))

      assert entity.legal_form == %{code: "999", name: nil}
    end

    test "a VAT payer register state of AKTIVNI is a VAT payer" do
      assert Ares.format_record(record("00177041")).vat_payer == true
      assert Ares.format_record(record("25083325")).vat_payer == true
    end

    test "a VAT group member is a VAT payer although its own register says NEEXISTUJICI" do
      komercni = Ares.format_record(record("45317054"))

      assert komercni.vat_payer == true
      assert komercni.dic == nil
      assert komercni.vat_group_dic == "CZ699001182"
    end

    test "both registers saying not registered is not a VAT payer" do
      entity =
        record("00177041")
        |> put_in(["seznamRegistraci", "stavZdrojeDph"], "ZANIKLY")
        |> Ares.format_record()

      assert entity.vat_payer == false
    end

    test "a record without register states does not know the VAT status" do
      entity = record("00177041") |> Map.delete("seznamRegistraci") |> Ares.format_record()

      assert entity.vat_payer == nil
    end

    test "activities are the CZ-NACE codes, never an empty list" do
      activities = Ares.format_record(record("00177041")).business_activities

      assert activities != []
      assert %{code: "70200", name: nil, main: nil} in activities

      assert Ares.format_record(record("25083325")).business_activities == [
               %{code: "64190", name: nil, main: nil}
             ]
    end

    test "a record without czNace has unknown activities" do
      entity = record("00177041") |> Map.delete("czNace") |> Ares.format_record()

      assert entity.business_activities == nil
    end

    test "the termination date is read from datumZaniku" do
      entity =
        record("25083325")
        |> Map.put("datumZaniku", "2026-01-31")
        |> Ares.format_record()

      assert entity.termination_date == ~D[2026-01-31]
      assert Ares.format_record(record("25083325")).termination_date == nil
    end
  end

  describe "format_vat_record/2" do
    test "the subject's own DIČ of a VAT payer" do
      vat = Ares.format_vat_record(record("00177041"), "CZ00177041")

      assert vat.vat_payer == true
      assert vat.unreliable_payer == nil
      assert vat.vat_registration_date == nil
      assert vat.vat_cancellation_date == nil
    end

    test "a VAT group member: its IČO-derived DIČ is not registered, the group DIČ is" do
      komercni = record("45317054")

      assert Ares.format_vat_record(komercni, "CZ45317054").vat_payer == false
      assert Ares.format_vat_record(komercni, "CZ699001182").vat_payer == true
    end
  end

  test "get_vat_info/1 refuses a DIČ ARES cannot answer, without a request" do
    assert Ares.get_vat_info("CZ8001011234") == {:error, {:unsupported_dic, "CZ8001011234"}}
  end

  # `search_by_person/2` mapped any 200 body that was not a search result to `{:ok, []}`, so
  # a changed or error body read as "this person has no ARES companies".
  # (`search_by_person/2` sends no request since GitLab #2122; see ares_search_pages_test.exs.)
  describe "search_result/1 (search_by_name/2)" do
    test "a body that is not a search result is an error, never {:ok, []}" do
      assert {:error, {:unexpected_response, _}} =
               Ares.search_result({:ok, %{"kod" => "CHYBA_VSTUPU", "popis" => "neplatný dotaz"}})
    end

    test "a transport error stays an error" do
      assert Ares.search_result({:error, :timeout}) == {:error, :timeout}
    end

    test "positive control: pocetCelkem 0 is nothing matched; a hit list is mapped" do
      assert Ares.search_result({:ok, %{"pocetCelkem" => 0}}) == {:ok, []}

      assert {:ok, [company]} =
               Ares.search_result(
                 {:ok, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [record("00177041")]}}
               )

      assert company.ico == "00177041"
    end
  end

  describe "legal_form_names/0" do
    test "every name is the current name of that code in the captured PravniForma list" do
      captured =
        @fixtures
        |> Path.join("ciselnik_pravni_forma_res.json")
        |> File.read!()
        |> Jason.decode!()
        |> current_names()

      for {code, name} <- Ares.legal_form_names() do
        assert Map.fetch(captured, code) == {:ok, name}, "code #{code}"
      end
    end
  end

  # Code => current Czech name, from the code list's `polozkyCiselniku` entries whose
  # validity is open-ended (ARES writes `platnostDo` "9999-09-09").
  defp current_names(%{"ciselniky" => [%{"polozkyCiselniku" => items} | _]}) do
    for %{"kod" => code, "nazev" => names, "platnostDo" => "9999-09-09"} <- items,
        %{"kodJazyka" => "cs", "nazev" => name} <- names,
        into: %{},
        do: {code, name}
  end
end
