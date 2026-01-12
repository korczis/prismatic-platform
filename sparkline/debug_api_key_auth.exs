#!/usr/bin/env elixir

# Quick debug script to test API key authentication
# Run with: elixir debug_api_key_auth.exs

defmodule DebugAuth do
  def test_factory_api_key do
    # Create API key using Factory method
    IO.puts("=== Testing Factory API Key ===")

    # Simulate what the test does
    workspace_id = Ecto.UUID.generate()

    # Build API key (this is what Factory.build(:api_key) does)
    unique_suffix = :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
    key = "sk_test_#{unique_suffix}"
    key_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)

    IO.puts("Generated key: #{key}")
    IO.puts("Generated hash: #{key_hash}")

    # Test hash verification (what Auth.validate_api_key does)
    test_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)
    IO.puts("Verification hash: #{test_hash}")
    IO.puts("Hashes match: #{key_hash == test_hash}")

    IO.puts("")
  end

  def test_auth_fixtures_api_key do
    # Test what our AuthFixtures does
    IO.puts("=== Testing AuthFixtures API Key ===")

    unique_id =
      "#{System.unique_integer([:positive])}_#{:os.system_time(:microsecond)}_#{Base.url_encode64(:crypto.strong_rand_bytes(4), padding: false)}"

    key =
      "sk_test_#{unique_id}_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}"

    key_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)

    IO.puts("Generated key: #{key}")
    IO.puts("Generated hash: #{key_hash}")

    test_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)
    IO.puts("Verification hash: #{test_hash}")
    IO.puts("Hashes match: #{key_hash == test_hash}")

    IO.puts("")
  end
end

DebugAuth.test_factory_api_key()
DebugAuth.test_auth_fixtures_api_key()
