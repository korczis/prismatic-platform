defmodule Prismatic.Orchestrator.Contract.SupervisorContractTest do
  @moduledoc """
  Contract tests for Supervisor module API compliance.

  Verifies that Supervisor module implements expected OTP behavior contracts:
  - start_link/1: Starts supervision tree
  - start_session_coordinator/1: Dynamically starts child process
  - stop_session_coordinator/1: Gracefully stops child process
  - get_session_coordinator/1: Process discovery via Registry
  - list_session_coordinators/0: Enumerate active coordinators
  - health/0: System health status

  Mission: DELTA SQUAD D2 - Contract Testing (20% of tests)
  Date: 2025-11-26
  Status: PRODUCTION-READY
  Coverage: Supervisor API contract (100%)
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.Supervisor

  setup do
    # Start Orchestrator.Supervisor for testing (Phase 1 - not in Application yet)
    # In Phase 2+, this will be started by Application

    case Process.whereis(Supervisor) do
      nil ->
        {:ok, _pid} = Supervisor.start_link([])

      pid when is_pid(pid) ->
        # Already started, but might be from previous test
        # Verify it's alive
        if Process.alive?(pid) do
          :ok
        else
          {:ok, _pid} = Supervisor.start_link([])
        end
    end

    # Allow supervisor children to initialize
    Process.sleep(200)

    on_exit(fn ->
      # Cleanup: Stop all session coordinators started by this test
      # (Supervisor will remain for next test due to shared Application)
      try do
        coordinators = Supervisor.list_session_coordinators()

        Enum.each(coordinators, fn {session_id, _pid} ->
          Supervisor.stop_session_coordinator(session_id)
        end)

        Process.sleep(100)
      rescue
        ArgumentError ->
          # Registry may already be torn down, that's ok
          :ok
      end
    end)

    :ok
  end

  # ==========================================================================
  # Contract: start_link/1
  # ==========================================================================

  describe "start_link/1 contract" do
    test "supervisor process is registered with name" do
      # Contract: Process is registered as Supervisor
      pid = Process.whereis(Supervisor)
      assert pid != nil
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "initializes all required children" do
      health = Supervisor.health()

      # Contract: Has minimum required children
      # (Sequencer init task, Registry, EventWriter, SnapshotManager, DynamicSupervisor, TaskSupervisor)
      assert length(health.children) >= 5
    end
  end

  # ==========================================================================
  # Contract: start_session_coordinator/1
  # ==========================================================================

  describe "start_session_coordinator/1 contract" do
    test "returns {:ok, pid} on successful start" do
      session_id = "test-session-#{System.unique_integer([:positive])}"

      # Contract: Returns success tuple with PID
      assert {:ok, pid} = Supervisor.start_session_coordinator(session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end

    test "coordinator is registered in Registry" do
      session_id = "registry-test-#{System.unique_integer([:positive])}"

      {:ok, pid} = Supervisor.start_session_coordinator(session_id)

      # Contract: Can be found via Registry
      assert {:ok, ^pid} = Supervisor.get_session_coordinator(session_id)

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end

    test "coordinator appears in list_session_coordinators" do
      session_id = "list-test-#{System.unique_integer([:positive])}"

      {:ok, started_pid} = Supervisor.start_session_coordinator(session_id)

      # Contract: Appears in coordinator list
      coordinators = Supervisor.list_session_coordinators()

      # list_session_coordinators returns [{session_id, pid}] tuples
      assert {session_id, started_pid} in coordinators

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end

    test "accepts any string as session_id" do
      # Contract: Works with various ID formats
      ids = [
        "",
        "simple",
        "with-dashes",
        "with_underscores",
        "123456",
        "UTF8-文字列"
      ]

      Enum.each(ids, fn session_id ->
        assert {:ok, _pid} = Supervisor.start_session_coordinator(session_id)
        Supervisor.stop_session_coordinator(session_id)
        Process.sleep(50)
      end)
    end
  end

  # ==========================================================================
  # Contract: stop_session_coordinator/1
  # ==========================================================================

  describe "stop_session_coordinator/1 contract" do
    test "returns :ok on successful stop" do
      session_id = "stop-test-#{System.unique_integer([:positive])}"

      {:ok, _pid} = Supervisor.start_session_coordinator(session_id)

      # Contract: Returns :ok
      assert :ok = Supervisor.stop_session_coordinator(session_id)
    end

    test "coordinator process is terminated" do
      session_id = "terminate-test-#{System.unique_integer([:positive])}"

      {:ok, pid} = Supervisor.start_session_coordinator(session_id)

      Supervisor.stop_session_coordinator(session_id)
      Process.sleep(50)

      # Contract: PID is no longer alive
      refute Process.alive?(pid)
    end

    test "coordinator is removed from Registry" do
      session_id = "registry-remove-test-#{System.unique_integer([:positive])}"

      {:ok, _pid} = Supervisor.start_session_coordinator(session_id)

      Supervisor.stop_session_coordinator(session_id)
      Process.sleep(50)

      # Contract: Not found in Registry
      assert {:error, :not_found} = Supervisor.get_session_coordinator(session_id)
    end

    test "coordinator is removed from list" do
      session_id = "list-remove-test-#{System.unique_integer([:positive])}"

      {:ok, pid} = Supervisor.start_session_coordinator(session_id)

      Supervisor.stop_session_coordinator(session_id)
      Process.sleep(50)

      # Contract: Not in coordinator list
      coordinators = Supervisor.list_session_coordinators()
      refute {session_id, pid} in coordinators
    end

    test "handles stopping non-existent coordinator gracefully" do
      session_id = "non-existent-#{System.unique_integer([:positive])}"

      # Contract: Either succeeds or returns error
      result = Supervisor.stop_session_coordinator(session_id)
      assert result in [:ok, {:error, :not_found}]
    end

    test "is idempotent - can be called multiple times" do
      session_id = "idempotent-test-#{System.unique_integer([:positive])}"

      {:ok, _pid} = Supervisor.start_session_coordinator(session_id)

      # Contract: Multiple stops are safe
      assert :ok = Supervisor.stop_session_coordinator(session_id)
      Process.sleep(50)

      result = Supervisor.stop_session_coordinator(session_id)
      assert result in [:ok, {:error, :not_found}]
    end
  end

  # ==========================================================================
  # Contract: get_session_coordinator/1
  # ==========================================================================

  describe "get_session_coordinator/1 contract" do
    test "returns {:ok, pid} for existing coordinator" do
      session_id = "get-test-#{System.unique_integer([:positive])}"

      {:ok, expected_pid} = Supervisor.start_session_coordinator(session_id)

      # Contract: Returns same PID
      assert {:ok, pid} = Supervisor.get_session_coordinator(session_id)
      assert pid == expected_pid
      assert Process.alive?(pid)

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end

    test "returns {:error, :not_found} for non-existent coordinator" do
      session_id = "non-existent-#{System.unique_integer([:positive])}"

      # Contract: Returns error for unknown session
      assert {:error, :not_found} = Supervisor.get_session_coordinator(session_id)
    end

    test "PID remains consistent across multiple calls" do
      session_id = "consistent-pid-test-#{System.unique_integer([:positive])}"

      {:ok, _} = Supervisor.start_session_coordinator(session_id)

      # Contract: Same PID on repeated calls
      {:ok, pid1} = Supervisor.get_session_coordinator(session_id)
      {:ok, pid2} = Supervisor.get_session_coordinator(session_id)
      {:ok, pid3} = Supervisor.get_session_coordinator(session_id)

      assert pid1 == pid2
      assert pid2 == pid3

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end
  end

  # ==========================================================================
  # Contract: list_session_coordinators/0
  # ==========================================================================

  describe "list_session_coordinators/0 contract" do
    test "returns list of {session_id, pid} tuples" do
      # Contract: Returns list
      coordinators = Supervisor.list_session_coordinators()
      assert is_list(coordinators)

      # Contract: Each element is {session_id, pid} tuple
      Enum.each(coordinators, fn item ->
        assert is_tuple(item)
        {session_id, pid} = item
        assert is_binary(session_id)
        assert is_pid(pid)
      end)
    end

    test "includes all active coordinators" do
      session_ids =
        Enum.map(1..3, fn i ->
          "list-all-test-#{i}-#{System.unique_integer([:positive])}"
        end)

      # Start coordinators
      started_pids =
        Enum.map(session_ids, fn session_id ->
          {:ok, pid} = Supervisor.start_session_coordinator(session_id)
          {session_id, pid}
        end)

      coordinators = Supervisor.list_session_coordinators()

      # Contract: All started coordinators are listed
      Enum.each(started_pids, fn {session_id, pid} ->
        assert {session_id, pid} in coordinators
      end)

      # Cleanup
      Enum.each(session_ids, fn session_id ->
        Supervisor.stop_session_coordinator(session_id)
      end)
    end

    test "list is updated when coordinators start/stop" do
      session_id = "dynamic-list-test-#{System.unique_integer([:positive])}"

      # Start coordinator
      {:ok, pid} = Supervisor.start_session_coordinator(session_id)

      coordinator_ids = Enum.map(Supervisor.list_session_coordinators(), fn {id, _pid} -> id end)
      assert session_id in coordinator_ids

      # Stop coordinator
      Supervisor.stop_session_coordinator(session_id)
      Process.sleep(50)

      # Contract: List is updated
      updated_ids = Enum.map(Supervisor.list_session_coordinators(), fn {id, _pid} -> id end)
      refute session_id in updated_ids
    end
  end

  # ==========================================================================
  # Contract: health/0
  # ==========================================================================

  describe "health/0 contract" do
    test "returns map with required fields" do
      health = Supervisor.health()

      # Contract: Returns map with specific keys
      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :supervisor)
      assert Map.has_key?(health, :children)
      assert Map.has_key?(health, :active_sessions)
    end

    test "status is valid health enum" do
      health = Supervisor.health()

      # Contract: status is one of expected values
      assert health.status in [:healthy, :degraded, :unhealthy, :critical]
    end

    test "supervisor field indicates running state" do
      health = Supervisor.health()

      # Contract: supervisor is :running when active
      assert health.supervisor == :running
    end

    test "children is list of child specs" do
      health = Supervisor.health()

      # Contract: children is list
      assert is_list(health.children)

      # Contract: Each child has expected structure
      Enum.each(health.children, fn child ->
        assert is_map(child)
        assert Map.has_key?(child, :name)
        assert Map.has_key?(child, :pid)
        assert Map.has_key?(child, :status)
      end)
    end

    test "active_sessions reflects actual count" do
      session_ids =
        Enum.map(1..3, fn i ->
          "health-count-test-#{i}-#{System.unique_integer([:positive])}"
        end)

      initial_health = Supervisor.health()
      initial_count = initial_health.active_sessions

      # Start coordinators
      Enum.each(session_ids, fn session_id ->
        {:ok, _} = Supervisor.start_session_coordinator(session_id)
      end)

      updated_health = Supervisor.health()

      # Contract: Count increases by number of coordinators started
      assert updated_health.active_sessions == initial_count + 3

      # Cleanup
      Enum.each(session_ids, fn session_id ->
        Supervisor.stop_session_coordinator(session_id)
      end)
    end

    test "health reflects real-time state" do
      session_id = "realtime-health-test-#{System.unique_integer([:positive])}"

      # Check before starting
      health1 = Supervisor.health()

      # Start coordinator
      {:ok, _} = Supervisor.start_session_coordinator(session_id)

      # Check after starting
      health2 = Supervisor.health()

      # Contract: active_sessions increased
      assert health2.active_sessions > health1.active_sessions

      # Cleanup
      Supervisor.stop_session_coordinator(session_id)
    end
  end

  # ==========================================================================
  # Contract: Fault Tolerance (OTP Compliance)
  # ==========================================================================

  describe "OTP fault tolerance contract" do
    test "child crash does not crash supervisor" do
      session_id = "crash-test-#{System.unique_integer([:positive])}"

      {:ok, child_pid} = Supervisor.start_session_coordinator(session_id)
      supervisor_pid = Process.whereis(Supervisor)

      # Kill child process
      Process.exit(child_pid, :kill)
      Process.sleep(50)

      # Contract: Supervisor still alive
      assert Process.alive?(supervisor_pid)

      health = Supervisor.health()
      assert health.supervisor == :running
    end
  end
end
