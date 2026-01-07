#!/usr/bin/env elixir

# Manual test script to verify strict mode behavior
# Usage: elixir test_vision_strict_manual.exs

defmodule VisionStrictTest do
  alias Sparkline.Vision.ProviderResolver
  alias Sparkline.Vision.Perception

  def run do
    IO.puts("\n=== Vision Strict Mode Manual Test ===\n")

    # Test 1: Check if strict mode is enabled
    test_strict_mode_detection()

    # Test 2: Test provider resolution
    test_provider_resolution()

    # Test 3: Test perception with strict mode
    test_perception_strict()

    IO.puts("\n=== All tests completed ===")
  end

  defp test_strict_mode_detection do
    IO.puts("Test 1: Strict Mode Detection")
    IO.puts("------------------------------")

    # Test without VISION_NO_MOCK
    System.delete_env("VISION_NO_MOCK")
    IO.puts("VISION_NO_MOCK not set: strict_mode? = #{ProviderResolver.strict_mode?()}")

    # Test with VISION_NO_MOCK=1
    System.put_env("VISION_NO_MOCK", "1")
    IO.puts("VISION_NO_MOCK=1: strict_mode? = #{ProviderResolver.strict_mode?()}")

    # Test with VISION_NO_MOCK=0
    System.put_env("VISION_NO_MOCK", "0")
    IO.puts("VISION_NO_MOCK=0: strict_mode? = #{ProviderResolver.strict_mode?()}")

    IO.puts("")
  end

  defp test_provider_resolution do
    IO.puts("Test 2: Provider Resolution")
    IO.puts("---------------------------")

    # Test in strict mode without API keys
    System.put_env("VISION_NO_MOCK", "1")
    System.delete_env("ANTHROPIC_API_KEY")
    System.delete_env("OPENAI_API_KEY")
    System.delete_env("VISION_PROVIDER")

    IO.puts("Strict mode, no API keys:")

    case ProviderResolver.resolve_provider() do
      {:error, reason} -> IO.puts("  ✓ Got expected error: #{inspect(reason)}")
      provider -> IO.puts("  ✗ Unexpectedly got provider: #{inspect(provider)}")
    end

    # Test non-strict mode without API keys
    System.delete_env("VISION_NO_MOCK")
    IO.puts("\nNon-strict mode, no API keys:")

    case ProviderResolver.resolve_provider() do
      :mock -> IO.puts("  ✓ Got mock provider as expected")
      other -> IO.puts("  ✗ Unexpected result: #{inspect(other)}")
    end

    # Test with explicit provider request
    System.put_env("VISION_NO_MOCK", "1")
    IO.puts("\nStrict mode, explicit :mock request:")

    case ProviderResolver.resolve_provider(provider: :mock) do
      {:error, reason} -> IO.puts("  ✓ Got expected error: #{inspect(reason)}")
      provider -> IO.puts("  ✗ Unexpectedly got provider: #{inspect(provider)}")
    end

    IO.puts("")
  end

  defp test_perception_strict do
    IO.puts("Test 3: Perception with Strict Mode")
    IO.puts("------------------------------------")

    # Test perception in strict mode without API keys
    System.put_env("VISION_NO_MOCK", "1")
    System.delete_env("ANTHROPIC_API_KEY")
    System.delete_env("OPENAI_API_KEY")

    image_url = "https://example.com/test.png"

    IO.puts("Attempting perception in strict mode without API keys:")

    case Perception.perceive(image_url) do
      {:error, reason} ->
        IO.puts("  ✓ Got expected error: #{inspect(reason)}")

      {:ok, _result} ->
        IO.puts("  ✗ Unexpectedly succeeded - should have failed without API key")
    end

    # Test perception in non-strict mode
    System.delete_env("VISION_NO_MOCK")
    IO.puts("\nAttempting perception in non-strict mode without API keys:")

    case Perception.perceive(image_url) do
      {:ok, result} ->
        if result.provider_metadata.vision[:mock] == true do
          IO.puts("  ✓ Successfully used mock provider")
        else
          IO.puts("  ? Got result but not marked as mock")
        end

      {:error, reason} ->
        IO.puts("  ✗ Unexpected error: #{inspect(reason)}")
    end

    IO.puts("")
  end
end

# Load the application
Mix.install([
  {:sparkline, path: ".", runtime: false}
])

Application.ensure_all_started(:sparkline)

# Run the tests
VisionStrictTest.run()
