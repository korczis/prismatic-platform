#!/bin/bash

echo "=== TESTING HOPAX OWNERSHIP FIX IN PRODUCTION ==="

# Test via fly ssh console with direct command
fly ssh console --app prismatic-prod -C 'bin/prismatic_platform eval "
IO.puts(\"Testing HOPAX ownership after deployment...\")
result = PrismaticCer.vet_supplier(\"60779713\", depth: :comprehensive)

case result do
  {:ok, %{beneficial_owners: owners}} ->
    total_ownership = Enum.reduce(owners, 0.0, fn owner, acc ->
      ownership = Map.get(owner, :ownership_pct) || Map.get(owner, :ownership_percentage) || 0.0
      acc + ownership
    end)

    if total_ownership == 100.0 do
      IO.puts(\"✅ HOPAX FIX SUCCESSFUL: 100% ownership\")
    else
      IO.puts(\"❌ HOPAX FIX FAILED: Expected 100%, got #{total_ownership}%\")
    end
  {:error, error} ->
    IO.puts(\"❌ ERROR: #{inspect(error)}\")
end
"'