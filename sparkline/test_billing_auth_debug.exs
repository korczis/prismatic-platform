#!/usr/bin/env elixir

# Run with MIX_ENV=test mix run test_billing_auth_debug.exs

import Sparkline.CanonicalFixtures
alias Sparkline.Auth

# Reproduce the exact scenario from billing test
IO.puts("=== Reproducing Billing Test Auth Issue ===")

# This is what billing test does
api_key = create_api_key_with_workspace()

IO.puts("API Key created:")
IO.puts("  Has :key field: #{Map.has_key?(api_key, :key)}")

if Map.has_key?(api_key, :key) do
  IO.puts("  Key: #{api_key.key}")
  IO.puts("  Key hash: #{api_key.key_hash}")

  # Test auth validation (what controller does)
  case Auth.validate_api_key(api_key.key) do
    {:ok, validated_api_key} ->
      IO.puts("  ✅ Auth validation: SUCCESS")
      IO.puts("  Validated workspace_id: #{validated_api_key.workspace_id}")

    {:error, reason} ->
      IO.puts("  ❌ Auth validation: FAILED - #{reason}")
  end
else
  IO.puts("  ❌ No :key field found!")
  IO.puts("  Available fields: #{Map.keys(api_key)}")
end
