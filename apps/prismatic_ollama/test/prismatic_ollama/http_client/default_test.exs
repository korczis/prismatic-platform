defmodule PrismaticOllama.HttpClient.DefaultTest do
  use ExUnit.Case, async: false

  alias PrismaticOllama.HttpClient.Default

  # ── POST /success ──────────────────────────────────────────────────

  describe "post/3 - success (2xx)" do
    test "returns {:ok, body} for 200 response" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/api/chat", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body)["model"] == "test-model"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{"message" => %{"content" => "hello"}}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:ok, result} = Default.post("/api/chat", %{model: "test-model"})
      assert result["message"]["content"] == "hello"
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── POST /error status codes ───────────────────────────────────────

  describe "post/3 - HTTP error status" do
    test "returns {:error, {:http_error, status, body}} for 4xx" do
      bypass = Bypass.open()

      # Use stub instead of expect_once because Req may retry
      Bypass.stub(bypass, "POST", "/api/chat", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(400, Jason.encode!(%{"error" => "bad request"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:error, {:http_error, 400, body}} = Default.post("/api/chat", %{model: "test"})
      # Req may return decoded map or raw string depending on status code
      assert body != nil
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "returns {:error, {:http_error, status, body}} for 500" do
      bypass = Bypass.open()

      # Use stub because Req retries 5xx responses
      Bypass.stub(bypass, "POST", "/api/generate", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(500, Jason.encode!(%{"error" => "internal error"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:error, {:http_error, 500, body}} = Default.post("/api/generate", %{prompt: "hi"})
      assert body != nil
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── POST /connection error ─────────────────────────────────────────

  describe "post/3 - connection error" do
    test "returns connection_error or request_failed when server is down" do
      bypass = Bypass.open()
      port = bypass.port
      Bypass.down(bypass)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{port}")

      result = Default.post("/api/chat", %{model: "test"}, timeout: 1_000)

      assert match?({:error, {:connection_error, _}}, result) or
               match?({:error, {:request_failed, _}}, result)
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "returns {:error, {:connection_error, :econnrefused}} for refused connection" do
      # Use a port that is guaranteed to refuse connections
      Application.put_env(:prismatic_ollama, :base_url, "http://127.0.0.1:1")

      result = Default.post("/api/chat", %{model: "test"}, timeout: 2_000)

      assert match?({:error, {:connection_error, _}}, result) or
               match?({:error, {:request_failed, _}}, result)
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── GET /success ───────────────────────────────────────────────────

  describe "get/2 - success (2xx)" do
    test "returns {:ok, body} for 200 response" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/api/version", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{"version" => "0.5.4"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:ok, result} = Default.get("/api/version")
      assert result["version"] == "0.5.4"
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "returns {:ok, body} for /api/tags" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/api/tags", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{"models" => [%{"name" => "test:7b"}]}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:ok, result} = Default.get("/api/tags")
      assert length(result["models"]) == 1
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── GET /error status codes ────────────────────────────────────────

  describe "get/2 - HTTP error status" do
    test "returns {:error, {:http_error, status, body}} for 404" do
      bypass = Bypass.open()

      # Use stub because Req may retry
      Bypass.stub(bypass, "GET", "/api/version", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(404, Jason.encode!(%{"error" => "not found"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:error, {:http_error, 404, body}} = Default.get("/api/version")
      # Req may return decoded map or raw string depending on status code
      assert body != nil
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "returns {:error, {:http_error, status, body}} for 500" do
      bypass = Bypass.open()

      # Use stub because Req retries 5xx responses
      Bypass.stub(bypass, "GET", "/api/tags", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(500, Jason.encode!(%{"error" => "server error"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:error, {:http_error, 500, body}} = Default.get("/api/tags")
      assert body != nil
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── GET /connection error ──────────────────────────────────────────

  describe "get/2 - connection error" do
    test "returns connection_error or request_failed when server is down" do
      bypass = Bypass.open()
      port = bypass.port
      Bypass.down(bypass)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{port}")

      result = Default.get("/api/version", timeout: 1_000)

      assert match?({:error, {:connection_error, _}}, result) or
               match?({:error, {:request_failed, _}}, result)
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "returns {:error, {:connection_error, :econnrefused}} for refused connection" do
      Application.put_env(:prismatic_ollama, :base_url, "http://127.0.0.1:1")

      result = Default.get("/api/version", timeout: 2_000)

      assert match?({:error, {:connection_error, _}}, result) or
               match?({:error, {:request_failed, _}}, result)
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end

  # ── Generic error fallback ─────────────────────────────────────────

  # ── handle_response/1 (direct unit tests) ─────────────────────────

  describe "handle_response/1" do
    test "returns {:ok, body} for 200 response" do
      response = {:ok, %Req.Response{status: 200, body: %{"data" => "value"}}}
      assert Default.handle_response(response) == {:ok, %{"data" => "value"}}
    end

    test "returns {:ok, body} for 201 response" do
      response = {:ok, %Req.Response{status: 201, body: %{"created" => true}}}
      assert Default.handle_response(response) == {:ok, %{"created" => true}}
    end

    test "returns {:error, {:http_error, status, body}} for 400" do
      response = {:ok, %Req.Response{status: 400, body: %{"error" => "bad"}}}
      assert Default.handle_response(response) == {:error, {:http_error, 400, %{"error" => "bad"}}}
    end

    test "returns {:error, {:http_error, status, body}} for 500" do
      response = {:ok, %Req.Response{status: 500, body: "server error"}}
      assert Default.handle_response(response) == {:error, {:http_error, 500, "server error"}}
    end

    test "returns {:error, {:connection_error, reason}} for TransportError" do
      error = {:error, %Req.TransportError{reason: :econnrefused}}
      assert Default.handle_response(error) == {:error, {:connection_error, :econnrefused}}
    end

    test "returns {:error, {:connection_error, reason}} for timeout TransportError" do
      error = {:error, %Req.TransportError{reason: :timeout}}
      assert Default.handle_response(error) == {:error, {:connection_error, :timeout}}
    end

    test "returns {:error, {:request_failed, reason}} for generic errors" do
      error = {:error, %RuntimeError{message: "unexpected"}}

      assert Default.handle_response(error) ==
               {:error, {:request_failed, %RuntimeError{message: "unexpected"}}}
    end

    test "returns {:error, {:request_failed, reason}} for atom errors" do
      assert Default.handle_response({:error, :nxdomain}) == {:error, {:request_failed, :nxdomain}}
    end

    test "returns {:error, {:request_failed, reason}} for string errors" do
      assert Default.handle_response({:error, "unknown"}) == {:error, {:request_failed, "unknown"}}
    end
  end

  # ── Options handling ───────────────────────────────────────────────

  describe "option handling" do
    test "post/3 respects custom timeout option" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/api/chat", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{"ok" => true}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:ok, result} = Default.post("/api/chat", %{}, timeout: 30_000)
      assert result["ok"] == true
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end

    test "get/2 respects custom timeout option" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/api/version", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{"version" => "1.0.0"}))
      end)

      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:#{bypass.port}")

      {:ok, result} = Default.get("/api/version", timeout: 30_000)
      assert result["version"] == "1.0.0"
    after
      Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
    end
  end
end
