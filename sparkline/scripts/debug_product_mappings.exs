#!/usr/bin/env elixir

# Debug script for product mapping configuration
IO.puts("=== PRODUCT MAPPING DEBUG ===\n")

# Check environment variables
IO.puts("Environment Variables:")
IO.puts("  DODO_ENVIRONMENT: #{inspect(System.get_env("DODO_ENVIRONMENT"))}")
IO.puts("  DODO_STARTER_PRODUCT_ID: #{inspect(System.get_env("DODO_STARTER_PRODUCT_ID"))}")
IO.puts("  DODO_PRO_PRODUCT_ID: #{inspect(System.get_env("DODO_PRO_PRODUCT_ID"))}")
IO.puts("  AUTO_SEED_PRODUCT_MAPPINGS: #{inspect(System.get_env("AUTO_SEED_PRODUCT_MAPPINGS"))}")
IO.puts("  BILLING_PROVIDER: #{inspect(System.get_env("BILLING_PROVIDER"))}")
IO.puts("")

# Check application config
dodo_config = Application.get_env(:sparkline, :dodo, [])
IO.puts("Application Config (:sparkline, :dodo):")
IO.inspect(dodo_config, pretty: true)
IO.puts("")

# Check what environment the seeder would use
config_env = dodo_config[:environment]
env_string = case config_env do
  :production -> "production"
  :sandbox -> "sandbox"
  _ -> "test"
end
IO.puts("Seeder will use environment: #{inspect(env_string)}")
IO.puts("")

# Check product mappings from database
alias Sparkline.Billing.ProviderProductMapping
alias Sparkline.Repo
import Ecto.Query

try do
  query = from(pm in ProviderProductMapping,
    where: pm.provider == "dodo",
    select: %{
      id: pm.id,
      package_id: pm.internal_package_id,
      product_id: pm.external_product_id,
      environment: pm.environment,
      enabled: pm.enabled,
      credits: pm.credits,
      price_cents: pm.price_cents,
      inserted_at: pm.inserted_at
    }
  )

  mappings = Repo.all(query)

  IO.puts("Database Product Mappings (count: #{length(mappings)}):")
  for mapping <- mappings do
    IO.puts("  - Package: #{mapping.package_id}")
    IO.puts("    Product ID: #{mapping.product_id}")
    IO.puts("    Environment: #{inspect(mapping.environment)}")
    IO.puts("    Enabled: #{mapping.enabled}")
    IO.puts("    Credits: #{mapping.credits}")
    IO.puts("    Price: $#{mapping.price_cents / 100}")
    IO.puts("    Created: #{mapping.inserted_at}")
    IO.puts("")
  end

  if Enum.empty?(mappings) do
    IO.puts("  ⚠️  NO PRODUCT MAPPINGS FOUND IN DATABASE!")
    IO.puts("  This is why checkout returns 422!")
  end
rescue
  error ->
    IO.puts("  ❌ ERROR querying database: #{inspect(error)}")
end

IO.puts("")

# Test ProductMapping module directly
alias Sparkline.Billing.Providers.Dodo.ProductMapping

IO.puts("Testing ProductMapping.get_package_details(\"starter\"):")
case ProductMapping.get_package_details("starter") do
  {:ok, details} ->
    IO.puts("  ✅ SUCCESS:")
    IO.inspect(details, pretty: true)
  {:error, reason} ->
    IO.puts("  ❌ ERROR: #{inspect(reason)}")
end

IO.puts("")
IO.puts("Testing ProductMapping.get_package_details(\"pro\"):")
case ProductMapping.get_package_details("pro") do
  {:ok, details} ->
    IO.puts("  ✅ SUCCESS:")
    IO.inspect(details, pretty: true)
  {:error, reason} ->
    IO.puts("  ❌ ERROR: #{inspect(reason)}")
end

IO.puts("")
IO.puts("=== END DEBUG ===")