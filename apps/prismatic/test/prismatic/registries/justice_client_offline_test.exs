defmodule Prismatic.Registries.JusticeClientOfflineTest do
  @moduledoc """
  Offline regression coverage for the ISIR ("lustrace") half of the Justice
  client (no socket is opened; see `Prismatic.Registries.OfflineCase`).

  Pins the 2026-07-29 parser rewrite: the real ISIR result page renders each
  hit as a `<td class="underLined">` holding several
  `<table class="vysledekLustrace">` blocks (header with the detail link,
  "Spisová značka", person / IČ / address, "Stav řízení"). The previous parser
  looked for `table.result tr` cells that the server never renders, so every
  insolvency search returned `{:ok, []}` — a debtor with real cases read as
  clean. The markup below mirrors the live page shape recorded in the client
  comments (both the active and the closed-case span classes).
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.JusticeClient

  @search_path "/isir/ueu/vysledek_lustrace.do"

  defp entry(opts) do
    span_class = Keyword.get(opts, :span_class, "vysledekLustrace")
    id = Keyword.fetch!(opts, :id)

    """
    <td class="underLined">
      <table class="vysledekLustrace">
        <tr><td>#{id}.</td><td><a href="evidence_upadcu_detail.do?id=#{id}">Detail</a></td></tr>
      </table>
      <table class="vysledekLustrace">
        <tr><th>Spisová značka:</th>
            <td><span class="#{span_class}">KSBR
                  #{Keyword.fetch!(opts, :case_number)}</span>
                <i><b><span class="#{span_class}">#{Keyword.fetch!(opts, :court)}</span></b></i></td></tr>
      </table>
      <table class="vysledekLustrace">
        <tr><th>Jméno/název:</th><td>#{Keyword.fetch!(opts, :debtor)}</td></tr>
        <tr><th>IČ:</th><td>#{Keyword.get(opts, :ico, "")}</td></tr>
        <tr><th>Rodné číslo / Datum nar.:</th><td>#{Keyword.get(opts, :birth, "")}</td></tr>
        <tr><th>Bydliště:</th><td>#{Keyword.get(opts, :address, "")}</td></tr>
      </table>
      <table class="vysledekLustrace">
        <tr><th>Stav řízení:</th><td>#{Keyword.fetch!(opts, :status)}</td></tr>
      </table>
    </td>
    """
  end

  # Like the real page, a result list states how many debtors it holds. The
  # count defaults to the number of result cells in `inner`.
  defp page(inner, count \\ nil) do
    count = count || length(String.split(inner, ~s(class="underLined"))) - 1

    """
    <html><body>
    <table class="vysledekLustrace"><tr>
      <td>POČET NALEZENÝCH DLUŽNÍKŮ</td><td><b>#{count}</b></td>
    </tr></table>
    <table><tr>#{inner}</tr></table>
    </body></html>
    """
  end

  describe "search_insolvency/1 parses the real lustrace markup" do
    test "active and closed cases are both extracted with case number, court, person and status" do
      html =
        page(
          entry(
            id: 1,
            case_number: "INS 12345 / 2023",
            court: "Krajský soud v Brně",
            debtor: "Martin Pavlík",
            birth: "01.02.1980",
            address: "Brno, Kotlářská 12",
            status: "Prohlášený konkurs"
          ) <>
            entry(
              id: 2,
              span_class: "skoncenyVysledekLustrace",
              case_number: "INS 999 / 2019",
              court: "Městský soud v Praze",
              debtor: "Firma s.r.o.",
              ico: "12345678",
              status: "Odškrtnutá - skončená věc"
            )
        )

      stub(fn conn ->
        send(
          self(),
          {:isir_request, conn.method, conn.request_path, URI.decode_query(conn.query_string)}
        )

        Req.Test.html(conn, html)
      end)

      assert {:ok, [first, second]} = JusticeClient.search_insolvency("Martin Pavlík")

      assert_received {:isir_request, "GET", @search_path, query}
      assert query["nazev_osoby"] == "Martin Pavlík"
      assert query["aktualnost"] == "AKTUALNI_I_UKONCENA"

      assert first.case_number == "KSBR INS 12345 / 2023"
      assert first.court == "Krajský soud v Brně"
      assert first.debtor == "Martin Pavlík"
      assert first.birth_info == "01.02.1980"
      assert first.address == "Brno, Kotlářská 12"
      assert first.status == "Prohlášený konkurs"
      assert first.detail_url == "https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do?id=1"

      assert second.case_number == "KSBR INS 999 / 2019"
      assert second.court == "Městský soud v Praze"
      assert second.ico == "12345678"
      assert second.status == "Odškrtnutá - skončená věc"
    end

    test "an eight-digit query is sent as an IČ filter" do
      stub(fn conn ->
        send(self(), {:isir_query, URI.decode_query(conn.query_string)})
        Req.Test.html(conn, page(""))
      end)

      assert {:ok, []} = JusticeClient.search_insolvency("12345678")
      assert_received {:isir_query, %{"ic" => "12345678"}}
    end

    test "a page that states zero debtors is {:ok, []}" do
      stub(fn conn -> Req.Test.html(conn, page("<td>žádné výsledky</td>")) end)
      assert {:ok, []} = JusticeClient.search_insolvency("Nikdo Neznámý")
    end

    test "ISIR's too-broad rejection is an explicit error, not a clean negative" do
      stub(fn conn ->
        Req.Test.html(
          conn,
          "<html><body><p>Zadaný dotaz je příliš obecný, upřesněte prosím zadání.</p></body></html>"
        )
      end)

      assert {:error, :query_too_broad} = JusticeClient.search_insolvency("Novák")
    end

    test "a result cell with fewer tables than the real layout is an error, not a dropped debtor" do
      malformed =
        ~s(<td class="underLined"><table class="vysledekLustrace"><tr><td>1.</td></tr></table></td>)

      stub(fn conn -> Req.Test.html(conn, page(malformed)) end)

      assert {:error, {:unexpected_page, :unreadable_result}} =
               JusticeClient.search_insolvency("Martin Pavlík")
    end

    test "extra tables inside an entry do not shift the labelled fields" do
      extra =
        ~s(<table class="vysledekLustrace"><tr><th>Poznámka:</th><td>bez vlivu</td></tr></table>)

      html =
        page(
          entry(
            id: 7,
            case_number: "INS 7 / 2024",
            court: "Krajský soud v Ostravě",
            debtor: "Petr Dvořák",
            status: "Povolené oddlužení"
          )
          |> String.replace("</td>\n", extra <> "</td>\n")
        )

      stub(fn conn -> Req.Test.html(conn, html) end)

      assert {:ok, [only]} = JusticeClient.search_insolvency("Petr Dvořák")
      assert only.debtor == "Petr Dvořák"
      assert only.status == "Povolené oddlužení"
      assert only.court == "Krajský soud v Ostravě"
    end

    test "a server error is surfaced as an API error" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)
      assert {:error, {:api_error, 500}} = JusticeClient.search_insolvency("Martin Pavlík")
    end
  end

  describe "search_insolvency/1 needs positive evidence of a result page (regression, #2093)" do
    alias Prismatic.OrJusticeFixtures, as: Fixtures

    test "the real zero-debtor page is {:ok, []}" do
      html = Fixtures.isir("lustrace_ic_25725882_zero_debtors.html")
      assert html =~ "POČET NALEZENÝCH DLUŽNÍKŮ"

      stub(fn conn -> Req.Test.html(conn, html) end)
      assert {:ok, []} = JusticeClient.search_insolvency("25725882")
    end

    test "the real one-debtor page yields the proceeding" do
      stub(fn conn ->
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))
      end)

      assert {:ok, [entry]} = JusticeClient.search_insolvency("25083325")

      assert entry.debtor == "Sberbank CZ, a.s. v likvidaci"
      assert entry.ico == "25083325"
      assert entry.case_number == "MSPH 95 INS 12575 / 2022"
      assert entry.court == "Městského soudu v Praze"
      assert entry.status == "Prohlášený konkurs"
      assert entry.address == "Praha 5, U Trezorky 921/2, PSČ 158 00"
      assert entry.detail_url =~ "evidence_upadcu_detail.do?id="
    end

    test "the real \"too general\" page is an explicit error" do
      stub(fn conn -> Req.Test.html(conn, Fixtures.isir("lustrace_nazev_a_too_general.html")) end)

      assert {:error, :query_too_broad} = JusticeClient.search_insolvency("a")
    end

    test "a 200 page that is not a result list is an error, not {:ok, []}" do
      for html <- [
            "<html><body></body></html>",
            "<html><body><h1>Služba je dočasně nedostupná</h1></body></html>",
            "<html><body><table><tr><td>žádné výsledky</td></tr></table></body></html>",
            Fixtures.html("search_ico_00000019_zero_hits.html")
          ] do
        stub(fn conn -> Req.Test.html(conn, html) end)

        assert {:error, {:unexpected_page, :no_result_count}} =
                 JusticeClient.search_insolvency("25725882")
      end
    end

    test "a stated count that disagrees with the entries read is an error" do
      one = Fixtures.isir("lustrace_ic_25083325_one_debtor.html")

      claims_two = String.replace(one, "<b>1</b>", "<b>2</b>")
      stub(fn conn -> Req.Test.html(conn, claims_two) end)

      assert {:error, {:unexpected_page, {:result_count_mismatch, stated: 2, parsed: 1}}} =
               JusticeClient.search_insolvency("25083325")

      # A page that states one debtor but whose list is missing: the old
      # parser answered {:ok, []} here.
      zero = Fixtures.isir("lustrace_ic_25725882_zero_debtors.html")
      claims_one = String.replace(zero, "<b>0</b>", "<b>1</b>")
      stub(fn conn -> Req.Test.html(conn, claims_one) end)

      assert {:error, {:unexpected_page, {:result_count_mismatch, stated: 1, parsed: 0}}} =
               JusticeClient.search_insolvency("25725882")
    end
  end

  describe "a list ISIR cut off is visible to the caller (regression, #2093)" do
    alias Prismatic.OrJusticeFixtures, as: Fixtures

    test "search_insolvency_page/1 flags a page that states more debtors than it lists" do
      stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(60, 50)) end)

      assert {:ok, %{truncated: true, stated_count: 60, entries: entries}} =
               JusticeClient.search_insolvency_page("Sberbank")

      assert length(entries) == 50
      assert hd(entries).debtor == "Sberbank CZ, a.s. v likvidaci"
    end

    test "a complete page is not flagged" do
      stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(3, 3)) end)

      assert {:ok, %{truncated: false, stated_count: 3, entries: [_, _, _]}} =
               JusticeClient.search_insolvency_page("Sberbank")

      stub(fn conn ->
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
      end)

      assert {:ok, %{truncated: false, stated_count: 0, entries: []}} =
               JusticeClient.search_insolvency_page("25725882")
    end

    test "search_insolvency/1 keeps returning the bare list for its existing callers" do
      stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(60, 50)) end)

      assert {:ok, entries} = JusticeClient.search_insolvency("Sberbank")
      assert length(entries) == 50
    end

    test "errors are the same for both functions" do
      stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(60, 7)) end)

      error = {:error, {:unexpected_page, {:result_count_mismatch, stated: 60, parsed: 7}}}
      assert JusticeClient.search_insolvency_page("Sberbank") == error
      assert JusticeClient.search_insolvency("Sberbank") == error
    end
  end
end
