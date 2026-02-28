#!/usr/bin/env elixir

# Debug VET-20251207-019781 issue
# Run: elixir scripts/debug_vet_case.exs

IO.puts "===================================================="
IO.puts "VET-20251207-019781 Debug Investigation"
IO.puts "===================================================="
IO.puts ""

# Connect to production if available
IO.puts "Checking database for VET case..."

# First check if the VET exists in cache
require Logger
alias PrismaticCer.{Cache, Vetting}
alias PrismaticCer.Schema.VettingResult

vetting_id = "VET-20251207-019781"

IO.puts "1. Checking ETS cache for #{vetting_id}..."
cache_result = Cache.get(:cer_vetting, "id:#{vetting_id}")
IO.inspect(cache_result, label: "Cache result")

IO.puts "\n2. Checking database directly..."
db_result = VettingResult.get(vetting_id)
IO.inspect(db_result, label: "Database result")

if db_result do
  IO.puts "\n3. Found in database! Converting to result format..."
  result = VettingResult.to_result(db_result)

  IO.puts "   - ID: #{result.id}"
  IO.puts "   - ICO: #{result.ico}"
  IO.puts "   - Company: #{result.company_name}"
  IO.puts "   - Risk Level: #{result.risk_level}"
  IO.puts "   - Vetted At: #{result.vetted_at}"
  IO.puts "   - Data Size: #{:erlang.byte_size(:erlang.term_to_binary(result))} bytes"

  # Test timing
  IO.puts "\n4. Testing retrieval timing..."
  start = System.monotonic_time()

  # Simulate the actual function call
  case Vetting.get_vetting_by_id(vetting_id) do
    {:ok, _result} ->
      elapsed = System.convert_time_unit(System.monotonic_time() - start, :native, :millisecond)
      IO.puts "   ✅ Retrieved successfully in #{elapsed}ms"

    {:error, :timeout} ->
      IO.puts "   ⏱️  TIMEOUT ERROR - Data too large or slow query"

    {:error, reason} ->
      IO.puts "   ❌ ERROR: #{inspect(reason)}"
  end
else
  IO.puts "   ❌ NOT FOUND in database"

  # Check for similar VET IDs to see if it's a typo
  IO.puts "\n3. Checking for similar VET IDs in the last 24 hours..."
  recent_vettings = VettingResult.list_recent(limit: 50)

  today_vets = Enum.filter(recent_vettings, fn v ->
    String.starts_with?(v.id, "VET-20251207")
  end)

  if length(today_vets) > 0 do
    IO.puts "   Found #{length(today_vets)} VET cases from today:"
    Enum.each(today_vets, fn v ->
      IO.puts "   - #{v.id} (#{v.ico} - #{v.company_name})"
    end)
  else
    IO.puts "   No VET cases found from today (2025-12-07)"
  end
end

IO.puts "\n===================================================="
IO.puts "ANALYSIS COMPLETE"
IO.puts "===================================================="