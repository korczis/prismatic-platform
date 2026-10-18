defmodule PrismaticCzechCourts.Clients.ReqClienttest do
  # `Req.default_options/1` is global, so these tests cannot run concurrently.
  use ExUnit.Case, async: false
  doctest PrismaticCzechCourts.Clients.ReqClient

  alias PrismaticCzechCourts.Clients.ReqClient

  # Routes every request built by `Req.new/1` to `plug` for the duration of a test,
  # so no socket is opened. `ReqClient` has no injection seam of its own.
  defp stub(plug) when is_function(plug, 1) do
    previous = Req.default_options()
    Req.default_options(Keyword.put(previous, :plug, plug))
    on_exit(fn -> Req.default_options(previous) end)
  end

  # The client rate-limits per host, so every test talks to its own.
  defp url(path \\ "/") do
    "https://host-#{System.unique_integer([:positive])}.req-client.test#{path}"
  end

  defp gzip(conn, status, body) do
    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.put_resp_header("content-encoding", "gzip")
    |> Plug.Conn.send_resp(status, :zlib.gzip(body))
  end

  # A codec Req never decodes, so the assertion holds whether or not the
  # optional :brotli / :ezstd libraries are loaded (#2095).
  defp undecodable(conn, status) do
    conn
    |> Plug.Conn.put_resp_content_type("text/html")
    |> Plug.Conn.put_resp_header("content-encoding", "x-unsupported")
    |> Plug.Conn.send_resp(status, <<0x8B, 0x00, 0xFF, 0x13, 0x37>>)
  end

  describe "undecodable content-encoding (#2095)" do
    test "get/2 refuses a body Req left compressed" do
      stub(fn conn -> undecodable(conn, 200) end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} = ReqClient.get(url())
    end

    test "post/3 refuses a body Req left compressed" do
      stub(fn conn -> undecodable(conn, 200) end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               ReqClient.post(url("/search"), "spisova_znacka=1")
    end

    @tag :tmp_dir
    test "download/3 writes nothing for a body Req left compressed", %{tmp_dir: tmp_dir} do
      stub(fn conn -> undecodable(conn, 200) end)
      target = Path.join(tmp_dir, "opaque.html")

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               ReqClient.download(url("/doc"), target)

      refute File.exists?(target)
    end

    test "an identity content-encoding is not an error" do
      stub(fn conn ->
        conn
        |> Plug.Conn.put_resp_header("content-encoding", "identity")
        |> Plug.Conn.send_resp(200, "plain")
      end)

      assert {:ok, %Req.Response{status: 200, body: "plain"}} = ReqClient.get(url())
    end
  end

  describe "get/2" do
    test "decompresses a gzip response it asked for (Req >= 0.6.1 does so only on request)" do
      test_pid = self()
      html = "<html><body><h1>Krajský soud v Brně</h1></body></html>"

      stub(fn conn ->
        send(test_pid, {:accept_encoding, Plug.Conn.get_req_header(conn, "accept-encoding")})
        gzip(conn, 200, html)
      end)

      assert {:ok, %Req.Response{status: 200, body: ^html}} = ReqClient.get(url())

      assert_received {:accept_encoding, [accept_encoding]}
      assert accept_encoding =~ "gzip"
    end

    test "returns an uncompressed response unchanged" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 200, "plain") end)

      assert {:ok, %Req.Response{status: 200, body: "plain"}} = ReqClient.get(url())
    end

    test "sends the browser-like default headers and the caller's additions" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:headers, conn.req_headers})
        Plug.Conn.send_resp(conn, 200, "ok")
      end)

      assert {:ok, _response} = ReqClient.get(url(), headers: [{"x-trace", "abc"}])

      assert_received {:headers, headers}
      assert {"accept-language", "cs-CZ,cs;q=0.9,en-US;q=0.8,en;q=0.7"} in headers
      assert {"x-trace", "abc"} in headers
    end

    test "reports a non-2xx status as an http error carrying the response" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "missing") end)

      assert {:error, {:http_error, 404, %Req.Response{body: "missing"}}} = ReqClient.get(url())
    end
  end

  describe "post/3" do
    test "decompresses a gzip response" do
      stub(fn conn -> gzip(conn, 200, "<p>přijato</p>") end)

      assert {:ok, %Req.Response{status: 200, body: "<p>přijato</p>"}} =
               ReqClient.post(url("/search"), "spisova_znacka=1")
    end

    test "reports a non-2xx status as an http error" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "boom") end)

      assert {:error, {:http_error, 500, %Req.Response{}}} = ReqClient.post(url(), "x=1")
    end
  end

  describe "download/3" do
    @tag :tmp_dir
    test "writes the decompressed body to the target path", %{tmp_dir: tmp_dir} do
      stub(fn conn -> gzip(conn, 200, "document body") end)
      target = Path.join(tmp_dir, "document.html")

      assert :ok = ReqClient.download(url("/doc"), target)
      assert File.read!(target) == "document body"
    end

    @tag :tmp_dir
    test "returns the error and writes nothing when the request fails", %{tmp_dir: tmp_dir} do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)
      target = Path.join(tmp_dir, "missing.html")

      assert {:error, {:http_error, 404, _response}} = ReqClient.download(url("/doc"), target)
      refute File.exists?(target)
    end
  end
end
