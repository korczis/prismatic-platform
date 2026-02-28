#!/usr/bin/env elixir

# Emergency script to clear HOPAX ownership cache and force recalculation

IO.puts("=== EMERGENCY HOPAX CACHE CLEARING ===")
ico = "60779713"

# Clear all possible caches for HOPAX
IO.puts("Clearing ETS caches...")

# Clear CER caches
try do
  :ets.delete_all_objects(:cer_cache)
  :ets.delete_all_objects(:cer_vetting)
  :ets.delete_all_objects(:cer_screening)
  IO.puts("✅ CER caches cleared")
rescue
  _ -> IO.puts("⚠️ CER caches not accessible")
end

# Clear commercial register caches
try do
  :ets.delete_all_objects(:commercial_register_cache)
  IO.puts("✅ Commercial register cache cleared")
rescue
  _ -> IO.puts("⚠️ Commercial register cache not accessible")
end

# Test fresh calculation
IO.puts("\nTesting fresh ownership calculation...")
result = PrismaticCer.vet_supplier(ico, depth: :comprehensive, force_refresh: true)

case result do
  {:ok, %{beneficial_owners: owners}} ->
    IO.puts("\n=== FRESH BENEFICIAL OWNERS ===")
    Enum.each(owners, fn owner ->
      ownership = Map.get(owner, :ownership_pct) || Map.get(owner, :ownership_percentage) || 0.0
      IO.puts("Owner: #{owner.name} - #{ownership}%")
    end)

    total_ownership = Enum.reduce(owners, 0.0, fn owner, acc ->
      ownership = Map.get(owner, :ownership_pct) || Map.get(owner, :ownership_percentage) || 0.0
      acc + ownership
    end)

    IO.puts("\nTotal ownership: #{total_ownership}%")

    if total_ownership == 100.0 do
      IO.puts("✅ EMERGENCY FIX SUCCESSFUL: 100% ownership")
    else
      IO.puts("❌ EMERGENCY FIX FAILED: Expected 100%, got #{total_ownership}%")
    end

  {:error, error} ->
    IO.puts("❌ ERROR: #{inspect(error)}")
end

IO.puts("\n=== CACHE CLEARING COMPLETE ===")