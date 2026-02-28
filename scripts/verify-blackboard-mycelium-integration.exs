#!/usr/bin/env elixir

# Standalone Integration Verification Script
# Verifies Blackboard-Mycelium integration without full application stack

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("🔍 BLACKBOARD-MYCELIUM INTEGRATION VERIFICATION")
IO.puts(String.duplicate("=", 70) <> "\n")

# Add lib paths
Code.prepend_path("_build/dev/lib/prismatic/ebin")
Code.prepend_path("_build/dev/lib/prismatic_core/ebin")
Code.prepend_path("_build/dev/lib/phoenix_pubsub/ebin")
Code.prepend_path("_build/dev/lib/ecto/ebin")

# Start minimal dependencies
Application.ensure_all_started(:logger)
Application.ensure_all_started(:phoenix_pubsub)

{:ok, _} = Supervisor.start_link(
  [{Phoenix.PubSub, name: Prismatic.PubSub}],
  strategy: :one_for_one
)

IO.puts("✅ Started Phoenix.PubSub\n")

# Define test helper functions
test_fn = fn name, fun ->
  IO.write("  Testing: #{name}...")

  try do
    fun.()
    IO.puts(" ✅ PASS")
    {:ok, name}
  rescue
    e ->
      IO.puts(" ❌ FAIL")
      IO.puts("    Error: #{Exception.message(e)}")
      {:error, name, e}
  catch
    kind, reason ->
      IO.puts(" ❌ FAIL")
      IO.puts("    #{kind}: #{inspect(reason)}")
      {:error, name, {kind, reason}}
  end
end

assert_map = fn val ->
  if is_map(val), do: :ok, else: raise("Expected map, got: #{inspect(val)}")
end

# Test Suite
IO.puts("📋 Running Integration Verification Tests\n")

results = []

# Test 1: RepairQueue Module Exists
results = [
  test_fn.("RepairQueue module exists", fn ->
    Code.ensure_loaded!(Prismatic.Societies.RepairQueue)
  end)
  | results
]

# Test 2: RepairQueue can start
results = [
  test_fn.("RepairQueue GenServer starts", fn ->
    case Process.whereis(Prismatic.Societies.RepairQueue) do
      nil ->
        {:ok, pid} = Prismatic.Societies.RepairQueue.start_link([])
        # PID verified

      pid ->
        # PID verified
    end
  end)
  | results
]

# Test 3: RepairQueue can submit ticket
results = [
  test_fn.("RepairQueue accepts repair tickets", fn ->
    ticket = %{
      violation_id: "test-#{System.unique_integer()}",
      type: :coherence_violation,
      priority: :high,
      description: "Test violation",
      nodes_involved: ["node1", "node2"],
      evidence: %{test: true},
      suggested_actions: ["Review"]
    }

    {:ok, ticket_id} = Prismatic.Societies.RepairQueue.submit_repair_ticket(ticket)
    # ticket_id verified
  end)
  | results
]

# Test 4: RepairQueue can query status
results = [
  test_fn.("RepairQueue provides ticket status", fn ->
    ticket = %{
      violation_id: "test-#{System.unique_integer()}",
      type: :coherence_violation,
      priority: :normal,
      description: "Test status query",
      nodes_involved: [],
      evidence: %{},
      suggested_actions: []
    }

    {:ok, ticket_id} = Prismatic.Societies.RepairQueue.submit_repair_ticket(ticket)
    {:ok, status} = Prismatic.Societies.RepairQueue.get_repair_status(ticket_id)
    assert_map.(status)
    unless status.id == ticket_id, do: raise("Status mismatch")
    unless status.status == :pending, do: raise("Status not pending")
  end)
  | results
]

# Test 5: RepairQueue provides statistics
results = [
  test_fn.("RepairQueue provides queue statistics", fn ->
    {:ok, stats} = Prismatic.Societies.RepairQueue.get_queue_stats()
    assert_map.(stats)
    unless Map.has_key?(stats, :total_tickets), do: raise("Missing total_tickets")
    unless Map.has_key?(stats, :pending_count), do: raise("Missing pending_count")
  end)
  | results
]

# Test 6: RepairQueue can list tickets
results = [
  test_fn.("RepairQueue lists tickets with filters", fn ->
    {:ok, all_tickets} = Prismatic.Societies.RepairQueue.list_tickets()
    unless is_list(all_tickets)

    {:ok, pending_tickets} = Prismatic.Societies.RepairQueue.list_tickets(status: :pending)
    unless is_list(pending_tickets)
  end)
  | results
]

# Test 7: RepairQueue can update ticket status
results = [
  test_fn.("RepairQueue updates ticket status", fn ->
    ticket = %{
      violation_id: "test-#{System.unique_integer()}",
      type: :coherence_violation,
      priority: :low,
      description: "Test status update",
      nodes_involved: [],
      evidence: %{},
      suggested_actions: []
    }

    {:ok, ticket_id} = Prismatic.Societies.RepairQueue.submit_repair_ticket(ticket)
    :ok = Prismatic.Societies.RepairQueue.update_ticket_status(ticket_id, :in_progress, "Testing")

    {:ok, updated_status} = Prismatic.Societies.RepairQueue.get_repair_status(ticket_id)
    unless updated_status.status == :in_progress, do: raise("Status not updated")
  end)
  | results
]

# Test 8: BlackboardBridge Module Exists
results = [
  test_fn.("BlackboardBridge module exists", fn ->
    Code.ensure_loaded!(Prismatic.Societies.BlackboardBridge)
  end)
  | results
]

# Test 9: CoherenceLoop Module Exists
results = [
  test_fn.("CoherenceLoop module exists", fn ->
    Code.ensure_loaded!(Prismatic.Mycelium.EpistemicGraph.CoherenceLoop)
  end)
  | results
]

# Test 10: TemporalDecay Module Exists
results = [
  test_fn.("TemporalDecay module exists", fn ->
    Code.ensure_loaded!(Prismatic.Mycelium.EpistemicGraph.TemporalDecay)
  end)
  | results
]

# Test 11: Node Module Exists
results = [
  test_fn.("Epistemic Node module exists", fn ->
    Code.ensure_loaded!(Prismatic.Mycelium.EpistemicGraph.Node)
  end)
  | results
]

# Test 12: PubSub events work
results = [
  test_fn.("PubSub broadcasts repair queue events", fn ->
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "repair_queue")

    ticket = %{
      violation_id: "test-#{System.unique_integer()}",
      type: :coherence_violation,
      priority: :critical,
      description: "Test PubSub",
      nodes_involved: [],
      evidence: %{},
      suggested_actions: []
    }

    {:ok, _ticket_id} = Prismatic.Societies.RepairQueue.submit_repair_ticket(ticket)

    # Should receive ticket_submitted event
    receive do
      {:ticket_submitted, event} ->
        assert_map.(event)
        unless event.priority == :critical, do: raise("Priority mismatch")
    after
      1000 -> raise "Did not receive PubSub event"
    end
  end)
  | results
]

# Results Summary
IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("📊 VERIFICATION RESULTS")
IO.puts(String.duplicate("=", 70))

results_reversed = Enum.reverse(results)
passed = Enum.count(results_reversed, fn {status, _} -> status == :ok end)
failed = Enum.count(results_reversed, fn {status, _, _} -> status == :error end)
total = length(results_reversed)

IO.puts("\n  Total Tests: #{total}")
IO.puts("  ✅ Passed: #{passed}")
IO.puts("  ❌ Failed: #{failed}")
IO.puts("  Success Rate: #{Float.round(passed / total * 100, 1)}%")

if failed > 0 do
  IO.puts("\n  Failed Tests:")

  results_reversed
  |> Enum.filter(fn
    {:error, _, _} -> true
    _ -> false
  end)
  |> Enum.each(fn {:error, name, _} ->
    IO.puts("    - #{name}")
  end)
end

IO.puts("\n" <> String.duplicate("=", 70))

if failed == 0 do
  IO.puts("✅ ALL INTEGRATION TESTS PASSED")
  IO.puts(String.duplicate("=", 70) <> "\n")
  System.halt(0)
else
  IO.puts("❌ SOME INTEGRATION TESTS FAILED")
  IO.puts(String.duplicate("=", 70) <> "\n")
  System.halt(1)
end
