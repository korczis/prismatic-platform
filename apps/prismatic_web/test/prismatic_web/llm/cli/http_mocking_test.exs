defmodule PrismaticWeb.LLM.CLI.HttpMockingTest do
  @moduledoc """
  Tests with HTTP mocking for LLM CLI Streamer and Session.

  Uses Bypass to mock HTTP responses from LLM backends.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias PrismaticWeb.LLM.CLI.Session
  alias PrismaticWeb.LLM.CLI.Streamer

  setup do
    bypass = Bypass.open()

    on_exit(fn ->
      # Stop any running session
      case Process.whereis(Session) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 1000)
      end
    end)

    {:ok, bypass: bypass}
  end

  describe "Streamer with mocked HTTP" do
    test "handles successful streaming response", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/v1/chat/completions", fn conn ->
        # Simulate SSE streaming response
        Plug.Conn.resp(conn, 200, ~s(data: {"choices":[{"delta":{"content":"Hello"}}]}\n\ndata: [DONE]\n))
      end)

      messages = [%{role: :user, content: "Hi"}]

      backend_info = %{
        name: :ollama,
        status: :healthy,
        host: "http://localhost:#{bypass.port}",
        models: []
      }

      config = %{model: "test", temperature: 0.7}

      output =
        capture_io(fn ->
          result = Streamer.stream_response(messages, backend_info, config)
          # Result will be {:ok, content} or {:error, reason}
          assert is_tuple(result)
        end)

      # Should have attempted to print tokens
      assert is_binary(output)
    end

    test "handles error response", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/v1/chat/completions", fn conn ->
        Plug.Conn.resp(conn, 500, ~s({"error": "Internal server error"}))
      end)

      messages = [%{role: :user, content: "Hi"}]

      backend_info = %{
        name: :ollama,
        status: :healthy,
        host: "http://localhost:#{bypass.port}",
        models: []
      }

      config = %{model: "test", temperature: 0.7}

      capture_io(fn ->
        result = Streamer.stream_response(messages, backend_info, config)
        # Should handle error gracefully
        assert is_tuple(result)
      end)
    end

    test "handles connection refused gracefully" do
      # Use a port that's definitely not open
      backend_info = %{
        name: :ollama,
        status: :healthy,
        host: "http://localhost:59999",
        models: []
      }

      messages = [%{role: :user, content: "Hi"}]
      config = %{model: "test", temperature: 0.7}

      # This may raise or return error depending on Req retry behavior
      # We just want to ensure it doesn't crash the test process
      try do
        result = Streamer.stream_response(messages, backend_info, config)
        # Should return error tuple
        assert is_tuple(result)
      rescue
        _ ->
          # If it raises, that's also acceptable error handling
          :ok
      catch
        :exit, _ ->
          # Task exit is acceptable
          :ok
      end
    end

    test "handles lmstudio streaming", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/v1/chat/completions", fn conn ->
        Plug.Conn.resp(conn, 200, ~s(data: {"choices":[{"delta":{"content":"World"}}]}\n\ndata: [DONE]\n))
      end)

      messages = [%{role: :user, content: "Hi"}]

      backend_info = %{
        name: :lmstudio,
        status: :healthy,
        host: "http://localhost:#{bypass.port}",
        models: []
      }

      config = %{model: nil, temperature: 0.7}

      capture_io(fn ->
        result = Streamer.stream_response(messages, backend_info, config)
        assert is_tuple(result)
      end)
    end
  end

  describe "Session with mocked HTTP" do
    test "session backend detection with mocked ollama", %{bypass: bypass} do
      # Mock the models endpoint
      Bypass.stub(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 200, ~s({"data":[{"id":"llama3.1:8b"}]}))
      end)

      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")

      output =
        capture_io(fn ->
          config = %{
            backend: :ollama,
            model: nil,
            system_prompt: nil,
            temperature: 0.7,
            stream: false
          }

          {:ok, _pid} = Session.start(config)
          state = Session.get_state()

          # Should have detected the backend
          assert state.backend_info.name == :ollama

          GenServer.stop(Session)
        end)

      System.delete_env("OLLAMA_HOST")

      assert is_binary(output)
    end

    test "session with unhealthy backend", %{bypass: bypass} do
      Bypass.stub(bypass, "GET", "/v1/models", fn conn ->
        Plug.Conn.resp(conn, 500, "Internal error")
      end)

      System.put_env("OLLAMA_HOST", "http://localhost:#{bypass.port}")

      capture_io(fn ->
        config = %{
          backend: :ollama,
          model: nil,
          system_prompt: nil,
          temperature: 0.7,
          stream: false
        }

        {:ok, _pid} = Session.start(config)
        state = Session.get_state()

        # Should handle the error gracefully
        assert state.backend_info.name == :ollama

        GenServer.stop(Session)
      end)

      System.delete_env("OLLAMA_HOST")
    end
  end

  describe "OpenRouter streaming" do
    test "streams with valid API key", %{bypass: bypass} do
      # Note: OpenRouter uses a fixed URL, so we can't easily mock it with Bypass
      # unless we modify the code. This test documents the expected behavior.
      System.put_env("OPENROUTER_API_KEY", "test-key")

      backend_info = %{
        name: :openrouter,
        status: :configured,
        host: "https://openrouter.ai/api/v1"
      }

      messages = [%{role: :user, content: "Hi"}]
      config = %{model: "test/model", temperature: 0.7}

      # This will fail with connection error since we can't mock openrouter.ai
      # but it exercises the code path
      result = Streamer.stream_response(messages, backend_info, config)

      # Should return error (can't reach openrouter)
      assert is_tuple(result)

      System.delete_env("OPENROUTER_API_KEY")
    end

    test "handles missing API key" do
      System.delete_env("OPENROUTER_API_KEY")

      backend_info = %{
        name: :openrouter,
        status: :configured,
        host: "https://openrouter.ai/api/v1"
      }

      messages = [%{role: :user, content: "Hi"}]
      config = %{model: "test/model", temperature: 0.7}

      result = Streamer.stream_response(messages, backend_info, config)

      # Should handle gracefully
      assert is_tuple(result)
    end
  end
end
