defmodule Prismatic.WebFetch.FetcherContentEncodingTest do
  @moduledoc """
  Regression coverage for GitLab #2095 in `Prismatic.WebFetch.Fetcher`, offline:
  every request is answered by a `Req.Test` stub through the
  `:web_fetch_req_options` seam.

  The fetcher sent `Accept-Encoding: gzip, deflate` and let callers
  (`Prismatic.WebCrawl.MicroCrawler`) send their own value. Req 0.6 decodes
  gzip, and `br`/`zstd` only with `:brotli`/`:ezstd`; it has no deflate decoder.
  A deflate answer came back as `{:ok, %{status: 200, body: <compressed bytes>}}`
  and every HTML consumer read it as an empty page.

  Kept apart from `fetcher_test.exs`, whose `doctest` does not compile (#2041),
  so these cases run.
  """

  # The fetcher registers under its module name and the Req option seam is global.
  use ExUnit.Case, async: false

  import Prismatic.AcceptEncodingAssertions, only: [assert_only_decodable: 1]

  alias Prismatic.WebFetch.Fetcher

  @env_key :web_fetch_req_options
  @stub __MODULE__
  @url "http://web-fetch.test/page"
  @html "<html><body><h1>Prismatic</h1></body></html>"

  setup do
    previous = Application.fetch_env(:prismatic, @env_key)
    Application.put_env(:prismatic, @env_key, plug: {Req.Test, @stub}, retry: false)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic, @env_key, value)
        :error -> Application.delete_env(:prismatic, @env_key)
      end
    end)

    fetcher =
      start_supervised!(
        {Fetcher,
         requests_per_second: 100,
         burst_capacity: 200,
         enable_deduplication: false,
         max_retries: 3,
         retry_base_delay: 1,
         max_retry_delay: 5}
      )

    # The request is made by the fetcher process, not by the test process. Only an
    # owner of the stub may allow another process, so the test owns it first; each
    # test then replaces this answer with `serve/2`.
    Req.Test.stub(@stub, &Plug.Conn.send_resp(&1, 500, "no answer stubbed"))
    assert :ok = Req.Test.allow(@stub, self(), fetcher)
    :ok
  end

  # Answers every request with `body` in `codec`, reporting each request to the test.
  defp serve(codec, body, status \\ 200) do
    test_pid = self()

    Req.Test.stub(@stub, fn conn ->
      send(test_pid, {:request, Plug.Conn.get_req_header(conn, "accept-encoding")})

      conn
      |> Plug.Conn.put_resp_content_type("text/html")
      |> Plug.Conn.put_resp_header("content-encoding", codec)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  test "advertises only codecs Req can decode" do
    serve("identity", @html)

    assert {:ok, %{status: 200, body: @html}} = Fetcher.fetch(@url)
    assert_received {:request, advertised}
    assert_only_decodable(advertised)
  end

  test "a caller's Accept-Encoding header cannot advertise more" do
    serve("identity", @html)

    assert {:ok, %{status: 200}} =
             Fetcher.fetch(@url, headers: [{"Accept-Encoding", "gzip, deflate, br"}])

    assert_received {:request, advertised}
    assert_only_decodable(advertised)
  end

  test "an atom-named caller header (:accept_encoding) cannot advertise more either" do
    serve("identity", @html)

    assert {:ok, %{status: 200}} = Fetcher.fetch(@url, headers: [accept_encoding: "deflate"])
    assert_received {:request, advertised}
    assert_only_decodable(advertised)
  end

  test "a gzip body is decompressed" do
    serve("gzip", :zlib.gzip(@html))

    assert {:ok, %{status: 200, body: @html}} = Fetcher.fetch(@url)
  end

  test "a body Req could not decode is a typed error and is not retried" do
    serve("deflate", :zlib.compress(@html))

    assert {:error, {:undecoded_content_encoding, ["deflate"]}} = Fetcher.fetch(@url)
    assert_received {:request, _advertised}
    refute_received {:request, _advertised}
  end

  test "an error status keeps its status even when Req could not decode its body" do
    serve("deflate", :zlib.compress("<html>busy</html>"), 503)

    assert {:ok, %{status: 503}} = Fetcher.fetch(@url)
  end
end
