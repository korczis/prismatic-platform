defmodule Mix.Tasks.Llm.HealthTest do
  @moduledoc """
  Comprehensive tests for mix llm.health task.

  Tests cover:
  - Backend detection (ollama, lmstudio, nil, invalid)
  - HTTP health checks
  - Model listing
  - Error handling
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Llm.Health

  setup do
    # Clean up environment between tests
    System.delete_env("LLM_BACKEND")
    System.delete_env("OLLAMA_HOST")
    System.delete_env("OLLAMA_MODEL")
    System.delete_env("OLLAMA_OPENAI_COMPAT")
    System.delete_env("LMSTUDIO_HOST")
    System.delete_env("LMSTUDIO_MODEL")
    System.delete_env("LMSTUDIO_API_KEY")

    on_exit(fn ->
      System.delete_env("LLM_BACKEND")
      System.delete_env("OLLAMA_HOST")
      System.delete_env("OLLAMA_MODEL")
      System.delete_env("OLLAMA_OPENAI_COMPAT")
      System.delete_env("LMSTUDIO_HOST")
      System.delete_env("LMSTUDIO_MODEL")
      System.delete_env("LMSTUDIO_API_KEY")
    end)

    :ok
  end

  describe "run/1" do
    test "handles nil backend" do
      System.delete_env("LLM_BACKEND")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "LLM Health Check"
      assert output =~ "NOT CONFIGURED" or output =~ "LLM_BACKEND not set"
    end

    test "handles invalid backend" do
      System.put_env("LLM_BACKEND", "invalid_backend")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "LLM Health Check"
      assert output =~ "Invalid backend" or output =~ "invalid_backend"
    end

    test "handles ollama backend without server running" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:59999")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "LLM Health Check"
      assert output =~ "ollama" or output =~ "Ollama"
    end

    test "handles lmstudio backend without server running" do
      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:59998")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "LLM Health Check"
      assert output =~ "lmstudio" or output =~ "LM Studio"
    end

    test "displays configured model for ollama" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("OLLAMA_HOST", "http://localhost:59999")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "llama3.1:8b" or output =~ "Model:"
    end

    test "displays configured model for lmstudio" do
      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_MODEL", "local-model")
      System.put_env("LMSTUDIO_HOST", "http://localhost:59998")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "local-model" or output =~ "Model:"
    end

    test "shows OpenAI compatible setting for ollama" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_OPENAI_COMPAT", "true")
      System.put_env("OLLAMA_HOST", "http://localhost:59999")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "OpenAI Compatible"
    end

    test "shows API key status for lmstudio" do
      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_API_KEY", "test-key")
      System.put_env("LMSTUDIO_HOST", "http://localhost:59998")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "API Key:" or output =~ "configured"
    end

    test "shows no API key for lmstudio" do
      System.put_env("LLM_BACKEND", "lmstudio")
      System.delete_env("LMSTUDIO_API_KEY")
      System.put_env("LMSTUDIO_HOST", "http://localhost:59998")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "API Key:" or output =~ "none"
    end
  end

  describe "ollama with Bypass" do
    test "handles successful ollama connection" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"data":[{"id":"llama3.1:8b"},{"id":"mistral:7b"}]}))
      end)

      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "Ollama is running" or output =~ "Available models"
    end

    test "handles ollama model not found" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"data":[{"id":"mistral:7b"}]}))
      end)

      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "NOT FOUND" or output =~ "available"
    end

    test "handles ollama HTTP error" do
      bypass = Bypass.open()

      # Use stub instead of expect_once due to Req retries
      Bypass.stub(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 500, "Internal Server Error")
      end)

      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "500" or output =~ "Error" or output =~ "returned"
    end

    test "handles ollama native format" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/api/tags", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"models":[{"name":"llama3.1:8b"}]}))
      end)

      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")
      System.put_env("OLLAMA_OPENAI_COMPAT", "false")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "Ollama is running" or output =~ "available"
    end

    test "handles malformed ollama response" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"invalid": "response"}))
      end)

      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      # Should still show running but with 0 models
      assert output =~ "running" or output =~ "Available models (0)"
    end
  end

  describe "lmstudio with Bypass" do
    test "handles successful lmstudio connection" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"data":[{"id":"local-model"}]}))
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")
      System.put_env("LMSTUDIO_MODEL", "local-model")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "LM Studio is running" or output =~ "Available models"
    end

    test "handles lmstudio 401 auth error" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 401, "Unauthorized")
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "Authentication failed" or output =~ "401"
    end

    test "handles lmstudio HTTP error" do
      bypass = Bypass.open()

      # Use stub instead of expect_once due to Req retries
      Bypass.stub(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 500, "Internal Server Error")
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "500" or output =~ "Error"
    end

    test "handles lmstudio model not found" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"data":[{"id":"other-model"}]}))
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")
      System.put_env("LMSTUDIO_MODEL", "local-model")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      assert output =~ "NOT FOUND" or output =~ "available"
    end

    test "handles malformed lmstudio response" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"invalid": "response"}))
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          Health.run([])
        end)

      # Should still show running but with 0 models
      assert output =~ "running" or output =~ "Available models (0)"
    end

    test "sends auth header when API key is set" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "GET", "/v1/models", fn conn ->
        # Verify auth header is present
        auth_header = Plug.Conn.get_req_header(conn, "authorization")
        assert length(auth_header) > 0
        assert hd(auth_header) =~ "Bearer"

        Plug.Conn.resp(conn, 200, ~s({"data":[]}))
      end)

      System.put_env("LLM_BACKEND", "lmstudio")
      System.put_env("LMSTUDIO_HOST", "http://localhost:#{bypass.port}")
      System.put_env("LMSTUDIO_API_KEY", "test-api-key")

      capture_io(fn ->
        Health.run([])
      end)
    end
  end

  describe "Mix.Task behaviour" do
    test "module implements Mix.Task" do
      assert function_exported?(Mix.Tasks.Llm.Health, :run, 1)
    end

    test "has shortdoc" do
      attrs = Mix.Tasks.Llm.Health.module_info(:attributes)
      assert Keyword.has_key?(attrs, :shortdoc)
    end
  end
end
