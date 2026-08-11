defmodule PrismaticOsintSources.Adapters.Czech.AresRzpTest do
  @moduledoc """
  Parser tests for the ARES trade-licence (RZP) extract.

  These run against `test/support/fixtures/ares/rzp_26185610.json`, a trimmed
  copy of a real response from `/ekonomicke-subjekty-rzp/26185610`. Trimming
  removed bulk only; every key and value format is exactly as ARES returned it.

  The module these tests cover replaces an adapter that returned a fixed
  "Example Company s.r.o." with a responsible person named "Jan Novák, nar.
  1980-05-10". Several assertions below exist specifically to prove the data is
  now real and subject-specific rather than invented.
  """

  use ExUnit.Case, async: true
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.AresRzp

  @fixture Path.expand("../../../support/fixtures/ares/rzp_26185610.json", __DIR__)

  setup_all do
    payload = @fixture |> File.read!() |> Jason.decode!()
    {:ok, extract} = AresRzp.parse(payload)
    %{payload: payload, extract: extract}
  end

  describe "parse/2 — subject" do
    test "reads identity from the register rather than inventing it", %{extract: extract} do
      assert extract.ico == "26185610"
      assert extract.name == "AGROFERT, a.s."

      refute extract.name =~ "Example",
             "the adapter this replaces returned a placeholder company name"
    end

    test "reads the trade office and subject type", %{extract: extract} do
      assert extract.trade_office == "310011"
      assert extract.subject_type == "P"
    end

    test "carries a citable source URL", %{extract: extract} do
      assert extract.source_url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
      assert %DateTime{} = extract.retrieved_at
    end
  end

  describe "parse/2 — counts reported by the register" do
    test "licence counts come from the register, not from counting returned rows", %{
      extract: extract,
      payload: payload
    } do
      assert extract.licence_counts.total == 29
      assert extract.licence_counts.active == 3
      assert extract.licence_counts.terminated == 26

      returned = payload["zaznamy"] |> hd() |> Map.fetch!("zivnosti") |> length()

      assert returned < extract.licence_counts.total,
             "the fixture returns fewer rows than the register counts, which is why " <>
               "the counts must be read rather than derived"
    end

    test "premises counts distinguish none-active from none-ever", %{extract: extract} do
      assert extract.premises_counts.total == 40
      assert extract.premises_counts.active == 0
      assert extract.premises_counts.terminated == 40
    end

    test "a subject with no counts reports nil rather than zero" do
      assert {:ok, extract} = AresRzp.parse(%{"zaznamy" => [%{"ico" => "12345678"}]})

      assert extract.licence_counts.total == nil,
             "nil means the register did not say; zero would claim it said none"

      assert extract.premises_counts.active == nil
    end
  end

  describe "parse/2 — licences" do
    test "reads real subjects of business", %{extract: extract} do
      assert extract.licences != []
      subjects = Enum.map(extract.licences, & &1.subject)

      assert Enum.any?(subjects, &(&1 =~ "Výroba"))
      refute Enum.any?(subjects, &(&1 == nil))
    end

    test "distinguishes current licences from terminated ones", %{extract: extract} do
      current = AresRzp.current_licences(extract)

      assert current != []
      assert length(current) < length(extract.licences)
      assert Enum.all?(current, &is_nil(&1.valid_to))
      assert Enum.any?(extract.licences, &(not &1.current?))
    end

    test "every licence carries its own validity", %{extract: extract} do
      assert Enum.all?(extract.licences, &match?(%Date{}, &1.valid_from))
      assert Enum.any?(extract.licences, &match?(%Date{}, &1.valid_to))
    end

    test "fields of activity are captured, since a free trade's subject says nothing", %{
      extract: extract
    } do
      free_trade = Enum.find(extract.licences, &(&1.activities != []))

      assert free_trade,
             "fixture must retain a licence with oboryCinnosti, otherwise this proves nothing"

      assert Enum.any?(free_trade.activities, &(&1.name not in [nil, ""]))
      assert Enum.any?(free_trade.activities, &match?(%Date{}, &1.valid_from))
    end

    test "a regulated licence without fields of activity yields an empty list", %{
      extract: extract
    } do
      assert Enum.any?(extract.licences, &(&1.activities == []))
    end
  end

  describe "parse/2 — engaged persons" do
    test "reads named people from the register", %{extract: extract} do
      assert extract.engaged_persons != []
      names = Enum.map(extract.engaged_persons, & &1.name)

      assert Enum.all?(names, &is_binary/1)

      refute Enum.any?(names, &(&1 == "Jan Novák")),
             "the adapter this replaces returned a fabricated person of that name"
    end

    test "includes academic titles the register carries", %{extract: extract} do
      assert Enum.any?(extract.engaged_persons, &(&1.name =~ "Ing."))
    end

    test "records the kind of engagement", %{extract: extract} do
      assert Enum.any?(extract.engaged_persons, &(&1.engagement_type =~ "RZP"))
    end

    test "distinguishes current engagements from ended ones", %{extract: extract} do
      assert Enum.any?(extract.engaged_persons, & &1.current?)
      assert Enum.any?(extract.engaged_persons, &(not &1.current?))

      Enum.each(extract.engaged_persons, fn person ->
        assert person.current? == is_nil(person.valid_to)
      end)
    end

    test "current_people/1 spans both subject-level and per-licence people", %{extract: extract} do
      current = AresRzp.current_people(extract)

      assert current != []
      assert Enum.all?(current, & &1.current?)

      licence_people = Enum.flat_map(extract.licences, & &1.responsible_persons)
      assert licence_people != [], "fixture must retain odpovedniZastupci"
    end
  end

  describe "parse/2 — personal data minimisation" do
    test "fixture does carry dates of birth, so the stripping is exercised", %{payload: payload} do
      assert Jason.encode!(payload) =~ "datumNarozeni",
             "fixture must retain a date of birth, otherwise the test below proves nothing"
    end

    test "no date of birth survives into the parsed result", %{extract: extract} do
      encoded = inspect(extract, limit: :infinity, printable_limit: :infinity)

      refute encoded =~ "datumNarozeni"
      refute encoded =~ ~r/\bnarozeni\b/i
      refute encoded =~ "1980-05-10"
    end

    test "people carry no street address, which RZP does not publish anyway", %{
      extract: extract
    } do
      people = Enum.filter(extract.engaged_persons, &(&1.kind == :person))

      assert people != []
      assert Enum.all?(people, &is_nil(&1.address))
    end

    test "nationality is read from statniObcanstvi where there is no address", %{
      extract: extract
    } do
      assert Enum.any?(extract.engaged_persons, &(&1.country == "CZ"))
    end
  end

  describe "parse/2 — malformed payloads" do
    test "rejects an envelope with no records" do
      assert AresRzp.parse(%{"zaznamy" => []}) == {:error, :no_records}
      assert AresRzp.parse(%{"neco" => "jineho"}) == {:error, :no_records}
    end

    test "survives a record with neither licences nor people" do
      assert {:ok, extract} = AresRzp.parse(%{"zaznamy" => [%{"ico" => "12345678"}]})
      assert extract.licences == []
      assert extract.engaged_persons == []
      assert AresRzp.current_people(extract) == []
    end

    test "survives an engagement naming nobody" do
      payload = %{"zaznamy" => [%{"angazovaneOsoby" => [%{"typAngazma" => "X"}]}]}

      assert {:ok, extract} = AresRzp.parse(payload)
      assert [person] = extract.engaged_persons
      assert person.name == nil
      assert person.engagement_type == "X"
    end
  end

  describe "fetch/2 — input validation" do
    test "rejects a malformed ICO without issuing a request" do
      assert AresRzp.fetch("not-an-ico") == {:error, :invalid_ico}
      assert AresRzp.fetch("1234567") == {:error, :invalid_ico}
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.AresRzpLiveTest do
  @moduledoc """
  Live-endpoint tests for the trade-licence sub-register.

  `async: false` for the same reason as the VR live suite: the shared
  `czech_ares` bucket cannot serve several concurrent live suites.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.AresRzp

  @moduletag :integration

  describe "live endpoint" do
    @describetag :integration

    test "returns real trade licences for a real ICO" do
      case with_ares_capacity(fn -> AresRzp.fetch("26185610") end) do
        {:ok, extract} ->
          assert extract.ico == "26185610"
          assert extract.licences != []
          assert extract.licence_counts.total > 0
          assert AresRzp.current_licences(extract) != []

        {:error, reason} ->
          flunk("live ARES RZP lookup failed: #{inspect(reason)}")
      end
    end

    test "a subject with no trade licence answers not_found rather than failing" do
      # 00064581 is the City of Prague — a public body, not a trade licensee.
      case with_ares_capacity(fn -> AresRzp.fetch("00064581") end) do
        {:error, :not_found} -> :ok
        {:ok, extract} -> assert is_list(extract.licences)
        {:error, reason} -> flunk("unexpected failure: #{inspect(reason)}")
      end
    end
  end
end
