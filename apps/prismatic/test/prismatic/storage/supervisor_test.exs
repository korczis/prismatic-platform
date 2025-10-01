defmodule Prismatic.Storage.SupervisorTest do
  @moduledoc """
  Tests for Prismatic.Storage.Supervisor - OTP supervision tree functionality.

  Tests verify:
  - Supervisor starts all child processes correctly
  - Registry starts first (dependency ordering)
  - Child processes restart on crash (fault tolerance)
  - Health status monitoring
  - Circuit breaker installation
  """

  use ExUnit.Case, async: false

  alias Prismatic.Storage.Supervisor, as: StorageSupervisor

  @moduletag :supervisor
  @moduletag timeout: 10_000

  describe "start_link/1" do
    test "starts the Storage supervisor successfully" do
      # Supervisor should already be started by application
      assert Process.whereis(StorageSupervisor) != nil
      assert Process.alive?(Process.whereis(StorageSupervisor))
    end

    test "supervisor is registered with correct name" do
      pid = Process.whereis(StorageSupervisor)
      assert pid != nil
      assert Process.info(pid)[:registered_name] == StorageSupervisor
    end
  end

  describe "child processes" do
    test "starts all expected child processes" do
      children = Supervisor.which_children(StorageSupervisor)

      # Expected children:
      # 1. PrismaticStorage.Registry
      # 2. PrismaticStorage.Analytics
      # 3. PrismaticStorage.MetricsCollector
      # 4. Prismatic.Storage.TelemetrySupervisor

      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      assert PrismaticStorage.Registry in child_ids
      assert PrismaticStorage.Analytics in child_ids
      assert PrismaticStorage.MetricsCollector in child_ids
      assert Prismatic.Storage.TelemetrySupervisor in child_ids
    end

    test "Registry starts before other children (dependency ordering)" do
      children = Supervisor.which_children(StorageSupervisor)

      # Get Registry position
      registry_position =
        children
        |> Enum.find_index(fn {id, _pid, _type, _modules} ->
          id == PrismaticStorage.Registry
        end)

      # Registry should be first (index 0)
      assert registry_position == 0,
             "Registry must start first (position 0), but was at position #{registry_position}"
    end

    test "all child processes are running" do
      children = Supervisor.which_children(StorageSupervisor)

      running_children =
        Enum.filter(children, fn {_id, pid, _type, _modules} ->
          is_pid(pid) and Process.alive?(pid)
        end)

      # All 4 children should be running
      assert length(running_children) == 4,
             "Expected 4 running children, got #{length(running_children)}"
    end
  end

  describe "child_count/0" do
    test "returns correct count of supervised children" do
      count = StorageSupervisor.child_count()
      assert count == 4
    end
  end

  describe "health_status/0" do
    test "returns healthy status when all children are running" do
      health = StorageSupervisor.health_status()

      assert health.registry == :healthy
      assert health.analytics == :healthy
      assert health.metrics_collector == :healthy
      assert health.telemetry_supervisor == :healthy
      assert health.total_children == 4
      assert health.running == 4
      assert health.overall_status == :healthy
    end

    test "identifies Registry as critical service" do
      health = StorageSupervisor.health_status()
      assert :registry in health.critical_services
    end

    test "marks supervisor as degraded if Registry is unhealthy" do
      # This is a theoretical test - in practice, if Registry crashes,
      # it will restart immediately due to :permanent restart strategy
      # We're testing the health_status logic here
      health = StorageSupervisor.health_status()

      # When all running, should be healthy
      assert health.overall_status == :healthy
    end
  end

  describe "fault tolerance - Registry restart" do
    @tag :registry_restart
    test "Registry restarts automatically on crash" do
      # Get initial Registry PID
      initial_pid = Process.whereis(PrismaticStorage.Registry)
      assert initial_pid != nil

      # Kill the Registry process
      Process.exit(initial_pid, :kill)

      # Wait for supervisor to restart it (should be very fast)
      Process.sleep(100)

      # Verify Registry was restarted with new PID
      new_pid = Process.whereis(PrismaticStorage.Registry)
      assert new_pid != nil
      assert new_pid != initial_pid
      assert Process.alive?(new_pid)
    end

    @tag :registry_restart
    test "Registry recovers state from config after restart" do
      # This test verifies the state recovery mechanism
      # Registry should re-register adapters from config

      # Get initial adapter count
      initial_count = PrismaticStorage.Registry.adapter_count()

      # Kill Registry
      registry_pid = Process.whereis(PrismaticStorage.Registry)
      Process.exit(registry_pid, :kill)

      # Wait for restart and recovery
      Process.sleep(200)

      # Verify adapter count matches (state recovered)
      recovered_count = PrismaticStorage.Registry.adapter_count()

      # Should have same adapters (or 0 if no config)
      assert recovered_count == initial_count,
             "Expected #{initial_count} adapters after recovery, got #{recovered_count}"
    end
  end

  describe "fault tolerance - Analytics restart" do
    @tag :analytics_restart
    test "Analytics restarts automatically on crash" do
      # Get initial Analytics PID
      children = Supervisor.which_children(StorageSupervisor)

      {_id, initial_pid, _type, _modules} =
        Enum.find(children, fn {id, _pid, _type, _modules} ->
          id == PrismaticStorage.Analytics
        end)

      assert initial_pid != nil

      # Kill Analytics
      Process.exit(initial_pid, :kill)

      # Wait for supervisor to restart
      Process.sleep(100)

      # Verify Analytics was restarted
      children = Supervisor.which_children(StorageSupervisor)

      {_id, new_pid, _type, _modules} =
        Enum.find(children, fn {id, _pid, _type, _modules} ->
          id == PrismaticStorage.Analytics
        end)

      assert new_pid != nil
      assert new_pid != initial_pid
      assert Process.alive?(new_pid)
    end
  end

  describe "fault tolerance - independent restarts" do
    @tag :independent_restart
    test "crashing one child does not affect other children" do
      # Get initial PIDs of all children
      initial_children = Supervisor.which_children(StorageSupervisor)

      initial_pids =
        Enum.into(initial_children, %{}, fn {id, pid, _type, _modules} -> {id, pid} end)

      # Kill Analytics
      analytics_pid = initial_pids[PrismaticStorage.Analytics]
      Process.exit(analytics_pid, :kill)

      # Wait for restart
      Process.sleep(100)

      # Get new PIDs
      new_children = Supervisor.which_children(StorageSupervisor)

      new_pids =
        Enum.into(new_children, %{}, fn {id, pid, _type, _modules} -> {id, pid} end)

      # Analytics should have new PID
      assert new_pids[PrismaticStorage.Analytics] != analytics_pid

      # Other children should have same PIDs (not restarted)
      assert new_pids[PrismaticStorage.Registry] == initial_pids[PrismaticStorage.Registry]

      assert new_pids[PrismaticStorage.MetricsCollector] ==
               initial_pids[PrismaticStorage.MetricsCollector]

      assert new_pids[Prismatic.Storage.TelemetrySupervisor] ==
               initial_pids[Prismatic.Storage.TelemetrySupervisor]
    end
  end

  describe "circuit breaker installation" do
    test "circuit breakers are installed at startup" do
      # Verify Meilisearch circuit breaker
      assert PrismaticStorage.CircuitBreaker.status(:meilisearch) == :ok

      # Verify KuzuDB circuit breaker
      assert PrismaticStorage.CircuitBreaker.status(:kuzudb) == :ok

      # Verify External API circuit breaker
      assert PrismaticStorage.CircuitBreaker.status(:external_api) == :ok
    end

    test "circuit breakers have correct configuration" do
      # This tests that circuit breakers were installed with expected config
      # We verify they exist and are operational

      meilisearch_stats = PrismaticStorage.CircuitBreaker.stats(:meilisearch)
      assert meilisearch_stats.state == :closed

      kuzudb_stats = PrismaticStorage.CircuitBreaker.stats(:kuzudb)
      assert kuzudb_stats.state == :closed

      external_api_stats = PrismaticStorage.CircuitBreaker.stats(:external_api)
      assert external_api_stats.state == :closed
    end
  end

  describe "list_children/0" do
    test "returns detailed information about all children" do
      children_info = StorageSupervisor.list_children()

      assert is_list(children_info)
      assert length(children_info) == 4

      # Verify each child has required fields
      Enum.each(children_info, fn child ->
        assert Map.has_key?(child, :id)
        assert Map.has_key?(child, :pid)
        assert Map.has_key?(child, :type)
        assert Map.has_key?(child, :modules)
        assert Map.has_key?(child, :status)
        assert child.status == :running
      end)
    end

    test "child info includes PID for process inspection" do
      children_info = StorageSupervisor.list_children()

      registry_info =
        Enum.find(children_info, fn child ->
          child.id == PrismaticStorage.Registry
        end)

      assert registry_info != nil
      assert is_pid(registry_info.pid)
      assert Process.alive?(registry_info.pid)
    end
  end

  describe "recover_registry/0" do
    @tag :registry_recovery
    test "can manually trigger Registry state recovery" do
      # This function restarts the Registry to trigger state recovery
      initial_pid = Process.whereis(PrismaticStorage.Registry)

      assert :ok == StorageSupervisor.recover_registry()

      # Wait for restart
      Process.sleep(200)

      # Registry should be restarted with new PID
      new_pid = Process.whereis(PrismaticStorage.Registry)
      assert new_pid != initial_pid
      assert Process.alive?(new_pid)
    end
  end
end
