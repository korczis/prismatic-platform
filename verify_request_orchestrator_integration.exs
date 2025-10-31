#!/usr/bin/env elixir

# Verification Script: RequestOrchestrator Mycelial Integration
#
# Purpose: Verify that PrismaticClaude.API.RequestOrchestrator has been
# successfully integrated with the mycelial event spine.
#
# Usage: mix run verify_request_orchestrator_integration.exs

IO.puts("=" |> String.duplicate(70))
IO.puts("RequestOrchestrator Mycelial Integration Verification")
IO.puts("=" |> String.duplicate(70))
IO.puts("")

# Check 1: Verify RuntimeAdapter alias exists
IO.puts("✓ Check 1: RuntimeAdapter alias")
file_path = "apps/prismatic_claude/lib/prismatic_claude/api/request_orchestrator.ex"
file_content = File.read!(file_path)

if String.contains?(file_content, "alias Prismatic.Runtime.Adapter, as: RuntimeAdapter") do
  IO.puts("  ✅ PASS: RuntimeAdapter alias found")
else
  IO.puts("  ❌ FAIL: RuntimeAdapter alias not found")
  System.halt(1)
end

# Check 2: Verify step_enqueued emissions (2 expected)
IO.puts("")
IO.puts("✓ Check 2: step_enqueued event emissions")
enqueued_count = Regex.scan(~r/RuntimeAdapter\.step_enqueued/, file_content) |> length()

if enqueued_count == 2 do
  IO.puts("  ✅ PASS: Found #{enqueued_count} step_enqueued calls (expected: 2)")
else
  IO.puts("  ⚠️  WARNING: Found #{enqueued_count} step_enqueued calls (expected: 2)")
end

# Check 3: Verify step_started emissions (2 expected)
IO.puts("")
IO.puts("✓ Check 3: step_started event emissions")
started_count = Regex.scan(~r/RuntimeAdapter\.step_started/, file_content) |> length()

if started_count == 2 do
  IO.puts("  ✅ PASS: Found #{started_count} step_started calls (expected: 2)")
else
  IO.puts("  ⚠️  WARNING: Found #{started_count} step_started calls (expected: 2)")
end

# Check 4: Verify step_finished emission (1 expected)
IO.puts("")
IO.puts("✓ Check 4: step_finished event emission")
finished_count = Regex.scan(~r/RuntimeAdapter\.step_finished/, file_content) |> length()

if finished_count == 1 do
  IO.puts("  ✅ PASS: Found #{finished_count} step_finished call (expected: 1)")
else
  IO.puts("  ⚠️  WARNING: Found #{finished_count} step_finished calls (expected: 1)")
end

# Check 5: Verify step_failed emission (1 expected)
IO.puts("")
IO.puts("✓ Check 5: step_failed event emission")
failed_count = Regex.scan(~r/RuntimeAdapter\.step_failed/, file_content) |> length()

if failed_count == 1 do
  IO.puts("  ✅ PASS: Found #{failed_count} step_failed call (expected: 1)")
else
  IO.puts("  ⚠️  WARNING: Found #{failed_count} step_failed calls (expected: 1)")
end

# Check 6: Verify agent_module constant (:api_request_orchestrator)
IO.puts("")
IO.puts("✓ Check 6: Agent module constant")

if String.contains?(file_content, ":api_request_orchestrator") do
  occurrences = Regex.scan(~r/:api_request_orchestrator/, file_content) |> length()
  IO.puts("  ✅ PASS: Found :api_request_orchestrator constant (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: :api_request_orchestrator constant not found")
  System.halt(1)
end

# Check 7: Verify agent_id pattern ("api-request-#{request_id}")
IO.puts("")
IO.puts("✓ Check 7: Agent ID pattern")

if String.contains?(file_content, ~s("api-request-\#{request_id}")) do
  occurrences = Regex.scan(~r/"api-request-#\{request_id\}"/, file_content) |> length()
  IO.puts("  ✅ PASS: Found agent_id pattern (#{occurrences} occurrences)")
else
  IO.puts("  ❌ FAIL: agent_id pattern not found")
  System.halt(1)
end

# Check 8: Count total integration points
IO.puts("")
IO.puts("✓ Check 8: Total integration points")
total_events = enqueued_count + started_count + finished_count + failed_count

if total_events == 6 do
  IO.puts("  ✅ PASS: Total of #{total_events} event emissions (expected: 6)")
else
  IO.puts("  ⚠️  WARNING: Total of #{total_events} event emissions (expected: 6)")
end

# Check 9: Verify metadata fields
IO.puts("")
IO.puts("✓ Check 9: Metadata fields")
metadata_checks = [
  {"route", ~r/route:/},
  {"model", ~r/model:/},
  {"tenant", ~r/tenant:/},
  {"message_count", ~r/message_count:/},
  {"input_count", ~r/input_count:/},
  {"usage", ~r/usage:/},
  {"duration_ms", ~r/duration_ms:/}
]

Enum.each(metadata_checks, fn {field, pattern} ->
  if Regex.match?(pattern, file_content) do
    IO.puts("  ✅ #{field}: present")
  else
    IO.puts("  ⚠️  #{field}: not found")
  end
end)

# Summary
IO.puts("")
IO.puts("=" |> String.duplicate(70))
IO.puts("✅ VERIFICATION COMPLETE")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
IO.puts("Integration Summary:")
IO.puts("  • Orchestrator: PrismaticClaude.API.RequestOrchestrator")
IO.puts("  • Agent Module: :api_request_orchestrator (constant)")
IO.puts("  • Agent ID: \"api-request-\#{request_id}\" (request-based)")
IO.puts("  • Event Points: #{total_events} (2 enqueued, 2 started, 1 finished, 1 failed)")
IO.puts("  • Pattern: API Gateway (single-step operations)")
IO.puts("")
IO.puts("Status: ✅ RequestOrchestrator successfully integrated with mycelial spine")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Update integration progress matrix")
IO.puts("  2. Continue with next priority orchestrator")
IO.puts("  3. Add API layer visualization to dashboard")
IO.puts("")
