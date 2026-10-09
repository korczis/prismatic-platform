defmodule Prismatic.OSINT.CzechLegal.Clients.CommercialRegisterTest do
  @moduledoc """
  The public-register client end to end, without a socket: every request is
  answered by a `Req.Test` stub serving captured live pages
  (`Prismatic.OrJusticeFixtures`).

  Regression for GitLab #2093: the client used to request endpoints that do
  not exist, match selectors that do not exist, fold HTTP 404 into `{:ok, []}`
  and invent `UNKNOWN_<random>` ids. "Could not read the register" must be an
  error, distinguishable from the register's own empty answer.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister

  # Answers with the fixtures and reports each request to the test process.
  defp stub_register do
    test = self()

    stub(fn conn ->
      conn = Plug.Conn.fetch_query_params(conn)
      send(test, {:request, conn.host, conn.request_path, conn.query_params})
      Fixtures.route(conn)
    end)
  end

  describe "search_by_ico/1" do
    test "returns the register's hit with its real subjektId and derived URLs" do
      stub_register()

      assert {:ok, [hit]} = CommercialRegister.search_by_ico("25725882")

      assert hit.subjekt_id == "515574"
      assert hit.company_name == "REDACTED a.s."
      assert hit.ico == "25725882"

      assert hit.extract_url ==
               "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=515574&typ=PLATNY"

      assert hit.full_extract_url ==
               "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=515574&typ=UPLNY"

      assert hit.documents_url == "https://or.justice.cz/ias/ui/vypis-sl-firma?subjektId=515574"
    end

    test "asks the real search endpoint, including struck-off subjects" do
      stub_register()

      assert {:ok, _} = CommercialRegister.search_by_ico("257 25 882")

      assert_received {:request, "or.justice.cz", "/ias/ui/rejstrik-$firma", params}
      assert params == %{"ico" => "25725882", "jenPlatne" => "VSECHNY"}
    end

    test "a short IČO is left-padded to the eight digits the register prints" do
      stub_register()

      assert {:ok, []} = CommercialRegister.search_by_ico("19")
      assert_received {:request, _host, _path, %{"ico" => "00000019"}}
    end

    test "a struck-off subject is returned, flagged, without a current extract URL" do
      stub_register()

      assert {:ok, [hit]} = CommercialRegister.search_by_ico("28194306")
      assert hit.struck_off
      assert hit.subject_state == "Vymazáno"
      assert hit.extract_url == nil
      assert hit.full_extract_url =~ "subjektId=692192&typ=UPLNY"
    end

    test "the register's zero-hit answer is {:ok, []}" do
      stub_register()

      assert {:ok, []} = CommercialRegister.search_by_ico("00000019")
    end

    test "input that is not an IČO is rejected without a request" do
      stub(fn _conn -> flunk("no request expected") end)

      assert {:error, :invalid_ico} = CommercialRegister.search_by_ico("not an ico")
      assert {:error, :invalid_ico} = CommercialRegister.search_by_ico("123456789")
    end
  end

  describe "could not read the register is an error, never {:ok, []}" do
    test "HTTP 404 (the old client reported this as an empty result)" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)

      assert {:error, {:http_error, 404}} = CommercialRegister.search_by_ico("25725882")
      assert {:error, {:http_error, 404}} = CommercialRegister.search_by_name("REDACTED a.s.")
    end

    test "HTTP 500" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "<html>error</html>") end)

      assert {:error, {:http_error, 500}} = CommercialRegister.search_by_ico("25725882")
    end

    test "HTTP 429" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 429, "") end)

      assert {:error, {:http_error, 429}} = CommercialRegister.search_by_ico("25725882")
    end

    test "a transport failure" do
      stub(fn conn -> Req.Test.transport_error(conn, :timeout) end)

      assert {:error, {:transport_error, :timeout}} = CommercialRegister.search_by_ico("25725882")
    end

    test "HTTP 200 with the bare form the site returns for a refused query" do
      stub_register()

      assert {:error, {:unexpected_page, :no_result_container}} =
               CommercialRegister.search_by_name("a")
    end

    test "HTTP 200 with a page that is not the register at all" do
      stub(fn conn ->
        Req.Test.html(conn, "<html><body>Service temporarily down</body></html>")
      end)

      assert {:error, {:unexpected_page, :no_result_container}} =
               CommercialRegister.search_by_ico("25725882")
    end

    test "HTTP 200 with a non-HTML body" do
      stub(fn conn -> Req.Test.json(conn, %{"error" => "maintenance"}) end)

      assert {:error, {:unexpected_page, :non_html_body}} =
               CommercialRegister.search_by_ico("25725882")
    end
  end

  describe "search_by_name/2" do
    test "keeps the punctuation of the name and asks for up to 500 subjects" do
      stub_register()

      assert {:ok, [hit]} = CommercialRegister.search_by_name("  REDACTED   HOLDING, SE ")
      assert hit.subjekt_id == "329650"

      assert_received {:request, "or.justice.cz", "/ias/ui/rejstrik-$firma", params}

      assert params == %{
               "nazev" => "REDACTED HOLDING, SE",
               "typHledani" => "STARTS_WITH",
               "jenPlatne" => "VSECHNY",
               "polozek" => "500"
             }
    end

    test "mode :word_prefix maps to the site's CONTAINS search" do
      stub_register()

      assert {:ok, _} = CommercialRegister.search_by_name("REDACTED HOLDING", mode: :word_prefix)
      assert_received {:request, _host, _path, %{"typHledani" => "CONTAINS"}}
    end

    test "returns every subject of a list the register cut off" do
      stub_register()

      assert {:ok, hits} = CommercialRegister.search_by_name("REDACTED")
      assert length(hits) == 50
    end

    test "rejects an empty name and unknown options without a request" do
      stub(fn _conn -> flunk("no request expected") end)

      assert {:error, :invalid_name} = CommercialRegister.search_by_name("   ")

      assert {:error, {:invalid_option, :fuzzy}} =
               CommercialRegister.search_by_name("X", mode: :fuzzy)

      assert {:error, {:invalid_option, 10}} =
               CommercialRegister.search_by_name("X", max_results: 10)
    end
  end

  describe "get_company_details/1" do
    test "reads the current extract of a subjektId" do
      stub_register()

      assert {:ok, details} = CommercialRegister.get_company_details("515574")

      assert_received {:request, "or.justice.cz", "/ias/ui/rejstrik-firma.vysledky",
                       %{"subjektId" => "515574", "typ" => "PLATNY"}}

      assert details.subjekt_id == "515574"
      assert details.extract_type == :current
      assert details.company_name == "REDACTED a.s."
      assert details.ico == "25725882"
      assert Decimal.equal?(details.share_capital, Decimal.new("350000000"))
      assert %DateTime{} = details.fetched_at

      assert details.source_url ==
               "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=515574&typ=PLATNY"
    end

    test "an unknown subjektId is an error, not a company named \"Unknown Company\"" do
      stub_register()

      assert {:error, {:unexpected_page, :invalid_subjekt_id}} =
               CommercialRegister.get_company_details("999999999")
    end

    test "an id that is not a subjektId is rejected without a request" do
      stub(fn _conn -> flunk("no request expected") end)

      assert {:error, :invalid_subjekt_id} = CommercialRegister.get_company_details("COMP-123")
    end

    test "a failed fetch is an error" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "") end)

      assert {:error, {:http_error, 503}} = CommercialRegister.get_company_details("515574")
    end
  end

  describe "live smoke test (excluded by default; run with --include live_network)" do
    @describetag :live_network
    @describetag timeout: 60_000

    setup do
      # Talk to the real site, at the client's default two-second pace.
      Application.delete_env(:prismatic, :czech_legal_req_options)
      Application.delete_env(:prismatic, CommercialRegister)
      :ok
    end

    test "IČO 25725882 resolves to REDACTED a.s. and its extract is readable" do
      assert {:ok, [hit]} = CommercialRegister.search_by_ico("25725882")
      assert hit.company_name == "REDACTED a.s."
      assert hit.subjekt_id == "515574"

      assert {:ok, details} = CommercialRegister.get_company_details(hit.subjekt_id)
      assert details.ico == "25725882"
      assert details.legal_form == "Akciová společnost"
    end
  end

  describe "search_page_by_name/2 (a cut-off list is visible to the caller)" do
    test "a complete list is not truncated and carries the stated count" do
      stub_register()

      assert {:ok, %{truncated: false, stated_count: 1, hits: [hit]}} =
               CommercialRegister.search_page_by_name("REDACTED HOLDING")

      assert hit.extract_url =~ "subjektId=329650&typ=PLATNY"
    end

    test "a list the register cut off is flagged, with no total" do
      stub_register()

      assert {:ok, %{truncated: true, stated_count: nil, hits: hits}} =
               CommercialRegister.search_page_by_name("REDACTED")

      assert length(hits) == 50
    end

    test "errors are the same as for search_by_name/2" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)

      assert {:error, {:http_error, 500}} = CommercialRegister.search_page_by_name("REDACTED")
      assert {:error, :invalid_name} = CommercialRegister.search_page_by_name(" ")
    end
  end

  describe "name search modes match the live form's \"Typ hledání v názvu\" select" do
    # Checked against or.justice.cz on 2026-10-08. The option labels are kept
    # in the bare-form fixture.
    test "the form offers CONTAINS = \"Dle začátku slov\" and STARTS_WITH = \"Od začátku\"" do
      form = Fixtures.html("search_name_a_no_result_container.html")

      assert form =~ ~s(<option value="CONTAINS">Dle začátku slov</option>)
      assert form =~ ~s(<option selected="selected" value="STARTS_WITH">Od začátku</option>)
    end

    test ":starts_with sends STARTS_WITH and :word_prefix sends CONTAINS" do
      stub_register()

      assert {:ok, _} = CommercialRegister.search_by_name("REDACTED HOLDING", mode: :starts_with)
      assert_received {:request, _host, _path, %{"typHledani" => "STARTS_WITH"}}

      assert {:ok, _} = CommercialRegister.search_by_name("REDACTED HOLDING", mode: :word_prefix)
      assert_received {:request, _host, _path, %{"typHledani" => "CONTAINS"}}
    end
  end
end
