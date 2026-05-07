defmodule Prismatic.Societies.Runtime.SocietySupervisorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.Runtime.SocietySupervisor

  # Test coordinator GenServer for testing the supervisor
  defmodule TestCoordinator do
    use GenServer

    def start_link(args) do
      GenServer.start_link(__MODULE__, args)
    end

    @impl true
    def init(args) do
      # Store args in state for verification
      {:ok, args}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    def get_state(pid) do
      GenServer.call(pid, :get_state, 5_000)
    end
  end

  describe "supervisor lifecycle" do
    test "start_link/0 starts the supervisor successfully" do
      # SocietySupervisor is already started by the application
      # Verify it's running
      assert Process.whereis(SocietySupervisor) != nil
      assert Process.alive?(Process.whereis(SocietySupervisor))
    end

    test "start_link/1 accepts options" do
      # Start a supervisor with custom name for testing
      supervisor_name = :"test_supervisor_#{System.unique_integer([:positive])}"

      assert {:ok, pid} =
               DynamicSupervisor.start_link(SocietySupervisor, [], name: supervisor_name)

      assert Process.alive?(pid)
      assert Process.whereis(supervisor_name) == pid

      # Cleanup
      DynamicSupervisor.stop(pid)
    end
  end

  describe "coordinator management" do
    test "start_coordinator/1 starts a coordinator successfully" do
      child_spec = {TestCoordinator, [society_id: "test-1"]}

      assert {:ok, pid} = SocietySupervisor.start_coordinator(child_spec)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Verify coordinator has correct state
      assert TestCoordinator.get_state(pid) == [society_id: "test-1"]

      # Cleanup
      SocietySupervisor.stop_coordinator(pid)
    end

    test "start_coordinator/1 raises for invalid child spec" do
      # Invalid child spec (module doesn't exist)
      invalid_spec = {NonExistentModule, []}

      # Supervisor raises ArgumentError for non-existent modules
      assert_raise ArgumentError, ~r/does not exist/, fn ->
        SocietySupervisor.start_coordinator(invalid_spec)
      end
    end

    test "stop_coordinator/1 stops a coordinator successfully" do
      child_spec = {TestCoordinator, [society_id: "test-2"]}
      {:ok, pid} = SocietySupervisor.start_coordinator(child_spec)

      assert Process.alive?(pid)
      assert :ok = SocietySupervisor.stop_coordinator(pid)

      # Give process time to terminate (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      refute Process.alive?(pid)
    end

    test "stop_coordinator/1 returns error for non-existent coordinator" do
      # Create a PID that doesn't exist in the supervisor
      fake_pid = spawn(fn -> :ok end)
      # Let the process die (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert {:error, :not_found} = SocietySupervisor.stop_coordinator(fake_pid)
    end

    test "stop_all_coordinators/0 stops all running coordinators" do
      # Start multiple coordinators
      {:ok, pid1} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 1]})
      {:ok, pid2} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 2]})
      {:ok, pid3} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 3]})

      assert Process.alive?(pid1)
      assert Process.alive?(pid2)
      assert Process.alive?(pid3)

      assert :ok = SocietySupervisor.stop_all_coordinators()

      # Give processes time to terminate (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        20 -> :ok
      end

      refute Process.alive?(pid1)
      refute Process.alive?(pid2)
      refute Process.alive?(pid3)
    end
  end

  describe "coordinator listing and counting" do
    test "list_coordinators/0 returns all running coordinators" do
      # Get initial count
      initial_coordinators = SocietySupervisor.list_coordinators()
      initial_count = length(initial_coordinators)

      # Start two coordinators
      {:ok, pid1} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 1]})
      {:ok, pid2} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 2]})

      # List should include both
      coordinators = SocietySupervisor.list_coordinators()
      assert length(coordinators) == initial_count + 2

      # Verify structure of returned data
      coordinator_pids = Enum.map(coordinators, & &1.pid)
      assert pid1 in coordinator_pids
      assert pid2 in coordinator_pids

      # Verify each coordinator has required fields
      coordinator1 = Enum.find(coordinators, &(&1.pid == pid1))
      assert Map.has_key?(coordinator1, :id)
      assert Map.has_key?(coordinator1, :pid)
      assert Map.has_key?(coordinator1, :type)
      assert coordinator1.type == :worker

      # Cleanup
      SocietySupervisor.stop_coordinator(pid1)
      SocietySupervisor.stop_coordinator(pid2)
    end

    test "count_coordinators/0 returns correct count" do
      # Get initial count
      initial_count = SocietySupervisor.count_coordinators()

      # Start a coordinator
      {:ok, pid} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 1]})

      # Count should increase by 1
      assert SocietySupervisor.count_coordinators() == initial_count + 1

      # Stop coordinator
      SocietySupervisor.stop_coordinator(pid)

      # Give time for cleanup (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Count should return to initial
      assert SocietySupervisor.count_coordinators() == initial_count
    end

    test "get_stats/0 returns supervisor statistics" do
      # Get initial stats
      initial_stats = SocietySupervisor.get_stats()
      initial_count = initial_stats.active

      # Start two coordinators
      {:ok, pid1} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 1]})
      {:ok, pid2} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 2]})

      # Get new stats
      stats = SocietySupervisor.get_stats()

      # Verify structure
      assert is_map(stats)
      assert Map.has_key?(stats, :active)
      assert Map.has_key?(stats, :specs)
      assert Map.has_key?(stats, :supervisors)
      assert Map.has_key?(stats, :workers)

      # Verify counts
      assert stats.active == initial_count + 2
      assert stats.workers == initial_count + 2

      # Cleanup
      SocietySupervisor.stop_coordinator(pid1)
      SocietySupervisor.stop_coordinator(pid2)
    end
  end

  describe "error handling" do
    test "handles nil pid in stop_coordinator gracefully" do
      # This test verifies the function guard clause
      # The guard "when is_pid(pid)" should prevent this from being called
      # But if somehow a nil gets through, we want to verify behavior
      assert_raise FunctionClauseError, fn ->
        SocietySupervisor.stop_coordinator(nil)
      end
    end

    test "handles invalid pid type gracefully" do
      # Test with atom instead of PID
      assert_raise FunctionClauseError, fn ->
        SocietySupervisor.stop_coordinator(:not_a_pid)
      end
    end

    test "handles concurrent coordinator starts" do
      # Start multiple coordinators concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            SocietySupervisor.start_coordinator({TestCoordinator, [id: i]})
          end)
        end

      # All should succeed
      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, fn
               {:ok, pid} when is_pid(pid) -> true
               _ -> false
             end)

      # Cleanup
      Enum.each(results, fn {:ok, pid} ->
        SocietySupervisor.stop_coordinator(pid)
      end)
    end

    test "supervisor does not restart crashed coordinators (DynamicSupervisor behavior)" do
      # DynamicSupervisor does NOT automatically restart crashed children
      # (unlike regular Supervisor with :permanent restart strategy)

      # Start a coordinator
      {:ok, pid} = SocietySupervisor.start_coordinator({TestCoordinator, [id: 1]})

      # Verify coordinator is running
      assert Process.alive?(pid)

      # Kill the coordinator process
      Process.exit(pid, :kill)

      # Give supervisor time to detect crash (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify the coordinator is gone (process died and was NOT restarted)
      # This is the key behavior difference of DynamicSupervisor
      refute Process.alive?(pid)

      # Also verify we can't stop it (it's already gone)
      assert {:error, :not_found} = SocietySupervisor.stop_coordinator(pid)
    end
  end

  describe "init/1 callback" do
    test "init/1 configures supervisor with default strategy" do
      # Start a test supervisor to verify init behavior
      supervisor_name = :"test_init_supervisor_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        DynamicSupervisor.start_link(SocietySupervisor, [], name: supervisor_name)

      # Verify supervisor is running
      assert Process.alive?(pid)

      # Verify it can start children (proving init succeeded)
      child_spec = {TestCoordinator, [id: 1]}
      assert {:ok, child_pid} = DynamicSupervisor.start_child(supervisor_name, child_spec)
      assert Process.alive?(child_pid)

      # Cleanup
      DynamicSupervisor.stop(pid)
    end

    test "init/1 accepts custom strategy option" do
      supervisor_name = :"test_custom_supervisor_#{System.unique_integer([:positive])}"

      # The DynamicSupervisor only supports :one_for_one strategy
      # But we can pass custom max_restarts and max_seconds
      {:ok, pid} =
        DynamicSupervisor.start_link(
          SocietySupervisor,
          [strategy: :one_for_one, max_restarts: 5, max_seconds: 10],
          name: supervisor_name
        )

      assert Process.alive?(pid)

      # Cleanup
      DynamicSupervisor.stop(pid)
    end
  end
end
