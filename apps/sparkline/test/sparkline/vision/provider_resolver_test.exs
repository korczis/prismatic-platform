defmodule Sparkline.Vision.ProviderResolverTest do
  use ExUnit.Case, async: false

  alias Sparkline.Vision.ProviderResolver

  describe "resolve_provider/1" do
    test "returns :anthropic when ANTHROPIC_API_KEY is set and no override" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.delete_env("VISION_PROVIDER")
      System.delete_env("OPENAI_API_KEY")

      assert ProviderResolver.resolve_provider() == :anthropic

      System.delete_env("ANTHROPIC_API_KEY")
    end

    test "returns :openai when VISION_PROVIDER=openai override is set" do
      System.put_env("VISION_PROVIDER", "openai")
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")

      assert ProviderResolver.resolve_provider() == :openai

      System.delete_env("VISION_PROVIDER")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")
    end

    test "returns :anthropic when VISION_PROVIDER=anthropic override is set" do
      System.put_env("VISION_PROVIDER", "anthropic")
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")

      assert ProviderResolver.resolve_provider() == :anthropic

      System.delete_env("VISION_PROVIDER")
      System.delete_env("ANTHROPIC_API_KEY")
    end

    test "returns error when no API keys are configured (strict mode)" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")
      # Ensure strict mode
      System.delete_env("VISION_ALLOW_MOCK")

      assert ProviderResolver.resolve_provider() == {:error, :vision_provider_required}
    end

    test "returns :mock when explicitly allowed" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")
      # Allow mock mode
      System.put_env("VISION_ALLOW_MOCK", "1")

      assert ProviderResolver.resolve_provider() == :mock

      System.delete_env("VISION_ALLOW_MOCK")
    end

    test "returns :openai as fallback when only OPENAI_API_KEY is set" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      System.delete_env("VISION_PROVIDER")

      assert ProviderResolver.resolve_provider() == :openai

      System.delete_env("OPENAI_API_KEY")
    end

    test "prefers Anthropic over OpenAI when both keys present" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      System.delete_env("VISION_PROVIDER")

      assert ProviderResolver.resolve_provider() == :anthropic

      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
    end

    test "respects provider option override" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      # Allow mock mode for testing
      System.put_env("VISION_ALLOW_MOCK", "1")

      assert ProviderResolver.resolve_provider(provider: :openai) == :openai
      assert ProviderResolver.resolve_provider(provider: :mock) == :mock

      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_ALLOW_MOCK")
    end
  end

  describe "fallback_enabled?/0" do
    test "returns true when VISION_FALLBACK_ENABLED=true" do
      System.put_env("VISION_FALLBACK_ENABLED", "true")
      assert ProviderResolver.fallback_enabled?() == true
      System.delete_env("VISION_FALLBACK_ENABLED")
    end

    test "returns false when VISION_FALLBACK_ENABLED is not true" do
      System.put_env("VISION_FALLBACK_ENABLED", "false")
      assert ProviderResolver.fallback_enabled?() == false

      System.delete_env("VISION_FALLBACK_ENABLED")
      assert ProviderResolver.fallback_enabled?() == false
    end
  end

  describe "available_providers/0" do
    test "returns all available providers based on API keys" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.put_env("OPENAI_API_KEY", "sk-test-key")

      providers = ProviderResolver.available_providers()
      assert :anthropic in providers
      assert :openai in providers
      assert :mock in providers

      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
    end

    test "always includes :mock provider" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      providers = ProviderResolver.available_providers()
      assert :mock in providers
    end
  end

  describe "get_provider_config/1" do
    test "returns Anthropic configuration" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.put_env("ANTHROPIC_VISION_MODEL", "claude-3-opus")
      System.put_env("ANTHROPIC_MAX_TOKENS", "2048")

      config = ProviderResolver.get_provider_config(:anthropic)

      assert config.provider == :anthropic
      assert config.api_key == "sk-ant-test-key"
      assert config.model == "claude-3-opus"
      assert config.max_tokens == 2048
      assert config.budget_limit == 0.30
      assert config.has_key == true

      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("ANTHROPIC_VISION_MODEL")
      System.delete_env("ANTHROPIC_MAX_TOKENS")
    end

    test "returns OpenAI configuration" do
      System.put_env("OPENAI_API_KEY", "sk-test-key")

      config = ProviderResolver.get_provider_config(:openai)

      assert config.provider == :openai
      assert config.api_key == "sk-test-key"
      assert config.has_key == true

      System.delete_env("OPENAI_API_KEY")
    end

    test "returns mock configuration" do
      config = ProviderResolver.get_provider_config(:mock)

      assert config.provider == :mock
      assert config.api_key == nil
      assert config.model == "mock-vision"
      assert config.budget_limit == 0.0
      assert config.has_key == true
    end
  end

  describe "decision logic validation" do
    test "never calls OpenAI by default when Anthropic is available" do
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      System.delete_env("VISION_PROVIDER")

      # Should always choose Anthropic
      for _ <- 1..10 do
        assert ProviderResolver.resolve_provider() == :anthropic
      end

      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
    end

    test "returns error when specified provider has no key (strict mode)" do
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")
      # Ensure strict mode
      System.delete_env("VISION_ALLOW_MOCK")

      assert ProviderResolver.resolve_provider() == {:error, :anthropic_api_key_missing}

      System.delete_env("VISION_PROVIDER")
    end

    test "falls back to mock when specified provider has no key (mock allowed)" do
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")
      # Allow mock mode
      System.put_env("VISION_ALLOW_MOCK", "1")

      assert ProviderResolver.resolve_provider() == :mock

      System.delete_env("VISION_PROVIDER")
      System.delete_env("VISION_ALLOW_MOCK")
    end
  end
end
