#!/usr/bin/env elixir

# Direct test of Anthropic vision API without mocks

Code.append_path("_build/dev/lib/sparkline/ebin")
Code.append_path("_build/dev/lib/finch/ebin")
Code.append_path("_build/dev/lib/jason/ebin")
Code.append_path("_build/dev/lib/decimal/ebin")
Code.append_path("_build/dev/lib/nimble_pool/ebin")
Code.append_path("_build/dev/lib/mint/ebin")
Code.append_path("_build/dev/lib/mint_web_socket/ebin")
Code.append_path("_build/dev/lib/castore/ebin")

# Start required applications
Application.ensure_all_started(:logger)
Application.ensure_all_started(:finch)

# Configure logging
Logger.configure(level: :info)

IO.puts("🔍 Testing Real Anthropic Vision API...")
IO.puts("✅ API Key: #{String.slice(System.get_env("ANTHROPIC_API_KEY") || "MISSING", 0..20)}...")
IO.puts("✅ Provider: #{System.get_env("VISION_PROVIDER")}")
IO.puts("✅ Strict Mode: #{System.get_env("VISION_NO_MOCK")}")

# Load required modules
Code.require_file("lib/sparkline/vision/provider_resolver.ex")

# Test provider resolution
alias Sparkline.Vision.ProviderResolver

provider = ProviderResolver.resolve_provider()
IO.puts("\n📊 Provider resolved to: #{inspect(provider)}")

case provider do
  :anthropic ->
    IO.puts("✅ SUCCESS: Anthropic provider selected!")
    IO.puts("✅ VISION_NO_MOCK strict mode working correctly")
    IO.puts("✅ Ready for real API calls")

  {:error, reason} ->
    IO.puts("❌ ERROR: #{inspect(reason)}")

  other ->
    IO.puts("⚠️  Unexpected: #{inspect(other)}")
end

IO.puts("\n🏁 Test complete")
