defmodule PrismaticWeb.CzechLegal.Clients.AresTest do
  @moduledoc """
  Regression tests for GitLab #2104: the web ARES client read keys the ARES v3 base record
  never carries (`platceDph`, `cinnosti`, `statutarniOrgan`), so every company was a non-payer
  with no activities; it crashed on every search hit (`get_in(subject, ["pravniForma",
  "nazev"])` on a string) and invented "Unknown legal form".

  The records are the captured ARES v3 responses in `apps/prismatic/test/fixtures/ares/`
  (the canonical copies; this app depends on `:prismatic`). They run through the client's
  own mapping, without a request. The previous tests called the live API and asserted
  `match?({:ok, _}, r) or match?({:error, _}, r)`, which no result can fail.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Ares

  @fixtures Path.expand("../../../../../prismatic/test/fixtures/ares", __DIR__)

  defp record(ico) do
    @fixtures |> Path.join("ekonomicke_subjekty_#{ico}.json") |> File.read!() |> Jason.decode!()
  end

  defp raw(name), do: @fixtures |> Path.join(name) |> File.read!()

  describe "positive control: the captured records have the v3 shape" do
    test "pravniForma is a code string and there is no platceDph" do
      skoda = record("00177041")

      assert skoda["pravniForma"] == "121"
      refute Map.has_key?(skoda, "platceDph")
      refute Map.has_key?(skoda, "statutarniOrgan")
    end
  end

  describe "parse_subject_response/2" do
    test "maps the legal form code and its name from the code list" do
      subject = Ares.parse_subject_response(record("00177041"), "00177041")

      assert subject.legal_form == "121"
      assert subject.legal_form_text == "Akciová společnost"
      assert subject.company_name == "Škoda Auto a.s."
    end

    test "a code outside the code list has no name, never an invented one" do
      body = Map.put(record("00177041"), "pravniForma", "999")

      assert Ares.parse_subject_response(body, "00177041").legal_form_text == nil
    end

    test "VAT payer from the VAT register state, including a VAT group member" do
      assert Ares.parse_subject_response(record("00177041"), "00177041").vat_payer == true

      komercni = Ares.parse_subject_response(record("45317054"), "45317054")
      assert komercni.vat_payer == true
      assert komercni.vat_number == nil
      assert komercni.vat_group_number == "CZ699001182"
    end

    test "a record without register states does not know the VAT status" do
      body = Map.delete(record("00177041"), "seznamRegistraci")

      assert Ares.parse_subject_response(body, "00177041").vat_payer == nil
    end

    test "activities are the CZ-NACE codes, never []" do
      activities = Ares.parse_subject_response(record("25083325"), "25083325").activities

      assert activities == [%{code: "64190", description: nil}]

      body = Map.delete(record("25083325"), "czNace")
      assert Ares.parse_subject_response(body, "25083325").activities == nil
    end

    test "the statutory body is not known from the base record" do
      assert Ares.parse_subject_response(record("00177041"), "00177041").statutory_body == nil
    end

    test "the raw JSON body maps the same way as the decoded one" do
      raw = File.read!(Path.join(@fixtures, "ekonomicke_subjekty_00177041.json"))
      decoded = record("00177041")

      parsed_raw = Ares.parse_subject_response(raw, "00177041")
      parsed_decoded = Ares.parse_subject_response(decoded, "00177041")

      assert Map.delete(parsed_raw, :retrieved_at) == Map.delete(parsed_decoded, :retrieved_at)
    end
  end

  describe "parse_search_response/1" do
    test "search hits with a string pravniForma map without raising" do
      body = %{"pocetCelkem" => 2, "ekonomickeSubjekty" => [record("00177041"), record("45317054")]}

      assert {:ok, [skoda, komercni]} = Ares.parse_search_response(body)
      assert skoda.ico == "00177041"
      assert skoda.legal_form == "121"
      assert skoda.legal_form_text == "Akciová společnost"
      assert komercni.company_name == "Komerční banka, a.s."
    end

    test "no match is an empty result" do
      assert Ares.parse_search_response(%{"pocetCelkem" => 0}) == {:ok, []}
    end

    # GitLab #2122: `pocetCelkem` was never read, so the first page of a longer list read as
    # every match. The captured page states 12 matches and returns two.
    test "a captured page shorter than its pocetCelkem is {:partial, page, total}" do
      assert {:partial, [skoda_auto, skoda], 12} =
               Ares.parse_search_response(raw("vyhledat_skoda_121_pocet2.json"))

      assert skoda_auto.company_name == "Škoda Auto a.s."
      assert skoda.ico == "00213101"
    end

    test "positive control: a captured page that holds every match is {:ok, subjects}" do
      assert {:ok, [%{ico: "00177041"}]} =
               Ares.parse_search_response(raw("vyhledat_skoda_auto_121.json"))
    end

    test "a list without pocetCelkem cannot say it is complete and is an error" do
      body = %{"ekonomickeSubjekty" => [record("00177041")]}

      assert {:error, {:unexpected_response, _}} = Ares.parse_search_response(body)
    end

    test "a page with an entry that is not a record is an error, not a shorter page" do
      body = %{"pocetCelkem" => 2, "ekonomickeSubjekty" => [record("00177041"), "00213101"]}

      assert {:error, {:unexpected_response, _}} = Ares.parse_search_response(body)
    end

    test "an empty page under a positive pocetCelkem is an error" do
      body = %{"pocetCelkem" => 12, "ekonomickeSubjekty" => []}

      assert {:error, {:unexpected_response, _}} = Ares.parse_search_response(body)
    end

    test "a body that is not a search answer is an error, not an empty result" do
      assert {:error, {:unexpected_response, _}} = Ares.parse_search_response("<html>")
      assert {:error, {:unexpected_response, _}} = Ares.parse_search_response(%{"kod" => "CHYBA"})
    end
  end

  describe "subject_result/2" do
    # A 200 body that was not a record came back as {:ok, %{error: :parse_error}} and was
    # cached for six hours.
    test "a body that is not an ARES record is an error" do
      assert {:error, {:parse_error, "<html>údržba</html>"}} =
               Ares.subject_result("<html>údržba</html>", "00177041")

      assert {:error, {:parse_error, ""}} = Ares.subject_result("", "00177041")
    end

    test "positive control: a captured record is a result" do
      assert {:ok, %{ico: "00177041", company_name: "Škoda Auto a.s."}} =
               Ares.subject_result(record("00177041"), "00177041")
    end
  end

  # `search_by_name/1` answers `{:partial, page, total}` for a cut-off page (GitLab #2122).
  # No lib module calls it, so no caller has to handle that shape; a new caller fails this
  # test until it handles the partial page and is listed here.
  describe "callers of search_by_name/1" do
    @apps_dir Path.expand("../../../../..", __DIR__)
    @handled []

    test "are only those that handle a partial page" do
      callers =
        for path <- Path.wildcard(Path.join(@apps_dir, "*/lib/**/*.{ex,exs}")),
            relative <- [Path.relative_to(path, @apps_dir)],
            relative != "prismatic_web/lib/prismatic_web/czech_legal/clients/ares.ex",
            source <- [File.read!(path)],
            source =~ "CzechLegal.Clients.Ares",
            source =~ ~r/Ares(\.|, :)search_by_name\b/,
            do: relative

      assert Enum.sort(callers) == @handled
    end

    test "positive control: the scan sees the module's users" do
      users =
        for path <- Path.wildcard(Path.join(@apps_dir, "*/lib/**/*.{ex,exs}")),
            File.read!(path) =~ "alias PrismaticWeb.CzechLegal.Clients.Ares\n",
            do: Path.relative_to(path, @apps_dir)

      assert "prismatic_web/lib/prismatic_web/contexts/czech_legal_intelligence.ex" in users
    end
  end

  describe "requests" do
    test "the name search is a POST to /ekonomicke-subjekty/vyhledat" do
      assert {:post, url, %{"obchodniJmeno" => "Navigara"}} = Ares.search_request("Navigara")
      assert String.ends_with?(url, "/ekonomicke-subjekty/vyhledat")
    end

    test "an IČO that is not eight digits is refused without a request" do
      assert Ares.get_economic_subject("123/../x") == {:error, {:invalid_ico, "123/../x"}}
    end

    test "an error object answered with 200 is not a record" do
      assert {:error, {:unexpected_response, _}} =
               Ares.subject_result(%{"kod" => "CHYBA_VSTUPU"}, "00177041")
    end
  end

  # `PrismaticOsintSources.Adapters.Czech.Ares` caches differently shaped records in
  # `:ares_cache`; sharing the table let one client's entry answer the other's lookup.
  test "the client caches in its own table, not the osint_sources adapter's :ares_cache" do
    refute Ares.cache_table() == :ares_cache
  end

  # The old `:httpc` fallback rescued every exception into a fabricated "Navigara AI s.r.o."
  # record stamped with the requested IČO.
  test "the client has no :httpc fallback that answered a failure with invented data" do
    {:ok, {Ares, [imports: imports]}} = :beam_lib.chunks(:code.which(Ares), [:imports])
    refute Enum.any?(imports, &match?({:httpc, _, _}, &1))
  end
end
