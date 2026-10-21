defmodule Prismatic.Registries.UndecodedResponseOfflineTest do
  @moduledoc """
  Regression coverage for GitLab #2095 (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  Req 0.6 decompresses a response only when the request passed
  `compressed: true`, and only for codecs it has a decoder for: gzip always,
  `br` with `:brotli`, `zstd` with `:ezstd`, deflate never. The ČÚZK client and
  the commercial-register client (through `Prismatic.OSINT.CzechLegal.Clients.Base`)
  sent their own `Accept-Encoding: gzip, deflate`, so a server was invited to
  answer deflate. Req then returned the compressed bytes with status 200, and
  the client handed them to Floki: a page that was never read could come back
  as "no records".

  These tests pin both halves of the fix: the request advertises only codecs
  Req can decode, and a body Req left compressed is a typed error.
  """

  use Prismatic.Registries.OfflineCase, async: false

  import Prismatic.AcceptEncodingAssertions, only: [assert_only_decodable: 1]

  alias Prismatic.Registries.CuzkClient
  alias Prismatic.Registries.JusticeClient

  @property_html """
  <html><body><table class="result-table">
    <tr><th>Adresa</th><th>Parcela</th><th>Výměra</th><th>Vlastník</th></tr>
    <tr><td>Katlářská 1, Brno</td><td>123/4</td><td>500 m2</td><td>Jan Novák</td></tr>
  </table></body></html>
  """

  defp report_accept_encoding(conn, test_pid) do
    send(test_pid, {:advertised, Plug.Conn.get_req_header(conn, "accept-encoding")})
    conn
  end

  # Req has no deflate decoder, so this body reaches the client still compressed.
  defp deflate(conn, html) do
    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.put_resp_header("content-encoding", "deflate")
    |> Plug.Conn.send_resp(200, :zlib.compress(html))
  end

  describe "CuzkClient.search_by_address/2" do
    test "advertises only codecs Req can decode" do
      test_pid = self()

      stub(fn conn ->
        conn
        |> report_accept_encoding(test_pid)
        |> Plug.Conn.put_resp_content_type("text/html")
        |> Plug.Conn.send_resp(200, @property_html)
      end)

      assert {:ok, [_property]} = CuzkClient.search_by_address("Katlářská", "Brno")
      assert_received {:advertised, advertised}
      assert_only_decodable(advertised)
    end

    test "a page Req could not decode is an error, not an empty result" do
      stub(&deflate(&1, @property_html))

      assert {:error, {:undecoded_content_encoding, ["deflate"]}} =
               CuzkClient.search_by_address("Katlářská", "Brno")
    end
  end

  describe "JusticeClient.search_commercial_register/1" do
    test "advertises only codecs Req can decode" do
      html = Prismatic.OrJusticeFixtures.html("search_name_REDACTED_holding.html")
      test_pid = self()

      stub(fn conn ->
        conn
        |> report_accept_encoding(test_pid)
        |> Plug.Conn.put_resp_content_type("text/html")
        |> Plug.Conn.send_resp(200, html)
      end)

      assert {:ok, [_entry]} = JusticeClient.search_commercial_register("REDACTED HOLDING")
      assert_received {:advertised, advertised}
      assert_only_decodable(advertised)
    end

    test "a result page Req could not decode is an error, not an empty result" do
      html = Prismatic.OrJusticeFixtures.html("search_name_REDACTED_holding.html")
      stub(&deflate(&1, html))

      assert {:error, {:undecoded_content_encoding, ["deflate"]}} =
               JusticeClient.search_commercial_register("REDACTED HOLDING")
    end
  end
end
