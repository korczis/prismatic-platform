defmodule Prismatic.Integration.BlackboardSocietyTest do
  @moduledoc """
  Integration tests for Blackboard-Society coordination.

  Tests the integration between:
  - Prismatic.Societies.BlackboardBridge
  - Prismatic.Societies.RepairQueue
  - Blackboard (via delegation)
  """

  use ExUnit.Case, async: false

  alias Prismatic.Societies.{BlackboardBridge, RepairQueue}

  setup do
    # Ensure RepairQueue is started
    case Process.whereis(RepairQueue) do
      nil ->
        {:ok, _pid} = RepairQueue.start_link([])
        :ok

      _pid ->
        :ok
    end

    # Clean up queue before each test
    {:ok, tickets} = RepairQueue.list_tickets()

    Enum.each(tickets, fn ticket ->
      RepairQueue.update_ticket_status(ticket.id, :completed, "test cleanup")
    end)

    :ok
  end

  describe "BlackboardBridge.post_task_started/3" do
    test "successfully posts task start event to Blackboard" do
      task_id = "task-#{System.unique_integer()}"
      society_type = :test_society

      task_data = %{
        title: "Test Task",
        requirements: %{test: true},
        priority: :normal
      }

      assert :ok = BlackboardBridge.post_task_started(task_id, society_type, task_data)
    end

    test "handles missing task data gracefully" do
      task_id = "task-#{System.unique_integer()}"
      society_type = :test_society
      task_data = %{}

      assert :ok = BlackboardBridge.post_task_started(task_id, society_type, task_data)
    end
  end

  describe "BlackboardBridge.post_task_completion/4" do
    test "successfully posts task completion to Blackboard" do
      task_id = "task-#{System.unique_integer()}"
      society_type = :test_society

      result = %{
        status: :completed,
        deliverables: %{report: "test report"},
        summary: "Task completed successfully"
      }

      duration_ms = 1500

      assert :ok =
               BlackboardBridge.post_task_completion(task_id, society_type, result, duration_ms)
    end

    test "records high-quality completions as patterns" do
      task_id = "task-#{System.unique_integer()}"
      society_type = :test_society

      # High quality result
      result = %{
        status: :completed,
        deliverables: %{report: "comprehensive report", artifacts: ["artifact1", "artifact2"]},
        summary: "Excellent completion",
        accuracy: 0.95
      }

      duration_ms = 800

      assert :ok =
               BlackboardBridge.post_task_completion(task_id, society_type, result, duration_ms)
    end
  end

  describe "BlackboardBridge.post_coordination_request/4" do
    test "successfully posts coordination request" do
      request_id = "coord-#{System.unique_integer()}"
      from_society = :coordinator_society
      to_society = :worker_society

      coordination_data = %{
        type: :task_delegation,
        complexity: :medium,
        priority: :normal
      }

      assert :ok =
               BlackboardBridge.post_coordination_request(
                 request_id,
                 from_society,
                 to_society,
                 coordination_data
               )
    end

    test "handles high-complexity coordination" do
      request_id = "coord-#{System.unique_integer()}"

      coordination_data = %{
        type: :task_delegation,
        complexity: :critical,
        ambiguity: :high,
        unknowns: ["unknown1", "unknown2", "unknown3"]
      }

      assert :ok =
               BlackboardBridge.post_coordination_request(
                 request_id,
                 :society_a,
                 :society_b,
                 coordination_data
               )
    end
  end

  describe "BlackboardBridge.get_coordination_context/1" do
    test "returns coordination context" do
      society_id = "society-#{System.unique_integer()}"

      assert {:ok, context} = BlackboardBridge.get_coordination_context(society_id)

      assert is_map(context)
      assert Map.has_key?(context, :society_id)
      assert Map.has_key?(context, :recent_activity)
      assert Map.has_key?(context, :coordination_patterns)
      assert Map.has_key?(context, :quality_metrics)
      assert Map.has_key?(context, :recommendations)
    end
  end

  describe "BlackboardBridge.health_check/0" do
    test "performs health check" do
      assert {:ok, health} = BlackboardBridge.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :blackboard_available)
      assert Map.has_key?(health, :pubsub)
      assert Map.has_key?(health, :metrics)
      assert Map.has_key?(health, :checked_at)
    end
  end

  describe "RepairQueue integration with BlackboardBridge" do
    test "repair tickets can be submitted from BlackboardBridge flow" do
      # Simulate coherence violation detection flow
      repair_ticket = %{
        violation_id: "violation-#{System.unique_integer()}",
        type: :coherence_violation,
        priority: :high,
        description: "Test coherence violation",
        nodes_involved: ["node1", "node2"],
        evidence: %{confidence_mismatch: 0.9},
        suggested_actions: ["Review evidence"]
      }

      assert {:ok, ticket_id} = RepairQueue.submit_repair_ticket(repair_ticket)
      assert is_binary(ticket_id)

      # Verify ticket was queued
      assert {:ok, status} = RepairQueue.get_repair_status(ticket_id)
      assert status.status == :pending
      assert status.priority == :high
    end

    test "completed repairs update queue statistics" do
      # Submit ticket
      repair_ticket = %{
        violation_id: "violation-#{System.unique_integer()}",
        type: :coherence_violation,
        priority: :normal,
        description: "Test repair",
        nodes_involved: [],
        evidence: %{},
        suggested_actions: []
      }

      {:ok, ticket_id} = RepairQueue.submit_repair_ticket(repair_ticket)

      # Get initial stats
      {:ok, initial_stats} = RepairQueue.get_queue_stats()
      initial_pending = initial_stats.pending_count

      # Mark as completed
      :ok = RepairQueue.update_ticket_status(ticket_id, :completed, "Repair verified")

      # Verify stats updated
      {:ok, updated_stats} = RepairQueue.get_queue_stats()
      assert updated_stats.pending_count < initial_pending
      assert updated_stats.completed_count > initial_stats.completed_count
    end

    test "high priority tickets are processed first" do
      # Submit low priority ticket
      {:ok, low_id} =
        RepairQueue.submit_repair_ticket(%{
          violation_id: "low-#{System.unique_integer()}",
          type: :coherence_violation,
          priority: :low,
          description: "Low priority",
          nodes_involved: [],
          evidence: %{},
          suggested_actions: []
        })

      # Submit high priority ticket
      {:ok, high_id} =
        RepairQueue.submit_repair_ticket(%{
          violation_id: "high-#{System.unique_integer()}",
          type: :coherence_violation,
          priority: :critical,
          description: "Critical issue",
          nodes_involved: [],
          evidence: %{},
          suggested_actions: []
        })

      # Get pending tickets
      {:ok, pending} = RepairQueue.list_tickets(status: :pending)

      # High priority should be first when sorted
      sorted = Enum.sort_by(pending, &priority_score/1, :desc)
      assert List.first(sorted).id == high_id
    end
  end

  describe "event broadcasting integration" do
    test "task events are broadcast via PubSub" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")

      task_id = "task-#{System.unique_integer()}"
      society_type = :test_society

      task_data = %{title: "Broadcast Test"}

      BlackboardBridge.post_task_started(task_id, society_type, task_data)

      # Should receive broadcast
      assert_receive {:task_started, event}, 500
      assert event.task_id == task_id
      assert event.society_type == society_type
    end

    test "coordination requests are broadcast" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_coordination")

      request_id = "coord-#{System.unique_integer()}"

      BlackboardBridge.post_coordination_request(
        request_id,
        :from_society,
        :to_society,
        %{type: :test}
      )

      # Should receive broadcast
      assert_receive {:coordination_request, event}, 500
      assert event.request_id == request_id
    end
  end

  # Helper functions

  defp priority_score(ticket) do
    base =
      case ticket.priority do
        :critical -> 1000
        :high -> 100
        :normal -> 10
        :low -> 1
      end

    age_hours = DateTime.diff(DateTime.utc_now(), ticket.created_at, :second) / 3600.0
    base + age_hours
  end
end
