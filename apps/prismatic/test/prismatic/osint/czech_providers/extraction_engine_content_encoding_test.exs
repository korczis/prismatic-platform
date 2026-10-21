defmodule Prismatic.OSINT.CzechProviders.ExtractionEngineContentEncodingTest do
  @moduledoc """
  `ExtractionEngine` sends through Finch, which decodes nothing (GitLab #2095).
  It advertises `Accept-Encoding: identity`, but a server or cache that
  compresses anyway used to hand gzip bytes to Floki, and the ISIR scraper
  answered `{:ok, %{results: [], total_count: 0}}` - "no insolvency" for a page
  it never read. Such a response is now refused before parsing.

  Offline: a one-shot HTTP/1.1 server on 127.0.0.1 (`:gen_tcp`) plays ARES or the ISIR
  web host, so the real Finch request path is exercised without the network.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechProviders.ExtractionEngine

  @page """
  <html><body><table class="result">
  <tr><th>Spisová značka</th><th>Dlužník</th><th>Stav</th></tr>
  <tr><td>INS 1234/2024</td><td>Example s.r.o.</td><td>Zahájeno</td><td>12345678</td></tr>
  </table></body></html>
  """

  setup do
    unless Process.whereis(Prismatic.Finch) do
      start_supervised!({Finch, name: Prismatic.Finch})
    end

    # cache_result/4 writes here after a successful extraction.
    if :ets.whereis(:extraction_cache) == :undefined do
      :ets.new(:extraction_cache, [:named_table, :public, :set])
    end

    :ok
  end

  test "a gzip page sent despite Accept-Encoding: identity is an error, not an empty result" do
    port = serve_once(200, [{"content-encoding", "gzip"}], :zlib.gzip(@page))

    assert ExtractionEngine.extract_data(isir_provider(port), "Example", :insolvency_search,
             use_cache: false,
             retry_count: 0,
             timeout: 5_000
           ) == {:error, {:http_request, {:undecoded_content_encoding, ["gzip"]}}}

    assert_receive {:request, request}, 1_000
    assert advertised_encoding(request) == "identity"
  end

  test "an uncompressed page is parsed (positive control)" do
    port = serve_once(200, [], @page)

    assert {:ok, %{total_count: 1, results: [row]}} =
             ExtractionEngine.extract_data(isir_provider(port), "Example", :insolvency_search,
               use_cache: false,
               retry_count: 0,
               timeout: 5_000
             )

    assert row.debtor_name == "Example s.r.o."
  end

  # Before the fix the search form was requested with a map of headers, which
  # Mint rejects with FunctionClauseError, so no Justice search went out at all.
  test "a gzip Justice search form is an error, not 'no companies found'" do
    port =
      serve_once(200, [{"content-encoding", "gzip"}], :zlib.gzip("<html><form></form></html>"))

    provider = %{id: "justice_cz_or", base_url: "http://127.0.0.1:#{port}"}

    assert ExtractionEngine.extract_data(provider, "Example s.r.o.", :company_search,
             use_cache: false,
             retry_count: 0,
             timeout: 5_000
           ) == {:error, {:http_request, {:undecoded_content_encoding, ["gzip"]}}}

    assert_receive {:request, request}, 1_000
    assert advertised_encoding(request) == "identity"
  end

  describe "ARES lookup (http_get/3)" do
    @ares_record Path.expand("../../../fixtures/ares/ekonomicke_subjekty_00177041.json", __DIR__)

    test "a gzip record is an error, not a parse failure or an empty result" do
      port = serve_once(200, [{"content-encoding", "gzip"}], :zlib.gzip(File.read!(@ares_record)))

      assert ExtractionEngine.extract_data(ares_provider(port), "00177041", :ico_lookup,
               use_cache: false,
               retry_count: 0,
               timeout: 5_000
             ) == {:error, {:http_request, {:undecoded_content_encoding, ["gzip"]}}}
    end

    # Before the fix http_get/3 passed `timeout:`/`recv_timeout:`, which Finch
    # rejects with ArgumentError, so no ARES lookup ever reached the network.
    test "an uncompressed record is parsed (positive control)" do
      port = serve_once(200, [], File.read!(@ares_record))

      assert {:ok, %{ico: "00177041"}} =
               ExtractionEngine.extract_data(ares_provider(port), "00177041", :ico_lookup,
                 use_cache: false,
                 retry_count: 0,
                 timeout: 5_000
               )
    end
  end

  defp ares_provider(port), do: %{id: "ares_gov_cz", api_endpoint: "http://127.0.0.1:#{port}"}

  defp isir_provider(port), do: %{id: "isir_justice_cz", base_url: "http://127.0.0.1:#{port}"}

  defp advertised_encoding(request) do
    request
    |> String.split("\r\n")
    |> Enum.find_value(fn line ->
      case String.split(line, ":", parts: 2) do
        [name, value] -> if String.downcase(name) == "accept-encoding", do: String.trim(value)
        _ -> nil
      end
    end)
  end

  # Accepts one connection, reports the request head to the test process and
  # answers with `status`, `headers` and `body`.
  defp serve_once(status, headers, body) do
    test = self()

    spawn_link(fn ->
      {:ok, listen} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
      {:ok, port} = :inet.port(listen)
      send(test, {:port, port})
      {:ok, socket} = :gen_tcp.accept(listen, 10_000)
      send(test, {:request, read_head(socket, "")})

      head =
        Enum.map_join(
          [{"content-type", "text/html; charset=utf-8"} | headers] ++
            [{"content-length", Integer.to_string(byte_size(body))}, {"connection", "close"}],
          fn {name, value} -> "#{name}: #{value}\r\n" end
        )

      # The client may have given up already; the test asserts on what it returned.
      _ = :gen_tcp.send(socket, ["HTTP/1.1 #{status} OK\r\n", head, "\r\n", body])
      :gen_tcp.close(socket)
      :gen_tcp.close(listen)
    end)

    assert_receive {:port, port}, 1_000
    port
  end

  defp read_head(socket, acc) do
    if String.contains?(acc, "\r\n\r\n") do
      acc
    else
      case :gen_tcp.recv(socket, 0, 5_000) do
        {:ok, data} -> read_head(socket, acc <> data)
        {:error, _reason} = error -> error
      end
    end
  end
end
