defmodule PrismaticCrawler.Pipeline.FetchTest do
  @moduledoc """
  `PrismaticCrawler.Pipeline.Fetch` sends through Finch, which decodes nothing
  (GitLab #2095). It advertises `Accept-Encoding: identity`, and a 2xx body a
  server compressed anyway is `{:error, {:undecoded_content_encoding, codecs}}`.

  Offline: a one-shot HTTP/1.1 server on 127.0.0.1 answers the real Finch
  request (`PrismaticCrawler.OneShotHttp`).
  """
  use ExUnit.Case, async: false

  import PrismaticCrawler.OneShotHttp

  alias PrismaticCrawler.Pipeline.Fetch

  doctest Fetch

  @page "<html><body><p>registered company</p></body></html>"

  setup do
    if !Process.whereis(PrismaticCrawler.Finch) do
      start_supervised!({Finch, name: PrismaticCrawler.Finch})
    end

    :ok
  end

  describe "execute/2" do
    test "a gzip body sent despite Accept-Encoding: identity is an error" do
      port = serve_once([{"content-encoding", "gzip"}], :zlib.gzip(@page))

      assert Fetch.execute("http://127.0.0.1:#{port}/", timeout: 5_000) ==
               {:error, {:undecoded_content_encoding, ["gzip"]}}

      assert_receive {:request, request}, 1_000
      assert advertised_encoding(request) == "identity"
    end

    test "an uncompressed body is returned (positive control)" do
      port = serve_once([], @page)

      assert {:ok, %{raw_content: @page, status_code: 200}} =
               Fetch.execute("http://127.0.0.1:#{port}/", timeout: 5_000)
    end
  end
end
