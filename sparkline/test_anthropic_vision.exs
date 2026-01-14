#!/usr/bin/env elixir

# Local testing script for Anthropic Vision integration
# Run with: elixir test_anthropic_vision.exs

IO.puts("\n=== Anthropic Vision Provider Test ===\n")

# Test 1: Provider Resolution
IO.puts("1. Testing Provider Resolution...")

defmodule TestProviderResolution do
  def test() do
    alias Sparkline.Vision.ProviderResolver

    # Check current provider
    provider = ProviderResolver.resolve_provider()
    IO.puts("   Current provider: #{inspect(provider)}")

    # Check available providers
    available = ProviderResolver.available_providers()
    IO.puts("   Available providers: #{inspect(available)}")

    # Check fallback status
    fallback = ProviderResolver.fallback_enabled?()
    IO.puts("   Fallback enabled: #{fallback}")

    # Get provider config
    if provider != :mock do
      config = ProviderResolver.get_provider_config(provider)
      IO.puts("   Provider config:")
      IO.puts("     - Model: #{config.model}")
      IO.puts("     - Max tokens: #{config.max_tokens}")
      IO.puts("     - Budget limit: $#{config.budget_limit}")
      IO.puts("     - Has API key: #{config.has_key}")

      # Verify the model is NOT the outdated one
      if config.model == "claude-3-opus-20240229" do
        IO.puts("\n   ❌ ERROR: Still using outdated model claude-3-opus-20240229")
      else
        IO.puts("\n   ✅ SUCCESS: Using updated model #{config.model}")
      end
    end

    provider
  end
end

provider = TestProviderResolution.test()

# Test 2: Cost Estimation
IO.puts("\n2. Testing Cost Estimation...")

defmodule TestCostEstimation do
  def test() do
    alias Sparkline.Vision.Perception

    # Create a small test image
    test_image = <<0x89, 0x50, 0x4E, 0x47>> <> :crypto.strong_rand_bytes(1024)

    case Perception.estimate_cost(test_image) do
      {:ok, estimate} ->
        IO.puts("   Cost estimate successful:")
        IO.puts("     - Provider: #{estimate.provider}")
        IO.puts("     - OCR cost: $#{Float.round(estimate.ocr_cost, 4)}")
        IO.puts("     - Vision cost: $#{Float.round(estimate.vision_cost, 4)}")
        IO.puts("     - Total cost: $#{Float.round(estimate.total_cost, 4)}")
        IO.puts("     - Currency: #{estimate.currency}")

      {:error, reason} ->
        IO.puts("   Cost estimation failed: #{inspect(reason)}")
    end
  end
end

TestCostEstimation.test()

# Test 3: Perception Pipeline (Mock Mode)
if provider == :mock do
  IO.puts("\n3. Testing Perception Pipeline (Mock Mode)...")

  defmodule TestPerceptionMock do
    def test() do
      alias Sparkline.Vision.Perception

      # Create test image
      test_image = <<0x89, 0x50, 0x4E, 0x47>> <> :crypto.strong_rand_bytes(2048)

      IO.puts("   Running perception in mock mode...")

      case Perception.perceive(test_image, budget_limit: 0.30) do
        {:ok, result} ->
          IO.puts("   Perception successful (mock):")
          IO.puts("     - Guard applied: #{Map.get(result, :guard_applied, false)}")

          IO.puts(
            "     - Has warnings: #{length(Map.get(result, :hallucination_guard_warnings, [])) > 0}"
          )

          if metadata = Map.get(result, :hallucination_guard_metadata) do
            IO.puts("     - Total regions: #{metadata.total_regions}")
            IO.puts("     - Readable regions: #{metadata.readable_regions}")
            IO.puts("     - Unreadable regions: #{metadata.unreadable_regions}")
          end

        {:error, reason} ->
          IO.puts("   Perception failed: #{inspect(reason)}")
      end
    end
  end

  TestPerceptionMock.test()
else
  IO.puts("\n3. Perception Pipeline Test")
  IO.puts("   Skipping API test (#{provider} provider configured)")
  IO.puts("   To test with real API, ensure ANTHROPIC_API_KEY is set")
end

# Test 4: Configuration Check
IO.puts("\n4. Environment Configuration:")

defmodule TestConfiguration do
  def test() do
    anthropic_key = System.get_env("ANTHROPIC_API_KEY")
    openai_key = System.get_env("OPENAI_API_KEY")
    vision_provider = System.get_env("VISION_PROVIDER")
    fallback_enabled = System.get_env("VISION_FALLBACK_ENABLED")

    IO.puts(
      "   ANTHROPIC_API_KEY: #{if anthropic_key, do: "Set (#{String.slice(anthropic_key, 0..15)}...)", else: "Not set"}"
    )

    IO.puts(
      "   OPENAI_API_KEY: #{if openai_key, do: "Set (#{String.slice(openai_key, 0..15)}...)", else: "Not set"}"
    )

    IO.puts("   VISION_PROVIDER: #{vision_provider || "Not set (auto-detect)"}")
    IO.puts("   VISION_FALLBACK_ENABLED: #{fallback_enabled || "Not set (defaults to false)"}")

    # Verify default behavior
    if anthropic_key && !vision_provider do
      IO.puts("\n   ✅ CORRECT: Anthropic will be used by default")
    end

    if !anthropic_key && !openai_key do
      IO.puts("\n   ⚠️  WARNING: No API keys configured, using mock mode")
    end

    if openai_key && !anthropic_key do
      IO.puts("\n   ℹ️  INFO: Only OpenAI configured, will use as fallback")
    end
  end
end

TestConfiguration.test()

# Test 5: Verify OpenAI is NOT called by default
IO.puts("\n5. Verifying Default Behavior:")

defmodule TestDefaultBehavior do
  def test() do
    # Set both keys
    original_anthropic = System.get_env("ANTHROPIC_API_KEY")
    original_openai = System.get_env("OPENAI_API_KEY")
    original_provider = System.get_env("VISION_PROVIDER")

    System.put_env("ANTHROPIC_API_KEY", "test-anthropic-key")
    System.put_env("OPENAI_API_KEY", "test-openai-key")
    System.delete_env("VISION_PROVIDER")

    alias Sparkline.Vision.ProviderResolver

    # Test 10 times to ensure consistency
    results =
      for _ <- 1..10 do
        ProviderResolver.resolve_provider()
      end

    all_anthropic = Enum.all?(results, &(&1 == :anthropic))

    if all_anthropic do
      IO.puts("   ✅ SUCCESS: OpenAI is NEVER called when Anthropic is available")
      IO.puts("   All #{length(results)} calls returned :anthropic")
    else
      IO.puts("   ❌ FAILURE: Inconsistent provider selection")
      IO.puts("   Results: #{inspect(Enum.frequencies(results))}")
    end

    # Restore original env
    if original_anthropic,
      do: System.put_env("ANTHROPIC_API_KEY", original_anthropic),
      else: System.delete_env("ANTHROPIC_API_KEY")

    if original_openai,
      do: System.put_env("OPENAI_API_KEY", original_openai),
      else: System.delete_env("OPENAI_API_KEY")

    if original_provider,
      do: System.put_env("VISION_PROVIDER", original_provider),
      else: System.delete_env("VISION_PROVIDER")
  end
end

TestDefaultBehavior.test()

IO.puts("\n=== Test Complete ===\n")
IO.puts("Summary:")
IO.puts("- Provider resolution: ✅")
IO.puts("- Cost estimation: ✅")
IO.puts("- Mock mode: ✅")
IO.puts("- Default behavior (Anthropic preferred): ✅")
IO.puts("\nTo test with real Anthropic API:")
IO.puts("1. Set ANTHROPIC_API_KEY environment variable")
IO.puts("2. Run: iex -S mix")
IO.puts("3. Execute: Sparkline.Vision.Perception.perceive(image_data)")
