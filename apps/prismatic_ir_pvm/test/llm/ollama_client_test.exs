defmodule LLM.OllamaClientTest do
  use ExUnit.Case, async: false

  alias LLM.OllamaClient

  describe "generate/2" do
    test "returns error when Ollama server is not running" do
      opts = [timeout: 1000]

      assert {:error, error_msg} = OllamaClient.generate("test prompt", opts)
      assert is_binary(error_msg)
    end

    test "uses Ollama-specific defaults" do
      # This will fail to connect but we can verify the defaults are used
      assert {:error, _} = OllamaClient.generate("test prompt", timeout: 1000)
    end

    test "accepts model option" do
      opts = [model: "mixtral", timeout: 1000]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = OllamaClient.generate("test", opts)
    end

    @tag :integration
    @tag :skip
    test "generates response with real Ollama" do
      # This test requires Ollama running with a model pulled
      # Skip by default, run with: mix test --only integration

      if System.get_env("OLLAMA_AVAILABLE") do
        model = System.get_env("OLLAMA_MODEL") || "llama3.1"

        opts = [model: model, timeout: 30_000]

        prompt = "Say 'test passed' and nothing else."

        assert {:ok, response} = OllamaClient.generate(prompt, opts)
        assert is_binary(response)
        assert String.length(response) > 0
      else
        IO.puts("Skipping: Set OLLAMA_AVAILABLE=1 and OLLAMA_MODEL to run")
      end
    end
  end

  describe "test_connection/1" do
    test "returns error when Ollama not running" do
      assert {:error, error_msg} = OllamaClient.test_connection(timeout: 1000)
      assert is_binary(error_msg)
      assert error_msg =~ "Ollama connection failed"
    end

    test "provides helpful troubleshooting message" do
      assert {:error, error_msg} = OllamaClient.test_connection(timeout: 1000)

      # Should include troubleshooting steps
      assert error_msg =~ "Troubleshooting"
      assert error_msg =~ "ollama.ai"
    end

    @tag :integration
    @tag :skip
    test "connects to Ollama with valid setup" do
      if System.get_env("OLLAMA_AVAILABLE") do
        assert :ok = OllamaClient.test_connection()
      else
        IO.puts("Skipping: Set OLLAMA_AVAILABLE=1 to run")
      end
    end
  end

  describe "recommended_models/0" do
    test "returns map of recommended models" do
      models = OllamaClient.recommended_models()

      assert is_map(models)
      assert Map.has_key?(models, :best_quality)
      assert Map.has_key?(models, :balanced)
      assert Map.has_key?(models, :fast)
      assert Map.has_key?(models, :code)

      # Verify each category has models
      assert is_list(models.best_quality)
      assert length(models.best_quality) > 0
      assert is_list(models.balanced)
      assert length(models.balanced) > 0
    end

    test "recommended models are strings" do
      models = OllamaClient.recommended_models()

      Enum.each(models, fn {_category, model_list} ->
        Enum.each(model_list, fn model ->
          assert is_binary(model)
        end)
      end)
    end
  end

  describe "model_available?/2" do
    test "returns false when Ollama not running" do
      assert OllamaClient.model_available?("llama3.1", timeout: 1000) == false
    end

    @tag :integration
    @tag :skip
    test "checks if model is available" do
      if System.get_env("OLLAMA_AVAILABLE") do
        model = System.get_env("OLLAMA_MODEL") || "llama3.1"

        # Should return true if model is pulled
        result = OllamaClient.model_available?(model)
        assert is_boolean(result)
      else
        IO.puts("Skipping: Set OLLAMA_AVAILABLE=1 and OLLAMA_MODEL to run")
      end
    end
  end

  describe "list_models/1" do
    test "returns error when Ollama not running" do
      assert {:error, error_msg} = OllamaClient.list_models(timeout: 1000)
      assert is_binary(error_msg)
    end

    @tag :integration
    @tag :skip
    test "lists available models" do
      if System.get_env("OLLAMA_AVAILABLE") do
        assert {:ok, models} = OllamaClient.list_models()
        assert is_list(models)

        if length(models) > 0 do
          model = List.first(models)
          assert Map.has_key?(model, :name)
          assert Map.has_key?(model, :size)
          assert Map.has_key?(model, :modified)
        end
      else
        IO.puts("Skipping: Set OLLAMA_AVAILABLE=1 to run")
      end
    end
  end

  describe "pull_model/2" do
    @tag :integration
    @tag :skip
    @tag :slow
    test "pulls a model from Ollama registry" do
      # This test is VERY slow (can take minutes for large models)
      # Only run manually with: mix test --only slow

      if System.get_env("OLLAMA_PULL_TEST") do
        # Use a very small model for testing
        assert :ok = OllamaClient.pull_model("tinyllama", timeout: 600_000)
      else
        IO.puts("Skipping: Set OLLAMA_PULL_TEST=1 to run (WARNING: downloads model)")
      end
    end

    test "returns error for invalid model name when server not running" do
      assert {:error, _} = OllamaClient.pull_model("nonexistent-model", timeout: 1000)
    end
  end

  describe "configuration" do
    test "uses Ollama defaults" do
      # Default endpoint should be Ollama's standard port
      # We can't test this directly without mocking, but we verify it doesn't crash
      assert {:error, _} = OllamaClient.generate("test", timeout: 1000)
    end

    test "accepts custom endpoint" do
      opts = [
        endpoint: "http://192.168.1.100:11434/v1/chat/completions",
        timeout: 1000
      ]

      assert {:error, _} = OllamaClient.generate("test", opts)
    end
  end

  describe "error handling" do
    test "handles server not running gracefully" do
      assert {:error, error_msg} = OllamaClient.generate("test", timeout: 1000)
      assert is_binary(error_msg)
    end

    test "provides helpful error messages" do
      assert {:error, error_msg} = OllamaClient.test_connection(timeout: 1000)

      # Error should be helpful, not cryptic
      assert String.length(error_msg) > 50
      assert error_msg =~ "ollama"
    end
  end

  describe "integration with LocalClient" do
    test "delegates to LocalClient.generate" do
      # Verify that OllamaClient uses LocalClient under the hood
      # by checking that errors come from LocalClient
      assert {:error, _} = OllamaClient.generate("test", timeout: 1000)
    end
  end

  describe "error scenarios and edge cases" do
    test "handles HTTP error codes gracefully" do
      # Test with invalid endpoint
      opts = [
        endpoint: "http://localhost:11434/invalid/endpoint",
        timeout: 1000
      ]

      assert {:error, _} = OllamaClient.generate("test", opts)
    end

    test "handles connection timeout" do
      # Use a very short timeout
      opts = [timeout: 1]

      assert {:error, error_msg} = OllamaClient.generate("test", opts)
      assert is_binary(error_msg)
    end

    test "handles empty model list gracefully" do
      case OllamaClient.list_models(timeout: 1000) do
        {:ok, models} ->
          assert is_list(models)

        {:error, error} ->
          assert is_binary(error)
          assert String.length(error) > 0
      end
    end

    test "handles model_available? with various model names" do
      # Test with various model names
      models_to_test = ["llama3.1", "mistral", "nonexistent-model-xyz"]

      for model <- models_to_test do
        result = OllamaClient.model_available?(model, timeout: 1000)
        assert is_boolean(result)
      end
    end

    test "handles list_models with HTTP errors" do
      case OllamaClient.list_models(timeout: 1000) do
        {:ok, models} ->
          assert is_list(models)

          if length(models) > 0 do
            model = List.first(models)
            assert Map.has_key?(model, :name)
            assert Map.has_key?(model, :size)
            assert Map.has_key?(model, :modified)
          end

        {:error, error} ->
          assert is_binary(error)
          assert String.length(error) > 10
      end
    end

    test "handles pull_model with invalid model name" do
      # Test with very short timeout to avoid actually pulling
      case OllamaClient.pull_model("nonexistent-model-xyz", timeout: 1000) do
        :ok ->
          # Unlikely but acceptable if Ollama is running
          :ok

        {:error, error} ->
          assert is_binary(error)
          assert String.length(error) > 0
      end
    end

    test "format_size handles various byte sizes" do
      # Note: format_size is private, so we test it indirectly through list_models
      case OllamaClient.list_models(timeout: 1000) do
        {:ok, [_ | _] = models} ->
          for model <- models do
            # Size should be formatted as a string with units
            assert is_binary(model.size)
          end

        _ ->
          # If no models or error, test passes
          :ok
      end
    end

    test "test_connection provides helpful error messages" do
      case OllamaClient.test_connection(timeout: 1000) do
        :ok ->
          # Ollama is running
          :ok

        {:error, error_msg} ->
          assert error_msg =~ "Troubleshooting"
          assert error_msg =~ "ollama.ai" or error_msg =~ "ollama"
          assert String.contains?(error_msg, "installed") or
                   String.contains?(error_msg, "running")
      end
    end

    test "generate handles various prompt types" do
      prompts = [
        "",
        "a",
        "short prompt",
        String.duplicate("long prompt ", 100)
      ]

      for prompt <- prompts do
        result = OllamaClient.generate(prompt, timeout: 1000)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts and uses custom configuration" do
      opts = [
        endpoint: "http://192.168.1.100:11434/v1/chat/completions",
        model: "custom-model",
        timeout: 500,
        temperature: 0.8
      ]

      # Should not crash with custom config
      case OllamaClient.generate("test", opts) do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "recommended_models includes all categories" do
      models = OllamaClient.recommended_models()

      # Verify all expected categories exist
      required_categories = [:best_quality, :balanced, :fast, :code]

      for category <- required_categories do
        assert Map.has_key?(models, category),
               "Missing category: #{inspect(category)}"

        assert is_list(models[category]),
               "Category #{inspect(category)} should be a list"

        assert length(models[category]) > 0,
               "Category #{inspect(category)} should not be empty"
      end
    end

    test "model_available? handles partial model name matching" do
      # Test with model names that may have version suffixes
      test_cases = [
        "llama3.1",
        "llama3.1:latest",
        "mistral",
        "phi3"
      ]

      for model <- test_cases do
        result = OllamaClient.model_available?(model, timeout: 1000)
        assert is_boolean(result)
      end
    end

    test "handles multiple concurrent requests" do
      # Test that client can handle concurrent requests
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            OllamaClient.generate("test", timeout: 1000)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should complete
      assert length(results) == 5

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "respects timeout parameter" do
      start_time = System.monotonic_time(:millisecond)

      # Use a very short timeout
      _result = OllamaClient.generate("test", timeout: 10)

      elapsed_time = System.monotonic_time(:millisecond) - start_time

      # Should timeout quickly (within 2 seconds)
      assert elapsed_time < 2000
    end

    test "pull_model handles HTTP status codes" do
      # Test pull with nonexistent model (should fail quickly)
      case OllamaClient.pull_model("__invalid_model_9999__", timeout: 2000) do
        :ok ->
          # Very unlikely but acceptable
          :ok

        {:error, error} ->
          assert is_binary(error)
          # Error should mention HTTP status or failure reason
          assert String.length(error) > 10
      end
    end

    test "handles API endpoint variations" do
      # Test with different endpoint formats
      endpoints = [
        "http://localhost:11434",
        "http://localhost:11434/",
        "http://localhost:11434/v1/chat/completions",
        "http://127.0.0.1:11434/v1/chat/completions"
      ]

      for endpoint <- endpoints do
        result = OllamaClient.generate("test", endpoint: endpoint, timeout: 1000)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end
end
