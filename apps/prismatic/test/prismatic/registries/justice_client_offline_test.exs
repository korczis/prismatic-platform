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

  defp page(inner), do: "<html><body><table><tr>#{inner}</tr></table></body></html>"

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

    test "a page without result cells is {:ok, []}" do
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

    test "a result cell with fewer tables than the real layout is skipped, not mis-parsed" do
      malformed =
        ~s(<td class="underLined"><table class="vysledekLustrace"><tr><td>1.</td></tr></table></td>)

      stub(fn conn -> Req.Test.html(conn, page(malformed)) end)
      assert {:ok, []} = JusticeClient.search_insolvency("Martin Pavlík")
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
end
