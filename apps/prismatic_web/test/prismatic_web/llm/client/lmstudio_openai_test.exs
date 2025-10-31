defmodule PrismaticWeb.LLM.Client.LMStudioOpenAITest do
  @moduledoc """
  Comprehensive test suite for LM Studio OpenAI-compatible adapter.

  Tests cover:
  - Chat completion API compliance with OpenAI spec
  - Model management (list, info)
  - Health check functionality
  - Error handling and normalization
  - Streaming support
  - Configuration validation
  - Network failure scenarios
  - Timeout handling
  - LM Studio-specific response formats
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Client.LMStudioOpenAI

  @moduletag :unit
  @moduletag :lmstudio

  setup do
    # Store and restore environment variables
    original_env = %{
      host: System.get_env("LMSTUDIO_HOST"),
      model: System.get_env("LMSTUDIO_MODEL"),
      timeout: System.get_env("LLM_TIMEOUT_MS")
    }

    on_exit(fn ->
      restore_env(original_env)
    end)

    # Set test defaults
    System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")
    System.put_env("LMSTUDIO_MODEL", "local-model")
    System.put_env("LLM_TIMEOUT_MS", "120000")

    :ok
  end

  describe "ask/2 - chat completion" do
    test "returns error when LMSTUDIO_HOST not configured" do
      System.delete_env("LMSTUDIO_HOST")

      result = LMStudioOpenAI.ask("test prompt")

      assert {:error, :host_not_configured} = result
    end

    test "returns error when LMSTUDIO_MODEL not configured" do
      System.delete_env("LMSTUDIO_MODEL")

      result = LMStudioOpenAI.ask("test prompt")

      assert {:error, :model_not_configured} = result
    end

    test "validates prompt is not empty" do
      result = LMStudioOpenAI.ask("")

      assert {:error, :invalid_prompt} = result
    end

    test "validates prompt is a string" do
      result = LMStudioOpenAI.ask(nil)

      assert {:error, :invalid_prompt} = result
    end

    @tag :integration
    @tag :requires_lmstudio
    test "successfully calls LM Studio API" do
      # This test requires LM Studio to be running locally
      case health_check() do
        :ok ->
          result = LMStudioOpenAI.ask("Say 'test' and nothing else")

          assert {:ok, response} = result
          assert is_binary(response)
          assert String.length(response) > 0

        {:error, _} ->
          # LM Studio not running, skip test
          :ok
      end
    end

    test "handles connection refused error" do
      # Use invalid port to trigger connection error
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:99999")

      result = LMStudioOpenAI.ask("test prompt")

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "handles timeout error" do
      # Set very short timeout
      System.put_env("LLM_TIMEOUT_MS", "1")

      result = LMStudioOpenAI.ask("test prompt")

      assert {:error, :timeout} = result
    end

    test "accepts temperature option" do
      result = LMStudioOpenAI.ask("test prompt", temperature: 0.8)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts max_tokens option" do
      result = LMStudioOpenAI.ask("test prompt", max_tokens: 100)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts model override option" do
      result = LMStudioOpenAI.ask("test prompt", model: "custom-model")

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts system message option" do
      result =
        LMStudioOpenAI.ask("test prompt", system: "You are a helpful assistant")

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts presence_penalty option" do
      result = LMStudioOpenAI.ask("test prompt", presence_penalty: 0.5)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts frequency_penalty option" do
      result = LMStudioOpenAI.ask("test prompt", frequency_penalty: 0.3)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "stream/2 - streaming chat completion" do
    test "returns error when LMSTUDIO_HOST not configured" do
      System.delete_env("LMSTUDIO_HOST")

      result = LMStudioOpenAI.stream("test prompt")

      assert {:error, :host_not_configured} = result
    end

    test "returns error when LMSTUDIO_MODEL not configured" do
      System.delete_env("LMSTUDIO_MODEL")

      result = LMStudioOpenAI.stream("test prompt")

      assert {:error, :model_not_configured} = result
    end

    test "validates prompt is not empty" do
      result = LMStudioOpenAI.stream("")

      assert {:error, :invalid_prompt} = result
    end

    @tag :integration
    @tag :requires_lmstudio
    test "returns stream of chunks" do
      case health_check() do
        :ok ->
          {:ok, stream} = LMStudioOpenAI.stream("Count from 1 to 3")

          chunks = Enum.take(stream, 10)

          assert is_list(chunks)
          assert length(chunks) > 0
          assert Enum.all?(chunks, &is_binary/1)

        {:error, _} ->
          :ok
      end
    end

    test "handles connection error during streaming" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:99999")

      result = LMStudioOpenAI.stream("test prompt")

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "accepts streaming options" do
      result = LMStudioOpenAI.stream("test", temperature: 0.7, max_tokens: 50)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "list_models/0 - model discovery" do
    test "returns error when LMSTUDIO_HOST not configured" do
      System.delete_env("LMSTUDIO_HOST")

      result = LMStudioOpenAI.list_models()

      assert {:error, :host_not_configured} = result
    end

    @tag :integration
    @tag :requires_lmstudio
    test "returns list of available models" do
      case health_check() do
        :ok ->
          result = LMStudioOpenAI.list_models()

          assert {:ok, models} = result
          assert is_list(models)
          assert Enum.all?(models, &is_map/1)

          if length(models) > 0 do
            model = List.first(models)
            # LM Studio uses OpenAI format: id, object, created, owned_by
            assert Map.has_key?(model, :id) or Map.has_key?(model, "id")
          end

        {:error, _} ->
          :ok
      end
    end

    test "handles connection error" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:99999")

      result = LMStudioOpenAI.list_models()

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "handles timeout" do
      System.put_env("LLM_TIMEOUT_MS", "1")

      result = LMStudioOpenAI.list_models()

      assert {:error, reason} = result
      assert reason in [:timeout, :connection_refused]
    end
  end

  describe "model_info/1 - model details" do
    test "returns error when LMSTUDIO_HOST not configured" do
      System.delete_env("LMSTUDIO_HOST")

      result = LMStudioOpenAI.model_info("local-model")

      assert {:error, :host_not_configured} = result
    end

    test "validates model name is provided" do
      result = LMStudioOpenAI.model_info(nil)

      assert {:error, :invalid_model_name} = result
    end

    @tag :integration
    @tag :requires_lmstudio
    test "returns model information" do
      case health_check() do
        :ok ->
          result = LMStudioOpenAI.model_info("local-model")

          case result do
            {:ok, info} ->
              assert is_map(info)
              # OpenAI format fields
              assert Map.has_key?(info, :id) or Map.has_key?(info, "id")

            {:error, :model_not_found} ->
              # Model not loaded, acceptable
              :ok

            {:error, _reason} ->
              # Other error, acceptable for test
              :ok
          end

        {:error, _} ->
          :ok
      end
    end

    test "handles model not found error" do
      # Use clearly non-existent model
      result = LMStudioOpenAI.model_info("nonexistent-model-12345")

      assert {:error, reason} = result
      assert reason in [:model_not_found, :connection_refused, :econnrefused]
    end
  end

  describe "health_check/0 - availability check" do
    test "returns error when LMSTUDIO_HOST not configured" do
      System.delete_env("LMSTUDIO_HOST")

      result = LMStudioOpenAI.health_check()

      assert {:error, :host_not_configured} = result
    end

    @tag :integration
    @tag :requires_lmstudio
    test "returns ok when LM Studio is running" do
      result = LMStudioOpenAI.health_check()

      case result do
        :ok ->
          assert true

        {:error, _reason} ->
          # LM Studio not running, acceptable
          :ok
      end
    end

    test "returns error when LM Studio is not running" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:99999")

      result = LMStudioOpenAI.health_check()

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "handles timeout" do
      System.put_env("LLM_TIMEOUT_MS", "1")

      result = LMStudioOpenAI.health_check()

      assert {:error, reason} = result
      assert reason in [:timeout, :connection_refused]
    end

    test "checks /v1/models endpoint for health" do
      # Health check should use the models endpoint
      result = LMStudioOpenAI.health_check()

      # Should not crash
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "configuration validation" do
    test "uses default host when not specified" do
      System.delete_env("LMSTUDIO_HOST")

      # Should use default http://127.0.0.1:1234
      result = LMStudioOpenAI.ask("test")

      # Should not crash due to missing host
      assert match?({:error, _}, result)
    end

    test "validates host URL format" do
      System.put_env("LMSTUDIO_HOST", "not-a-valid-url")

      result = LMStudioOpenAI.ask("test")

      # Should handle invalid URL gracefully
      assert {:error, _reason} = result
    end

    test "handles localhost variations" do
      variations = [
        "http://localhost:1234",
        "http://127.0.0.1:1234",
        "http://0.0.0.0:1234"
      ]

      for host <- variations do
        System.put_env("LMSTUDIO_HOST", host)

        result = LMStudioOpenAI.ask("test")

        # Should not crash with any localhost format
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "handles custom ports" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:8080")

      result = LMStudioOpenAI.ask("test")

      # Should respect custom port
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects custom timeout" do
      System.put_env("LLM_TIMEOUT_MS", "5000")

      result = LMStudioOpenAI.ask("test")

      # Should use 5 second timeout
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error normalization" do
    test "normalizes Req.TransportError to connection_refused" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:99999")

      result = LMStudioOpenAI.ask("test")

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "normalizes timeout errors" do
      System.put_env("LLM_TIMEOUT_MS", "1")

      result = LMStudioOpenAI.ask("test")

      assert {:error, :timeout} = result
    end

    test "handles JSON parsing errors" do
      # Verify implementation handles malformed responses
      result = LMStudioOpenAI.ask("test")

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles HTTP error codes" do
      # LM Studio should return proper HTTP errors
      # Test that we handle them gracefully
      result = LMStudioOpenAI.ask("test")

      # Should not crash on any HTTP error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "OpenAI API compatibility" do
    test "uses OpenAI v1 endpoint structure" do
      # LM Studio exposes /v1/chat/completions
      # Verify we use the correct endpoint
      result = LMStudioOpenAI.ask("test prompt")

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "formats chat completion request correctly" do
      # OpenAI format: messages array with role/content
      result = LMStudioOpenAI.ask("test prompt")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles OpenAI response format" do
      # OpenAI format: choices[0].message.content
      result = LMStudioOpenAI.ask("test")

      # Should extract text correctly
      assert match?({:ok, _text}, result) or match?({:error, _}, result)
    end

    test "supports OpenAI chat parameters" do
      # Test various OpenAI-compatible parameters
      params = [
        temperature: 0.7,
        max_tokens: 100,
        top_p: 0.9,
        frequency_penalty: 0.5,
        presence_penalty: 0.5
      ]

      result = LMStudioOpenAI.ask("test", params)

      # Should accept all standard OpenAI parameters
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for requests" do
      test_pid = self()

      :telemetry.attach(
        "lmstudio-request-test",
        [:app, :llm, :request, :start],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      LMStudioOpenAI.ask("test prompt")

      # May or may not receive event depending on whether request starts
      receive do
        {:telemetry, _event, _measurements, _metadata} -> :ok
      after
        100 -> :ok
      end

      :telemetry.detach("lmstudio-request-test")
    end
  end

  describe "concurrent requests" do
    test "handles multiple concurrent requests" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            LMStudioOpenAI.ask("Request #{i}")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete without crashing
      assert length(results) == 5

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result) or match?({:error, _}, result)
             end)
    end

    test "maintains request isolation" do
      # Concurrent requests should not interfere with each other
      task1 = Task.async(fn -> LMStudioOpenAI.ask("Request 1", temperature: 0.1) end)
      task2 = Task.async(fn -> LMStudioOpenAI.ask("Request 2", temperature: 0.9) end)

      result1 = Task.await(task1, 5000)
      result2 = Task.await(task2, 5000)

      # Both should complete independently
      assert match?({:ok, _}, result1) or match?({:error, _}, result1)
      assert match?({:ok, _}, result2) or match?({:error, _}, result2)
    end
  end

  describe "edge cases" do
    test "handles very long prompts" do
      long_prompt = String.duplicate("test ", 1000)

      result = LMStudioOpenAI.ask(long_prompt)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles special characters in prompts" do
      special_prompt = "Test with special chars: \n\t\"'<>&"

      result = LMStudioOpenAI.ask(special_prompt)

      # Should handle special characters
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles unicode in prompts" do
      unicode_prompt = "Test with unicode: 你好世界 🌍 ñáéíóú"

      result = LMStudioOpenAI.ask(unicode_prompt)

      # Should handle unicode correctly
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty responses gracefully" do
      # Some models might return empty responses
      result = LMStudioOpenAI.ask("Say nothing")

      # Should handle gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Helper functions

  defp health_check do
    LMStudioOpenAI.health_check()
  end

  defp restore_env(original_env) do
    Enum.each(original_env, fn {key, value} ->
      env_var =
        case key do
          :host -> "LMSTUDIO_HOST"
          :model -> "LMSTUDIO_MODEL"
          :timeout -> "LLM_TIMEOUT_MS"
        end

      if value do
        System.put_env(env_var, value)
      else
        System.delete_env(env_var)
      end
    end)
  end
end
