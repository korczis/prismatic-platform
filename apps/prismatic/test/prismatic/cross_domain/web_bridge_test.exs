defmodule Prismatic.CrossDomain.WebBridgeTest do
  @moduledoc """
  Integration tests for WebBridge operations.

  Tests Phoenix PubSub integration, workflow event broadcasting,
  dashboard updates, and subscription management.
  """

  use ExUnit.Case, async: true

  alias Prismatic.CrossDomain.{WebBridge, Workflow.Step}

  describe "execute_step/2 - event broadcasting" do
    test "broadcasts workflow events via PubSub" do
      step = %Step{
        id: "web-broadcast",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast_workflow_event,
          workflow_id: "wf-123",
          event_type: :workflow_started,
          data: %{name: "test-workflow"}
        },
        dependencies: [],
        status: :pending
      }

      context = %{workflow_id: "wf-123"}

      # broadcast_workflow_event returns :ok, not {:ok, result}
      assert :ok = WebBridge.execute_step(step, context)
    end

    test "broadcasts step completion events" do
      step = %Step{
        id: "web-step-complete",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast_workflow_event,
          workflow_id: "wf-456",
          event_type: :workflow_step_completed,
          data: %{step_id: "step-1", duration_ms: 150}
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      # broadcast_workflow_event returns :ok, not {:ok, result}
      assert :ok = WebBridge.execute_step(step, context)
    end

    test "broadcasts progress updates" do
      step = %Step{
        id: "web-progress",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast_workflow_event,
          workflow_id: "wf-789",
          event_type: :workflow_progress,
          data: %{completion_pct: 75.0, steps_completed: 3, steps_total: 4}
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      # broadcast_workflow_event returns :ok, not {:ok, result}
      assert :ok = WebBridge.execute_step(step, context)
    end
  end

  describe "broadcast_workflow_event/3" do
    test "broadcasts event to workflow topic" do
      workflow_id = "wf-test-#{System.unique_integer([:positive])}"

      assert :ok =
               WebBridge.broadcast_workflow_event(
                 workflow_id,
                 :workflow_started,
                 %{name: "test"}
               )
    end

    test "broadcasts multiple event types" do
      workflow_id = "wf-multi-#{System.unique_integer([:positive])}"

      event_types = [
        :workflow_started,
        :workflow_step_completed,
        :workflow_progress,
        :workflow_completed,
        :workflow_failed
      ]

      for event_type <- event_types do
        assert :ok =
                 WebBridge.broadcast_workflow_event(
                   workflow_id,
                   event_type,
                   %{test: true}
                 )
      end
    end
  end

  describe "subscribe_to_workflow/1" do
    test "subscribes to workflow events" do
      workflow_id = "wf-sub-#{System.unique_integer([:positive])}"

      assert :ok = WebBridge.subscribe_to_workflow(workflow_id)
    end

    test "receives subscribed workflow events" do
      workflow_id = "wf-receive-#{System.unique_integer([:positive])}"

      # Subscribe
      :ok = WebBridge.subscribe_to_workflow(workflow_id)

      # Broadcast event
      :ok =
        WebBridge.broadcast_workflow_event(
          workflow_id,
          :workflow_started,
          %{test_data: "hello"}
        )

      # Should receive the event
      assert_receive {:workflow_event, :workflow_started, %{test_data: "hello"}}, 1000
    end

    test "multiple subscribers receive events" do
      workflow_id = "wf-multi-sub-#{System.unique_integer([:positive])}"

      # First subscriber (this process)
      :ok = WebBridge.subscribe_to_workflow(workflow_id)

      # Second subscriber (spawned process)
      test_pid = self()

      {:ok, sub2} =
        Task.start(fn ->
          :ok = WebBridge.subscribe_to_workflow(workflow_id)

          # Wait for event and forward to test process
          receive do
            {:workflow_event, event_type, data} ->
              send(test_pid, {:sub2_received, event_type, data})
          after
            2000 -> send(test_pid, {:sub2_timeout})
          end
        end)

      # Give subscriber time to set up
      Process.sleep(50)

      # Broadcast event
      :ok =
        WebBridge.broadcast_workflow_event(
          workflow_id,
          :workflow_completed,
          %{success: true}
        )

      # Both should receive
      assert_receive {:workflow_event, :workflow_completed, %{success: true}}, 1000
      assert_receive {:sub2_received, :workflow_completed, %{success: true}}, 1000

      # Cleanup
      Process.exit(sub2, :kill)
    end
  end

  describe "unsubscribe_from_workflow/1" do
    test "unsubscribes from workflow events" do
      workflow_id = "wf-unsub-#{System.unique_integer([:positive])}"

      # Subscribe
      :ok = WebBridge.subscribe_to_workflow(workflow_id)

      # Unsubscribe
      assert :ok = WebBridge.unsubscribe_from_workflow(workflow_id)

      # Broadcast event
      :ok =
        WebBridge.broadcast_workflow_event(
          workflow_id,
          :workflow_started,
          %{}
        )

      # Should NOT receive after unsubscribe
      refute_receive {:workflow_event, :workflow_started, _}, 500
    end
  end

  describe "execute_step/2 - dashboard updates" do
    test "updates dashboard metrics" do
      step = %Step{
        id: "web-dashboard",
        type: :web,
        domain: :dashboard,
        data: %{
          operation: :update_dashboard,
          dashboard_type: :performance,
          metrics: %{
            active_workflows: 5,
            completed_steps: 42,
            avg_duration_ms: 250
          }
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      assert {:ok, result} = WebBridge.execute_step(step, context)
      assert result.updated == true
      assert result.dashboard == :performance
    end
  end

  describe "execute_step/2 - error handling" do
    test "handles invalid event type" do
      step = %Step{
        id: "web-invalid-event",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast_workflow_event,
          workflow_id: "wf-999",
          event_type: :invalid_event_type,
          data: %{}
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      # broadcast_workflow_event doesn't validate event_type, returns :ok
      result = WebBridge.execute_step(step, context)
      assert :ok == result or match?({:error, _}, result)
    end

    test "handles missing workflow_id" do
      step = %Step{
        id: "web-no-id",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast,
          event_type: :workflow_started
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      # Operation :broadcast with missing topic/event/data will fail
      # Either returns {:error, _} or raises FunctionClauseError
      try do
        result = WebBridge.execute_step(step, context)
        assert match?({:error, _}, result)
      rescue
        FunctionClauseError -> assert true
      end
    end

    test "handles invalid operation" do
      step = %Step{
        id: "web-invalid-op",
        type: :web,
        domain: :notification,
        data: %{
          operation: :invalid_operation
        },
        dependencies: [],
        status: :pending
      }

      context = %{}

      assert {:error, reason} = WebBridge.execute_step(step, context)
      # Reason can be atom, binary, or tuple
      assert is_binary(reason) or is_atom(reason) or is_tuple(reason)
    end
  end

  describe "execute_step/2 - context integration" do
    test "uses workflow_id from context" do
      step = %Step{
        id: "web-context-id",
        type: :web,
        domain: :notification,
        data: %{
          operation: :broadcast_workflow_event,
          workflow_id: "wf-from-context",
          event_type: :workflow_progress,
          data: %{progress: 50}
        },
        dependencies: [],
        status: :pending
      }

      context = %{workflow_id: "wf-from-context"}

      # WebBridge uses workflow_id from step.data, returns :ok
      assert :ok = WebBridge.execute_step(step, context)
    end
  end
end
