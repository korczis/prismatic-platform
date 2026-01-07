#!/usr/bin/env elixir

# Test script to verify vision provider configuration
# Run with: elixir test_vision_provider.exs
# Or in IEx: c("test_vision_provider.exs")

IO.puts("\n=== Vision Provider Configuration Test ===\n")

# Check environment variables
anthropic_key = System.get_env("ANTHROPIC_API_KEY")
openai_key = System.get_env("OPENAI_API_KEY")
vision_provider = System.get_env("VISION_PROVIDER")

IO.puts("Environment Variables:")

IO.puts(
  "  ANTHROPIC_API_KEY: #{if anthropic_key, do: "✓ Set (#{String.slice(anthropic_key || "", 0..9)}...)", else: "✗ Not set"}"
)

IO.puts("  OPENAI_API_KEY: #{if openai_key, do: "✓ Set", else: "✗ Not set"}")
IO.puts("  VISION_PROVIDER: #{vision_provider || "(not set - will auto-detect)"}")
IO.puts("")

# If running in IEx, test provider resolution
if Code.ensure_loaded?(Sparkline.Vision.ProviderResolver) do
  IO.puts("Provider Resolution:")

  provider = Sparkline.Vision.ProviderResolver.resolve_provider()
  IO.puts("  Selected Provider: #{inspect(provider)}")

  available = Sparkline.Vision.ProviderResolver.available_providers()
  IO.puts("  Available Providers: #{inspect(available)}")

  config = Sparkline.Vision.ProviderResolver.get_provider_config(provider)
  IO.puts("  Provider Config:")
  IO.puts("    - Model: #{config[:model]}")
  IO.puts("    - Has API Key: #{config[:has_key]}")
  IO.puts("    - Max Tokens: #{config[:max_tokens]}")
  IO.puts("    - Budget Limit: $#{config[:budget_limit]}")

  if provider == :mock do
    IO.puts("\n⚠️  WARNING: Running in MOCK mode!")
    IO.puts("  Set ANTHROPIC_API_KEY environment variable to use real vision analysis")
  else
    IO.puts("\n✓ Real provider configured: #{provider}")
  end
else
  IO.puts("Note: Run this in IEx after starting the server to test provider resolution:")
  IO.puts("  iex -S mix phx.server")
  IO.puts("  c(\"test_vision_provider.exs\")")
end

IO.puts("\n=== End Test ===\n")
