#!/bin/bash

echo "Checking production product mappings..."

fly ssh console --app sparkline << 'EOF'
/app/bin/sparkline remote << 'ELIXIR'
import Ecto.Query
alias Sparkline.Repo
alias Sparkline.Billing.ProviderProductMapping

# Check total mappings
count = Repo.one(from m in ProviderProductMapping, select: count(m.id))
IO.puts("Total mappings: #{count}")

# Check for specific product
mapping = Repo.one(from m in ProviderProductMapping, where: m.external_product_id == "pdt_0NVgfw3xekACXtEBDfnWf")
if mapping do
  IO.puts("✅ FOUND mapping for pdt_0NVgfw3xekACXtEBDfnWf")
  IO.puts("   Package: #{mapping.internal_package_id}")
  IO.puts("   Provider: #{mapping.provider}")
  IO.puts("   Environment: #{mapping.environment}")
else
  IO.puts("❌ NO mapping for pdt_0NVgfw3xekACXtEBDfnWf")
end

# List all mappings
mappings = Repo.all(ProviderProductMapping)
IO.puts("\nAll mappings:")
Enum.each(mappings, fn m ->
  IO.puts("  #{m.internal_package_id} => #{m.external_product_id}")
end)

:ok
ELIXIR
exit
EOF