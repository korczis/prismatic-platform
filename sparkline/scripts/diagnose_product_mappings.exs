#!/usr/bin/env elixir

# Diagnostic script for product mappings
# Usage: fly ssh console -a APP_NAME < scripts/diagnose_product_mappings.exs

Application.ensure_all_started(:sparkline)
alias Sparkline.Repo
alias Sparkline.Billing.ProviderProductMapping

IO.puts("\n========================================")
IO.puts("PRODUCT MAPPING DIAGNOSTIC REPORT")
IO.puts("========================================")

# 1. Check environment configuration
dodo_config = Application.get_env(:sparkline, :dodo, [])
environment = case dodo_config[:environment] do
  :production -> "production"
  :sandbox -> "sandbox"
  _ -> "test"
end

IO.puts("\n1. ENVIRONMENT CONFIGURATION:")
IO.puts("   Dodo environment atom: #{inspect(dodo_config[:environment])}")
IO.puts("   Resolved environment: #{environment}")
IO.puts("   Provider name: #{Application.get_env(:sparkline, :billing_provider_name, "dodo")}")
IO.puts("   App name: #{System.get_env("FLY_APP_NAME") || "local"}")
IO.puts("   Is staging?: #{Application.get_env(:sparkline, :is_staging, false)}")

# 2. Check all product mappings in database
IO.puts("\n2. DATABASE PRODUCT MAPPINGS:")
import Ecto.Query

all_mappings = Repo.all(
  from m in ProviderProductMapping,
    order_by: [asc: m.environment, asc: m.internal_package_id]
)

if Enum.empty?(all_mappings) do
  IO.puts("   ⚠️  NO MAPPINGS FOUND IN DATABASE!")
else
  Enum.each(all_mappings, fn mapping ->
    IO.puts("   - Environment: #{mapping.environment || "nil"}")
    IO.puts("     Package ID: #{mapping.internal_package_id}")
    IO.puts("     Product ID: #{mapping.external_product_id}")
    IO.puts("     Credits: #{mapping.credits}")
    IO.puts("     Price: $#{Decimal.div(mapping.price_cents, 100)}")
    IO.puts("     Enabled: #{mapping.enabled}")
    IO.puts("     ---")
  end)
end

# 3. Check specific mappings for current environment
IO.puts("\n3. MAPPINGS FOR CURRENT ENVIRONMENT (#{environment}):")
provider = Application.get_env(:sparkline, :billing_provider_name, "dodo")

for package_id <- ["starter", "pro"] do
  IO.puts("\n   Package: #{package_id}")

  case ProviderProductMapping.get_by_package_id(package_id, provider, environment) do
    {:ok, mapping} ->
      IO.puts("   ✅ Found in database")
      IO.puts("      Product ID: #{mapping.external_product_id}")
      IO.puts("      Credits: #{mapping.credits}")
      IO.puts("      Price: $#{Decimal.div(mapping.price_cents, 100)}")

    {:error, :not_found} ->
      IO.puts("   ❌ NOT FOUND for environment '#{environment}'")

      # Check if exists for other environments
      other_envs = Repo.all(
        from m in ProviderProductMapping,
          where: m.internal_package_id == ^package_id and m.provider == ^provider,
          select: m.environment
      )

      if length(other_envs) > 0 do
        IO.puts("      But exists for environments: #{inspect(other_envs)}")
      end
  end
end

# 4. Test ProductMapping module behavior
IO.puts("\n4. PRODUCTMAPPING MODULE BEHAVIOR TEST:")
alias Sparkline.Billing.Providers.Dodo.ProductMapping

for package_id <- ["starter", "pro"] do
  IO.puts("\n   Testing package: #{package_id}")

  case ProductMapping.get_product_id(package_id) do
    {:ok, product_id} ->
      IO.puts("   ✅ get_product_id: #{product_id}")
    {:error, reason} ->
      IO.puts("   ❌ get_product_id error: #{inspect(reason)}")
  end

  case ProductMapping.get_credits(package_id) do
    {:ok, credits} ->
      IO.puts("   ✅ get_credits: #{credits}")
    {:error, reason} ->
      IO.puts("   ❌ get_credits error: #{inspect(reason)}")
  end

  case ProductMapping.get_package_details(package_id) do
    {:ok, details} ->
      IO.puts("   ✅ get_package_details: #{inspect(details)}")
    {:error, reason} ->
      IO.puts("   ❌ get_package_details error: #{inspect(reason)}")
  end
end

# 5. Check for NULL environment mappings (global fallbacks)
IO.puts("\n5. GLOBAL MAPPINGS (NULL environment):")
global_mappings = Repo.all(
  from m in ProviderProductMapping,
    where: is_nil(m.environment) and m.provider == ^provider
)

if Enum.empty?(global_mappings) do
  IO.puts("   No global mappings found")
else
  Enum.each(global_mappings, fn mapping ->
    IO.puts("   - Package: #{mapping.internal_package_id}")
    IO.puts("     Product ID: #{mapping.external_product_id}")
  end)
end

IO.puts("\n========================================")
IO.puts("END OF DIAGNOSTIC REPORT")
IO.puts("========================================\n")