#!/usr/bin/env elixir
# Fix staging product mappings with correct Dodo product IDs

alias Sparkline.Billing.ProviderProductMapping
alias Sparkline.Repo

# Get environment info
provider = System.get_env("BILLING_PROVIDER") || "dodo"
environment = System.get_env("DODO_ENVIRONMENT") || "test"

starter_id = System.get_env("DODO_STARTER_PRODUCT_ID")
pro_id = System.get_env("DODO_PRO_PRODUCT_ID")

IO.puts("""
=== FIX STAGING PRODUCT MAPPINGS ===
Provider: #{provider}
Environment: #{environment}
Starter ID: #{starter_id || "NOT SET"}
Pro ID: #{pro_id || "NOT SET"}
""")

unless starter_id && pro_id do
  IO.puts("ERROR: Missing DODO_STARTER_PRODUCT_ID or DODO_PRO_PRODUCT_ID")
  System.halt(1)
end

# Define mapping data
mappings = [
  %{
    provider_name: provider,
    environment: environment,
    package_id: "starter",
    external_product_id: starter_id,
    name: "Starter Package",
    credits: 49,
    price_amount: 1900,
    price_currency: "USD",
    metadata: %{
      display_name: "Starter (49 Credits)",
      description: "$19 USD → 49 Credits"
    }
  },
  %{
    provider_name: provider,
    environment: environment,
    package_id: "pro",
    external_product_id: pro_id,
    name: "Pro Package",
    credits: 199,
    price_amount: 7900,
    price_currency: "USD",
    metadata: %{
      display_name: "Pro (199 Credits)",
      description: "$79 USD → 199 Credits"
    }
  }
]

# Upsert each mapping
for mapping <- mappings do
  case ProviderProductMapping.upsert_mapping(mapping) do
    {:ok, result} ->
      IO.puts("✅ Upserted #{mapping.package_id}: #{mapping.external_product_id}")

    {:error, reason} ->
      IO.puts("❌ Failed to upsert #{mapping.package_id}: #{inspect(reason)}")
  end
end

# Verify mappings
IO.puts("\n=== VERIFICATION ===")
all_mappings = ProviderProductMapping.list_mappings(provider, environment)

for mapping <- all_mappings do
  IO.puts("#{mapping.package_id} -> #{mapping.external_product_id} (#{mapping.name})")
end

IO.puts("\n✅ Fix completed!")