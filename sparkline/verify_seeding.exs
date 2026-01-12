#!/usr/bin/env elixir

# Connect to production and verify product mappings
IO.puts("🔍 Verifying product mappings in production...")

alias Sparkline.Repo
alias Sparkline.Billing.ProviderProductMapping
import Ecto.Query

# Count total mappings
total = Repo.one(from m in ProviderProductMapping, select: count(m.id))
IO.puts("✅ Total product mappings in database: #{total}")

# Check for specific product ID
target_product_id = "pdt_0NVgfw3xekACXtEBDfnWf"

mapping =
  Repo.one(from m in ProviderProductMapping, where: m.external_product_id == ^target_product_id)

if mapping do
  IO.puts("✅ Found mapping for product_id: #{target_product_id}")
  IO.puts("   - Internal Package: #{mapping.internal_package_id}")
  IO.puts("   - Provider: #{mapping.provider}")
  IO.puts("   - Environment: #{mapping.environment}")
  IO.puts("   - Credits: #{mapping.credits}")
  IO.puts("   - Price: $#{mapping.price_cents / 100}")
  IO.puts("   - Enabled: #{mapping.enabled}")
else
  IO.puts("❌ NO mapping found for product_id: #{target_product_id}")
end

# List all mappings
IO.puts("\n📦 All product mappings:")
mappings = Repo.all(ProviderProductMapping)

Enum.each(mappings, fn m ->
  IO.puts(
    "   #{m.internal_package_id} => #{m.external_product_id} (#{m.provider}/#{m.environment})"
  )
end)
