defmodule Prismatic.Registries.GzipResponseOfflineTest do
  @moduledoc """
  Regression coverage for the Req 0.5 -> 0.6 upgrade (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  The commercial-register and cadastre requests send their own
  `Accept-Encoding: gzip, deflate` header, so the servers answer gzip. Req 0.5
  decompressed such a response unconditionally; Req 0.6.1 decompresses only
  when the request sets `compressed: true`. Without that option the clients
  hand raw gzip bytes to Floki, which finds no rows, and a company or an owner
  that exists reads as `{:ok, []}` — a silent false negative.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.CuzkClient
  alias Prismatic.Registries.JusticeClient

  defp gzip(conn, html) do
    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.put_resp_header("content-encoding", "gzip")
    |> Plug.Conn.send_resp(200, :zlib.gzip(html))
  end

  defp advertises_gzip?(conn) do
    conn
    |> Plug.Conn.get_req_header("accept-encoding")
    |> Enum.any?(&String.contains?(&1, "gzip"))
  end

  describe "JusticeClient.search_commercial_register/1" do
    test "a gzip-encoded result page is decompressed before parsing" do
      html = """
      <html><body><table class="result-table">
        <tr><th>Název</th><th>IČO</th><th>Soud</th><th>Stav</th></tr>
        <tr><td><a href="/ias/ui/rejstrik-firma?subjektId=1">Padeliky Brno s.r.o.</a></td>
            <td>12345678</td><td>Krajský soud v Brně</td><td>Aktivní</td></tr>
      </table></body></html>
      """

      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:advertises_gzip, advertises_gzip?(conn)})
        gzip(conn, html)
      end)

      assert {:ok, [entry]} = JusticeClient.search_commercial_register("Padeliky Brno")
      assert entry.name == "Padeliky Brno s.r.o."
      assert entry.ico == "12345678"
      assert_received {:advertises_gzip, true}
    end
  end

  describe "CuzkClient.search_by_owner/1" do
    test "a gzip-encoded result page is decompressed before parsing" do
      html = """
      <html><body>
        <div class="owner-result"><span class="name">Jan Novák</span></div>
      </body></html>
      """

      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:advertises_gzip, advertises_gzip?(conn)})
        gzip(conn, html)
      end)

      assert {:ok, [_owner]} = CuzkClient.search_by_owner("Jan Novák")
      assert_received {:advertises_gzip, true}
    end
  end
end
