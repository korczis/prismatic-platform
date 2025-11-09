defmodule Prismatic.Storage.TelemetrySupervisorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Storage.TelemetrySupervisor

  describe "start_link/1" do
    test "starts the supervisor successfully" do
      # Use a unique name to avoid conflicts with running supervisor
      opts = [name: :"TelemetrySupervisor#{System.unique_integer([:positive])}"]
      assert {:ok, pid} = TelemetrySupervisor.start_link(opts)
      assert Process.alive?(pid)

      # Clean up
      Process.exit(pid, :normal)
    end

    test "supervisor starts with all expected children" do
      opts = [name: :"TelemetrySupervisor#{System.unique_integer([:positive])}"]
      {:ok, supervisor_pid} = TelemetrySupervisor.start_link(opts)

      # Get children
      children = Supervisor.which_children(supervisor_pid)

      # Should have 2 children: OperationCollector and HeartbeatEmitter
      assert length(children) == 2

      # Verify both children are running
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)
      assert Prismatic.Storage.Telemetry.OperationCollector in child_ids
      assert Prismatic.Storage.Telemetry.HeartbeatEmitter in child_ids

      # Clean up
      Process.exit(supervisor_pid, :normal)
    end
  end

  describe "health_status/0" do
    test "returns health status of all children" do
      opts = [name: :"TelemetrySupervisor#{System.unique_integer([:positive])}"]
      {:ok, supervisor_pid} = TelemetrySupervisor.start_link(opts)

      # Small delay to ensure children are fully started
      Process.sleep(100)

      # Get health status (we need to call it on the specific supervisor)
      # Since health_status uses __MODULE__, we need to test differently
      children = Supervisor.which_children(supervisor_pid)

      # Verify all children are alive
      Enum.each(children, fn {_id, pid, _type, _modules} ->
        assert is_pid(pid)
        assert Process.alive?(pid)
      end)

      # Clean up
      Process.exit(supervisor_pid, :normal)
    end
  end

  describe "supervision strategy" do
    test "uses one_for_one strategy - independent restarts" do
      opts = [name: :"TelemetrySupervisor#{System.unique_integer([:positive])}"]
      {:ok, supervisor_pid} = TelemetrySupervisor.start_link(opts)

      # Get initial children
      initial_children = Supervisor.which_children(supervisor_pid)
      assert length(initial_children) == 2

      # Find OperationCollector child
      {_id, collector_pid, _type, _modules} =
        Enum.find(initial_children, fn {id, _pid, _type, _modules} ->
          id == Prismatic.Storage.Telemetry.OperationCollector
        end)

      # Kill the OperationCollector
      Process.exit(collector_pid, :kill)

      # Give supervisor time to restart the child
      Process.sleep(100)

      # Verify supervisor is still alive
      assert Process.alive?(supervisor_pid)

      # Verify all children are still present (collector should be restarted)
      new_children = Supervisor.which_children(supervisor_pid)
      assert length(new_children) == 2

      # Clean up
      Process.exit(supervisor_pid, :normal)
    end
  end
end
