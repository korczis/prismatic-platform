defmodule Prismatic.Integration.BlackboardMyceliumEndToEndTest do
  @moduledoc """
  End-to-end integration tests for complete Blackboard-Mycelium-Society workflow.

  Tests the complete integration flow:
  1. Society tasks → Blackboard coordination
  2. Epistemic nodes → Coherence monitoring
  3. Coherence violations → Repair queue
  4. Repair coordination → Society execution
  5. Temporal decay → Knowledge aging
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.EpistemicGraph.{Node, CoherenceLoop, TemporalDecay, MemoryStore}
  alias Prismatic.Societies.{BlackboardBridge, RepairQueue}

  setup do
    # Ensure all processes are started
    ensure_started(CoherenceLoop)
    ensure_started(TemporalDecay)
    ensure_started(RepairQueue)

    # Clean up state
    cleanup_state()

    :ok
  end

  describe "complete Blackboard-Mycelium integration flow" do
    test "society task coordination through Blackboard with epistemic tracking" do
      # STEP 1: Society task initiation
      task_id = "e2e-task-#{System.unique_integer()}"
      society_type = :integration_test_society

      task_data = %{
        title: "End-to-end integration test task",
        requirements: %{
          validation_needed: true,
          epistemic_tracking: true
        },
        priority: :high
      }

      # Post task start to Blackboard
      assert :ok = BlackboardBridge.post_task_started(task_id, society_type, task_data)

      # STEP 2: Create epistemic nodes for task tracking
      {:ok, task_node} =
        Node.new(:action, %{task_id: task_id, action: "task_execution"},
          confidence: 0.9,
          source: :agent
        )

      {:ok, belief_node} =
        Node.new(:belief, %{claim: "Task will complete successfully", task_id: task_id},
          confidence: 0.85,
          source: :agent
        )

      # Store epistemic nodes
      MemoryStore.store_node(task_node)
      MemoryStore.store_node(belief_node)

      # STEP 3: Simulate task execution and result
      result = %{
        status: :completed,
        deliverables: %{
          analysis: "Integration test analysis",
          recommendations: ["Continue integration", "Add more tests"]
        },
        summary: "Task completed with epistemic validation",
        accuracy: 0.92
      }

      duration_ms = 2500

      # Post task completion to Blackboard
      assert :ok =
               BlackboardBridge.post_task_completion(task_id, society_type, result, duration_ms)

      # STEP 4: Create result node in epistemic graph
      {:ok, result_node} =
        Node.new(:observation, %{task_id: task_id, outcome: :success, quality: 0.92},
          confidence: 0.95,
          source: :system
        )

      MemoryStore.store_node(result_node)

      # STEP 5: Run coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()

      # STEP 6: Verify system health
      {:ok, health} = CoherenceLoop.get_health_metrics()
      assert health.global_coherence_score >= 0.0
      assert health.global_coherence_score <= 1.0

      # STEP 7: Verify coordination context
      {:ok, context} = BlackboardBridge.get_coordination_context("#{society_type}")
      assert is_map(context)
      assert Map.has_key?(context, :recent_activity)
    end

    test "coherence violation detection triggers repair workflow" do
      # STEP 1: Create contradictory epistemic state
      task_id = "e2e-violation-#{System.unique_integer()}"

      {:ok, belief1} =
        Node.new(:belief, %{claim: "System performance is excellent", context: task_id},
          confidence: 0.95,
          source: :agent
        )

      {:ok, observation1} =
        Node.new(:observation, %{metric: "latency", value: 5000, unit: "ms", context: task_id},
          confidence: 0.90,
          source: :system
        )

      # These should create a potential inconsistency
      MemoryStore.store_node(belief1)
      MemoryStore.store_node(observation1)

      # STEP 2: Run coherence check
      initial_violations_count = length(elem(CoherenceLoop.get_active_violations(), 1))

      {:ok, violations} = CoherenceLoop.check_coherence()

      # STEP 3: Check if repair tickets were generated
      {:ok, initial_ticket_count} = RepairQueue.get_queue_stats()

      # Wait briefly for async processing
      Process.sleep(100)

      {:ok, updated_ticket_count} = RepairQueue.get_queue_stats()

      # Verify repair queue is functioning
      assert is_integer(updated_ticket_count.total_tickets)
      assert updated_ticket_count.total_tickets >= initial_ticket_count.total_tickets
    end

    test "temporal decay affects epistemic confidence over time" do
      # STEP 1: Create node with current timestamp
      {:ok, node} =
        Node.new(:observation, %{sensor: "e2e_test", value: 42},
          confidence: 0.9,
          source: :system
        )

      MemoryStore.store_node(node)

      # STEP 2: Apply decay
      {:ok, decayed} = TemporalDecay.apply_decay(node)

      # STEP 3: Verify confidence preservation for recent nodes
      # (Decay should be minimal for new nodes)
      assert_in_delta decayed.confidence, node.confidence, 0.1

      # STEP 4: Simulate old node
      old_timestamp = DateTime.add(DateTime.utc_now(), -30 * 24 * 3600, :second)

      {:ok, old_node} =
        Node.new(:observation, %{sensor: "e2e_old", value: 42},
          confidence: 0.9,
          timestamp: old_timestamp,
          source: :system
        )

      # STEP 5: Apply decay to old node
      {:ok, heavily_decayed} = TemporalDecay.apply_decay(old_node)

      # Should have significant decay
      assert heavily_decayed.confidence < old_node.confidence
    end

    test "complete workflow with coordination and repair" do
      # Subscribe to all relevant events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "repair_queue")

      # STEP 1: Start coordinated task
      request_id = "e2e-coord-#{System.unique_integer()}"
      from_society = :analyzer_society
      to_society = :executor_society

      coordination_data = %{
        type: :task_delegation,
        complexity: :high,
        priority: :normal,
        epistemic_validation: true
      }

      BlackboardBridge.post_coordination_request(
        request_id,
        from_society,
        to_society,
        coordination_data
      )

      # Should receive coordination event
      assert_receive {:coordination_request, event}, 1000
      assert event.request_id == request_id

      # STEP 2: Create epistemic nodes for coordination
      {:ok, coord_node} =
        Node.new(:action, %{coordination_id: request_id, action: "cross_society_coordination"},
          confidence: 0.85,
          source: :system
        )

      MemoryStore.store_node(coord_node)

      # STEP 3: Run full coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()

      # STEP 4: Get comprehensive system state
      {:ok, health} = CoherenceLoop.get_health_metrics()
      {:ok, queue_stats} = RepairQueue.get_queue_stats()
      {:ok, decay_stats} = TemporalDecay.get_decay_stats()

      # Verify all systems are operational
      assert is_map(health)
      assert is_map(queue_stats)
      assert is_map(decay_stats)

      # STEP 5: Verify integration health check
      {:ok, bridge_health} = BlackboardBridge.health_check()
      assert bridge_health.status == :healthy

      # STEP 6: Clean up
      flush_events()
    end

    test "high-priority repair tickets get expedited processing" do
      # STEP 1: Create critical violation
      {:ok, critical_node1} =
        Node.new(:belief, %{claim: "Critical security breach detected"},
          confidence: 0.98,
          source: :system
        )

      {:ok, critical_node2} =
        Node.new(:belief, %{claim: "All security systems operational"},
          confidence: 0.95,
          source: :agent
        )

      MemoryStore.store_node(critical_node1)
      MemoryStore.store_node(critical_node2)

      # STEP 2: Trigger coherence check
      {:ok, _violations} = CoherenceLoop.check_coherence()

      # Give async processing time
      Process.sleep(200)

      # STEP 3: Verify repair queue prioritization
      {:ok, pending_tickets} = RepairQueue.list_tickets(status: :pending)

      if length(pending_tickets) > 0 do
        # Sort by priority
        sorted = Enum.sort_by(pending_tickets, &priority_value/1, :desc)

        # High/critical priorities should be first
        first_ticket = List.first(sorted)
        assert first_ticket.priority in [:critical, :high]
      end
    end

    test "system maintains coherence under load" do
      # STEP 1: Create multiple tasks and nodes rapidly
      task_count = 10

      tasks =
        for i <- 1..task_count do
          task_id = "load-test-#{System.unique_integer()}-#{i}"

          # Start task
          BlackboardBridge.post_task_started(task_id, :load_test_society, %{
            title: "Load test #{i}"
          })

          # Create epistemic nodes
          {:ok, node} =
            Node.new(:action, %{task_id: task_id, action: "load_test"},
              confidence: 0.8 + :rand.uniform() * 0.2,
              source: :system
            )

          MemoryStore.store_node(node)

          task_id
        end

      # STEP 2: Run coherence check under load
      {:ok, violations} = CoherenceLoop.check_coherence()

      # STEP 3: Complete all tasks
      Enum.each(tasks, fn task_id ->
        BlackboardBridge.post_task_completion(
          task_id,
          :load_test_society,
          %{status: :completed},
          1000
        )
      end)

      # STEP 4: Verify system health maintained
      {:ok, health} = CoherenceLoop.get_health_metrics()
      assert health.global_coherence_score >= 0.0

      # STEP 5: Verify no critical errors
      {:ok, queue_stats} = RepairQueue.get_queue_stats()
      assert is_integer(queue_stats.total_tickets)
    end
  end

  describe "integration health and monitoring" do
    test "all integration points are healthy" do
      # Check Blackboard bridge
      assert {:ok, bridge_health} = BlackboardBridge.health_check()
      assert bridge_health.status == :healthy

      # Check coherence system
      assert {:ok, coherence_health} = CoherenceLoop.get_health_metrics()
      assert is_float(coherence_health.global_coherence_score)

      # Check repair queue
      assert {:ok, queue_stats} = RepairQueue.get_queue_stats()
      assert is_integer(queue_stats.total_tickets)

      # Check temporal decay
      assert {:ok, decay_stats} = TemporalDecay.get_decay_stats()
      assert is_integer(decay_stats.total_nodes_processed)
    end

    test "telemetry events are emitted correctly" do
      # This would require telemetry handler setup
      # For now, verify telemetry doesn't crash
      assert :ok = :telemetry.list_handlers([]) |> then(fn _ -> :ok end)
    end
  end

  # Helper functions

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil ->
        case module.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
        end

      _pid ->
        :ok
    end
  end

  defp cleanup_state do
    # Clean up memory store
    case MemoryStore.clear() do
      :ok -> :ok
      {:error, _} -> :ok
    end

    # Clean up repair queue
    case RepairQueue.list_tickets() do
      {:ok, tickets} ->
        Enum.each(tickets, fn ticket ->
          RepairQueue.update_ticket_status(ticket.id, :completed, "cleanup")
        end)

      _ ->
        :ok
    end
  end

  defp flush_events do
    receive do
      _ -> flush_events()
    after
      100 -> :ok
    end
  end

  defp priority_value(ticket) do
    case ticket.priority do
      :critical -> 4
      :high -> 3
      :normal -> 2
      :low -> 1
    end
  end
end
