defmodule Prismatic.OSINT.CzechLegal.Clients.ISIRTest do
  @moduledoc """
  Regression (GitLab #2094 item 1): `Clients.ISIR` parsed ISIR with selectors
  the site does not render (`tr.result, table.isir-table tbody tr,
  .proceeding-row`) and mapped a parse failure to `{:ok, []}`, so a debtor
  with real proceedings read as clean, and `ISIRAgent` published that as a
  result. The client now delegates to `JusticeClient`'s parser, which needs
  the page's own statement of how many debtors it found.

  Served with the ISIR pages captured on 2026-10-08
  (`test/fixtures/isir/README.md`). No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent
  alias Prismatic.OSINT.CzechLegal.Clients.ISIR

  defp serve(html) do
    test_pid = self()

    stub(fn conn ->
      send(test_pid, {:isir_query, conn.request_path, URI.decode_query(conn.query_string)})
      Req.Test.html(conn, html)
    end)
  end

  # Pages that are not a readable ISIR result list. The second has the shape
  # the old selectors looked for; the old client read it as a clean answer.
  defp corrupt_pages do
    one = Fixtures.isir("lustrace_ic_25083325_one_debtor.html")

    [
      "<html><body></body></html>",
      """
      <html><body><table class="isir-table"><tbody>
      <tr class="result"><td>INS 1/2024</td><td>Krajský soud</td><td>Někdo</td></tr>
      </tbody></table></body></html>
      """,
      "<html><body><h1>Služba je dočasně nedostupná</h1></body></html>",
      String.replace(one, "<b>1</b>", "<b>2</b>"),
      Fixtures.html("search_ico_00000019_zero_hits.html")
    ]
  end

  describe "search_by_ico/1" do
    test "a known debtor is found (positive control)" do
      serve(Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))

      assert {:ok, %{proceedings: [proceeding], stated_count: 1, truncated: false}} =
               ISIR.search_by_ico("25083325")

      assert_received {:isir_query, "/isir/ueu/vysledek_lustrace.do", query}
      assert query["ic"] == "25083325"
      assert query["aktualnost"] == "AKTUALNI_I_UKONCENA"

      assert proceeding.debtor_name == "Sberbank CZ, a.s. v likvidaci"
      assert proceeding.debtor_ico == "25083325"
      assert proceeding.case_number == "MSPH 95 INS 12575 / 2022"
      assert proceeding.court == "Městského soudu v Praze"
      assert proceeding.status == "Prohlášený konkurs"
      assert proceeding.debtor_address == "Praha 5, U Trezorky 921/2, PSČ 158 00"
      assert proceeding.detail_url =~ "evidence_upadcu_detail.do?id="
      assert proceeding.source_url == proceeding.detail_url
    end

    test "the page that states zero debtors is an empty, complete answer" do
      serve(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))

      assert {:ok, %{proceedings: [], stated_count: 0, truncated: false}} =
               ISIR.search_by_ico("25725882")
    end

    test "a page that cannot be read is a parse error, never {:ok, _}" do
      for html <- corrupt_pages() do
        serve(html)
        assert {:error, {:parse_error, _why}} = ISIR.search_by_ico("25083325")
      end
    end

    test "ISIR's too-broad rejection and HTTP failures are errors" do
      serve(Fixtures.isir("lustrace_nazev_a_too_general.html"))
      assert {:error, :query_too_broad} = ISIR.search_by_name("a")

      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)
      assert {:error, {:api_error, 500}} = ISIR.search_by_ico("25083325")
    end

    test "a list ISIR cut off says so" do
      serve(Fixtures.isir_page(60, 50))

      assert {:ok, %{proceedings: proceedings, stated_count: 60, truncated: true}} =
               ISIR.search_by_ico("25083325")

      assert length(proceedings) == 50
    end

    test "a short IČO is padded and a long one is refused without a request" do
      serve(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))

      assert {:ok, %{proceedings: []}} = ISIR.search_by_ico("123")
      assert_received {:isir_query, _path, %{"ic" => "00000123"}}

      assert {:error, :invalid_ico} = ISIR.search_by_ico("123456789")
      assert {:error, :invalid_ico} = ISIR.search_by_ico("n/a")
      refute_received {:isir_query, _path, _query}
    end
  end

  describe "search_by_name/1 and search_by_person_name/1" do
    test "a company name is sent whole and unsanitised in the surname field" do
      serve(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))

      assert {:ok, %{proceedings: []}} = ISIR.search_by_name(" Sberbank CZ, a.s. ")
      assert_received {:isir_query, _path, query}
      assert query["nazev_osoby"] == "Sberbank CZ, a.s."
      refute Map.has_key?(query, "jmeno_osoby")

      assert {:error, :empty_query} = ISIR.search_by_name("  ")
    end

    test "a person is sent as first name and surname" do
      serve(Fixtures.isir_person_page("Martin Pavlík", "01.02.1980", "Brno, Kotlářská 12"))

      assert {:ok, %{proceedings: [%{debtor_name: "Martin Pavlík"}]}} =
               ISIR.search_by_person_name("Martin Pavlík")

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"}}
    end

    test "a corrupt page is a parse error for name searches too" do
      for html <- corrupt_pages() do
        serve(html)
        assert {:error, {:parse_error, _why}} = ISIR.search_by_name("Sberbank CZ")
        assert {:error, {:parse_error, _why}} = ISIR.search_by_person_name("Martin Pavlík")
      end
    end
  end

  # Review finding (#2094): ISIR.search_by_name/1 and the agent logged the
  # searched name at info level. Capture includes debug lines.
  describe "no person name in the log" do
    test "client name searches and an :individual agent task log no name" do
      serve(Fixtures.isir_person_page("Martin Pavlík", "01.02.1980", "Brno, Kotlářská 12"))
      if Process.whereis(ISIRAgent) == nil, do: start_supervised!({ISIRAgent, name: ISIRAgent})
      Req.Test.allow(stub_name(), self(), Process.whereis(ISIRAgent))

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _result} = ISIR.search_by_name("Martin Pavlík")
          {:ok, _result} = ISIR.search_by_person_name("Martin Pavlík")

          {:ok, _result} =
            ISIRAgent.execute_task(%{
              investigation_id: nil,
              entity_id: "Martin Pavlík",
              entity_type: :individual
            })
        end)

      assert log =~ "ISIR search by name"
      refute log =~ "Pavlík"
      refute log =~ "Martin"
    end
  end

  describe "the closed-case marking reaches the client's proceedings" do
    test "JusticeClient reads it and the client maps it to :state" do
      serve(Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))

      assert {:ok, %{entries: [%{case_closed: false}]}} =
               Prismatic.Registries.JusticeClient.search_insolvency_page("25083325")

      serve(Fixtures.isir_case_page("Odškrtnutá - skončená věc", closed: true))

      assert {:ok, %{entries: [%{case_closed: true}]}} =
               Prismatic.Registries.JusticeClient.search_insolvency_page("25083325")

      assert {:ok, %{proceedings: [%{state: :closed}]}} = ISIR.search_by_ico("25083325")
    end
  end
end
