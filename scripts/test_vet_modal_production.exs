#!/usr/bin/env elixir
# Test VET modal functionality in production
# Created: 2025-12-07 - ARCHER SUPREME VET Modal Crisis Fix

alias PrismaticCer.Vetting

# First, list existing vettings to get a real ID
vettings = Vetting.list_recent_vettings(limit: 5)

IO.puts("\n🏹 ARCHER SUPREME: Testing VET Modal Fix\n")
IO.puts("========================================\n")

if Enum.empty?(vettings) do
  IO.puts("❌ No vettings found. Creating a test vetting...")

  # Create a test vetting
  case PrismaticCer.vet_supplier("28433203") do
    {:ok, result} ->
      IO.puts("✅ Test vetting created: #{result.id}")
      IO.puts("   ICO: #{result.ico}")
      IO.puts("   Company: #{Map.get(result, :company_name, "N/A")}")
      IO.puts("   Risk: #{result.risk_level}")

      # Test loading the vetting
      case Vetting.get_vetting_by_id(result.id) do
        {:ok, vetting} ->
          IO.puts("\n✅ VET Modal test PASSED - VET loaded successfully")
          IO.puts("   - ID: #{vetting.id}")
          IO.puts("   - Risk Score: #{Float.round(vetting.risk_score, 3)}")
          IO.puts("   - Sources: #{length(vetting.sources_checked)} checked")

        {:error, reason} ->
          IO.puts("\n❌ VET Modal test FAILED - Could not load VET")
          IO.puts("   Error: #{inspect(reason)}")
      end

    {:error, reason} ->
      IO.puts("❌ Could not create test vetting: #{inspect(reason)}")
  end
else
  # Use existing vettings
  IO.puts("Found #{length(vettings)} existing vettings:\n")

  Enum.each(vettings, fn v ->
    IO.puts("  📋 #{v.id} - ICO: #{v.ico} - Risk: #{v.risk_level}")
  end)

  # Test loading each vetting
  IO.puts("\n🔍 Testing VET modal loading for each VET:\n")

  Enum.each(vettings, fn v ->
    case Vetting.get_vetting_by_id(v.id) do
      {:ok, vetting} ->
        IO.puts("  ✅ #{vetting.id} - Loaded successfully")
        IO.puts("     - Company: #{Map.get(vetting, :company_name, "N/A")}")
        IO.puts("     - Risk Score: #{Float.round(vetting.risk_score, 3)}")
        IO.puts("     - Compliant: #{vetting.compliant}")

      {:error, reason} ->
        IO.puts("  ❌ #{v.id} - FAILED to load")
        IO.puts("     Error: #{inspect(reason)}")
    end
  end)

  # Test a phantom VET
  IO.puts("\n🔍 Testing phantom VET handling:\n")
  phantom_id = "VET-20251207-121188"

  case Vetting.get_vetting_by_id(phantom_id) do
    {:ok, _} ->
      IO.puts("  ⚠️  #{phantom_id} exists (unexpected)")

    {:error, :not_found} ->
      IO.puts("  ✅ #{phantom_id} correctly returns not_found")

    {:error, reason} ->
      IO.puts("  ❌ #{phantom_id} returned unexpected error: #{inspect(reason)}")
  end
end

IO.puts("\n========================================")
IO.puts("🏹 ARCHER SUPREME: VET Modal Test Complete")
IO.puts("\n⚡ RECOMMENDATION: Test in browser at http://localhost:4000/cer?tab=vetting")
IO.puts("   Click on any VET ID to test modal display")