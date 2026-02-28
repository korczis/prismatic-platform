defmodule Sparkline.Vision.ProviderResolverStrictTest do
  @moduledoc """
  Tests for strict mode enforcement in provider resolver.
  """
  use ExUnit.Case, async: false

  alias Sparkline.Vision.ProviderResolver

  describe "strict_mode?/0" do
    test "defaults to strict mode when VISION_ALLOW_MOCK is not set" do
      # Clear any existing env var
      System.delete_env("VISION_ALLOW_MOCK")
      System.delete_env("VISION_NO_MOCK")

      # Should default to strict (no mock)
      assert ProviderResolver.strict_mode?() == true
    end

    test "disables strict mode when VISION_ALLOW_MOCK=1" do
      System.put_env("VISION_ALLOW_MOCK", "1")
      assert ProviderResolver.strict_mode?() == false
      System.delete_env("VISION_ALLOW_MOCK")
    end

    test "stays strict when VISION_ALLOW_MOCK is any other value" do
      System.put_env("VISION_ALLOW_MOCK", "0")
      assert ProviderResolver.strict_mode?() == true

      System.put_env("VISION_ALLOW_MOCK", "false")
      assert ProviderResolver.strict_mode?() == true

      System.put_env("VISION_ALLOW_MOCK", "")
      assert ProviderResolver.strict_mode?() == true

      System.delete_env("VISION_ALLOW_MOCK")
    end
  end

  describe "resolve_provider/1 in strict mode" do
    setup do
      # Clear environment
      System.delete_env("VISION_ALLOW_MOCK")
      System.delete_env("VISION_NO_MOCK")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")

      on_exit(fn ->
        System.delete_env("VISION_ALLOW_MOCK")
        System.delete_env("ANTHROPIC_API_KEY")
        System.delete_env("OPENAI_API_KEY")
        System.delete_env("VISION_PROVIDER")
      end)

      :ok
    end

    test "returns error when no API keys are configured (strict by default)" do
      # No API keys, strict mode by default
      result = ProviderResolver.resolve_provider()
      assert result == {:error, :vision_provider_required}
    end

    test "uses Anthropic when ANTHROPIC_API_KEY is present" do
      System.put_env("ANTHROPIC_API_KEY", "test-key")

      result = ProviderResolver.resolve_provider()
      assert result == :anthropic
    end

    test "uses OpenAI when only OPENAI_API_KEY is present" do
      System.put_env("OPENAI_API_KEY", "test-key")

      result = ProviderResolver.resolve_provider()
      assert result == :openai
    end

    test "prefers Anthropic over OpenAI when both keys present" do
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      System.put_env("OPENAI_API_KEY", "test-key")

      result = ProviderResolver.resolve_provider()
      assert result == :anthropic
    end

    test "returns error when requested provider key is missing in strict mode" do
      # Request anthropic but no key
      System.put_env("VISION_PROVIDER", "anthropic")

      result = ProviderResolver.resolve_provider()
      assert result == {:error, :anthropic_api_key_missing}
    end

    test "allows mock when VISION_ALLOW_MOCK=1" do
      System.put_env("VISION_ALLOW_MOCK", "1")

      # No API keys but mock allowed
      result = ProviderResolver.resolve_provider()
      assert result == :mock
    end

    test "respects explicit provider override when key is available" do
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      System.put_env("OPENAI_API_KEY", "test-key")
      System.put_env("VISION_PROVIDER", "openai")

      result = ProviderResolver.resolve_provider()
      assert result == :openai
    end
  end

  describe "available_providers/0" do
    setup do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      on_exit(fn ->
        System.delete_env("ANTHROPIC_API_KEY")
        System.delete_env("OPENAI_API_KEY")
      end)

      :ok
    end

    test "lists available providers based on API keys" do
      # No keys - only mock
      assert ProviderResolver.available_providers() == [:mock]

      # Anthropic only
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      assert ProviderResolver.available_providers() == [:anthropic, :mock]

      # Both keys
      System.put_env("OPENAI_API_KEY", "test-key")
      providers = ProviderResolver.available_providers()
      assert :anthropic in providers
      assert :openai in providers
      assert :mock in providers
    end
  end
end
