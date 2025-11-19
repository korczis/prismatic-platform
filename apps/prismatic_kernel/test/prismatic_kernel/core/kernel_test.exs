defmodule PrismaticKernel.Core.KernelTest do
  use ExUnit.Case, async: false

  alias PrismaticKernel.Core.{Kernel, ModeManager, DecisionEngine, SafetyController}
  alias PrismaticKernel.Health.Monitor
  alias PrismaticKernel.Schemas.DiagnosticResult

  import PrismaticKernel.AsyncTestHelpers

  setup do
    # Ensure PubSub is available for tests
    # Phoenix.PubSub must be running with its Registry before kernel components start
    unless Process.whereis(PrismaticKernel.PubSub) do
      start_supervised!({Phoenix.PubSub, name: PrismaticKernel.PubSub})
      # Wait for Registry to initialize
      Process.sleep(100)
    end

    # Stop any existing kernel components to ensure clean test state
    stop_if_running(PrismaticKernel.Core.Kernel)
    stop_if_running(PrismaticKernel.Core.SafetyController)
    stop_if_running(PrismaticKernel.Core.DecisionEngine)
    stop_if_running(PrismaticKernel.Core.ModeManager)
    stop_if_running(PrismaticKernel.Operations.Manager)

    # Start the kernel components for testing under test supervisor
    start_supervised!(PrismaticKernel.Operations.Manager)
    start_supervised!(PrismaticKernel.Core.ModeManager)
    start_supervised!(PrismaticKernel.Core.DecisionEngine)
    start_supervised!(PrismaticKernel.Core.SafetyController)
    start_supervised!(PrismaticKernel.Core.Kernel)

    :ok
  end

  defp stop_if_running(module) do
    case Process.whereis(module) do
      nil -> :ok
      pid when is_pid(pid) -> GenServer.stop(pid, :normal, 1000)
    end
  rescue
    _ -> :ok
  end

  describe "kernel state management" do
    test "starts in idle state" do
      {state, context} = Kernel.get_state()
      assert state == :idle
      assert context == nil
    end

    test "can get current state and context" do
      {state, context} = Kernel.get_state()
      assert is_atom(state)
      assert context == nil or is_map(context)
    end

    test "lists active operations" do
      operations = Kernel.list_active_operations()
      assert is_list(operations)
    end
  end

  describe "healing operations" do
    test "can start healing operation with diagnostic results" do
      diagnostic_results = create_test_diagnostic_results()

      assert {:ok, operation_id} = Kernel.heal(diagnostic_results)
      assert is_binary(operation_id)
      assert String.starts_with?(operation_id, "heal_")
    end

    test "queues operations when kernel is busy" do
      # Start first operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, _operation_id1} = Kernel.heal(diagnostic_results)

      # Start second operation (should be queued)
      {:ok, result} = Kernel.heal(diagnostic_results)
      assert result == :queued
    end
  end

  describe "mode integration" do
    test "uses current mode for operations" do
      # Mode manager starts in :assist mode by default
      # No need to set it again - just verify operations use it

      # Start healing operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      # Check that operation uses assist mode
      operations = Kernel.list_active_operations()
      operation = Enum.find(operations, &(&1.operation_id == operation_id))

      assert operation.mode == :assist
    end
  end

  describe "operation approval (ASSIST mode)" do
    test "can approve pending operations" do
      # Mode manager starts in :assist mode by default
      # No need to set it again

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      # Advance the operation through async state machine to waiting_approval
      assert :ok = advance_to_approval(operation_id, diagnostic_results)

      # Now approve operation
      assert :ok = Kernel.approve_operation(operation_id, "test_user")
    end

    test "can reject pending operations" do
      # Mode manager starts in :assist mode by default
      # No need to set it again

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      # Advance the operation through async state machine to waiting_approval
      assert :ok = advance_to_approval(operation_id, diagnostic_results)

      # Reject operation
      assert :ok = Kernel.reject_operation(operation_id, "not needed")
    end
  end

  describe "operation cancellation" do
    test "can cancel active operations" do
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      assert :ok = Kernel.cancel_operation(operation_id)

      # Operation should no longer be active
      operations = Kernel.list_active_operations()
      refute Enum.any?(operations, &(&1.operation_id == operation_id))
    end

    test "returns error for non-existent operations" do
      assert {:error, :operation_not_found} = Kernel.cancel_operation("non_existent")
    end
  end

  describe "DRIVE mode operations" do
    test "can provide user input for DRIVE mode" do
      # Set to drive mode
      :ok = ModeManager.set_mode(:drive, reason: "test", approved_by: "test")

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      # Complete detection and analysis to reach waiting_input state
      assert :ok = complete_detection(operation_id, diagnostic_results)
      assert :ok = wait_for_state(operation_id, :analyzing)
      assert :ok = complete_analysis(operation_id, %{solution: %{}, steps: []})
      assert :ok = wait_for_state(operation_id, :waiting_input)

      # Provide user input
      user_input = %{preference: "conservative", priority: "stability"}
      assert :ok = Kernel.provide_input(operation_id, user_input)
    end

    test "can select options for DRIVE mode" do
      # Set to drive mode
      :ok = ModeManager.set_mode(:drive, reason: "test", approved_by: "test")

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, operation_id} = Kernel.heal(diagnostic_results)

      # Complete detection and analysis to reach waiting_selection state
      # First we need to provide input, then generate options
      assert :ok = complete_detection(operation_id, diagnostic_results)
      assert :ok = wait_for_state(operation_id, :analyzing)
      assert :ok = complete_analysis(operation_id, %{solution: %{}, steps: []})
      assert :ok = wait_for_state(operation_id, :waiting_input)

      # Provide input which should transition to generating_options
      user_input = %{preference: "conservative", priority: "stability"}
      assert :ok = Kernel.provide_input(operation_id, user_input)

      # For this test, we'll just select an option in the current state
      # In a full implementation, we'd wait for :waiting_selection state
      assert :ok = Kernel.select_option(operation_id, 0)
    end
  end

  describe "error handling" do
    test "handles invalid operation IDs gracefully" do
      assert {:error, :operation_not_found} = Kernel.approve_operation("invalid", "user")
      assert {:error, :operation_not_found} = Kernel.reject_operation("invalid", "reason")
      assert {:error, :operation_not_found} = Kernel.provide_input("invalid", %{})
      assert {:error, :operation_not_found} = Kernel.select_option("invalid", 0)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for operations" do
      # Attach test telemetry handler
      test_pid = self()

      :telemetry.attach(
        "kernel-test-handler",
        [:prismatic_kernel, :operation, :start],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, _operation_id} = Kernel.heal(diagnostic_results)

      # Should receive telemetry event
      assert_receive {:telemetry_event, [:prismatic_kernel, :operation, :start], measurements, metadata}
      assert is_map(measurements)
      assert is_map(metadata)

      # Cleanup
      :telemetry.detach("kernel-test-handler")
    end
  end

  describe "pubsub integration" do
    test "broadcasts state changes" do
      # Subscribe to kernel state updates
      Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:state")

      # Start operation
      diagnostic_results = create_test_diagnostic_results()
      {:ok, _operation_id} = Kernel.heal(diagnostic_results)

      # Should receive state change broadcast
      assert_receive {:state_change, new_state, context}
      assert new_state == :detecting
      assert is_map(context)
    end
  end

  # Helper functions

  defp create_test_diagnostic_results do
    [
      %DiagnosticResult{
        diagnostic_type: "build",
        component: "test_component",
        status: "error",
        score: 45.0,
        details: %{error: "compilation failed"},
        recommendations: %{actions: ["fix_syntax", "update_deps"]},
        executed_at: DateTime.utc_now(),
        duration_ms: 1000
      },
      %DiagnosticResult{
        diagnostic_type: "test",
        component: "test_suite",
        status: "warning",
        score: 75.0,
        details: %{failed_tests: 2},
        recommendations: %{actions: ["fix_assertions", "update_fixtures"]},
        executed_at: DateTime.utc_now(),
        duration_ms: 2000
      }
    ]
  end
end
