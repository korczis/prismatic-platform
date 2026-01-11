#!/usr/bin/env elixir

# Test script for Dodo webhook processing
# Run with: mix run scripts/test_dodo_webhook.exs

alias Sparkline.Billing.LedgerIntegration
alias Sparkline.Billing.Providers.Dodo.ProductMapping
alias Sparkline.Workspace.Workspace

IO.puts("=== Dodo Webhook Test Script ===\n")

# 1. Test Product Mapping
IO.puts("1. Testing Product Mapping:")
IO.puts("   Starter Product ID: #{ProductMapping.get_product_id("starter")}")
IO.puts("   Starter Credits: #{ProductMapping.get_credits("starter")}")
IO.puts("   Pro Product ID: #{ProductMapping.get_product_id("pro")}")
IO.puts("   Pro Credits: #{ProductMapping.get_credits("pro")}")

# Reverse lookup test
starter_id = ProductMapping.get_product_id("starter")
IO.puts("   Reverse lookup starter: #{ProductMapping.get_package_by_product_id(starter_id)}")

# 2. Test LedgerIntegration with new plan names
IO.puts("\n2. Testing LedgerIntegration:")
starter_plan = LedgerIntegration.get_plan!(:starter)
IO.puts("   Starter Plan: #{inspect(starter_plan)}")
pro_plan = LedgerIntegration.get_plan!(:pro)
IO.puts("   Pro Plan: #{inspect(pro_plan)}")

# 3. Test webhook signature generation
IO.puts("\n3. Testing Webhook Signature:")
webhook_secret = "test_secret_key"
payload = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})
signature = :crypto.mac(:hmac, :sha256, webhook_secret, payload) |> Base.encode16(case: :lower)
IO.puts("   Payload: #{payload}")
IO.puts("   Signature: #{signature}")

# 4. Simulate webhook payload processing
IO.puts("\n4. Testing Webhook Processing Flow:")

# Use a simple test workspace ID (can be any valid UUID)
workspace_id = "test-workspace-#{System.system_time(:second)}"
IO.puts("   Using workspace ID: #{workspace_id}")

# Test credit purchase
payment_id = "test_payment_#{System.system_time(:second)}"
IO.puts("   Testing credit purchase for payment: #{payment_id}")

case LedgerIntegration.credit_purchase!(workspace_id, "starter", payment_id, provider: "dodo") do
  {:ok, result} ->
    IO.puts("   ✅ Credits added: #{result.credits_added}")
    IO.puts("   ✅ New balance: #{result.new_balance}")
  {:error, reason} ->
    IO.puts("   ❌ Error: #{inspect(reason)}")
end

# Test idempotency
IO.puts("\n5. Testing Idempotency:")
case LedgerIntegration.credit_purchase!(workspace_id, "starter", payment_id, provider: "dodo") do
  {:ok, result} ->
    IO.puts("   ✅ Same payment processed again - balance: #{result.new_balance}")
  {:error, reason} ->
    IO.puts("   ❌ Error: #{inspect(reason)}")
end

# Get final balance
{:ok, balance} = LedgerIntegration.get_balance(workspace_id)
IO.puts("\n6. Final Balance: #{balance} credits")

IO.puts("\n=== Test Complete ===")