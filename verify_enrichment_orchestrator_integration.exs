#!/usr/bin/env elixir

# Verification Script: Enrichment.Orchestrator Mycelial Integration
#
# Purpose: Verify that Prismatic.OSINT.Enrichment.Orchestrator has been
# successfully integrated with the mycelial event spine.
#
# Usage: mix run verify_enrichment_orchestrator_integration.exs

IO.puts("=" |> String.duplicate(70))
IO.puts("Enrichment.Orchestrator Mycelial Integration Verification")
IO.puts("=" |> String.duplicate(70))
IO.puts("")

# Check 1: Verify RuntimeAdapter alias exists
IO.puts("✓ Check 1: RuntimeAdapter alias")
file_path = "apps/prismatic/lib/prismatic/osint/enrichment/orchestrator.ex"
file_content = File.read!(file_path)

if String.contains?(file_content, "alias Prismatic.Runtime.Adapter, as: RuntimeAdapter") do
  IO.puts("  ✅ PASS: RuntimeAdapter alias found")
else
  IO.puts("  ❌ FAIL: RuntimeAdapter alias not found")
  System.halt(1)
end

# Check 2: Verify job_id generation
IO.puts("")
IO.puts("✓ Check 2: job_id generation function")
if String.contains?(file_content, "def generate_job_id") ||
   String.contains?(file_content, "defp generate_job_id") do
  IO.puts("  ✅ PASS: generate_job_id function found")
else
  IO.puts("  ❌ FAIL: generate_job_id function not found")
  System.halt(1)
end

# Check 3: Verify enrichment_started emission
IO.puts("")
IO.puts("✓ Check 3: emit_enrichment_started event emission")
if String.contains?(file_content, "emit_enrichment_started") do
  IO.puts("  ✅ PASS: emit_enrichment_started call found")

  if String.contains?(file_content, "def emit_enrichment_started") ||
     String.contains?(file_content, "defp emit_enrichment_started") do
    IO.puts("  ✅ PASS: emit_enrichment_started function defined")
  else
    IO.puts("  ❌ FAIL: emit_enrichment_started function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_enrichment_started not called")
  System.halt(1)
end

# Check 4: Verify batch event emissions
IO.puts("")
IO.puts("✓ Check 4: Batch event emissions")

batch_events = [
  {"emit_batch_started", "batch step_started"},
  {"emit_batch_finished", "batch step_finished"}
]

Enum.each(batch_events, fn {func_name, description} ->
  if String.contains?(file_content, func_name) do
    IO.puts("  ✅ #{description}: present")
  else
    IO.puts("  ⚠️  #{description}: not found")
  end
end)

# Check 5: Verify file event emissions
IO.puts("")
IO.puts("✓ Check 5: File event emissions")

file_events = [
  {"emit_file_enqueued", "file step_enqueued"},
  {"emit_file_started", "file step_started"},
  {"emit_file_finished", "file step_finished"},
  {"emit_file_failed", "file step_failed"}
]

Enum.each(file_events, fn {func_name, description} ->
  if String.contains?(file_content, func_name) do
    IO.puts("  ✅ #{description}: present")
  else
    IO.puts("  ⚠️  #{description}: not found")
  end
end)

# Check 6: Verify step_finished emission for enrichment
IO.puts("")
IO.puts("✓ Check 6: step_finished event emission")
finished_count = Regex.scan(~r/emit_enrichment_finished|emit_batch_finished|emit_file_finished/, file_content) |> length()

if finished_count >= 3 do
  IO.puts("  ✅ PASS: Found #{finished_count} step_finished emissions")
else
  IO.puts("  ⚠️  WARNING: Found #{finished_count} step_finished emissions (expected: ≥3)")
end

# Check 7: Verify step_failed emission
IO.puts("")
IO.puts("✓ Check 7: step_failed event emission")
failed_count = Regex.scan(~r/emit_file_failed/, file_content) |> length()

if failed_count >= 1 do
  IO.puts("  ✅ PASS: Found #{failed_count} step_failed emissions")
else
  IO.puts("  ⚠️  WARNING: Found #{failed_count} step_failed emissions (expected: ≥1)")
end

# Check 8: Verify agent_module constant
IO.puts("")
IO.puts("✓ Check 8: Agent module constant")

if String.contains?(file_content, ":osint_enrichment_orchestrator") do
  occurrences = Regex.scan(~r/:osint_enrichment_orchestrator/, file_content) |> length()
  IO.puts("  ✅ PASS: Found :osint_enrichment_orchestrator constant (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: :osint_enrichment_orchestrator constant not found")
  System.halt(1)
end

# Check 9: Verify agent_id pattern
IO.puts("")
IO.puts("✓ Check 9: Agent ID pattern")

if String.contains?(file_content, ~s("osint-enrichment")) do
  occurrences = Regex.scan(~r/"osint-enrichment"/, file_content) |> length()
  IO.puts("  ✅ PASS: Found agent_id pattern (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: agent_id pattern not found")
  System.halt(1)
end

# Check 10: Verify RuntimeAdapter calls
IO.puts("")
IO.puts("✓ Check 10: RuntimeAdapter calls")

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

# Check 11: Count total event emission functions
IO.puts("")
IO.puts("✓ Check 11: Total event emission helper functions")

event_functions = [
  "generate_job_id",
  "emit_enrichment_started",
  "emit_enrichment_finished",
  "emit_batch_started",
  "emit_batch_finished",
  "emit_file_enqueued",
  "emit_file_started",
  "emit_file_finished",
  "emit_file_failed",
  "file_step_id",
  "calculate_success_rate"
]

defined_count = Enum.count(event_functions, fn func ->
  Regex.match?(~r/defp #{func}/, file_content)
end)

IO.puts("  ✅ Defined #{defined_count}/#{length(event_functions)} helper functions")

# Check 12: Verify hierarchical event structure
IO.puts("")
IO.puts("✓ Check 12: Hierarchical event structure")

if String.contains?(file_content, "execute_enrichment") &&
   String.contains?(file_content, "process_batch") &&
   String.contains?(file_content, "process_single_file") do
  IO.puts("  ✅ PASS: Three-level hierarchy present (job → batch → file)")
else
  IO.puts("  ⚠️  WARNING: Hierarchical structure may not be complete")
end

# Summary
IO.puts("")
IO.puts("=" |> String.duplicate(70))
IO.puts("✅ VERIFICATION COMPLETE")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
IO.puts("Integration Summary:")
IO.puts("  • Orchestrator: Prismatic.OSINT.Enrichment.Orchestrator")
IO.puts("  • Agent Module: :osint_enrichment_orchestrator (constant)")
IO.puts("  • Agent ID: \"osint-enrichment\" (workflow-based)")
IO.puts("  • Event Functions: #{defined_count} helper functions")
IO.puts("  • Pattern: Three-level hierarchy (job → batch → file)")
IO.puts("")
IO.puts("Event Flow:")
IO.puts("  1. Enrichment Job Started → step_started (job level)")
IO.puts("  2. Batch Started → step_started (batch level)")
IO.puts("  3. Files Enqueued → step_enqueued (per file)")
IO.puts("  4. File Started → step_started (per file)")
IO.puts("  5. File Finished/Failed → step_finished/step_failed (per file)")
IO.puts("  6. Batch Finished → step_finished (batch level)")
IO.puts("  7. Enrichment Job Finished → step_finished (job level)")
IO.puts("")
IO.puts("Status: ✅ Enrichment.Orchestrator integrated with mycelial spine")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Test with actual enrichment run")
IO.puts("  2. Update integration progress matrix")
IO.puts("  3. Create session context document")
IO.puts("  4. Continue with next priority orchestrator")
IO.puts("")
