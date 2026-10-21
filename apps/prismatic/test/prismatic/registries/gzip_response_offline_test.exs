defmodule Prismatic.Registries.GzipResponseOfflineTest do
  @moduledoc """
  Regression coverage for the Req 0.5 -> 0.6 upgrade (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  The commercial-register and cadastre requests advertise gzip, so the servers
  answer gzip. Req 0.5 decompressed such a response unconditionally; Req 0.6.1
  decompresses only when the request sets `compressed: true`. Without that
  option the clients hand raw gzip bytes to Floki, which finds no rows, and a
  company or a property that exists reads as `{:ok, []}` — a silent false
  negative. Codecs Req cannot decode (deflate) are covered in
  `undecoded_response_offline_test.exs` (GitLab #2095).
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
      # a captured or.justice.cz result page: the register's own markup is what the
      # parser reads, so a gzip body it could not decompress would read as no result
      html = Prismatic.OrJusticeFixtures.html("search_name_REDACTED_holding.html")
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:advertises_gzip, advertises_gzip?(conn)})
        gzip(conn, html)
      end)

      assert {:ok, [entry]} = JusticeClient.search_commercial_register("REDACTED HOLDING")
      assert entry.name == "REDACTED HOLDING, SE"
      assert entry.ico == "27927822"
      assert_received {:advertises_gzip, true}
    end
  end

  # The owner search sends no request any more (GitLab #2094 item 11); the
  # address search shares the request path.
  describe "CuzkClient.search_by_address/2" do
    test "a gzip-encoded result page is decompressed before parsing" do
      html = """
      <html><body><table class="result-table">
        <tr><th>Adresa</th><th>Parcela</th><th>Výměra</th><th>Vlastník</th></tr>
        <tr><td>Katlářská 1, Brno</td><td>123/4</td><td>500 m2</td><td>Jan Novák</td></tr>
      </table></body></html>
      """

      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:advertises_gzip, advertises_gzip?(conn)})
        gzip(conn, html)
      end)

      assert {:ok, [property]} = CuzkClient.search_by_address("Katlářská", "Brno")
      assert property.parcel_number == "123/4"
      assert property.owner == "Jan Novák"
      assert_received {:advertises_gzip, true}
    end
  end
end
