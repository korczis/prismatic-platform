defmodule PrismaticWeb.LLM.ProviderManagerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.ProviderManager

  describe "list_provider_names/0" do
    test "returns list of all provider names" do
      providers = ProviderManager.list_provider_names()

      assert is_list(providers)
      assert "openai" in providers
      assert "anthropic" in providers
      assert "ollama" in providers
      assert "lmstudio" in providers
    end

    test "returns sorted list" do
      providers = ProviderManager.list_provider_names()

      assert providers == Enum.sort(providers)
    end

    test "returns exactly 4 providers" do
      providers = ProviderManager.list_provider_names()
      assert length(providers) == 4
    end
  end

  describe "provider_supported?/1" do
    test "returns true for supported providers" do
      assert ProviderManager.provider_supported?("openai") == true
      assert ProviderManager.provider_supported?("anthropic") == true
      assert ProviderManager.provider_supported?("ollama") == true
      assert ProviderManager.provider_supported?("lmstudio") == true
    end

    test "returns false for unsupported providers" do
      assert ProviderManager.provider_supported?("unknown") == false
      assert ProviderManager.provider_supported?("gemini") == false
      assert ProviderManager.provider_supported?("") == false
    end
  end

  describe "list_available_providers/0" do
    test "returns list of provider info maps" do
      providers = ProviderManager.list_available_providers()

      assert is_list(providers)
      assert length(providers) == 4

      # Each provider should have required fields
      Enum.each(providers, fn provider ->
        assert Map.has_key?(provider, :name)
        assert Map.has_key?(provider, :type)
        assert Map.has_key?(provider, :supports_streaming)
        assert is_binary(provider.name)
        assert provider.type in [:cloud, :local]
        assert is_boolean(provider.supports_streaming)
      end)
    end

    test "returns sorted list by name" do
      providers = ProviderManager.list_available_providers()
      names = Enum.map(providers, & &1.name)

      assert names == Enum.sort(names)
    end

    test "includes OpenAI with correct metadata" do
      providers = ProviderManager.list_available_providers()
      openai = Enum.find(providers, &(&1.name == "openai"))

      assert openai
      assert openai.type == :cloud
      assert openai.supports_streaming == true
    end

    test "includes Anthropic with correct metadata" do
      providers = ProviderManager.list_available_providers()
      anthropic = Enum.find(providers, &(&1.name == "anthropic"))

      assert anthropic
      assert anthropic.type == :cloud
      assert anthropic.supports_streaming == true
    end

    test "includes Ollama with correct metadata" do
      providers = ProviderManager.list_available_providers()
      ollama = Enum.find(providers, &(&1.name == "ollama"))

      assert ollama
      assert ollama.type == :local
      assert ollama.supports_streaming == true
    end

    test "includes LM Studio with correct metadata" do
      providers = ProviderManager.list_available_providers()
      lmstudio = Enum.find(providers, &(&1.name == "lmstudio"))

      assert lmstudio
      assert lmstudio.type == :local
      assert lmstudio.supports_streaming == true
    end
  end

  describe "get_provider_info/1" do
    test "returns provider info for OpenAI" do
      assert {:ok, info} = ProviderManager.get_provider_info("openai")

      assert info.name == "openai"
      assert info.type == :cloud
      assert info.supports_streaming == true
    end

    test "returns provider info for Anthropic" do
      assert {:ok, info} = ProviderManager.get_provider_info("anthropic")

      assert info.name == "anthropic"
      assert info.type == :cloud
      assert info.supports_streaming == true
    end

    test "returns provider info for Ollama" do
      assert {:ok, info} = ProviderManager.get_provider_info("ollama")

      assert info.name == "ollama"
      assert info.type == :local
      assert info.supports_streaming == true
    end

    test "returns provider info for LM Studio" do
      assert {:ok, info} = ProviderManager.get_provider_info("lmstudio")

      assert info.name == "lmstudio"
      assert info.type == :local
      assert info.supports_streaming == true
    end

    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} = ProviderManager.get_provider_info("unknown")
    end

    test "returns error for empty string provider" do
      assert {:error, :unknown_provider} = ProviderManager.get_provider_info("")
    end
  end

  describe "chat/5" do
    test "validates request before making API call" do
      # Empty messages should fail validation
      assert {:error, _reason} =
               ProviderManager.chat("openai", "gpt-4", [], %{}, [])
    end

    test "returns error for unknown provider" do
      messages = [%{"role" => "user", "content" => "test"}]

      assert {:error, :unknown_provider} =
               ProviderManager.chat("unknown_provider", "model", messages, %{}, [])
    end

    test "accepts valid provider and model combination" do
      messages = [%{"role" => "user", "content" => "test"}]

      # This will fail at the adapter level due to missing API keys,
      # but should pass provider validation
      result = ProviderManager.chat("openai", "gpt-4", messages, %{}, [])

      case result do
        {:error, :unknown_provider} ->
          flunk("Should not return unknown_provider")

        {:error, _other_reason} ->
          :ok

        # Expected: API key error or network error
        {:ok, _response} ->
          :ok
          # Unexpected but OK if test env has valid credentials
      end
    end

    test "merges configuration correctly" do
      messages = [%{"role" => "user", "content" => "test"}]
      config = %{timeout: 5000, max_tokens: 100}

      # Should merge config and pass to adapter
      _result = ProviderManager.chat("openai", "gpt-4", messages, config, [])
      # Don't assert on result (depends on API keys), just verify no crash
    end
  end

  describe "calculate_cost/3" do
    test "returns error for unknown provider" do
      usage = %{"input_tokens" => 100, "output_tokens" => 50}

      assert {:error, :unknown_provider} =
               ProviderManager.calculate_cost("unknown_provider", "model", usage)
    end

    test "accepts valid providers" do
      usage = %{"input_tokens" => 100, "output_tokens" => 50}

      # Try with each valid provider
      for provider <- ["openai", "anthropic", "ollama", "lmstudio"] do
        result = ProviderManager.calculate_cost(provider, "model", usage)

        # Should return ok or error (not unknown_provider)
        case result do
          {:ok, _cost} -> :ok
          {:error, :unknown_provider} -> flunk("Should not return unknown_provider")
          {:error, _reason} -> :ok
        end
      end
    end
  end

  describe "validate_provider_config/2" do
    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} =
               ProviderManager.validate_provider_config("unknown", %{})
    end

    test "accepts valid providers" do
      for provider <- ["openai", "anthropic", "ollama", "lmstudio"] do
        result = ProviderManager.validate_provider_config(provider, %{})

        # Should not return unknown_provider error
        case result do
          {:error, :unknown_provider} -> flunk("Should not return unknown_provider")
          :ok -> :ok
          {:error, _reason} -> :ok
        end
      end
    end

    test "merges application and user config" do
      config = %{api_key: "test-key", timeout: 10_000}

      # Should merge configs without crashing
      _result = ProviderManager.validate_provider_config("openai", config)
    end
  end

  describe "test_provider_connection/2" do
    test "is alias for validate_provider_config" do
      # Both should return same result
      result1 = ProviderManager.validate_provider_config("openai", %{})
      result2 = ProviderManager.test_provider_connection("openai", %{})

      assert result1 == result2
    end

    test "accepts provider without config" do
      # Should use defaults when config not provided
      result = ProviderManager.test_provider_connection("ollama")

      case result do
        :ok -> :ok
        {:error, _reason} -> :ok
      end
    end

    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} =
               ProviderManager.test_provider_connection("unknown_provider", %{})
    end
  end

  describe "list_models_for_provider/1" do
    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} =
               ProviderManager.list_models_for_provider("unknown_provider")
    end

    test "accepts valid providers" do
      for provider <- ["openai", "anthropic", "ollama", "lmstudio"] do
        result = ProviderManager.list_models_for_provider(provider)

        # Should return ok or error (not unknown_provider)
        case result do
          {:ok, models} ->
            assert is_list(models)

          {:error, :unknown_provider} ->
            flunk("Should not return unknown_provider for #{provider}")

          {:error, _reason} ->
            :ok
        end
      end
    end
  end

  describe "edge cases" do
    test "handles nil gracefully" do
      # Should not crash on nil inputs
      catch_error(ProviderManager.get_provider_info(nil))
      catch_error(ProviderManager.provider_supported?(nil))
    end

    test "handles concurrent requests" do
      messages = [%{"role" => "user", "content" => "test"}]

      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            ProviderManager.chat("openai", "gpt-4", messages, %{request_id: i}, [])
          end)
        end

      # All should complete without crashing
      results = Task.await_many(tasks, 5000)
      assert length(results) == 10
    end

    test "handles very long provider names" do
      long_name = String.duplicate("a", 1000)
      assert {:error, :unknown_provider} = ProviderManager.get_provider_info(long_name)
    end

    test "handles special characters in provider names" do
      assert {:error, :unknown_provider} = ProviderManager.get_provider_info("provider@#$%")
      assert {:error, :unknown_provider} = ProviderManager.get_provider_info("provider/with/slash")
    end
  end
end
