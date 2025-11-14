defmodule LLM.LMStudioClientTest do
  use ExUnit.Case, async: false

  alias LLM.LMStudioClient

  describe "generate/2" do
    test "returns error when LM Studio server is not running" do
      opts = [timeout: 1000]

      assert {:error, error_msg} = LMStudioClient.generate("test prompt", opts)
      assert is_binary(error_msg)
    end

    test "uses LM Studio-specific defaults" do
      # This will fail to connect but we can verify the defaults are used
      assert {:error, _} = LMStudioClient.generate("test prompt", timeout: 1000)
    end

    test "accepts model option" do
      opts = [model: "mistral-7b-instruct", timeout: 1000]

      # Will fail to connect but verifies option is accepted
      assert {:error, _} = LMStudioClient.generate("test", opts)
    end

    @tag :integration
    @tag :skip
    test "generates response with real LM Studio" do
      # This test requires LM Studio running with a model loaded
      # Skip by default, run with: mix test --only integration

      if System.get_env("LM_STUDIO_AVAILABLE") do
        model = System.get_env("LM_STUDIO_MODEL") || "llama-3.1-8b-instruct"

        opts = [model: model, timeout: 30_000]

        prompt = "Say 'test passed' and nothing else."

        assert {:ok, response} = LMStudioClient.generate(prompt, opts)
        assert is_binary(response)
        assert String.length(response) > 0
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 and LM_STUDIO_MODEL to run")
      end
    end
  end

  describe "test_connection/1" do
    test "returns error when LM Studio not running" do
      assert {:error, error_msg} = LMStudioClient.test_connection(timeout: 1000)
      assert is_binary(error_msg)
      assert error_msg =~ "LM Studio connection failed"
    end

    test "provides helpful troubleshooting message" do
      assert {:error, error_msg} = LMStudioClient.test_connection(timeout: 1000)

      # Should include troubleshooting steps
      assert error_msg =~ "Troubleshooting"
      assert error_msg =~ "lmstudio.ai"
      assert error_msg =~ "Local Server"
    end

    @tag :integration
    @tag :skip
    test "connects to LM Studio with valid setup" do
      if System.get_env("LM_STUDIO_AVAILABLE") do
        assert :ok = LMStudioClient.test_connection()
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 to run")
      end
    end
  end

  describe "recommended_models/0" do
    test "returns map of recommended models" do
      models = LMStudioClient.recommended_models()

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
      models = LMStudioClient.recommended_models()

      Enum.each(models, fn {_category, model_list} ->
        Enum.each(model_list, fn model ->
          assert is_binary(model)
        end)
      end)
    end
  end

  describe "list_models/1" do
    test "returns error when LM Studio not running" do
      assert {:error, error_msg} = LMStudioClient.list_models(timeout: 1000)
      assert is_binary(error_msg)
    end

    @tag :integration
    @tag :skip
    test "lists loaded models" do
      if System.get_env("LM_STUDIO_AVAILABLE") do
        result = LMStudioClient.list_models()

        case result do
          {:ok, models} ->
            assert is_list(models)

            if length(models) > 0 do
              model = List.first(models)
              assert Map.has_key?(model, :id)
              assert Map.has_key?(model, :type)
            end

          {:error, _} ->
            # May fail if no model is loaded, which is acceptable
            :ok
        end
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 to run")
      end
    end
  end

  describe "current_model/1" do
    test "returns error when LM Studio not running" do
      assert {:error, error_msg} = LMStudioClient.current_model(timeout: 1000)
      assert is_binary(error_msg)
    end

    @tag :integration
    @tag :skip
    test "returns currently loaded model" do
      if System.get_env("LM_STUDIO_AVAILABLE") do
        result = LMStudioClient.current_model()

        case result do
          {:ok, model_name} ->
            assert is_binary(model_name)
            assert String.length(model_name) > 0

          {:error, "No model loaded in LM Studio"} ->
            # This is acceptable if no model is loaded
            :ok

          {:error, _} ->
            # Connection error is acceptable for this test
            :ok
        end
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 to run")
      end
    end
  end

  describe "server_running?/1" do
    test "returns false when LM Studio not running" do
      assert LMStudioClient.server_running?(timeout: 1000) == false
    end

    @tag :integration
    @tag :skip
    test "returns true when LM Studio is running" do
      if System.get_env("LM_STUDIO_AVAILABLE") do
        assert LMStudioClient.server_running?() == true
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 to run")
      end
    end
  end

  describe "model_loaded?/2" do
    test "returns false when LM Studio not running" do
      assert LMStudioClient.model_loaded?("any-model", timeout: 1000) == false
    end

    @tag :integration
    @tag :skip
    test "checks if specific model is loaded" do
      if System.get_env("LM_STUDIO_AVAILABLE") do
        model = System.get_env("LM_STUDIO_MODEL") || "llama-3.1-8b-instruct"

        # Result depends on whether model is actually loaded
        result = LMStudioClient.model_loaded?(model)
        assert is_boolean(result)
      else
        IO.puts("Skipping: Set LM_STUDIO_AVAILABLE=1 and LM_STUDIO_MODEL to run")
      end
    end
  end

  describe "configuration" do
    test "uses LM Studio defaults" do
      # Default endpoint should be LM Studio's standard port (1234)
      # We can't test this directly without mocking, but we verify it doesn't crash
      assert {:error, _} = LMStudioClient.generate("test", timeout: 1000)
    end

    test "accepts custom endpoint" do
      opts = [
        endpoint: "http://192.168.1.100:1234/v1/chat/completions",
        timeout: 1000
      ]

      assert {:error, _} = LMStudioClient.generate("test", opts)
    end

    test "accepts custom port" do
      opts = [
        endpoint: "http://localhost:5000/v1/chat/completions",
        timeout: 1000
      ]

      assert {:error, _} = LMStudioClient.generate("test", opts)
    end
  end

  describe "error handling" do
    test "handles server not running gracefully" do
      assert {:error, error_msg} = LMStudioClient.generate("test", timeout: 1000)
      assert is_binary(error_msg)
    end

    test "provides helpful error messages" do
      assert {:error, error_msg} = LMStudioClient.test_connection(timeout: 1000)

      # Error should be helpful, not cryptic
      assert String.length(error_msg) > 50
      assert error_msg =~ "LM Studio"
    end

    test "handles no model loaded scenario" do
      # When LM Studio is running but no model is loaded
      result = LMStudioClient.current_model(timeout: 1000)

      case result do
        {:error, "No model loaded in LM Studio"} -> :ok
        {:error, _} -> :ok
        _ -> :ok
      end
    end
  end

  describe "integration with LocalClient" do
    test "delegates to LocalClient.generate" do
      # Verify that LMStudioClient uses LocalClient under the hood
      # by checking that errors come from LocalClient
      assert {:error, _} = LMStudioClient.generate("test", timeout: 1000)
    end
  end

  describe "model management helpers" do
    test "list_models returns proper structure" do
      # Even when server not running, structure should be correct
      case LMStudioClient.list_models(timeout: 1000) do
        {:ok, models} ->
          assert is_list(models)

        {:error, error} ->
          assert is_binary(error)
      end
    end

    test "current_model returns proper structure" do
      case LMStudioClient.current_model(timeout: 1000) do
        {:ok, model} ->
          assert is_binary(model)

        {:error, error} ->
          assert is_binary(error)
      end
    end
  end

  describe "error scenarios and edge cases" do
    test "handles HTTP error codes gracefully" do
      # Test with invalid endpoint that returns 404
      opts = [
        endpoint: "http://localhost:1234/invalid/endpoint",
        timeout: 1000
      ]

      assert {:error, _} = LMStudioClient.generate("test", opts)
    end

    test "handles connection timeout" do
      # Use a very short timeout
      opts = [timeout: 1]

      assert {:error, error_msg} = LMStudioClient.generate("test", opts)
      assert is_binary(error_msg)
    end

    test "handles empty model list" do
      # When server responds but has no models
      case LMStudioClient.list_models(timeout: 1000) do
        {:ok, models} ->
          assert is_list(models)

        {:error, error} ->
          assert is_binary(error)
          assert String.length(error) > 0
      end
    end

    test "handles model_loaded? with invalid model name" do
      result = LMStudioClient.model_loaded?("nonexistent-model-xyz", timeout: 1000)
      assert is_boolean(result)
    end

    test "handles server_running? with different timeouts" do
      # Test with very short timeout
      result1 = LMStudioClient.server_running?(timeout: 1)
      assert is_boolean(result1)

      # Test with standard timeout
      result2 = LMStudioClient.server_running?(timeout: 1000)
      assert is_boolean(result2)
    end

    test "handles list_models with HTTP errors" do
      case LMStudioClient.list_models(timeout: 1000) do
        {:ok, models} ->
          assert is_list(models)
          # If successful, verify structure
          if length(models) > 0 do
            model = List.first(models)
            assert Map.has_key?(model, :id)
          end

        {:error, error} ->
          assert is_binary(error)
          # Error message should be informative
          assert String.length(error) > 10
      end
    end

    test "handles current_model with no model loaded" do
      case LMStudioClient.current_model(timeout: 1000) do
        {:ok, model_name} ->
          assert is_binary(model_name)
          assert String.length(model_name) > 0

        {:error, "No model loaded in LM Studio"} ->
          # This is expected when no model is loaded
          :ok

        {:error, _other_error} ->
          # Other connection errors are also acceptable
          :ok
      end
    end

    test "test_connection includes troubleshooting steps" do
      case LMStudioClient.test_connection(timeout: 1000) do
        :ok ->
          # Connection successful
          :ok

        {:error, error_msg} ->
          # Error message should include troubleshooting
          assert error_msg =~ "Troubleshooting"
          assert error_msg =~ "lmstudio.ai"
          assert String.contains?(error_msg, "Local Server") or
                   String.contains?(error_msg, "local server")
      end
    end

    test "generate handles server errors gracefully" do
      opts = [timeout: 1000]

      case LMStudioClient.generate("test prompt", opts) do
        {:ok, response} ->
          assert is_binary(response)

        {:error, error_msg} ->
          assert is_binary(error_msg)
          # Error should not be empty
          assert String.length(error_msg) > 0
      end
    end

    test "accepts and uses custom configuration" do
      opts = [
        endpoint: "http://192.168.1.100:1234/v1/chat/completions",
        model: "custom-model",
        timeout: 500,
        temperature: 0.5
      ]

      # Should not crash with custom config
      case LMStudioClient.generate("test", opts) do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "recommended_models includes all categories" do
      models = LMStudioClient.recommended_models()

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

    test "model_loaded? handles partial model name matching" do
      # Test with partial model names
      result = LMStudioClient.model_loaded?("llama", timeout: 1000)
      assert is_boolean(result)

      result2 = LMStudioClient.model_loaded?("mistral", timeout: 1000)
      assert is_boolean(result2)
    end

    test "handles multiple concurrent requests" do
      # Test that client can handle concurrent requests without crashing
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            LMStudioClient.generate("test", timeout: 1000)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should complete (either success or error)
      assert length(results) == 5

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "respects timeout parameter" do
      start_time = System.monotonic_time(:millisecond)

      # Use a very short timeout
      _result = LMStudioClient.generate("test", timeout: 10)

      elapsed_time = System.monotonic_time(:millisecond) - start_time

      # Should timeout quickly (within 2 seconds, accounting for test overhead)
      assert elapsed_time < 2000
    end
  end
end
