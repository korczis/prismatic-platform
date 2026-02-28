#!/usr/bin/env elixir

# Diagnostic script to check vetting case VET-20251206-630868

IO.puts("🔍 Diagnosing Vetting Case: VET-20251206-630868")
IO.puts("================================================")

vetting_id = "VET-20251206-630868"

# Check in cache
IO.puts("\n📦 Checking ETS Cache...")
case PrismaticCer.Cache.get(:cer_vetting, "id:#{vetting_id}") do
  {:ok, cached} ->
    IO.puts("✅ Found in cache!")
    IO.inspect(cached, label: "Cached data", limit: :infinity)
  :miss ->
    IO.puts("❌ NOT found in ETS cache")
end

# Check in database
IO.puts("\n🗄️  Checking Database...")
case PrismaticCer.Schema.VettingResult.get(vetting_id) do
  nil ->
    IO.puts("❌ NOT found in database")
  record ->
    IO.puts("✅ Found in database!")
    IO.inspect(record, label: "Database record", limit: :infinity)

    # Convert to result format and check fields
    result = PrismaticCer.Schema.VettingResult.to_result(record)
    IO.puts("\n📋 Converted to result format:")
    IO.inspect(result, label: "Result", limit: :infinity)

    # Check for missing fields
    IO.puts("\n🔎 Field Validation:")
    IO.puts("  - ID: #{inspect(result.id)}")
    IO.puts("  - ICO: #{inspect(result.ico)}")
    IO.puts("  - Company Name: #{inspect(Map.get(result, :company_name))}")
    IO.puts("  - Risk Level: #{inspect(result.risk_level)}")
    IO.puts("  - Vetted At: #{inspect(result.vetted_at)}")
end

# Try the same method the LiveView uses
IO.puts("\n🎯 Testing LiveView Method...")
case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
  {:ok, vetting} ->
    IO.puts("✅ get_vetting_by_id SUCCESS!")
    IO.inspect(vetting, label: "Vetting detail", limit: :infinity)
  {:error, reason} ->
    IO.puts("❌ get_vetting_by_id FAILED!")
    IO.inspect(reason, label: "Error")
end

IO.puts("\n✅ Diagnosis Complete!")
