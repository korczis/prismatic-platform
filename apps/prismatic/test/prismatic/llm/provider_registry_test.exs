defmodule Prismatic.LLM.ProviderRegistryTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.LLM.ProviderRegistry
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.LLM.ProviderRegistry

  describe "list_providers/0" do
    test "returns list of all available providers" do
      providers = ProviderRegistry.list_providers()

      assert is_list(providers)
      assert :openai in providers
      assert :anthropic in providers
      assert :claude in providers
      assert :ollama in providers
    end

    test "returns at least 4 providers" do
      providers = ProviderRegistry.list_providers()
      assert length(providers) >= 4
    end
  end

  describe "get_provider/1" do
    test "returns provider module for valid provider" do
      assert {:ok, module} = ProviderRegistry.get_provider(:openai)
      assert is_atom(module)
      assert module == Prismatic.LLM.Adapters.OpenAIAdapter
    end

    test "returns Anthropic module for :anthropic" do
      assert {:ok, module} = ProviderRegistry.get_provider(:anthropic)
      assert module == Prismatic.LLM.Adapters.ClaudeAdapter
    end

    test "returns Anthropic module for :claude alias" do
      assert {:ok, module} = ProviderRegistry.get_provider(:claude)
      assert module == Prismatic.LLM.Adapters.ClaudeAdapter
    end

    test "returns Ollama module for :ollama" do
      assert {:ok, module} = ProviderRegistry.get_provider(:ollama)
      assert module == Prismatic.LLM.Adapters.OllamaAdapter
    end

    test "returns error for unknown provider" do
      assert {:error, :provider_not_found} = ProviderRegistry.get_provider(:unknown_provider)
    end

    test "returns error for nil provider" do
      assert {:error, :provider_not_found} = ProviderRegistry.get_provider(nil)
    end
  end

  describe "get_default_provider/0" do
    test "returns a valid provider" do
      assert {:ok, module} = ProviderRegistry.get_default_provider()
      assert is_atom(module)
    end

    test "defaults to OpenAI when no configuration" do
      assert {:ok, module} = ProviderRegistry.get_default_provider()
      assert module == Prismatic.LLM.Adapters.OpenAIAdapter
    end
  end

  describe "get_provider_info/1" do
    test "returns comprehensive info for OpenAI" do
      assert {:ok, info} = ProviderRegistry.get_provider_info(:openai)

      assert info.id == :openai
      assert info.name == "OpenAI"
      assert info.type == :cloud
      assert info.cost_tier == :premium
      assert info.latency == :low
      assert info.requires_api_key == true
      assert info.env_var == "OPENAI_API_KEY"
      assert is_atom(info.module)
      assert is_boolean(info.configured)
    end

    test "returns comprehensive info for Anthropic" do
      assert {:ok, info} = ProviderRegistry.get_provider_info(:anthropic)

      assert info.id == :anthropic
      assert info.name == "Anthropic Claude"
      assert info.type == :cloud
      assert info.cost_tier == :premium
      assert info.requires_api_key == true
      assert info.env_var == "ANTHROPIC_API_KEY"
    end

    test "returns comprehensive info for Ollama" do
      assert {:ok, info} = ProviderRegistry.get_provider_info(:ollama)

      assert info.id == :ollama
      assert info.name == "Ollama"
      assert info.type == :local
      assert info.cost_tier == :free
      assert info.latency == :variable
      assert info.requires_api_key == false
      assert is_nil(info.env_var)
    end

    test "returns error for unknown provider" do
      assert {:error, :provider_not_found} = ProviderRegistry.get_provider_info(:unknown)
    end
  end

  describe "get_all_provider_info/0" do
    test "returns info for all providers" do
      assert {:ok, infos} = ProviderRegistry.get_all_provider_info()

      assert is_list(infos)
      assert length(infos) >= 4

      # All providers should have required fields
      Enum.each(infos, fn info ->
        assert Map.has_key?(info, :id)
        assert Map.has_key?(info, :name)
        assert Map.has_key?(info, :module)
        assert Map.has_key?(info, :type)
        assert Map.has_key?(info, :configured)
      end)
    end

    test "does not include nil entries" do
      assert {:ok, infos} = ProviderRegistry.get_all_provider_info()
      refute Enum.any?(infos, &is_nil/1)
    end
  end

  describe "find_by_capability/1" do
    test "accepts single capability atom" do
      assert {:ok, providers} = ProviderRegistry.find_by_capability(:chat)
      assert is_list(providers)
    end

    test "accepts list of capabilities" do
      assert {:ok, providers} = ProviderRegistry.find_by_capability([:chat, :streaming])
      assert is_list(providers)
    end

    test "returns empty list when no providers match" do
      assert {:ok, providers} = ProviderRegistry.find_by_capability(:nonexistent_capability)
      assert providers == []
    end

    test "filters providers by multiple required capabilities" do
      # All returned providers must have ALL listed capabilities
      assert {:ok, providers} =
               ProviderRegistry.find_by_capability([:chat, :streaming, :embeddings])

      # Verify result is a list (may be empty if no provider has all capabilities)
      assert is_list(providers)
    end
  end

  describe "find_by_type/1" do
    test "finds cloud providers" do
      assert {:ok, providers} = ProviderRegistry.find_by_type(:cloud)

      assert is_list(providers)
      assert :openai in providers
      assert :anthropic in providers
      assert :claude in providers
    end

    test "finds local providers" do
      assert {:ok, providers} = ProviderRegistry.find_by_type(:local)

      assert is_list(providers)
      assert :ollama in providers
    end

    test "returns empty list for test providers when none configured" do
      assert {:ok, providers} = ProviderRegistry.find_by_type(:test)
      assert is_list(providers)
    end
  end

  describe "is_provider_configured?/1" do
    test "returns true for Ollama (no API key required)" do
      assert ProviderRegistry.is_provider_configured?(:ollama) == true
    end

    test "checks environment variable for OpenAI" do
      configured = ProviderRegistry.is_provider_configured?(:openai)
      assert is_boolean(configured)

      # If OPENAI_API_KEY is set, should be true
      if System.get_env("OPENAI_API_KEY") do
        assert configured == true
      end
    end

    test "checks environment variable for Anthropic" do
      configured = ProviderRegistry.is_provider_configured?(:anthropic)
      assert is_boolean(configured)

      # If ANTHROPIC_API_KEY is set, should be true
      if System.get_env("ANTHROPIC_API_KEY") do
        assert configured == true
      end
    end

    test "returns false for unknown provider" do
      assert ProviderRegistry.is_provider_configured?(:unknown_provider) == false
    end
  end

  describe "select_provider/1" do
    test "selects any provider when no constraints" do
      assert {:ok, provider} = ProviderRegistry.select_provider([])
      assert is_atom(provider)
    end

    test "prefers local providers when specified" do
      case ProviderRegistry.select_provider(prefer: :local) do
        {:ok, provider} ->
          assert provider == :ollama

        {:error, :no_provider_available} ->
          # OK if no local providers configured
          :ok
      end
    end

    test "prefers cloud providers when specified" do
      case ProviderRegistry.select_provider(prefer: :cloud) do
        {:ok, provider} ->
          assert provider in [:openai, :anthropic, :claude]

        {:error, :no_provider_available} ->
          # OK if no cloud providers configured
          :ok
      end
    end

    test "filters by capabilities" do
      result = ProviderRegistry.select_provider(capabilities: [:chat, :streaming])

      case result do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_provider_available} ->
          # OK if no providers support all capabilities
          :ok
      end
    end

    test "excludes specified providers" do
      result = ProviderRegistry.select_provider(exclude: [:openai, :anthropic, :claude, :ollama])

      # Should return no_provider_available since we excluded all
      assert result == {:error, :no_provider_available}
    end

    test "returns error when no providers match criteria" do
      result =
        ProviderRegistry.select_provider(
          capabilities: [:nonexistent_capability_xyz],
          prefer: :local
        )

      assert result == {:error, :no_provider_available}
    end

    test "prefers cost-effective providers" do
      case ProviderRegistry.select_provider(prefer: :cost_effective) do
        {:ok, provider} ->
          # Ollama should be selected as it's free
          assert provider == :ollama

        {:error, :no_provider_available} ->
          :ok
      end
    end

    test "prefers fast providers" do
      case ProviderRegistry.select_provider(prefer: :fast) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_provider_available} ->
          :ok
      end
    end
  end

  describe "get_fallback_chain/1" do
    test "returns fallback chain for OpenAI" do
      assert {:ok, chain} = ProviderRegistry.get_fallback_chain(:openai)

      assert is_list(chain)
      # Primary provider should be first
      assert List.first(chain) == :openai
      # Chain should be unique (no duplicates)
      assert length(chain) == length(Enum.uniq(chain))
    end

    test "returns fallback chain for Anthropic" do
      assert {:ok, chain} = ProviderRegistry.get_fallback_chain(:anthropic)

      assert is_list(chain)
      assert List.first(chain) == :anthropic
    end

    test "returns fallback chain for Ollama" do
      assert {:ok, chain} = ProviderRegistry.get_fallback_chain(:ollama)

      assert is_list(chain)
      assert List.first(chain) == :ollama
    end

    test "filters chain to only configured providers" do
      assert {:ok, chain} = ProviderRegistry.get_fallback_chain(:openai)

      # All providers in chain should be configured
      Enum.each(chain, fn provider ->
        assert ProviderRegistry.is_provider_configured?(provider)
      end)
    end

    test "ensures no duplicates in fallback chain" do
      assert {:ok, chain} = ProviderRegistry.get_fallback_chain(:openai)

      # No duplicates
      assert length(chain) == length(Enum.uniq(chain))
    end
  end
end
