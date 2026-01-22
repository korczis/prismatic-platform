#!/usr/bin/env elixir

# Production fix script - inline version for execution
Application.ensure_all_started(:sparkline)
alias Sparkline.Repo
alias Sparkline.Billing.ProviderProductMapping
import Ecto.Query

IO.puts("\n===== PRODUCTION PARITY FIX =====")

# Check environment
dodo_config = Application.get_env(:sparkline, :dodo, [])
environment = case dodo_config[:environment] do
  :production -> "production"
  :sandbox -> "sandbox"
  _ -> "test"
end
IO.puts("Environment: #{environment}")

# Product IDs
starter_product_id = System.get_env("DODO_STARTER_PRODUCT_ID") || "pdt_0NVgfw3xekACXtEBDfnWf"
pro_product_id = System.get_env("DODO_PRO_PRODUCT_ID") || "pdt_0NW0UkePdYk623AZeRwpZ"

# Upsert mappings
mappings = [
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

Enum.each(mappings, fn attrs ->
  case ProviderProductMapping.upsert_mapping(attrs) do
    {:ok, mapping} ->
      IO.puts("✅ Upserted #{mapping.internal_package_id}")
    {:error, changeset} ->
      IO.puts("❌ Failed #{attrs.internal_package_id}: #{inspect(changeset.errors)}")
  end
end)

# Verify
alias Sparkline.Billing.Providers.Dodo.ProductMapping
for package_id <- ["starter", "pro"] do
  case ProductMapping.get_product_id(package_id) do
    {:ok, product_id} ->
      IO.puts("✅ #{package_id} → #{product_id}")
    {:error, reason} ->
      IO.puts("❌ #{package_id} failed: #{inspect(reason)}")
  end
end

IO.puts("===== FIX COMPLETE =====")