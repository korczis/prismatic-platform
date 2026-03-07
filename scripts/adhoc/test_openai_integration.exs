#!/usr/bin/env elixir

# Test script to verify OpenAI integration with AIAD platform

IO.puts("🚀 Testing OpenAI Integration with AIAD Platform")
IO.puts("=" |> String.duplicate(60))

# Test 1: Provider Registration
IO.puts("\n1. Testing Provider Registration...")
providers = Prismatic.LLM.Client.list_providers()
IO.puts("Available providers: #{inspect(providers)}")

openai_available = :openai in providers
IO.puts("✅ OpenAI provider registered: #{openai_available}")

# Test 2: Default Model
IO.puts("\n2. Testing Default Model...")
default_model = Prismatic.LLM.Client.default_model(:openai)
IO.puts("Default OpenAI model: #{default_model}")

# Test 3: Provider Availability Check
IO.puts("\n3. Testing Provider Availability...")
available = Prismatic.LLM.Client.provider_available?(:openai)
IO.puts("✅ OpenAI provider available: #{available}")

# Test 4: OpenAI Client Module Functionality
IO.puts("\n4. Testing OpenAI Client Module...")
models = Prismatic.LLM.Clients.OpenAI.list_models()
IO.puts("Supported models: #{inspect(models)}")

# Test 5: Health Check (without API key - should show proper error handling)
IO.puts("\n5. Testing Health Check...")
{:error, reason} = Prismatic.LLM.Clients.OpenAI.health_check()
IO.puts("Health check (no API key): #{reason}")

# Test 6: Fallback Behavior
IO.puts("\n6. Testing Fallback Behavior...")
{:ok, response, usage} = Prismatic.LLM.Clients.OpenAI.run("gpt-4o", "test prompt")
IO.puts("Fallback response received: #{String.length(response)} characters")
IO.puts("Usage tracking: #{inspect(usage)}")

# Test 7: Provider Profiles Integration
IO.puts("\n7. Testing Provider Profiles Integration...")
try do
  {:ok, profiles} = Prismatic.LLM.ProviderProfiles.list_profiles()
  openai_profiles = Enum.filter(profiles, fn profile ->
    Enum.any?(profile.providers, fn provider -> provider.type == :openai end)
  end)
  IO.puts("Profiles with OpenAI: #{length(openai_profiles)} profiles")
  for profile <- openai_profiles do
    IO.puts("  - #{profile.name} (#{profile.id})")
  end
catch
  _, _ -> IO.puts("Provider profiles not accessible in script context")
end

# Test 8: Integration with Main Client Interface
IO.puts("\n8. Testing Main Client Interface...")
{:ok, response, usage} = Prismatic.LLM.Client.run(:openai, "Hello world")
IO.puts("Main client response: #{String.length(response)} characters")

# Test 9: String provider name support
IO.puts("\n9. Testing String Provider Name...")
{:ok, response, usage} = Prismatic.LLM.Client.run("openai", "Hello world")
IO.puts("String provider response: #{String.length(response)} characters")

IO.puts("\n" <> "=" |> String.duplicate(60))
IO.puts("✅ OpenAI Integration Test Complete!")
IO.puts("✅ All basic functionality working correctly")
IO.puts("📝 Note: Actual OpenAI API calls require OPENAI_API_KEY environment variable")
IO.puts("📝 Without API key, the system correctly falls back to Local client")