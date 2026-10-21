defmodule PrismaticCrawler.HttpClientTest do
  @moduledoc """
  `PrismaticCrawler.HttpClient` sends through Finch, which decodes nothing
  (GitLab #2095). It advertises `Accept-Encoding: identity`, and a 2xx body a
  server compressed anyway is `{:error, {:undecoded_content_encoding, codecs}}`
  instead of gzip bytes handed to the parsers.

  Offline: a one-shot HTTP/1.1 server on 127.0.0.1 answers the real Finch
  request (`PrismaticCrawler.OneShotHttp`).
  """
  use ExUnit.Case, async: false

  import PrismaticCrawler.OneShotHttp

  alias PrismaticCrawler.HttpClient

  @page "<html><body><p>registered company</p></body></html>"

  setup do
    if !Process.whereis(PrismaticCrawler.Finch) do
      start_supervised!({Finch, name: PrismaticCrawler.Finch})
    end

    :ok
  end

  describe "get/3" do
    test "a gzip body sent despite Accept-Encoding: identity is an error" do
      port = serve_once([{"content-encoding", "gzip"}], :zlib.gzip(@page))

      assert HttpClient.get("http://127.0.0.1:#{port}/", [], timeout: 5_000, retries: 0) ==
               {:error, {:undecoded_content_encoding, ["gzip"]}}

      assert_receive {:request, request}, 1_000
      assert advertised_encoding(request) == "identity"
    end

    test "an uncompressed body is returned (positive control)" do
      port = serve_once([], @page)

      assert {:ok, %Finch.Response{status: 200, body: @page}} =
               HttpClient.get("http://127.0.0.1:#{port}/", [], timeout: 5_000, retries: 0)
    end
  end
end
