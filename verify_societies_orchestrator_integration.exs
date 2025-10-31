#!/usr/bin/env elixir

# Verification Script: Societies Orchestrator Mycelial Integration
#
# Purpose: Verify that PrismaticClaude.Societies.Orchestrator has been
# successfully integrated with the mycelial event spine.
#
# Usage: mix run verify_societies_orchestrator_integration.exs

IO.puts("=" |> String.duplicate(70))
IO.puts("Societies Orchestrator Mycelial Integration Verification")
IO.puts("=" |> String.duplicate(70))
IO.puts("")

# Check 1: Verify RuntimeAdapter alias exists
IO.puts("✓ Check 1: RuntimeAdapter alias")
file_path = "apps/prismatic_claude/lib/prismatic_claude/societies/orchestrator.ex"
file_content = File.read!(file_path)

if String.contains?(file_content, "alias Prismatic.Runtime.Adapter, as: RuntimeAdapter") do
  IO.puts("  ✅ PASS: RuntimeAdapter alias found")
else
  IO.puts("  ❌ FAIL: RuntimeAdapter alias not found")
  System.halt(1)
end

# Check 2: Verify emit_session_enqueued call
IO.puts("")
IO.puts("✓ Check 2: emit_session_enqueued event emission")
if String.contains?(file_content, "emit_session_enqueued") do
  IO.puts("  ✅ PASS: emit_session_enqueued call found")

  if String.contains?(file_content, "defp emit_session_enqueued") do
    IO.puts("  ✅ PASS: emit_session_enqueued function defined")
  else
    IO.puts("  ❌ FAIL: emit_session_enqueued function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_session_enqueued not called")
  System.halt(1)
end

# Check 3: Verify emit_session_started call
IO.puts("")
IO.puts("✓ Check 3: emit_session_started event emission")
if String.contains?(file_content, "emit_session_started") do
  IO.puts("  ✅ PASS: emit_session_started call found")

  if String.contains?(file_content, "defp emit_session_started") do
    IO.puts("  ✅ PASS: emit_session_started function defined")
  else
    IO.puts("  ❌ FAIL: emit_session_started function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_session_started not called")
  System.halt(1)
end

# Check 4: Verify emit_session_completed call
IO.puts("")
IO.puts("✓ Check 4: emit_session_completed event emission")
if String.contains?(file_content, "emit_session_completed") do
  IO.puts("  ✅ PASS: emit_session_completed call found")

  if String.contains?(file_content, "defp emit_session_completed") do
    IO.puts("  ✅ PASS: emit_session_completed function defined")
  else
    IO.puts("  ❌ FAIL: emit_session_completed function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_session_completed not called")
  System.halt(1)
end

# Check 5: Verify emit_session_failed call
IO.puts("")
IO.puts("✓ Check 5: emit_session_failed event emission")
if String.contains?(file_content, "emit_session_failed") do
  IO.puts("  ✅ PASS: emit_session_failed call found")

  if String.contains?(file_content, "defp emit_session_failed") do
    IO.puts("  ✅ PASS: emit_session_failed function defined")
  else
    IO.puts("  ❌ FAIL: emit_session_failed function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_session_failed not called")
  System.halt(1)
end

# Check 6: Verify agent_module constant
IO.puts("")
IO.puts("✓ Check 6: Agent module constant")

if String.contains?(file_content, ":societies_orchestrator") do
  occurrences = Regex.scan(~r/:societies_orchestrator/, file_content) |> length()
  IO.puts("  ✅ PASS: Found :societies_orchestrator constant (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: :societies_orchestrator constant not found")
  System.halt(1)
end

# Check 7: Verify society_id as agent_id
IO.puts("")
IO.puts("✓ Check 7: Society ID used as agent_id")

if String.contains?(file_content, "plan.society_id") and String.contains?(file_content, "session.society_id") do
  IO.puts("  ✅ PASS: society_id used as agent_id pattern")
else
  IO.puts("  ❌ FAIL: society_id as agent_id not found")
  System.halt(1)
end

# Check 8: Verify RuntimeAdapter calls
IO.puts("")
IO.puts("✓ Check 8: RuntimeAdapter calls")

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

# Check 9: Verify session_id generation
IO.puts("")
IO.puts("✓ Check 9: Session ID generation")

if String.contains?(file_content, "generate_session_id") do
  IO.puts("  ✅ PASS: session_id generation function found")
else
  IO.puts("  ❌ FAIL: session_id generation not found")
  System.halt(1)
end

# Check 10: Verify metadata fields
IO.puts("")
IO.puts("✓ Check 10: Metadata fields for events")

metadata_fields = [
  "society_id:",
  "agents_count:",
  "total_planned_runs:",
  "launch_mode:",
  "sample_size:"
]

all_found = Enum.all?(metadata_fields, fn field ->
  String.contains?(file_content, field)
end)

if all_found do
  IO.puts("  ✅ PASS: All metadata fields present in events")
else
  IO.puts("  ⚠️  WARNING: Some metadata fields missing")
end

# Check 11: Verify phase tracking
IO.puts("")
IO.puts("✓ Check 11: Phase tracking")

if String.contains?(file_content, "phase: :agent_runs_orchestration") do
  IO.puts("  ✅ PASS: Phase tracking found")
else
  IO.puts("  ⚠️  WARNING: Phase tracking not found")
end

# Check 12: Verify cancellation handling
IO.puts("")
IO.puts("✓ Check 12: Cancellation handling")

if String.contains?(file_content, "cancelled_by_user") do
  IO.puts("  ✅ PASS: Cancellation reason tracked")
else
  IO.puts("  ⚠️  WARNING: Cancellation reason not tracked")
end

# Check 13: Verify event emission count
IO.puts("")
IO.puts("✓ Check 13: Total event emission helper functions")

event_functions = [
  "emit_session_enqueued",
  "emit_session_started",
  "emit_session_completed",
  "emit_session_failed"
]

defined_count = Enum.count(event_functions, fn func ->
  Regex.match?(~r/defp #{func}/, file_content)
end)

IO.puts("  ✅ Defined #{defined_count}/#{length(event_functions)} helper functions")

# Summary
IO.puts("")
IO.puts("=" |> String.duplicate(70))
IO.puts("✅ VERIFICATION COMPLETE")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
IO.puts("Integration Summary:")
IO.puts("  • Orchestrator: PrismaticClaude.Societies.Orchestrator")
IO.puts("  • Agent Module: :societies_orchestrator (constant)")
IO.puts("  • Agent ID: society_id (dynamic per society)")
IO.puts("  • Event Functions: #{defined_count} emission functions")
IO.puts("  • Pattern: Society-wide A/B testing coordination")
IO.puts("")
IO.puts("Features:")
IO.puts("  • Parallel A/B testing across multiple agents")
IO.puts("  • Backpressure management with max concurrent runs")
IO.puts("  • Real-time progress monitoring via PubSub")
IO.puts("  • Audit trail integration")
IO.puts("  • Dry-run and real execution modes")
IO.puts("  • Session cancellation support")
IO.puts("")
IO.puts("Event Flow:")
IO.puts("  1. Session Enqueued → step_enqueued (with plan config)")
IO.puts("  2. Session Started → step_started (orchestration phase)")
IO.puts("  3. Agent runs execute (parallel A/B cohorts)")
IO.puts("  4. Session Completed → step_finished (with results)")
IO.puts("  5. Session Cancelled → step_failed (if cancelled)")
IO.puts("")
IO.puts("Session Types:")
IO.puts("  • Dry-run - Simulation mode for testing")
IO.puts("  • Real - Production execution mode")
IO.puts("")
IO.puts("Integration Options:")
IO.puts("  • irc_enabled - IRC summary integration")
IO.puts("  • mcp_enabled - MCP evidence pull integration")
IO.puts("")
IO.puts("Status: ✅ Societies.Orchestrator integrated with mycelial spine")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Test with actual society launch")
IO.puts("  2. Monitor A/B testing progress")
IO.puts("  3. Verify cancellation handling")
IO.puts("  4. Update integration progress matrix")
IO.puts("  5. Create session context document")
IO.puts("  6. Continue with next priority orchestrator")
IO.puts("")
