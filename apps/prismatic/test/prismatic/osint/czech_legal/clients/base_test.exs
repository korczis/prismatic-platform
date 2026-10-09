defmodule Prismatic.OSINT.CzechLegal.Clients.BaseTest do
  @moduledoc """
  Offline coverage for the shared Czech legal HTTP client: no socket is opened,
  every request built by `Req.new/1` is answered by a plug installed through
  `Req.default_options/1` (the client has no injection seam of its own).
  """

  # `Req.default_options/1` is global, so these tests cannot run concurrently.
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.Base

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

  describe "get/2" do
    test "decompresses a gzip response it asked for (Req >= 0.6.1 does so only on request)" do
      test_pid = self()
      html = "<html><body><p class=\"court\">Městský soud v Praze</p></body></html>"

      stub(fn conn ->
        send(test_pid, {:accept_encoding, Plug.Conn.get_req_header(conn, "accept-encoding")})
        gzip(conn, "text/html", html)
      end)

      assert {:ok, ^html} = Base.get(@url)
      assert_received {:accept_encoding, ["gzip, deflate"]}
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

  describe "rate_limit/1" do
    test "returns :ok after the delay" do
      assert :ok = Base.rate_limit(1)
    end
  end
end
