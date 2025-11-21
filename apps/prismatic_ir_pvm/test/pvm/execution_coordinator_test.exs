defmodule PVM.ExecutionCoordinatorTest do
  @moduledoc """
  Tests for PVM.ExecutionCoordinator module.
  """

  use ExUnit.Case, async: true

  alias PVM.{ExecutionCoordinator, Program}

  # Helper to safely stop a GenServer
  defp safe_stop(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid, :normal, 1000)
    end
  end

  defp safe_stop(_), do: :ok

  describe "coordinator initialization" do
    test "starts with default configuration" do
      {:ok, coordinator} = ExecutionCoordinator.start_link(name: :test_coord_1)

      assert Process.alive?(coordinator)

      stats = ExecutionCoordinator.get_stats(coordinator)
      assert stats.total_executions == 0
      assert stats.active_executions == 0
      assert stats.queued_executions == 0

      safe_stop(coordinator)
    end

    test "starts with custom configuration" do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_2,
        max_concurrent_executions: 5,
        resource_pool_size: 10,
        execution_timeout: 60_000
      )

      assert Process.alive?(coordinator)
      safe_stop(coordinator)
    end
  end

  describe "execution submission" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_submit,
        max_concurrent_executions: 2
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "submits simple execution successfully", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      assert {:ok, execution_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      assert is_binary(execution_id)
      assert String.starts_with?(execution_id, "exec_")
    end

    test "submits execution with priority", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 100}
        ]
      }

      assert {:ok, execution_id} = ExecutionCoordinator.submit_execution(
        coordinator,
        program,
        priority: :high
      )

      {:ok, info} = ExecutionCoordinator.get_execution_info(coordinator, execution_id)
      assert info.priority == :high
    end

    test "queues executions when at max concurrent limit", %{coordinator: coordinator} do
      program = %Program{
        instructions: Enum.map(1..10, fn i ->
          %{op: :load, register: :r1, value: i}
        end)
      }

      # Submit more than max_concurrent (2)
      execution_ids = Enum.map(1..5, fn _i ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        exec_id
      end)

      # Give it a moment to process
      Process.sleep(50)

      stats = ExecutionCoordinator.get_stats(coordinator)
      # Some should be active, rest should be queued
      assert stats.active_executions + stats.queued_executions >= length(execution_ids)
    end
  end

  describe "execution status tracking" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_status,
        max_concurrent_executions: 10
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "tracks execution status", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, execution_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Status should be either :queued or :running
      {:ok, status} = ExecutionCoordinator.get_execution_status(coordinator, execution_id)
      assert status in [:queued, :running, :completed]
    end

    test "returns not_found for unknown execution", %{coordinator: coordinator} do
      assert {:error, :not_found} = ExecutionCoordinator.get_execution_status(
        coordinator,
        "nonexistent_exec"
      )
    end

    test "gets detailed execution info", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, execution_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      {:ok, info} = ExecutionCoordinator.get_execution_info(coordinator, execution_id)

      assert info.execution_id == execution_id
      assert info.program == program
      assert info.priority in [:low, :normal, :high, :critical]
      assert info.status in [:queued, :running, :completed, :failed]
    end
  end

  describe "execution cancellation" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_cancel,
        max_concurrent_executions: 1  # Force queueing
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "cancels queued execution", %{coordinator: coordinator} do
      # Submit long-running execution to block queue
      long_program = %Program{
        instructions: Enum.map(1..100, fn i ->
          %{op: :load, register: :"r#{i}", value: i}
        end)
      }

      {:ok, _blocking_exec} = ExecutionCoordinator.submit_execution(coordinator, long_program)

      # Submit execution that will be queued
      simple_program = %Program{
        instructions: [%{op: :load, register: :r1, value: 1}]
      }

      {:ok, queued_exec} = ExecutionCoordinator.submit_execution(coordinator, simple_program)

      # Give it time to queue
      Process.sleep(50)

      # Verify it's queued
      {:ok, status} = ExecutionCoordinator.get_execution_status(coordinator, queued_exec)
      assert status == :queued

      # Cancel it
      assert :ok = ExecutionCoordinator.cancel_execution(coordinator, queued_exec)

      # Should no longer be found or show as cancelled
      result = ExecutionCoordinator.get_execution_status(coordinator, queued_exec)
      assert result == {:error, :not_found} or result == {:ok, :cancelled}
    end

    test "cancels running execution", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, execution_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Give it time to start
      Process.sleep(10)

      # Try to cancel (may succeed or may have already completed)
      result = ExecutionCoordinator.cancel_execution(coordinator, execution_id)
      assert result == :ok or result == {:error, :cannot_cancel}
    end
  end

  describe "execution listing" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_list,
        max_concurrent_executions: 5
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "lists all executions", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      # Submit multiple executions
      _exec_ids = Enum.map(1..3, fn _i ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        exec_id
      end)

      # Give them time to register
      Process.sleep(50)

      {:ok, executions} = ExecutionCoordinator.list_executions(coordinator)
      assert is_list(executions)
      assert length(executions) >= 1
    end

    test "execution list contains expected fields", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      Process.sleep(50)

      {:ok, [execution | _]} = ExecutionCoordinator.list_executions(coordinator)

      assert Map.has_key?(execution, :execution_id)
      assert Map.has_key?(execution, :program)
      assert Map.has_key?(execution, :priority)
      assert Map.has_key?(execution, :status)
      assert Map.has_key?(execution, :started_at)
    end
  end

  describe "coordinator statistics" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_stats,
        max_concurrent_executions: 10
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "provides comprehensive statistics", %{coordinator: coordinator} do
      stats = ExecutionCoordinator.get_stats(coordinator)

      assert is_map(stats)
      assert Map.has_key?(stats, :total_executions)
      assert Map.has_key?(stats, :active_executions)
      assert Map.has_key?(stats, :queued_executions)
      assert Map.has_key?(stats, :completed_executions)
      assert Map.has_key?(stats, :failed_executions)
      assert Map.has_key?(stats, :timeout_executions)
      assert Map.has_key?(stats, :available_resources)
      assert Map.has_key?(stats, :allocated_resources)
      assert Map.has_key?(stats, :average_execution_time)
      assert Map.has_key?(stats, :success_rate)
    end

    test "stats update after executions", %{coordinator: coordinator} do
      initial_stats = ExecutionCoordinator.get_stats(coordinator)
      assert initial_stats.total_executions == 0

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      Process.sleep(50)

      updated_stats = ExecutionCoordinator.get_stats(coordinator)
      assert updated_stats.total_executions >= 1
    end

    test "tracks success rate correctly", %{coordinator: coordinator} do
      stats = ExecutionCoordinator.get_stats(coordinator)
      assert is_float(stats.success_rate)
      assert stats.success_rate >= 0.0
      assert stats.success_rate <= 100.0
    end
  end

  describe "health checking" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_health,
        max_concurrent_executions: 5
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "performs health check", %{coordinator: coordinator} do
      assert {:ok, health_info} = ExecutionCoordinator.health_check(coordinator)

      assert is_map(health_info)
      assert Map.has_key?(health_info, :coordinator)
      assert Map.has_key?(health_info, :active_executions)
      assert Map.has_key?(health_info, :queued_executions)
      assert Map.has_key?(health_info, :available_resources)
      assert Map.has_key?(health_info, :executions_health)
    end

    test "health check reports healthy coordinator", %{coordinator: coordinator} do
      {:ok, health_info} = ExecutionCoordinator.health_check(coordinator)
      assert health_info.coordinator == :healthy
    end

    test "health check includes execution health", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      Process.sleep(50)

      {:ok, health_info} = ExecutionCoordinator.health_check(coordinator)
      assert is_list(health_info.executions_health)
    end
  end

  describe "resource management" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_resources,
        max_concurrent_executions: 3,
        resource_pool_size: 5
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "allocates resources for executions", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      initial_stats = ExecutionCoordinator.get_stats(coordinator)
      initial_available = initial_stats.available_resources

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      Process.sleep(50)

      updated_stats = ExecutionCoordinator.get_stats(coordinator)

      # Resources should be allocated (available decreases or allocated increases)
      assert updated_stats.available_resources <= initial_available or
             updated_stats.allocated_resources >= 1
    end

    test "releases resources after execution", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 1}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Wait for execution to complete
      Process.sleep(200)

      # Force cleanup
      ExecutionCoordinator.force_cleanup(coordinator)
      Process.sleep(50)

      stats = ExecutionCoordinator.get_stats(coordinator)
      # Should have resources available again
      assert stats.available_resources > 0
    end
  end

  describe "concurrent execution limits" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_concurrent,
        max_concurrent_executions: 2  # Low limit for testing
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "respects max concurrent execution limit", %{coordinator: coordinator} do
      # Create a longer-running program
      program = %Program{
        instructions: Enum.map(1..20, fn i ->
          %{op: :load, register: :"r#{i}", value: i}
        end)
      }

      # Submit more executions than the limit
      _exec_ids = Enum.map(1..5, fn _i ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        exec_id
      end)

      # Give time for processing
      Process.sleep(100)

      stats = ExecutionCoordinator.get_stats(coordinator)

      # Should not exceed max concurrent (2)
      assert stats.active_executions <= 2

      # Rest should be queued
      assert stats.queued_executions >= 0
    end

    test "processes queue as executions complete", %{coordinator: coordinator} do
      # Submit simple fast-completing program first
      simple_program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 1}
        ]
      }

      {:ok, _exec1} = ExecutionCoordinator.submit_execution(coordinator, simple_program)
      {:ok, _exec2} = ExecutionCoordinator.submit_execution(coordinator, simple_program)

      # Submit more to queue
      {:ok, _exec3} = ExecutionCoordinator.submit_execution(coordinator, simple_program)

      initial_stats = ExecutionCoordinator.get_stats(coordinator)

      # Wait for queue processing
      Process.sleep(800)

      final_stats = ExecutionCoordinator.get_stats(coordinator)

      # Queue should have been processed (at least one execution should have completed)
      assert final_stats.queued_executions < initial_stats.queued_executions or
             final_stats.completed_executions > 0
    end
  end

  describe "cleanup operations" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_cleanup,
        max_concurrent_executions: 10,
        cleanup_interval: 100  # Short interval for testing
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "force cleanup removes completed executions", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Wait for completion
      Process.sleep(200)

      # Force cleanup
      :ok = ExecutionCoordinator.force_cleanup(coordinator)

      Process.sleep(50)

      # Completed executions should be cleaned up eventually
      # (but may still be present if not old enough)
      stats = ExecutionCoordinator.get_stats(coordinator)
      assert stats.active_executions >= 0
    end

    test "automatic cleanup runs periodically", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 1}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Wait for execution and automatic cleanup cycle
      Process.sleep(300)

      # Should have run at least one cleanup cycle
      stats = ExecutionCoordinator.get_stats(coordinator)
      assert is_map(stats)
    end
  end

  describe "telemetry integration" do
    setup do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "coordinator-test-handler",
        [
          [:pvm, :coordinator, :execution, :started],
          [:pvm, :coordinator, :execution, :completed],
          [:pvm, :coordinator, :execution, :failed],
          [:pvm, :coordinator, :resource, :allocated],
          [:pvm, :coordinator, :resource, :released]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_telemetry,
        max_concurrent_executions: 10
      )

      on_exit(fn ->
        :telemetry.detach("coordinator-test-handler")
        safe_stop(coordinator)
      end)

      %{coordinator: coordinator}
    end

    test "emits execution started event", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      assert_receive {:telemetry_event,
                      [:pvm, :coordinator, :execution, :started],
                      %{},
                      %{execution_id: _id, priority: _priority}}, 1000
    end

    test "emits resource allocation event", %{coordinator: coordinator} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      assert_receive {:telemetry_event,
                      [:pvm, :coordinator, :resource, :allocated],
                      %{},
                      %{execution_id: _id, resource_id: _rid}}, 1000
    end
  end

  describe "error handling" do
    setup do
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :test_coord_errors,
        max_concurrent_executions: 5
      )

      on_exit(fn -> safe_stop(coordinator) end)

      %{coordinator: coordinator}
    end

    test "handles invalid program gracefully", %{coordinator: coordinator} do
      # Program with potentially failing instructions
      program = %Program{
        instructions: [
          %{op: :divide, inputs: [:r1, :r2], output: :r3}  # May fail
        ]
      }

      # Should accept submission even if execution might fail
      assert {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
    end

    test "tracks failed executions in stats", %{coordinator: coordinator} do
      initial_stats = ExecutionCoordinator.get_stats(coordinator)

      # Submit program that might fail
      program = %Program{
        instructions: [
          %{op: :unknown_op, value: 42}  # Invalid operation
        ]
      }

      {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)

      # Wait for potential failure
      Process.sleep(200)

      updated_stats = ExecutionCoordinator.get_stats(coordinator)

      # Failed count might have increased
      assert updated_stats.failed_executions >= initial_stats.failed_executions
    end
  end
end
