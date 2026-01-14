#!/usr/bin/env elixir

# Test script to verify vision provider :auto handling fix
# Run with: elixir test_vision_provider_fix.exs

Mix.start()
Mix.shell(Mix.Shell.Process)
Code.require_file("config/config.exs")

# Start the app
{:ok, _} = Application.ensure_all_started(:sparkline)

alias Sparkline.Analysis.{Analysis, Analyzer}

IO.puts("\n========================================")
IO.puts("Testing Vision Provider :auto Resolution")
IO.puts("========================================\n")

# Test 1: :auto provider
IO.puts("Test 1: Testing :auto provider resolution...")

analysis_auto = %Analysis{
  id: Ecto.UUID.generate(),
  input_content: "Test content with auto vision provider",
  input_type: "image",
  analysis_type: "core",
  input_metadata: %{
    "image_url" => "https://example.com/test-auto.jpg",
    "vision_provider" => "auto"
  },
  status: "processing",
  inserted_at: DateTime.utc_now(),
  updated_at: DateTime.utc_now()
}

result_auto = Analyzer.analyze(analysis_auto)

case result_auto do
  {:ok, _} ->
    IO.puts("✅ SUCCESS: :auto provider resolved correctly")

  {:error, {:unsupported_vision_provider, :auto}} ->
    IO.puts("❌ FAILURE: :auto provider not resolved - BUG STILL EXISTS!")

  {:error, reason} ->
    IO.puts("⚠️  Other error (expected): #{inspect(reason)}")
end

# Test 2: nil provider (should default)
IO.puts("\nTest 2: Testing nil provider (should default)...")

analysis_nil = %Analysis{
  id: Ecto.UUID.generate(),
  input_content: "Test content with no vision provider",
  input_type: "image",
  analysis_type: "core",
  input_metadata: %{
    "image_url" => "https://example.com/test-nil.jpg"
    # No vision_provider specified
  },
  status: "processing",
  inserted_at: DateTime.utc_now(),
  updated_at: DateTime.utc_now()
}

result_nil = Analyzer.analyze(analysis_nil)

case result_nil do
  {:ok, _} ->
    IO.puts("✅ SUCCESS: nil provider defaulted correctly")

  {:error, {:unsupported_vision_provider, _}} ->
    IO.puts("❌ FAILURE: nil provider not resolved!")

  {:error, reason} ->
    IO.puts("⚠️  Other error (expected): #{inspect(reason)}")
end

# Test 3: Explicit OpenAI
IO.puts("\nTest 3: Testing explicit openai provider...")

analysis_openai = %Analysis{
  id: Ecto.UUID.generate(),
  input_content: "Test content with OpenAI vision provider",
  input_type: "image",
  analysis_type: "core",
  input_metadata: %{
    "image_url" => "https://example.com/test-openai.jpg",
    "vision_provider" => "openai"
  },
  status: "processing",
  inserted_at: DateTime.utc_now(),
  updated_at: DateTime.utc_now()
}

result_openai = Analyzer.analyze(analysis_openai)

case result_openai do
  {:ok, _} ->
    IO.puts("✅ SUCCESS: openai provider works")

  {:error, {:unsupported_vision_provider, _}} ->
    IO.puts("❌ FAILURE: openai provider not supported!")

  {:error, reason} ->
    IO.puts("⚠️  Other error (expected): #{inspect(reason)}")
end

# Test 4: Check environment for API keys
IO.puts("\n========================================")
IO.puts("Environment Check:")
IO.puts("========================================")

openai_key = System.get_env("OPENAI_API_KEY")
anthropic_key = System.get_env("ANTHROPIC_API_KEY")

IO.puts("OPENAI_API_KEY: #{if openai_key, do: "✅ Set", else: "❌ Not set"}")
IO.puts("ANTHROPIC_API_KEY: #{if anthropic_key, do: "✅ Set", else: "❌ Not set"}")

IO.puts("\n========================================")
IO.puts("Test Complete!")
IO.puts("========================================\n")

IO.puts("Summary:")
IO.puts("- The :auto provider should now resolve to :openai or :anthropic")
IO.puts("- If no API keys are set, it defaults to :openai for graceful degradation")
IO.puts("- The {:unsupported_vision_provider, :auto} error should NOT occur anymore")
IO.puts("")
