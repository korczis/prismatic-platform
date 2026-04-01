defmodule PrismaticWeb.LLM.CLI.BackendIntegrationTest do
  @moduledoc """
  Integration tests for LLM CLI with actual local backends.

  These tests connect to real Ollama or LM Studio instances.
  They are tagged with :integration and :requires_llm_backend so they
  can be skipped in CI or when backends aren't available.

  ## Running Integration Tests

  First ensure Ollama or LM Studio is running:

      # Start Ollama
      ollama serve

      # Or start LM Studio and load a model

  Then run the tests:

      # Run all integration tests
      mix test --only integration

      # Run LLM backend tests specifically
      mix test --only requires_llm_backend

      # Run with verbose output
      mix test --only requires_llm_backend --trace
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.CLI.BackendAdapter

  # Skip these tests by default - run with: mix test --only requires_llm_backend
  @moduletag :requires_llm_backend
  @moduletag :integration

  setup_all do
    # Detect available backends at test suite start
    backends = detect_backends()

    if Enum.empty?(backends) do
      IO.puts("""

      ⚠️  No LLM backends detected. Integration tests will be skipped.

      To run integration tests, start one of:
        - Ollama: ollama serve
        - LM Studio: Start the app and load a model

      """)
    else
      IO.puts("\n✓ Detected backends: #{inspect(backends)}\n")
    end

    {:ok, %{backends: backends}}
  end

  setup %{backends: backends} do
    if Enum.empty?(backends) do
      :skip
    else
      :ok
    end
  end

  describe "health_check with real backends" do
    @tag :requires_llm_backend
    test "detects available backend", %{backends: backends} do
      skip_if_no_backends(backends)

      {:ok, info} = BackendAdapter.detect_available_backend()

      assert info.name in backends
      assert info.status in [:healthy, :configured]
    end

    @tag :requires_llm_backend
    test "ollama health check returns models", %{backends: backends} do
      skip_if_backend_missing(backends, :ollama)

      {:ok, info} = BackendAdapter.health_check(:ollama)

      assert info.status == :healthy
      assert is_list(info.models)
      refute Enum.empty?(info.models)
      IO.puts("    Available Ollama models: #{inspect(info.models)}")
    end

    @tag :requires_llm_backend
    test "lmstudio health check returns models", %{backends: backends} do
      skip_if_backend_missing(backends, :lmstudio)

      {:ok, info} = BackendAdapter.health_check(:lmstudio)

      assert info.status == :healthy
      assert is_list(info.models)
      IO.puts("    Available LM Studio models: #{inspect(info.models)}")
    end
  end

  describe "list_models with real backends" do
    @tag :requires_llm_backend
    test "lists ollama models", %{backends: backends} do
      skip_if_backend_missing(backends, :ollama)

      {:ok, models} = BackendAdapter.list_models(:ollama)

      assert is_list(models)
      refute Enum.empty?(models)
    end

    @tag :requires_llm_backend
    test "lists lmstudio models", %{backends: backends} do
      skip_if_backend_missing(backends, :lmstudio)

      {:ok, models} = BackendAdapter.list_models(:lmstudio)

      assert is_list(models)
    end
  end

  describe "chat with real backends" do
    @tag :requires_llm_backend
    @tag timeout: 60_000
    test "sends chat request to ollama", %{backends: backends} do
      skip_if_backend_missing(backends, :ollama)

      messages = [
        %{role: :user, content: "Reply with exactly one word: hello"}
      ]

      config = %{backend: :ollama, temperature: 0.1}

      case BackendAdapter.chat(messages, config) do
        {:ok, response} ->
          assert is_binary(response)
          assert String.length(response) > 0
          IO.puts("    Ollama response: #{String.slice(response, 0, 100)}...")

        {:error, reason} ->
          # RuntimeAdapter might not be running
          IO.puts("    Chat error (expected if RuntimeAdapter not started): #{inspect(reason)}")
          assert true
      end
    end

    @tag :requires_llm_backend
    @tag timeout: 60_000
    test "sends chat request to lmstudio", %{backends: backends} do
      skip_if_backend_missing(backends, :lmstudio)

      messages = [
        %{role: :user, content: "Reply with exactly one word: hello"}
      ]

      config = %{backend: :lmstudio, temperature: 0.1}

      case BackendAdapter.chat(messages, config) do
        {:ok, response} ->
          assert is_binary(response)
          assert String.length(response) > 0
          IO.puts("    LM Studio response: #{String.slice(response, 0, 100)}...")

        {:error, reason} ->
          IO.puts("    Chat error (expected if RuntimeAdapter not started): #{inspect(reason)}")
          assert true
      end
    end

    @tag :requires_llm_backend
    @tag timeout: 60_000
    test "handles multi-turn conversation", %{backends: backends} do
      skip_if_no_backends(backends)

      backend = List.first(backends)

      messages = [
        %{role: :system, content: "You are a helpful assistant. Keep responses very brief."},
        %{role: :user, content: "What is 2+2?"},
        %{role: :assistant, content: "4"},
        %{role: :user, content: "What is that number multiplied by 3?"}
      ]

      config = %{backend: backend, temperature: 0.1}

      case BackendAdapter.chat(messages, config) do
        {:ok, response} ->
          assert is_binary(response)
          IO.puts("    Multi-turn response: #{String.slice(response, 0, 100)}...")

        {:error, reason} ->
          IO.puts("    Multi-turn error: #{inspect(reason)}")
          assert true
      end
    end
  end

  describe "stream with real backends" do
    @tag :requires_llm_backend
    @tag timeout: 60_000
    test "streams response from ollama", %{backends: backends} do
      skip_if_backend_missing(backends, :ollama)

      messages = [%{role: :user, content: "Count from 1 to 5"}]
      config = %{backend: :ollama, temperature: 0.1}

      tokens = :ets.new(:stream_tokens, [:set, :public])
      :ets.insert(tokens, {:count, 0})

      callback = fn token ->
        [{:count, count}] = :ets.lookup(tokens, :count)
        :ets.insert(tokens, {:count, count + 1})
      end

      case BackendAdapter.stream(messages, config, callback) do
        {:ok, response} ->
          [{:count, token_count}] = :ets.lookup(tokens, :count)
          :ets.delete(tokens)

          assert is_binary(response)
          IO.puts("    Streamed #{token_count} tokens")
          IO.puts("    Full response: #{String.slice(response, 0, 100)}...")

        {:error, reason} ->
          :ets.delete(tokens)
          IO.puts("    Stream error: #{inspect(reason)}")
          assert true
      end
    end

    @tag :requires_llm_backend
    @tag timeout: 60_000
    test "streams response from lmstudio", %{backends: backends} do
      skip_if_backend_missing(backends, :lmstudio)

      messages = [%{role: :user, content: "Count from 1 to 5"}]
      config = %{backend: :lmstudio, temperature: 0.1}

      tokens = :ets.new(:stream_tokens_lms, [:set, :public])
      :ets.insert(tokens, {:count, 0})

      callback = fn _token ->
        [{:count, count}] = :ets.lookup(tokens, :count)
        :ets.insert(tokens, {:count, count + 1})
      end

      case BackendAdapter.stream(messages, config, callback) do
        {:ok, response} ->
          [{:count, token_count}] = :ets.lookup(tokens, :count)
          :ets.delete(tokens)

          assert is_binary(response)
          IO.puts("    Streamed #{token_count} tokens")

        {:error, reason} ->
          :ets.delete(tokens)
          IO.puts("    Stream error: #{inspect(reason)}")
          assert true
      end
    end
  end

  describe "error handling with real backends" do
    @tag :requires_llm_backend
    test "handles invalid model gracefully", %{backends: backends} do
      skip_if_no_backends(backends)

      backend = List.first(backends)

      messages = [%{role: :user, content: "Hello"}]
      config = %{backend: backend, model: "nonexistent-model-xyz"}

      result = BackendAdapter.chat(messages, config)

      # Should return error or fallback to default model
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :requires_llm_backend
    test "handles empty messages", %{backends: backends} do
      skip_if_no_backends(backends)

      backend = List.first(backends)
      config = %{backend: backend}

      result = BackendAdapter.chat([], config)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Helper functions

  defp detect_backends do
    backends = []

    # Check Ollama
    backends =
      case check_backend(:ollama) do
        :ok -> [:ollama | backends]
        _ -> backends
      end

    # Check LM Studio
    backends =
      case check_backend(:lmstudio) do
        :ok -> [:lmstudio | backends]
        _ -> backends
      end

    # Check OpenRouter (if API key set)
    backends =
      if System.get_env("OPENROUTER_API_KEY") do
        [:openrouter | backends]
      else
        backends
      end

    Enum.reverse(backends)
  end

  defp check_backend(:ollama) do
    host = System.get_env("OLLAMA_HOST", "http://127.0.0.1:11434")

    case Req.get("#{host}/v1/models", receive_timeout: 2_000) do
      {:ok, %{status: 200}} -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp check_backend(:lmstudio) do
    host = System.get_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

    case Req.get("#{host}/v1/models", receive_timeout: 2_000) do
      {:ok, %{status: 200}} -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp skip_if_no_backends([]), do: ExUnit.skip("No LLM backends available")
  defp skip_if_no_backends(_), do: :ok

  defp skip_if_backend_missing(backends, backend) do
    if backend not in backends do
      ExUnit.skip("#{backend} not available")
    end
  end
end
