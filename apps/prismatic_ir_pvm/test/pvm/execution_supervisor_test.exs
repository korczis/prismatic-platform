defmodule PVM.ExecutionSupervisorTest do
  @moduledoc """
  Test suite for PVM.ExecutionSupervisor.

  Verifies supervision tree behavior including:
  - Supervisor startup and initialization
  - Child process management and monitoring
  - Automatic restart on process failure
  - Health checking and status reporting
  - Resource cleanup on termination

  Tests use isolated supervision trees to prevent interference.
  """

  use ExUnit.Case, async: false

  alias PVM.{ExecutionSupervisor, RuntimeRegistry}

  require Logger

  # Test timeout for supervisor operations
  @test_timeout 5_000

  describe "supervisor startup" do
    test "starts successfully with default options" do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"

      assert {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)
      assert Process.alive?(supervisor_pid)

      # Verify supervision tree structure
      children = Supervisor.which_children(supervisor_name)
      assert length(children) >= 1

      # Should include RuntimeRegistry as first child
      {child_id, child_pid, _type, _modules} = List.first(children)
      assert child_id == PVM.RuntimeRegistry
      assert is_pid(child_pid)
      assert Process.alive?(child_pid)

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end

    test "starts with custom restart strategy" do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"

      assert {:ok, supervisor_pid} = ExecutionSupervisor.start_link(
        name: supervisor_name,
        max_restarts: 5,
        max_seconds: 10
      )

      assert Process.alive?(supervisor_pid)

      # Cleanup
      Supervisor.stop(supervisor_pid)
    end

    test "emits telemetry events on startup" do
      # Set up telemetry capture
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-supervisor-start",
        [:pvm, :execution_supervisor, :start],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "test-supervisor-init",
        [:pvm, :execution_supervisor, :init],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      supervisor_name = :"test_supervisor_#{System.unique_integer()}"

      # Start supervisor
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      # Verify telemetry events
      assert_receive {:telemetry, ^ref, [:pvm, :execution_supervisor, :start], _measurements, metadata}, 1000
      assert metadata[:name] == supervisor_name

      assert_receive {:telemetry, ^ref, [:pvm, :execution_supervisor, :init], _measurements, metadata}, 1000
      assert metadata[:max_restarts] == 3
      assert metadata[:max_seconds] == 5

      # Cleanup
      :telemetry.detach("test-supervisor-start")
      :telemetry.detach("test-supervisor-init")
      Supervisor.stop(supervisor_pid)
    end
  end

  describe "child process management" do
    setup do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      on_exit(fn -> Supervisor.stop(supervisor_pid) end)

      {:ok, supervisor_name: supervisor_name, supervisor_pid: supervisor_pid}
    end

    test "lists child status correctly", %{supervisor_name: supervisor_name} do
      children = ExecutionSupervisor.get_children_status()
      assert length(children) >= 1

      # Find RuntimeRegistry child
      registry_child = Enum.find(children, fn child -> child.id == PVM.RuntimeRegistry end)
      assert registry_child != nil
      assert registry_child.status == :running
      assert is_pid(registry_child.pid)
    end

    test "finds child PIDs by ID", %{supervisor_name: supervisor_name} do
      assert {:ok, registry_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
      assert is_pid(registry_pid)
      assert Process.alive?(registry_pid)

      # Non-existent child
      assert {:error, :not_found} = ExecutionSupervisor.get_child_pid(NonExistentChild)
    end

    test "restarts child process manually", %{supervisor_name: supervisor_name} do
      # Get original PID
      {:ok, original_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)

      # Restart the child
      assert :ok = ExecutionSupervisor.restart_child(PVM.RuntimeRegistry)

      # Should have new PID after restart
      {:ok, new_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
      assert new_pid != original_pid
      assert Process.alive?(new_pid)
    end
  end

  describe "automatic restart behavior" do
    setup do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      on_exit(fn -> Supervisor.stop(supervisor_pid) end)

      {:ok, supervisor_name: supervisor_name, supervisor_pid: supervisor_pid}
    end

    test "automatically restarts crashed child process", %{supervisor_name: supervisor_name} do
      # Get original RuntimeRegistry PID
      {:ok, original_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)

      # Kill the RuntimeRegistry process
      Process.exit(original_pid, :kill)

      # Wait for supervisor to detect crash and restart
      :timer.sleep(100)

      # Should have new PID
      {:ok, new_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
      assert new_pid != original_pid
      assert Process.alive?(new_pid)

      # Verify the new process is functional
      children = ExecutionSupervisor.get_children_status()
      registry_child = Enum.find(children, fn child -> child.id == PVM.RuntimeRegistry end)
      assert registry_child.status == :running
    end

    test "child process remains functional after restart", %{supervisor_name: supervisor_name} do
      # Get original RuntimeRegistry PID
      {:ok, original_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)

      # Kill the RuntimeRegistry process
      Process.exit(original_pid, :kill)

      # Wait for restart
      :timer.sleep(100)

      # Verify functionality by testing RuntimeRegistry operations
      assert :ok = RuntimeRegistry.register("test-exec-123", %{test: true})
      assert {:ok, _pid} = RuntimeRegistry.lookup("test-exec-123")
      assert :ok = RuntimeRegistry.unregister("test-exec-123")
    end
  end

  describe "health monitoring" do
    setup do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      on_exit(fn -> Supervisor.stop(supervisor_pid) end)

      {:ok, supervisor_name: supervisor_name, supervisor_pid: supervisor_pid}
    end

    test "reports healthy status when running normally", %{supervisor_name: supervisor_name} do
      health = ExecutionSupervisor.health_check()

      assert health.status == :healthy
      assert is_pid(health.supervisor_pid)
      assert health.children >= 1
      assert health.running_children >= 1
      assert health.running_children == health.children
      assert health.memory_usage_kb > 0
    end

    test "includes memory usage in health check", %{supervisor_name: supervisor_name} do
      health = ExecutionSupervisor.health_check()

      assert health.memory_usage_kb > 0
      assert is_integer(health.memory_usage_kb)
    end

    test "reports child count correctly", %{supervisor_name: supervisor_name} do
      health = ExecutionSupervisor.health_check()

      # Should have at least RuntimeRegistry
      assert health.children >= 1
      assert health.running_children >= 1
    end
  end

  describe "resource cleanup" do
    test "cleans up resources on supervisor termination" do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      # Get child PIDs
      {:ok, registry_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)

      # Stop supervisor
      Supervisor.stop(supervisor_pid)

      # Verify processes are terminated
      refute Process.alive?(supervisor_pid)
      refute Process.alive?(registry_pid)
    end

    test "supervisor can be restarted after termination" do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"

      # Start, stop, and restart supervisor
      {:ok, supervisor_pid1} = ExecutionSupervisor.start_link(name: supervisor_name)
      Supervisor.stop(supervisor_pid1)

      {:ok, supervisor_pid2} = ExecutionSupervisor.start_link(name: supervisor_name)
      assert supervisor_pid1 != supervisor_pid2
      assert Process.alive?(supervisor_pid2)

      # Verify functionality
      {:ok, registry_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
      assert Process.alive?(registry_pid)

      # Cleanup
      Supervisor.stop(supervisor_pid2)
    end
  end

  describe "error handling" do
    setup do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      on_exit(fn -> Supervisor.stop(supervisor_pid) end)

      {:ok, supervisor_name: supervisor_name, supervisor_pid: supervisor_pid}
    end

    test "handles nonexistent child restart gracefully", %{supervisor_name: supervisor_name} do
      assert {:error, _reason} = ExecutionSupervisor.restart_child(NonExistentChild)
    end

    test "health check handles unhealthy supervisor" do
      # Stop the supervisor for this test
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"

      # Health check when supervisor not running
      health = ExecutionSupervisor.health_check()

      # Should still return a health structure, but unhealthy
      assert health.status == :unhealthy
      assert health.supervisor_pid == nil
      assert health.children == 0
      assert health.running_children == 0
    end
  end

  describe "integration with RuntimeRegistry" do
    setup do
      supervisor_name = :"test_supervisor_#{System.unique_integer()}"
      {:ok, supervisor_pid} = ExecutionSupervisor.start_link(name: supervisor_name)

      on_exit(fn -> Supervisor.stop(supervisor_pid) end)

      {:ok, supervisor_name: supervisor_name, supervisor_pid: supervisor_pid}
    end

    test "RuntimeRegistry functions work under supervision", %{supervisor_name: supervisor_name} do
      # Verify RuntimeRegistry is functional
      assert :ok = RuntimeRegistry.register("test-exec-456", %{
        program_id: "test-program",
        started_at: DateTime.utc_now()
      })

      assert {:ok, _pid} = RuntimeRegistry.lookup("test-exec-456")

      {:ok, metadata} = RuntimeRegistry.get_metadata("test-exec-456")
      assert metadata.program_id == "test-program"

      executions = RuntimeRegistry.list_executions()
      assert length(executions) == 1

      assert RuntimeRegistry.count() == 1

      health = RuntimeRegistry.health_check()
      assert health.status == :healthy

      # Cleanup
      assert :ok = RuntimeRegistry.unregister("test-exec-456")
    end

    test "RuntimeRegistry survives and recovers from crashes", %{supervisor_name: supervisor_name} do
      # Register an execution
      assert :ok = RuntimeRegistry.register("test-exec-789", %{test: true})
      assert RuntimeRegistry.count() == 1

      # Kill RuntimeRegistry
      {:ok, registry_pid} = ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)
      Process.exit(registry_pid, :kill)

      # Wait for restart
      :timer.sleep(100)

      # Registry should be functional again (though data is lost - expected behavior)
      assert RuntimeRegistry.count() == 0
      health = RuntimeRegistry.health_check()
      assert health.status == :healthy

      # Can register new executions
      assert :ok = RuntimeRegistry.register("test-exec-new", %{recovered: true})
      assert RuntimeRegistry.count() == 1
    end
  end
end
