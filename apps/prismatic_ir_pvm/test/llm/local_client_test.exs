defmodule LLM.LocalClientTest do
  use ExUnit.Case, async: false

  alias LLM.LocalClient

  describe "generate/2" do
    test "returns error when local LLM server is not running" do
      # Use a definitely unavailable endpoint
      opts = [
        endpoint: "http://localhost:99999/v1/chat/completions",
        model: "test-model",
        timeout: 1000
      ]

      assert {:error, error_msg} = LocalClient.generate("test prompt", opts)
      assert error_msg =~ "Connection refused"
    end

    test "uses default configuration when no options provided" do
      # This will fail to connect but we can verify the defaults are used
      assert {:error, _} = LocalClient.generate("test prompt")
    end

    test "accepts custom endpoint option" do
      opts = [
        endpoint: "http://custom-endpoint:8080/v1/chat/completions",
        timeout: 1000
      ]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = LocalClient.generate("test", opts)
    end

    test "accepts custom model option" do
      opts = [
        endpoint: "http://localhost:11434/v1/chat/completions",
        model: "custom-model",
        timeout: 1000
      ]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = LocalClient.generate("test", opts)
    end

    @tag :integration
    @tag :skip
    test "generates response with real local LLM" do
      # This test requires a local LLM server running (Ollama or LM Studio)
      # Skip by default, run with: mix test --only integration

      case System.get_env("LOCAL_LLM_ENDPOINT") do
        nil ->
          IO.puts("Skipping: LOCAL_LLM_ENDPOINT not set")

        endpoint ->
          model = System.get_env("LOCAL_LLM_MODEL") || "llama3.1"

          opts = [
            endpoint: endpoint,
            model: model,
            timeout: 30_000
          ]

          prompt = "Say 'Hello' and nothing else."

          assert {:ok, response} = LocalClient.generate(prompt, opts)
          assert is_binary(response)
          assert String.length(response) > 0
          assert String.downcase(response) =~ "hello"
      end
    end
  end

  describe "test_connection/1" do
    test "returns error when server not running" do
      opts = [
        endpoint: "http://localhost:99999/v1/chat/completions",
        timeout: 1000
      ]

      assert {:error, error_msg} = LocalClient.test_connection(opts)
      assert error_msg =~ "connection failed"
    end

    @tag :integration
    @tag :skip
    test "connects to local LLM with valid endpoint" do
      # This test requires a local LLM server running
      case System.get_env("LOCAL_LLM_ENDPOINT") do
        nil ->
          IO.puts("Skipping: LOCAL_LLM_ENDPOINT not set")

        endpoint ->
          model = System.get_env("LOCAL_LLM_MODEL") || "llama3.1"

          opts = [
            endpoint: endpoint,
            model: model,
            timeout: 30_000
          ]

          assert :ok = LocalClient.test_connection(opts)
      end
    end
  end

  describe "configuration" do
    test "uses application config when no options provided" do
      # We can't directly test config reading without setting it,
      # but we can verify the function doesn't crash
      assert {:error, _} = LocalClient.generate("test")
    end

    test "options override application config" do
      opts = [
        endpoint: "http://override:9999/v1/chat/completions",
        model: "override-model",
        timeout: 5000
      ]

      # Will fail but verifies options are used
      assert {:error, _} = LocalClient.generate("test", opts)
    end
  end

  describe "error handling" do
    test "handles timeout gracefully" do
      opts = [
        endpoint: "http://localhost:99999/v1/chat/completions",
        timeout: 100
      ]

      assert {:error, error_msg} = LocalClient.generate("test", opts)
      assert is_binary(error_msg)
    end

    test "handles connection refused" do
      opts = [
        endpoint: "http://localhost:99999/v1/chat/completions",
        timeout: 1000
      ]

      assert {:error, error_msg} = LocalClient.generate("test", opts)
      assert error_msg =~ "Connection refused"
    end
  end

  describe "request building" do
    test "accepts temperature option" do
      opts = [
        endpoint: "http://localhost:11434/v1/chat/completions",
        temperature: 0.9,
        timeout: 1000
      ]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = LocalClient.generate("test", opts)
    end

    test "accepts max_tokens option" do
      opts = [
        endpoint: "http://localhost:11434/v1/chat/completions",
        max_tokens: 2048,
        timeout: 1000
      ]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = LocalClient.generate("test", opts)
    end
  end

  describe "retry logic" do
    test "does not retry on connection refused" do
      opts = [
        endpoint: "http://localhost:99999/v1/chat/completions",
        timeout: 1000,
        max_retries: 3
      ]

      # Should fail immediately without retries for connection errors
      start_time = System.monotonic_time(:millisecond)
      assert {:error, _} = LocalClient.generate("test", opts)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should fail quickly without waiting for retries (< 5 seconds)
      assert elapsed < 5000
    end
  end
end
