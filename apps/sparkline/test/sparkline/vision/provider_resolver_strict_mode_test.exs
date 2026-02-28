defmodule Sparkline.Vision.ProviderResolverStrictModeTest do
  use ExUnit.Case
  alias Sparkline.Vision.ProviderResolver

  describe "strict mode (VISION_NO_MOCK=1)" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_provider = System.get_env("VISION_PROVIDER")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")
      original_openai_key = System.get_env("OPENAI_API_KEY")

      on_exit(fn ->
        # Restore original env vars
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("VISION_PROVIDER", original_provider)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)
        restore_env("OPENAI_API_KEY", original_openai_key)
      end)

      :ok
    end

    test "returns error when no API keys configured" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")

      assert {:error, :vision_provider_required} = ProviderResolver.resolve_provider()
    end

    test "returns error when explicit provider=anthropic but no key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")

      assert {:error, :anthropic_api_key_missing} = ProviderResolver.resolve_provider()
    end

    test "returns error when explicit provider=openai but no key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("VISION_PROVIDER", "openai")
      System.delete_env("OPENAI_API_KEY")

      assert {:error, :openai_api_key_missing} = ProviderResolver.resolve_provider()
    end

    test "returns error when :mock provider is explicitly requested" do
      System.put_env("VISION_NO_MOCK", "1")

      assert {:error, :vision_provider_required} =
               ProviderResolver.resolve_provider(provider: :mock)
    end

    test "returns anthropic when key is present" do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("ANTHROPIC_API_KEY", "***REMOVED***")
      System.delete_env("VISION_PROVIDER")

      assert :anthropic = ProviderResolver.resolve_provider()
    end

    test "returns openai when only OpenAI key is present" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.put_env("OPENAI_API_KEY", "test_key_456")
      System.delete_env("VISION_PROVIDER")

      assert :openai = ProviderResolver.resolve_provider()
    end

    test "strict_mode?/0 returns true when VISION_NO_MOCK=1" do
      System.put_env("VISION_NO_MOCK", "1")
      assert ProviderResolver.strict_mode?() == true
    end

    test "strict_mode?/0 returns false when VISION_NO_MOCK is not set" do
      System.delete_env("VISION_NO_MOCK")
      assert ProviderResolver.strict_mode?() == false
    end

    test "strict_mode?/0 returns false when VISION_NO_MOCK=0" do
      System.put_env("VISION_NO_MOCK", "0")
      assert ProviderResolver.strict_mode?() == false
    end
  end

  describe "non-strict mode (default)" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_provider = System.get_env("VISION_PROVIDER")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")
      original_openai_key = System.get_env("OPENAI_API_KEY")

      on_exit(fn ->
        # Restore original env vars
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("VISION_PROVIDER", original_provider)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)
        restore_env("OPENAI_API_KEY", original_openai_key)
      end)

      # Ensure strict mode is off
      System.delete_env("VISION_NO_MOCK")
      :ok
    end

    test "falls back to mock when no API keys configured" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")

      assert :mock = ProviderResolver.resolve_provider()
    end

    test "falls back to mock when explicit provider has no key" do
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")

      assert :mock = ProviderResolver.resolve_provider()
    end

    test "allows explicit :mock provider" do
      assert :mock = ProviderResolver.resolve_provider(provider: :mock)
    end

    test "uses anthropic when key is present" do
      System.put_env("ANTHROPIC_API_KEY", "test_key")
      System.delete_env("VISION_PROVIDER")

      assert :anthropic = ProviderResolver.resolve_provider()
    end
  end

  # Helper function to restore environment variables
  defp restore_env(_key, nil), do: :ok
  defp restore_env(key, value), do: System.put_env(key, value)
end
