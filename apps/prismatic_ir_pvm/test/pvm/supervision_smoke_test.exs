defmodule PVM.SupervisionSmokeTest do
  @moduledoc """
  Smoke tests for PVM supervision infrastructure.
  Verifies basic functionality works correctly.
  """

  use ExUnit.Case, async: false

  alias PVM.{ExecutionSupervisor, RuntimeRegistry, RuntimeETS}

  test "supervision infrastructure starts successfully" do
    # The ExecutionSupervisor should be started by Application
    children = ExecutionSupervisor.get_children_status()
    assert length(children) >= 1

    # Should include RuntimeRegistry
    registry_child = Enum.find(children, fn child -> child.id == PVM.RuntimeRegistry end)
    assert registry_child != nil
    assert registry_child.status == :running
  end

  test "runtime registry basic functionality" do
    execution_id = "smoke-test-#{System.unique_integer()}"

    # Register execution
    assert :ok = RuntimeRegistry.register(execution_id, %{test: true})

    # Lookup execution
    assert {:ok, pid} = RuntimeRegistry.lookup(execution_id)
    assert is_pid(pid)

    # Get metadata
    assert {:ok, metadata} = RuntimeRegistry.get_metadata(execution_id)
    assert metadata.test == true

    # Count executions
    count_before = RuntimeRegistry.count()
    assert count_before >= 1

    # Unregister execution
    assert :ok = RuntimeRegistry.unregister(execution_id)

    # Verify removal
    assert {:error, :not_found} = RuntimeRegistry.lookup(execution_id)

    count_after = RuntimeRegistry.count()
    assert count_after == count_before - 1
  end

  test "health checking works" do
    # ExecutionSupervisor health check
    supervisor_health = ExecutionSupervisor.health_check()
    assert supervisor_health.status == :healthy
    assert supervisor_health.children >= 1
    assert supervisor_health.running_children >= 1

    # RuntimeRegistry health check
    registry_health = RuntimeRegistry.health_check()
    assert registry_health.status == :healthy
    assert registry_health.executions >= 0
    assert registry_health.ets_size >= 0
  end

  test "supervision tree structure is correct" do
    children = ExecutionSupervisor.get_children_status()

    # Should have RuntimeRegistry
    assert Enum.any?(children, & &1.id == PVM.RuntimeRegistry)

    # Should have RuntimeETS dynamic supervisor
    assert Enum.any?(children, & &1.id == PVM.RuntimeETSSupervisor)

    # All children should be running
    assert Enum.all?(children, & &1.status == :running)

    # Can get child PIDs
    {:ok, registry_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
    assert is_pid(registry_pid)
    assert Process.alive?(registry_pid)

    {:ok, dynamic_supervisor_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeETSSupervisor)
    assert is_pid(dynamic_supervisor_pid)
    assert Process.alive?(dynamic_supervisor_pid)
  end

  test "RuntimeETS dynamic supervision works" do
    execution_id = "smoke-runtime-ets-#{System.unique_integer()}"

    # Start a RuntimeETS process via the supervisor
    assert {:ok, runtime_pid} = ExecutionSupervisor.start_runtime_ets(execution_id)
    assert is_pid(runtime_pid)
    assert Process.alive?(runtime_pid)

    # Give process time to fully initialize
    :timer.sleep(100)

    # Test basic RuntimeETS functionality
    assert :ok = RuntimeETS.put_register(execution_id, :test_reg, "smoke_value")
    assert {:ok, "smoke_value"} = RuntimeETS.get_register(execution_id, :test_reg)

    # Verify it appears in the process list
    runtime_processes = ExecutionSupervisor.list_runtime_ets()
    runtime_process = Enum.find(runtime_processes, & &1.execution_id == execution_id)
    assert runtime_process != nil
    assert runtime_process.pid == runtime_pid
    assert is_map(runtime_process.stats)

    # Test detailed health check includes RuntimeETS
    detailed_health = ExecutionSupervisor.detailed_health_check()
    assert detailed_health.runtime_ets_health.total_processes >= 1
    assert detailed_health.runtime_ets_health.healthy_processes >= 1

    # Stop the RuntimeETS process
    assert :ok = ExecutionSupervisor.stop_runtime_ets(execution_id)
    refute Process.alive?(runtime_pid)

    # Verify it's no longer in the process list
    updated_runtime_processes = ExecutionSupervisor.list_runtime_ets()
    assert Enum.find(updated_runtime_processes, & &1.execution_id == execution_id) == nil
  end
end
