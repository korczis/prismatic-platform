#!/usr/bin/env elixir

# Test script for vetting functionality with timeout protection

IO.puts("Testing vetting for ICO 28433203...")

# Test with very short timeout to see the timeout protection work
case PrismaticCer.vet_supplier("28433203", depth: :standard, timeout: 3_000) do
  {:ok, result} ->
    IO.puts("\n✅ SUCCESS - Standard vetting completed!")
    IO.puts("Company: #{Map.get(result, :company_name, "Unknown")}")
    IO.puts("Risk Level: #{Map.get(result, :risk_level, "Unknown")}")
    IO.puts("Compliant: #{Map.get(result, :compliant, "Unknown")}")

  {:error, {:timeout, message}} ->
    IO.puts("\n⏱️ TIMEOUT - #{message}")
    IO.puts("This is expected with a 3-second timeout for comprehensive vetting.")

  {:error, reason} ->
    IO.puts("\n❌ ERROR - #{inspect(reason)}")
end

IO.puts("\nTesting with longer timeout (10 seconds)...")

case PrismaticCer.vet_supplier("28433203", depth: :comprehensive, timeout: 10_000) do
  {:ok, result} ->
    IO.puts("\n✅ SUCCESS - Comprehensive vetting completed!")
    IO.puts("Company: #{Map.get(result, :company_name, "Unknown")}")
    IO.puts("Risk Level: #{Map.get(result, :risk_level, "Unknown")}")
    IO.puts("Compliant: #{Map.get(result, :compliant, "Unknown")}")
    IO.puts("Beneficial Owners: #{inspect(Map.get(result, :beneficial_owners, []))}")

  {:error, {:timeout, message}} ->
    IO.puts("\n⏱️ TIMEOUT - #{message}")
    IO.puts("External APIs may be slow or unavailable.")

  {:error, reason} ->
    IO.puts("\n❌ ERROR - #{inspect(reason)}")
end