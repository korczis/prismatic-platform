#!/usr/bin/env elixir

# Simple VET check script - run with: mix run scripts/simple_vet_check.exs

vetting_id = "VET-20251207-019781"

IO.puts """
====================================================
Checking VET case: #{vetting_id}
====================================================
"""

# Check if the VET exists
case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
  {:ok, result} ->
    IO.puts "✅ FOUND!"
    IO.puts "Company: #{result.company_name}"
    IO.puts "ICO: #{result.ico}"
    IO.puts "Risk: #{result.risk_level}"

  {:error, :not_found} ->
    IO.puts "❌ NOT FOUND"

    # Check recent vettings
    recent = PrismaticCer.Schema.VettingResult.list_recent(limit: 10)
    IO.puts "\nRecent VET cases:"
    Enum.each(recent, fn v ->
      IO.puts "- #{v.id} (#{v.ico})"
    end)

  {:error, :timeout} ->
    IO.puts "⏱️  TIMEOUT (>15s)"

  {:error, reason} ->
    IO.puts "❌ ERROR: #{inspect(reason)}"
end