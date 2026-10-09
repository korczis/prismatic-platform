defmodule Prismatic.Registries.CzechRegistryClientOfflineTest do
  @moduledoc """
  Offline regression coverage for `CzechRegistryClient.search_person/1`
  (no socket is opened; see `Prismatic.Registries.OfflineCase`).

  Pins the 2026-07-29 error-surfacing change: a source whose lookup FAILED is
  listed under `errors` / `sources_failed`, so an empty field is a clean
  negative only when its source is absent from `errors`. Before, every failure
  collapsed into `[]` and a bot-walled ČÚZK or a 500 from ISIR read as "no
  records". The four sources run in `Task.async`; `Req.Test` stubs follow the
  `$callers` chain, so one stub routed by host serves all of them.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.CzechRegistryClient

  defp route(conn) do
    case conn.host do
      "ares.gov.cz" ->
        Req.Test.json(conn, %{
          "pocetCelkem" => 1,
          "ekonomickeSubjekty" => [
            %{
              "ico" => "11111111",
              "obchodniJmeno" => "Martin Pavlík",
              "sidlo" => %{"nazevObce" => "Brno"}
            }
          ]
        })

      "infosoud.justice.cz" ->
        Req.Test.html(conn, "<html><body></body></html>")

      "isir.justice.cz" ->
        Plug.Conn.send_resp(conn, 500, "")

      "nahlizenidokn.cuzk.cz" ->
        redirect(conn, "https://validate.perfdrive.com/challenge")
    end
  end

  describe "search_person/1" do
    test "failed sources are named in errors/sources_failed while successful ones keep their data" do
      stub(&route/1)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Martin Pavlík")

      assert [%{name: "Martin Pavlík", ico: "11111111"}] = consolidated.business_connections
      assert consolidated.court_records == []
      assert consolidated.insolvency_records == []
      assert consolidated.property_ownership == []

      assert Enum.sort(consolidated.sources_failed) == [:cuzk, :isir]

      assert %{source: :isir, reason: {:api_error, 500}} =
               Enum.find(consolidated.errors, &(&1.source == :isir))

      assert %{source: :cuzk, reason: :not_publicly_searchable} =
               Enum.find(consolidated.errors, &(&1.source == :cuzk))

      assert consolidated.search_term == "Martin Pavlík"
    end

    test "with every source answering, errors is empty and sources_failed is empty" do
      stub(fn conn ->
        case conn.host do
          "ares.gov.cz" ->
            Req.Test.json(conn, %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []})

          # The register's real zero-debtor page. A bare "<td>nic</td>" page
          # stood here; it carries no stated count and is now, correctly, an
          # unread source rather than an answer.
          "isir.justice.cz" ->
            Req.Test.html(
              conn,
              Prismatic.OrJusticeFixtures.isir("lustrace_ic_25725882_zero_debtors.html")
            )

          "nahlizenidokn.cuzk.cz" ->
            Req.Test.html(conn, "<html><body></body></html>")

          _ ->
            Req.Test.html(conn, "<html><body></body></html>")
        end
      end)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Nikdo Neznámý")
      assert consolidated.errors == []
      assert consolidated.sources_failed == []
      assert consolidated.business_connections == []
    end
  end
end
