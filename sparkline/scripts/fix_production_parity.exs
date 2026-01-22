#!/usr/bin/env elixir

# Fix Production-Staging Parity Script
# Purpose: Ensure production has proper product mappings and credit gating
# Usage: fly ssh console -a sparkline < scripts/fix_production_parity.exs

Application.ensure_all_started(:sparkline)
alias Sparkline.Repo
alias Sparkline.Billing.ProviderProductMapping
import Ecto.Query

IO.puts("\n=====================================")
IO.puts("PRODUCTION-STAGING PARITY FIX REPORT")
IO.puts("=====================================")

# 1. CHECK CURRENT STATE
IO.puts("\n1. CURRENT ENVIRONMENT:")
dodo_config = Application.get_env(:sparkline, :dodo, [])
environment = case dodo_config[:environment] do
  :production -> "production"
  :sandbox -> "sandbox"
  _ -> "test"
end
IO.puts("   Dodo environment: #{inspect(dodo_config[:environment])}")
IO.puts("   Resolved string: #{environment}")

# 2. CHECK EXISTING MAPPINGS
IO.puts("\n2. EXISTING MAPPINGS:")
existing = Repo.all(
  from m in ProviderProductMapping,
    where: m.provider == "dodo",
    select: {m.environment, m.internal_package_id, m.external_product_id, m.credits}
)

if Enum.empty?(existing) do
  IO.puts("   ⚠️  NO MAPPINGS FOUND")
else
  Enum.each(existing, fn {env, package, product, credits} ->
    IO.puts("   #{env || "nil"}: #{package} → #{product} (#{credits} credits)")
  end)
end

# 3. GET PRODUCT IDS FROM ENV (OR USE DEFAULTS)
IO.puts("\n3. CONFIGURED PRODUCT IDS:")
starter_product_id = System.get_env("DODO_STARTER_PRODUCT_ID") || "pdt_0NVgfw3xekACXtEBDfnWf"
pro_product_id = System.get_env("DODO_PRO_PRODUCT_ID") || "pdt_0NW0UkePdYk623AZeRwpZ"
IO.puts("   Starter: #{starter_product_id}")
IO.puts("   Pro: #{pro_product_id}")

# 4. FIX MAPPINGS FOR CURRENT ENVIRONMENT
IO.puts("\n4. FIXING MAPPINGS FOR ENVIRONMENT '#{environment}':")

mappings_to_upsert = [
  %{
    provider: "dodo",
    environment: environment,
    external_product_id: starter_product_id,
    internal_package_id: "starter",
    credits: 6,
    price_cents: 1000,
    currency: "USD",
    name: "Starter Package",
    description: "Perfect for getting started",
    metadata: %{},
    enabled: true,
    priority: 100
  },
  %{
    provider: "dodo",
    environment: environment,
    external_product_id: pro_product_id,
    internal_package_id: "pro",
    credits: 25,
    price_cents: 3000,
    currency: "USD",
    name: "Pro Package",
    description: "Best value for regular users",
    metadata: %{},
    enabled: true,
    priority: 100
  }
]

Enum.each(mappings_to_upsert, fn attrs ->
  case ProviderProductMapping.upsert_mapping(attrs) do
    {:ok, mapping} ->
      IO.puts("   ✅ Upserted #{mapping.internal_package_id}: #{mapping.external_product_id}")
    {:error, changeset} ->
      IO.puts("   ❌ Failed to upsert #{attrs.internal_package_id}: #{inspect(changeset.errors)}")
  end
end)

# 5. VERIFY FIXES
IO.puts("\n5. VERIFICATION:")
alias Sparkline.Billing.Providers.Dodo.ProductMapping

for package_id <- ["starter", "pro"] do
  case ProductMapping.get_product_id(package_id) do
    {:ok, product_id} ->
      IO.puts("   ✅ #{package_id} → #{product_id}")
    {:error, reason} ->
      IO.puts("   ❌ #{package_id} lookup failed: #{inspect(reason)}")
  end
end

# 6. TEST CHECKOUT FLOW (WITHOUT ACTUAL PAYMENT)
IO.puts("\n6. TESTING CHECKOUT FLOW:")
provider = Application.get_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.Dodo)

# Try to get checkout URL for starter package
case ProductMapping.get_package_details("starter") do
  {:ok, details} ->
    IO.puts("   ✅ Starter package ready:")
    IO.puts("      Product ID: #{details.product_id}")
    IO.puts("      Credits: #{details.credits}")
    IO.puts("      Price: $#{details.price}")
  {:error, reason} ->
    IO.puts("   ❌ Starter package not ready: #{inspect(reason)}")
end

# 7. CHECK CREDIT GATING CONFIG
IO.puts("\n7. CREDIT GATING STATUS:")
# Check if credit checks are enforced
case Sparkline.Billing.LedgerIntegration.check_quota("test-workspace", "analysis", 1) do
  {:ok, :within_quota, _} ->
    IO.puts("   ⚠️  Credit checks may be bypassed (returns within_quota for test)")
  {:error, :quota_exceeded, _} ->
    IO.puts("   ✅ Credit checks are enforced")
  other ->
    IO.puts("   ❓ Unexpected response: #{inspect(other)}")
end

IO.puts("\n=====================================")
IO.puts("FIX COMPLETE")
IO.puts("=====================================")

IO.puts("\nNEXT STEPS:")
IO.puts("1. Test checkout: curl -X POST /api/v1/credits/purchase -d '{\"package_id\":\"starter\"}'")
IO.puts("2. Verify credit enforcement: Try analysis with 0 balance")
IO.puts("3. If DODO is still in test mode, update DODO_ENVIRONMENT secret")
IO.puts("")