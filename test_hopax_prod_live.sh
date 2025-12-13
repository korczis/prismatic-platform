#!/bin/bash
echo "🔍 Testing HOPAX fix on LIVE PRODUCTION..."
echo ""

fly ssh console --app prismatic-prod -C 'cd /app && bin/prismatic_platform eval "
IO.puts(\"=== HOPAX Production Test ===\")
IO.puts(\"Testing ICO 60779713...\")
IO.puts(\"\")

# Test Commercial Register
IO.puts(\"1. Commercial Register ICO Resolution:\")
case PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details(\"60779713\") do
  {:ok, data} ->
    other_facts = Map.get(data, :other_facts, \"\")
    has_court = String.contains?(other_facts, \"rozsudku\")
    IO.puts(\"   Court ruling text: #{String.length(other_facts)} chars\")
    IO.puts(\"   Has court ruling: #{has_court}\")
  {:error, reason} ->
    IO.puts(\"   ERROR: #{inspect(reason)}\")
end

IO.puts(\"\")
IO.puts(\"2. CER Supplier Vetting:\")
case PrismaticCer.vet_supplier(\"60779713\", depth: :comprehensive) do
  {:ok, result} ->
    IO.puts(\"   Risk Level: #{result.risk_level}\")
    IO.puts(\"   Risk Score: #{result.risk_score}\")
    IO.puts(\"   Compliant: #{result.compliant}\")
    legal_count = length(Map.get(result, :legal_issues, []))
    IO.puts(\"   Legal Issues: #{legal_count}\")
  {:error, reason} ->
    IO.puts(\"   ERROR: #{inspect(reason)}\")
end

IO.puts(\"\")
IO.puts(\"=== Test Complete ===\")
"'
