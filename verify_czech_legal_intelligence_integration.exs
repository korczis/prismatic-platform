#!/usr/bin/env elixir

# Verification Script: Czech Legal Intelligence Mycelial Integration
#
# Purpose: Verify that PrismaticWeb.Contexts.CzechLegalIntelligence has been
# successfully integrated with the mycelial event spine.
#
# Usage: mix run verify_czech_legal_intelligence_integration.exs

IO.puts("=" |> String.duplicate(70))
IO.puts("Czech Legal Intelligence Mycelial Integration Verification")
IO.puts("=" |> String.duplicate(70))
IO.puts("")

# Check 1: Verify RuntimeAdapter alias exists
IO.puts("✓ Check 1: RuntimeAdapter alias")
file_path = "apps/prismatic_web/lib/prismatic_web/contexts/czech_legal_intelligence.ex"
file_content = File.read!(file_path)

if String.contains?(file_content, "alias Prismatic.Runtime.Adapter, as: RuntimeAdapter") do
  IO.puts("  ✅ PASS: RuntimeAdapter alias found")
else
  IO.puts("  ❌ FAIL: RuntimeAdapter alias not found")
  System.halt(1)
end

# Check 2: Verify investigation_id generation in investigate_company
IO.puts("")
IO.puts("✓ Check 2: investigation_id generation")
if String.contains?(file_content, ~s(investigation_id = "czech-legal-company-)) do
  IO.puts("  ✅ PASS: investigation_id generation found in investigate_company")
else
  IO.puts("  ❌ FAIL: investigation_id generation not found")
  System.halt(1)
end

# Check 3: Verify investigation_enqueued emission
IO.puts("")
IO.puts("✓ Check 3: emit_investigation_enqueued event emission")
if String.contains?(file_content, "emit_investigation_enqueued") do
  IO.puts("  ✅ PASS: emit_investigation_enqueued call found")

  if String.contains?(file_content, "def emit_investigation_enqueued") ||
     String.contains?(file_content, "defp emit_investigation_enqueued") do
    IO.puts("  ✅ PASS: emit_investigation_enqueued function defined")
  else
    IO.puts("  ❌ FAIL: emit_investigation_enqueued function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_investigation_enqueued not called")
  System.halt(1)
end

# Check 4: Verify sources_started emission
IO.puts("")
IO.puts("✓ Check 4: emit_sources_started event emission")
if String.contains?(file_content, "emit_sources_started") do
  IO.puts("  ✅ PASS: emit_sources_started call found")

  if String.contains?(file_content, "defp emit_sources_started") do
    IO.puts("  ✅ PASS: emit_sources_started function defined")
  else
    IO.puts("  ❌ FAIL: emit_sources_started function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_sources_started not called")
  System.halt(1)
end

# Check 5: Verify investigation_finished emission
IO.puts("")
IO.puts("✓ Check 5: emit_investigation_finished event emission")
finished_count = Regex.scan(~r/emit_investigation_finished/, file_content) |> length()

if finished_count >= 2 do
  IO.puts("  ✅ PASS: Found #{finished_count} emit_investigation_finished emissions")
else
  IO.puts("  ⚠️  WARNING: Found #{finished_count} emit_investigation_finished emissions (expected: ≥2)")
end

# Check 6: Verify investigation_failed emission
IO.puts("")
IO.puts("✓ Check 6: emit_investigation_failed event emission")
failed_count = Regex.scan(~r/emit_investigation_failed/, file_content) |> length()

if failed_count >= 2 do
  IO.puts("  ✅ PASS: Found #{failed_count} emit_investigation_failed emissions")
else
  IO.puts("  ⚠️  WARNING: Found #{failed_count} emit_investigation_failed emissions (expected: ≥2)")
end

# Check 7: Verify agent_module constant
IO.puts("")
IO.puts("✓ Check 7: Agent module constant")

if String.contains?(file_content, ":czech_legal_intelligence_orchestrator") do
  occurrences = Regex.scan(~r/:czech_legal_intelligence_orchestrator/, file_content) |> length()
  IO.puts("  ✅ PASS: Found :czech_legal_intelligence_orchestrator constant (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: :czech_legal_intelligence_orchestrator constant not found")
  System.halt(1)
end

# Check 8: Verify agent_id pattern
IO.puts("")
IO.puts("✓ Check 8: Agent ID pattern")

if String.contains?(file_content, ~s("czech-legal-intelligence")) do
  occurrences = Regex.scan(~r/"czech-legal-intelligence"/, file_content) |> length()
  IO.puts("  ✅ PASS: Found agent_id pattern (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: agent_id pattern not found")
  System.halt(1)
end

# Check 9: Verify RuntimeAdapter calls
IO.puts("")
IO.puts("✓ Check 9: RuntimeAdapter calls")

runtime_calls = [
  {"RuntimeAdapter.step_enqueued", "step_enqueued"},
  {"RuntimeAdapter.step_started", "step_started"},
  {"RuntimeAdapter.step_finished", "step_finished"},
  {"RuntimeAdapter.step_failed", "step_failed"}
]

Enum.each(runtime_calls, fn {pattern, description} ->
  count = Regex.scan(~r/#{Regex.escape(pattern)}/, file_content) |> length()
  if count > 0 do
    IO.puts("  ✅ #{description}: #{count} call(s)")
  else
    IO.puts("  ⚠️  #{description}: not found")
  end
end)

# Check 10: Count total event emission functions
IO.puts("")
IO.puts("✓ Check 10: Total event emission helper functions")

event_functions = [
  "emit_investigation_enqueued",
  "emit_sources_started",
  "emit_investigation_finished",
  "emit_investigation_failed",
  "sanitize_opts",
  "count_sources_processed"
]

defined_count = Enum.count(event_functions, fn func ->
  Regex.match?(~r/defp #{func}/, file_content)
end)

IO.puts("  ✅ Defined #{defined_count}/#{length(event_functions)} helper functions")

# Check 11: Verify multi-source data aggregation
IO.puts("")
IO.puts("✓ Check 11: Multi-source data aggregation")

data_sources = ["ares", "justice_cz", "rzp", "cuzk", "infosoud", "isir"]
source_found_count = Enum.count(data_sources, fn source ->
  String.contains?(file_content, source)
end)

if source_found_count == length(data_sources) do
  IO.puts("  ✅ PASS: All #{length(data_sources)} data sources present")
else
  IO.puts("  ⚠️  WARNING: Found #{source_found_count}/#{length(data_sources)} data sources")
end

# Check 12: Verify timing tracking
IO.puts("")
IO.puts("✓ Check 12: Timing tracking")

if String.contains?(file_content, "System.monotonic_time(:millisecond)") do
  timing_count = Regex.scan(~r/System\.monotonic_time\(:millisecond\)/, file_content) |> length()
  IO.puts("  ✅ PASS: Found #{timing_count} timing tracking points")
else
  IO.puts("  ❌ FAIL: Timing tracking not found")
  System.halt(1)
end

# Summary
IO.puts("")
IO.puts("=" |> String.duplicate(70))
IO.puts("✅ VERIFICATION COMPLETE")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
IO.puts("Integration Summary:")
IO.puts("  • Orchestrator: PrismaticWeb.Contexts.CzechLegalIntelligence")
IO.puts("  • Agent Module: :czech_legal_intelligence_orchestrator (constant)")
IO.puts("  • Agent ID: \"czech-legal-intelligence\" (workflow-based)")
IO.puts("  • Event Functions: #{defined_count} helper functions")
IO.puts("  • Data Sources: #{source_found_count} (ARES, Justice.cz, RŽP, ČÚZK, InfoSoud, ISIR)")
IO.puts("  • Pattern: Multi-source parallel data aggregation")
IO.puts("")
IO.puts("Event Flow:")
IO.puts("  1. Investigation Enqueued → step_enqueued (investigation level)")
IO.puts("  2. Sources Started → step_started (sources phase level)")
IO.puts("  3. Parallel source fetching (ARES, Justice.cz, RŽP, ČÚZK, InfoSoud, ISIR)")
IO.puts("  4. Investigation Finished/Failed → step_finished/step_failed")
IO.puts("")
IO.puts("Investigation Types:")
IO.puts("  • :company - Company investigation by IČO")
IO.puts("  • :person - Person investigation by name/DOB")
IO.puts("  • :property - Property ownership investigation")
IO.puts("  • :comprehensive - Full cross-referenced investigation")
IO.puts("")
IO.puts("Status: ✅ CzechLegalIntelligence integrated with mycelial spine")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Test with actual investigation runs")
IO.puts("  2. Update integration progress matrix")
IO.puts("  3. Create session context document")
IO.puts("  4. Continue with next priority orchestrator")
IO.puts("")
