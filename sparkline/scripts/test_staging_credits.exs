#!/usr/bin/env elixir

# Test script to verify staging-specific credit amounts
# Run with: mix run scripts/test_staging_credits.exs

Mix.Task.run("app.start")

alias Sparkline.Billing.Providers.Dodo.ProductMapping
alias Sparkline.Billing.LedgerIntegration

# Simulate staging environment
System.put_env("ENVIRONMENT", "staging")

IO.puts("Testing Staging Credit Configuration")
IO.puts("====================================\n")

# Test ProductMapping
IO.puts("1. ProductMapping Credit Detection:")
IO.puts("   Starter credits: #{ProductMapping.get_credits("starter")} (expected: 49)")
IO.puts("   Pro credits: #{ProductMapping.get_credits("pro")} (expected: 119)")

# Test LedgerIntegration credit purchase
payment_id = "test-payment-#{:erlang.unique_integer([:positive])}"

IO.puts("\n2. Testing LedgerIntegration with staging credits:")

# Use a test workspace ID
workspace_id = "test-workspace-staging-#{:erlang.unique_integer([:positive])}"
IO.puts("   Using test workspace ID: #{workspace_id}")

try do
  # Test starter package
  {:ok, result} = LedgerIntegration.credit_purchase!(
    workspace_id,
    "starter",
    "#{payment_id}-starter",
    provider: "test"
  )

  IO.puts("   ✅ Starter package credited: #{result.credits_added} credits (expected: 49)")
  IO.puts("      New balance: #{result.new_balance}")

  # Test pro package
  {:ok, result2} = LedgerIntegration.credit_purchase!(
    workspace_id,
    "pro",
    "#{payment_id}-pro",
    provider: "test"
  )

  IO.puts("   ✅ Pro package credited: #{result2.credits_added} credits (expected: 119)")
  IO.puts("      New balance: #{result2.new_balance}")

rescue
  e ->
    IO.puts("   ❌ Error: #{inspect(e)}")
end

IO.puts("\n3. Environment Detection Status:")
IO.puts("   ENVIRONMENT: #{System.get_env("ENVIRONMENT") || "not set"}")
IO.puts("   FLY_APP_NAME: #{System.get_env("FLY_APP_NAME") || "not set"}")

# Clean up
System.delete_env("ENVIRONMENT")

IO.puts("\n✅ Test complete!")