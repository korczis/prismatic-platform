defmodule Prismatic.OSINT.CzechLegal.Clients.BaseTest do
  @moduledoc """
  Regression tests for the shared HTTP layer of the Czech legal clients.

  `post/3` called `Map.get/2` on its keyword options (`BadMapError`) and
  `build_headers/1` called `Keyword.merge/2` on string-keyed header lists
  (`ArgumentError`), so every caller that passed options or its own headers —
  `CourtCases.search_civil/1` does both — crashed before a request was made.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.Base

  defp echo_headers do
    test = self()

    stub(fn conn ->
      send(test, {:request, conn.method, Map.new(conn.req_headers)})
      Req.Test.html(conn, "<html>ok</html>")
    end)
  end

  test "post/3 accepts keyword options and custom headers" do
    echo_headers()

    assert {:ok, "<html>ok</html>"} =
             Base.post("https://example.test/search", %{"q" => "x"},
               timeout: 5_000,
               headers: [{"Accept", "text/html"}, {"X-Probe", "1"}]
             )

    assert_received {:request, "POST", headers}
    assert headers["accept"] == "text/html"
    assert headers["x-probe"] == "1"
    assert headers["user-agent"] == "PrismaticPlatform/1.0 (Legal Research)"
  end

  test "post/3 works without options" do
    echo_headers()

    assert {:ok, _body} = Base.post("https://example.test/search", %{"q" => "x"})
  end

  test "get/2 lets a custom header replace the default of the same name" do
    echo_headers()

    assert {:ok, _body} =
             Base.get("https://example.test/", headers: [{"accept-language", "en"}])

    assert_received {:request, "GET", headers}
    assert headers["accept-language"] == "en"
    assert headers["accept"] =~ "text/html"
  end
end

defmodule Prismatic.OSINT.CzechLegal.Clients.BaseHttpTest do
  @moduledoc """
  Offline coverage for the shared Czech legal HTTP client: no socket is opened,
  every request built by `Req.new/1` is answered by a plug installed through
  `Req.default_options/1` (the client has no injection seam of its own).
  """

  # `Req.default_options/1` is global, so these tests cannot run concurrently.
  use ExUnit.Case, async: false

  import Prismatic.AcceptEncodingAssertions, only: [assert_only_decodable: 1]

  alias Prismatic.OSINT.CzechLegal.Clients.Base
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  @url "https://czech-legal-base.test/search"

  defp stub(plug) when is_function(plug, 1) do
    previous = Req.default_options()
    Req.default_options(Keyword.put(previous, :plug, plug))
    on_exit(fn -> Req.default_options(previous) end)
  end

  defp gzip(conn, content_type, body) do
    conn
    |> Plug.Conn.put_resp_content_type(content_type)
    |> Plug.Conn.put_resp_header("content-encoding", "gzip")
    |> Plug.Conn.send_resp(200, :zlib.gzip(body))
  end

  # Req has no deflate decoder, so a deflate body comes back still compressed.
  defp deflate(conn, content_type, body) do
    conn
    |> Plug.Conn.put_resp_content_type(content_type)
    |> Plug.Conn.put_resp_header("content-encoding", "deflate")
    |> Plug.Conn.send_resp(200, :zlib.compress(body))
  end

  describe "get/2" do
    test "decompresses a gzip response it asked for (Req >= 0.6.1 does so only on request)" do
      test_pid = self()
      html = "<html><body><p class=\"court\">Městský soud v Praze</p></body></html>"

      stub(fn conn ->
        send(test_pid, {:accept_encoding, Plug.Conn.get_req_header(conn, "accept-encoding")})
        gzip(conn, "text/html", html)
      end)

      assert {:ok, ^html} = Base.get(@url)
      assert_received {:accept_encoding, advertised}
      assert_only_decodable(advertised)
    end

    test "a caller's Accept-Encoding cannot advertise codecs Req cannot decode" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:accept_encoding, Plug.Conn.get_req_header(conn, "accept-encoding")})
        Plug.Conn.send_resp(conn, 200, "ok")
      end)

      assert {:ok, "ok"} = Base.get(@url, headers: [{"Accept-Encoding", "gzip, deflate, br"}])
      assert_received {:accept_encoding, advertised}
      assert_only_decodable(advertised)
    end

    test "an atom-named caller header (:accept_encoding) is dropped too" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:accept_encoding, Plug.Conn.get_req_header(conn, "accept-encoding")})
        Plug.Conn.send_resp(conn, 200, "ok")
      end)

      assert {:ok, "ok"} = Base.get(@url, headers: [accept_encoding: "deflate"])
      assert_received {:accept_encoding, advertised}
      assert_only_decodable(advertised)
    end

    test "refuses a 200 body Req could not decode instead of returning it as a page" do
      html = "<html><body><p class=\"court\">Městský soud v Praze</p></body></html>"
      stub(&deflate(&1, "text/html", html))

      assert {:error, {:undecoded_content_encoding, ["deflate"]}} = Base.get(@url)
    end

    test "passes query parameters given as a keyword list or a map" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:query, conn.query_string})
        Plug.Conn.send_resp(conn, 200, "ok")
      end)

      assert {:ok, "ok"} = Base.get(@url, params: [ico: "12345678"])
      assert_received {:query, "ico=12345678"}

      assert {:ok, "ok"} = Base.get(@url, %{params: [ico: "87654321"]})
      assert_received {:query, "ico=87654321"}
    end

    test "maps 404 and 429 to dedicated errors" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)
      assert {:error, :not_found} = Base.get(@url)

      stub(fn conn -> Plug.Conn.send_resp(conn, 429, "") end)
      assert {:error, :rate_limited} = Base.get(@url)
    end

    test "reports any other status with its body" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "maintenance") end)

      assert {:error, {:http_error, 503, "maintenance"}} = Base.get(@url)
    end

    test "reports a transport failure" do
      stub(fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      assert {:error, {:transport_error, :econnrefused}} = Base.get(@url)
    end
  end

  describe "post/3" do
    test "sends JSON and decodes a gzip-encoded JSON answer" do
      test_pid = self()

      stub(fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        send(test_pid, {:posted, conn.method, Jason.decode!(body)})
        gzip(conn, "application/json", ~s({"found": 2}))
      end)

      assert {:ok, %{"found" => 2}} = Base.post(@url, %{"query" => "Novák"}, %{})
      assert_received {:posted, "POST", %{"query" => "Novák"}}
    end

    test "maps 404, 429 and unexpected statuses" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)
      assert {:error, :not_found} = Base.post(@url, %{}, %{})

      stub(fn conn -> Plug.Conn.send_resp(conn, 429, "") end)
      assert {:error, :rate_limited} = Base.post(@url, %{}, %{})

      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)
      assert {:error, {:http_error, 500, "boom"}} = Base.post(@url, %{}, %{})
    end

    test "refuses a 2xx body Req could not decode" do
      stub(fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.put_resp_header("content-encoding", "x-unsupported")
        |> Plug.Conn.send_resp(201, <<0, 1, 2, 3>>)
      end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               Base.post(@url, %{"query" => "Novák"}, %{})
    end
  end

  describe "parse_html/1 and extract_text/2" do
    test "parses a document and extracts trimmed text by selector" do
      html =
        "<div><span class=\"name\">  Firma s.r.o. </span><span class=\"ico\">123</span></div>"

      assert {:ok, document} = Base.parse_html(html)
      assert Base.extract_text(html, ".name") == "Firma s.r.o."
      assert Base.extract_text(document, ".ico") == "123"
      assert Base.extract_text(html, ".missing") == ""
    end
  end

  describe "sanitize_query/1" do
    test "trims, strips punctuation, keeps Czech letters, digits, spaces and hyphens" do
      assert Base.sanitize_query("  Žluťoučký kůň-2 s.r.o.; DROP  ") == "Žluťoučký kůň-2 sro DROP"
    end

    test "caps the query at 255 characters" do
      assert String.length(Base.sanitize_query(String.duplicate("a", 400))) == 255
    end
  end

  # Spacing across processes is covered in shared_rate_limit_test.exs.
  describe "rate_limit/2" do
    # rate_limit/2 needs the limiter; OSINTSupervisor runs it in the
    # application tree, and the test starts its own when that is not running.
    setup do
      Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
      :ok
    end

    test "returns :ok once the source's slot has come" do
      assert :ok = Base.rate_limit({__MODULE__, make_ref()}, 1)
    end
  end
end
