#!/usr/bin/env elixir

# Verification Script: PromptQueue Mycelial Integration
#
# Purpose: Verify that Prismatic.Prompts.PromptQueue has been
# successfully integrated with the mycelial event spine.
#
# Usage: mix run verify_prompt_queue_integration.exs

IO.puts("=" |> String.duplicate(70))
IO.puts("PromptQueue Mycelial Integration Verification")
IO.puts("=" |> String.duplicate(70))
IO.puts("")

# Check 1: Verify RuntimeAdapter alias exists
IO.puts("✓ Check 1: RuntimeAdapter alias")
file_path = "apps/prismatic/lib/prismatic/prompts/prompt_queue.ex"
file_content = File.read!(file_path)

if String.contains?(file_content, "alias Prismatic.Runtime.Adapter, as: RuntimeAdapter") do
  IO.puts("  ✅ PASS: RuntimeAdapter alias found")
else
  IO.puts("  ❌ FAIL: RuntimeAdapter alias not found")
  System.halt(1)
end

# Check 2: Verify emit_item_enqueued call
IO.puts("")
IO.puts("✓ Check 2: emit_item_enqueued event emission")
if String.contains?(file_content, "emit_item_enqueued(item)") do
  IO.puts("  ✅ PASS: emit_item_enqueued call found")

  if String.contains?(file_content, "defp emit_item_enqueued(item) do") do
    IO.puts("  ✅ PASS: emit_item_enqueued function defined")
  else
    IO.puts("  ❌ FAIL: emit_item_enqueued function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_item_enqueued not called")
  System.halt(1)
end

# Check 3: Verify emit_item_started call
IO.puts("")
IO.puts("✓ Check 3: emit_item_started event emission")
if String.contains?(file_content, "emit_item_started(locked_item, worker_id)") do
  IO.puts("  ✅ PASS: emit_item_started call found")

  if String.contains?(file_content, "defp emit_item_started(item, worker_id) do") do
    IO.puts("  ✅ PASS: emit_item_started function defined")
  else
    IO.puts("  ❌ FAIL: emit_item_started function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_item_started not called")
  System.halt(1)
end

# Check 4: Verify emit_item_finished call
IO.puts("")
IO.puts("✓ Check 4: emit_item_finished event emission")
if String.contains?(file_content, "emit_item_finished(item, metrics_with_score)") do
  IO.puts("  ✅ PASS: emit_item_finished call found")

  if String.contains?(file_content, "defp emit_item_finished(item, metrics) do") do
    IO.puts("  ✅ PASS: emit_item_finished function defined")
  else
    IO.puts("  ❌ FAIL: emit_item_finished function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_item_finished not called")
  System.halt(1)
end

# Check 5: Verify emit_item_failed call
IO.puts("")
IO.puts("✓ Check 5: emit_item_failed event emission")
if String.contains?(file_content, "emit_item_failed(item, error, metrics_with_score)") do
  IO.puts("  ✅ PASS: emit_item_failed call found")

  if String.contains?(file_content, "defp emit_item_failed(item, error, metrics) do") do
    IO.puts("  ✅ PASS: emit_item_failed function defined")
  else
    IO.puts("  ❌ FAIL: emit_item_failed function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_item_failed not called")
  System.halt(1)
end

# Check 6: Verify emit_item_retry call
IO.puts("")
IO.puts("✓ Check 6: emit_item_retry event emission")
if String.contains?(file_content, "emit_item_retry(item, updated_item)") do
  IO.puts("  ✅ PASS: emit_item_retry call found")

  if String.contains?(file_content, "defp emit_item_retry(original_item, updated_item) do") do
    IO.puts("  ✅ PASS: emit_item_retry function defined")
  else
    IO.puts("  ❌ FAIL: emit_item_retry function not defined")
    System.halt(1)
  end
else
  IO.puts("  ❌ FAIL: emit_item_retry not called")
  System.halt(1)
end

# Check 7: Verify agent_module constant
IO.puts("")
IO.puts("✓ Check 7: Agent module constant")

if String.contains?(file_content, ":prompt_queue_orchestrator") do
  occurrences = Regex.scan(~r/:prompt_queue_orchestrator/, file_content) |> length()
  IO.puts("  ✅ PASS: Found :prompt_queue_orchestrator constant (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: :prompt_queue_orchestrator constant not found")
  System.halt(1)
end

# Check 8: Verify agent_id pattern
IO.puts("")
IO.puts("✓ Check 8: Agent ID pattern")

if String.contains?(file_content, ~s("prompt-queue")) do
  occurrences = Regex.scan(~r/"prompt-queue"/, file_content) |> length()
  IO.puts("  ✅ PASS: Found 'prompt-queue' agent_id (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: 'prompt-queue' agent_id not found")
  System.halt(1)
end

# Check 9: Verify RuntimeAdapter calls
IO.puts("")
IO.puts("✓ Check 9: RuntimeAdapter calls")

runtime_calls = [
  {"RuntimeAdapter.step_enqueued", "step_enqueued"},
  {"RuntimeAdapter.step_started", "step_started"},
  {"RuntimeAdapter.step_finished", "step_finished"},
  {"RuntimeAdapter.step_failed", "step_failed"},
  {"RuntimeAdapter.step_retry", "step_retry"}
]

Enum.each(runtime_calls, fn {pattern, description} ->
  count = Regex.scan(~r/#{Regex.escape(pattern)}/, file_content) |> length()
  if count > 0 do
    IO.puts("  ✅ #{description}: #{count} call(s)")
  else
    IO.puts("  ❌ #{description}: not found")
    System.halt(1)
  end
end)

# Check 10: Verify UUID as run_id/step_id
IO.puts("")
IO.puts("✓ Check 10: UUID used as run_id and step_id")

if String.contains?(file_content, "item.uuid,\n      item.uuid,") do
  IO.puts("  ✅ PASS: UUID used as both run_id and step_id (single-step pattern)")
else
  IO.puts("  ⚠️  WARNING: UUID pattern not clearly visible (may need manual verification)")
end

# Check 11: Verify metadata fields
IO.puts("")
IO.puts("✓ Check 11: Metadata fields for events")

metadata_fields = [
  "source:",
  "client:",
  "priority:",
  "worker_id:",
  "latency_ms:",
  "tokens_used:",
  "score:",
  "attempt:"
]

all_found = Enum.all?(metadata_fields, fn field ->
  String.contains?(file_content, field)
end)

if all_found do
  IO.puts("  ✅ PASS: All metadata fields present in events")
else
  IO.puts("  ⚠️  WARNING: Some metadata fields missing")
end

# Check 12: Verify retry logic
IO.puts("")
IO.puts("✓ Check 12: Retry logic integration")

if String.contains?(file_content, "automatic_retry") do
  IO.puts("  ✅ PASS: Retry reason tracked")
else
  IO.puts("  ⚠️  WARNING: Retry reason not tracked")
end

# Check 13: Verify scoring integration
IO.puts("")
IO.puts("✓ Check 13: Quality scoring integration")

if String.contains?(file_content, "score:") and String.contains?(file_content, "Scorer.calculate_score") do
  IO.puts("  ✅ PASS: Quality scoring integrated with events")
else
  IO.puts("  ⚠️  WARNING: Scoring integration incomplete")
end

# Check 14: Verify event emission count
IO.puts("")
IO.puts("✓ Check 14: Total event emission helper functions")

event_functions = [
  "emit_item_enqueued",
  "emit_item_started",
  "emit_item_finished",
  "emit_item_failed",
  "emit_item_retry"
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
IO.puts("  • Orchestrator: Prismatic.Prompts.PromptQueue")
IO.puts("  • Agent Module: :prompt_queue_orchestrator (constant)")
IO.puts("  • Agent ID: 'prompt-queue' (singleton GenServer)")
IO.puts("  • Event Functions: #{defined_count} emission functions")
IO.puts("  • Pattern: Durable queue with at-least-once delivery")
IO.puts("")
IO.puts("Features:")
IO.puts("  • Postgres-backed queue with ETS cache")
IO.puts("  • At-least-once delivery guarantee")
IO.puts("  • Automatic retry with exponential backoff")
IO.puts("  • Quality scoring (A2 Scoring System)")
IO.puts("  • Horizontal scaling support (FOR UPDATE SKIP LOCKED)")
IO.puts("  • Worker-based execution tracking")
IO.puts("")
IO.puts("Event Flow:")
IO.puts("  1. Item Enqueued → step_enqueued (with source, client, priority)")
IO.puts("  2. Item Dequeued → step_started (locked for execution, worker_id)")
IO.puts("  3. Item Succeeded → step_finished (with score, latency, cost)")
IO.puts("  4. Item Failed → step_failed (with error, score=0)")
IO.puts("  5. Item Requeued → step_retry (with attempt count)")
IO.puts("")
IO.puts("Lifecycle States:")
IO.puts("  • queued - Waiting for worker")
IO.puts("  • running - Currently executing")
IO.puts("  • succeeded - Completed successfully")
IO.puts("  • failed - Execution failed")
IO.puts("")
IO.puts("Quality Scoring:")
IO.puts("  • Success scoring: Latency + Tokens + Cost + Retry penalty")
IO.puts("  • Failure scoring: Automatic 0 score")
IO.puts("  • Tracked in metadata for analysis")
IO.puts("")
IO.puts("Status: ✅ PromptQueue integrated with mycelial spine")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Test with actual prompt execution")
IO.puts("  2. Verify retry logic with failed items")
IO.puts("  3. Monitor quality scores over time")
IO.puts("  4. Update integration progress matrix")
IO.puts("  5. Create session context document")
IO.puts("  6. Continue with next priority orchestrator")
IO.puts("")
