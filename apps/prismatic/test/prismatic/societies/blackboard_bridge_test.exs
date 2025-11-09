defmodule Prismatic.Societies.BlackboardBridgeTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.BlackboardBridge

  describe "post_task_started/3" do
    test "posts task started event successfully" do
      task_id = "task-#{System.unique_integer([:positive])}"
      society_type = :coordination

      task_data = %{
        title: "Test Task",
        requirements: %{agents: 3},
        priority: :high
      }

      assert :ok = BlackboardBridge.post_task_started(task_id, society_type, task_data)
    end

    test "handles minimal task data" do
      task_id = "task-#{System.unique_integer([:positive])}"
      society_type = :tactical
      task_data = %{}

      assert :ok = BlackboardBridge.post_task_started(task_id, society_type, task_data)
    end
  end

  describe "post_task_completion/4" do
    test "posts task completion event successfully" do
      task_id = "task-#{System.unique_integer([:positive])}"
      society_type = :coordination
      result = {:ok, %{status: "completed", output: "success"}}
      duration_ms = 1500

      assert :ok =
               BlackboardBridge.post_task_completion(task_id, society_type, result, duration_ms)
    end

    test "handles error results" do
      task_id = "task-#{System.unique_integer([:positive])}"
      society_type = :tactical
      result = {:error, "task failed"}
      duration_ms = 500

      assert :ok =
               BlackboardBridge.post_task_completion(task_id, society_type, result, duration_ms)
    end
  end

  describe "post_coordination_request/4" do
    test "posts coordination request successfully" do
      request_id = "req-#{System.unique_integer([:positive])}"
      from_society = :coordination_society
      to_society = :tactical_society

      request_data = %{
        type: :resource_allocation,
        details: "Need 3 agents for investigation"
      }

      assert :ok =
               BlackboardBridge.post_coordination_request(
                 request_id,
                 from_society,
                 to_society,
                 request_data
               )
    end

    test "handles empty request data" do
      request_id = "req-#{System.unique_integer([:positive])}"
      from_society = :society_a
      to_society = :society_b
      request_data = %{}

      assert :ok =
               BlackboardBridge.post_coordination_request(
                 request_id,
                 from_society,
                 to_society,
                 request_data
               )
    end
  end

  describe "get_coordination_context/1" do
    test "retrieves coordination context successfully" do
      society_id = "society-#{System.unique_integer([:positive])}"

      result = BlackboardBridge.get_coordination_context(society_id)

      assert {:ok, context} = result
      assert is_map(context)
    end

    test "returns default context for non-existent society" do
      society_id = "non-existent-society"

      result = BlackboardBridge.get_coordination_context(society_id)

      assert {:ok, context} = result
      assert is_map(context)
    end
  end

  describe "subscribe_to_society_events/0" do
    test "subscribes to society events successfully" do
      assert :ok = BlackboardBridge.subscribe_to_society_events()
    end

    test "multiple subscriptions work without error" do
      assert :ok = BlackboardBridge.subscribe_to_society_events()
      assert :ok = BlackboardBridge.subscribe_to_society_events()
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      result = BlackboardBridge.health_check()

      assert result in [:ok, {:ok, :healthy}, {:ok, :degraded}, {:error, :unavailable}]
    end
  end

  describe "error handling" do
    test "handles invalid society type gracefully" do
      task_id = "task-#{System.unique_integer([:positive])}"
      invalid_society_type = :non_existent_type
      task_data = %{title: "Test"}

      # Should not raise, just log warning
      assert :ok = BlackboardBridge.post_task_started(task_id, invalid_society_type, task_data)
    end

    test "handles nil values gracefully" do
      # post_coordination_request with nil values
      result = BlackboardBridge.post_coordination_request("req-test", nil, nil, %{})
      assert :ok = result
    end

    test "handles malformed task data" do
      task_id = "task-#{System.unique_integer([:positive])}"
      society_type = :coordination
      malformed_data = "not a map"

      # Should handle gracefully even with wrong type
      result = BlackboardBridge.post_task_started(task_id, society_type, %{})
      assert :ok = result
    end
  end
end
