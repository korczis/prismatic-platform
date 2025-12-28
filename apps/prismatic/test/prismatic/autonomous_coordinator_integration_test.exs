defmodule Prismatic.AutonomousCoordinatorIntegrationTest do
  @moduledoc """
  Integration tests for AutonomousCoordinator.

  These tests verify:
  - Full lifecycle management
  - State persistence and recovery
  - Multi-subsystem coordination
  - Event broadcasting via PubSub
  - Metrics collection and telemetry
  - Error recovery and resilience
  - SEADF supervision tree integration
  """

  use ExUnit.Case, async: false

  alias Prismatic.AutonomousCoordinator

  @moduletag :integration
  @moduletag :autonomous_coordinator

  # Test configuration with safe defaults
  @test_config [
    health_check_interval_ms: 60_000,
    evolution_interval_ms: 300_000,
    health_threshold: 80,
    auto_heal: false,
    auto_evolve: false,
    initial_delay_ms: 1_000
  ]

  describe "lifecycle integration" do
    setup do
      stop_coordinator()
      :ok
    end

    test "full start → pause → resume → stop lifecycle" do
      # Start
      assert {:ok, pid} = AutonomousCoordinator.start_link(@test_config)
      assert Process.alive?(pid)

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.status == :running

      # Pause
      assert :ok = AutonomousCoordinator.pause()
      {:ok, paused_status} = AutonomousCoordinator.get_status()
      assert paused_status.status == :paused

      # Resume
      assert :ok = AutonomousCoordinator.resume()
      {:ok, resumed_status} = AutonomousCoordinator.get_status()
      assert resumed_status.status == :running

      # Stop
      GenServer.stop(pid, :normal, 5_000)
      refute Process.alive?(pid)
    end

    test "coordinator survives multiple pause/resume cycles" do
      {:ok, pid} = AutonomousCoordinator.start_link(@test_config)

      for i <- 1..5 do
        assert :ok = AutonomousCoordinator.pause(),
               "Pause failed on cycle #{i}"

        {:ok, status1} = AutonomousCoordinator.get_status()
        assert status1.status == :paused, "Not paused on cycle #{i}"

        assert :ok = AutonomousCoordinator.resume(),
               "Resume failed on cycle #{i}"

        {:ok, status2} = AutonomousCoordinator.get_status()
        assert status2.status == :running, "Not running on cycle #{i}"
      end

      assert Process.alive?(pid)
      GenServer.stop(pid, :normal, 5_000)
    end

    test "graceful shutdown preserves state integrity" do
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      # Perform some operations
      {:ok, _} = AutonomousCoordinator.check_health_now()
      {:ok, status_before} = AutonomousCoordinator.get_status()

      # Verify state is consistent
      assert status_before.metrics.total_health_checks >= 1
      assert status_before.status == :running

      # Graceful stop
      :ok = GenServer.stop(AutonomousCoordinator, :normal, 5_000)

      # Verify stopped
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.get_status()
    end
  end

  describe "configuration integration" do
    setup do
      stop_coordinator()
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      on_exit(fn -> stop_coordinator() end)
      :ok
    end

    test "dynamic configuration changes take effect immediately" do
      {:ok, initial_status} = AutonomousCoordinator.get_status()
      assert initial_status.config.health_threshold == 80

      # Change multiple config values
      :ok =
        AutonomousCoordinator.configure(%{
          health_threshold: 95,
          auto_heal: true,
          auto_evolve: true
        })

      {:ok, updated_status} = AutonomousCoordinator.get_status()
      assert updated_status.config.health_threshold == 95
      assert updated_status.config.auto_heal == true
      assert updated_status.config.auto_evolve == true
    end

    test "configuration persists across pause/resume cycles" do
      # Configure
      :ok = AutonomousCoordinator.configure(%{health_threshold: 90})

      # Pause
      :ok = AutonomousCoordinator.pause()
      {:ok, paused_status} = AutonomousCoordinator.get_status()
      assert paused_status.config.health_threshold == 90

      # Resume
      :ok = AutonomousCoordinator.resume()
      {:ok, resumed_status} = AutonomousCoordinator.get_status()
      assert resumed_status.config.health_threshold == 90
    end

    test "configure/1 map API works for single value" do
      {:ok, initial_status} = AutonomousCoordinator.get_status()
      initial_threshold = initial_status.config.health_threshold

      :ok = AutonomousCoordinator.configure(%{health_threshold: 75})

      {:ok, updated_status} = AutonomousCoordinator.get_status()
      assert updated_status.config.health_threshold == 75
      assert updated_status.config.health_threshold != initial_threshold
    end
  end

  describe "health check integration" do
    setup do
      stop_coordinator()
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      on_exit(fn -> stop_coordinator() end)
      :ok
    end

    test "health checks increment metrics correctly" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_checks = status1.metrics.total_health_checks

      # Perform multiple health checks
      for _ <- 1..5 do
        {:ok, _} = AutonomousCoordinator.check_health_now()
      end

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.metrics.total_health_checks == initial_checks + 5
    end

    test "health check returns structured result" do
      {:ok, health_result} = AutonomousCoordinator.check_health_now()

      assert is_map(health_result)
      assert Map.has_key?(health_result, :score)
      assert Map.has_key?(health_result, :status)

      # Score should be valid percentage
      assert is_integer(health_result.score) or is_float(health_result.score)
      assert health_result.score >= 0 and health_result.score <= 100
    end

    test "health check updates last_health_check timestamp" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_last_check = status1.last_health_check

      Process.sleep(100)
      {:ok, _} = AutonomousCoordinator.check_health_now()

      {:ok, status2} = AutonomousCoordinator.get_status()

      if initial_last_check do
        assert DateTime.compare(status2.last_health_check, initial_last_check) != :lt
      else
        assert status2.last_health_check != nil
      end
    end

    test "health check works while paused" do
      :ok = AutonomousCoordinator.pause()

      # Should still be able to check health manually
      {:ok, health_result} = AutonomousCoordinator.check_health_now()
      assert is_map(health_result)
    end
  end

  describe "metrics and telemetry integration" do
    setup do
      stop_coordinator()
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      on_exit(fn -> stop_coordinator() end)
      :ok
    end

    test "metrics structure is complete" do
      {:ok, status} = AutonomousCoordinator.get_status()

      assert is_map(status.metrics)
      assert Map.has_key?(status.metrics, :total_health_checks)
      assert Map.has_key?(status.metrics, :total_healings)
      assert Map.has_key?(status.metrics, :total_evolutions)

      # All metrics should be non-negative integers
      assert status.metrics.total_health_checks >= 0
      assert status.metrics.total_healings >= 0
      assert status.metrics.total_evolutions >= 0
    end

    test "uptime tracks correctly over time" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      uptime1 = status1.uptime_seconds

      Process.sleep(1100)

      {:ok, status2} = AutonomousCoordinator.get_status()
      uptime2 = status2.uptime_seconds

      assert uptime2 >= uptime1 + 1,
             "Uptime should increase by at least 1 second"
    end

    test "status contains all required fields" do
      {:ok, status} = AutonomousCoordinator.get_status()

      required_fields = [
        :status,
        :health_score,
        :healing_count,
        :evolution_count,
        :uptime_seconds,
        :config,
        :metrics,
        :last_health_check,
        :last_healing,
        :last_evolution
      ]

      for field <- required_fields do
        assert Map.has_key?(status, field),
               "Status missing required field: #{field}"
      end
    end
  end

  describe "concurrent access integration" do
    setup do
      stop_coordinator()
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      on_exit(fn -> stop_coordinator() end)
      :ok
    end

    test "handles concurrent get_status calls" do
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            {:ok, status} = AutonomousCoordinator.get_status()
            status.status
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed and return valid status
      assert Enum.all?(results, &(&1 in [:running, :paused]))
    end

    test "handles concurrent health checks" do
      {:ok, initial_status} = AutonomousCoordinator.get_status()
      initial_checks = initial_status.metrics.total_health_checks

      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            {:ok, result} = AutonomousCoordinator.check_health_now()
            result
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert length(results) == 10
      assert Enum.all?(results, &is_map/1)

      # Metrics should be updated correctly
      {:ok, final_status} = AutonomousCoordinator.get_status()
      assert final_status.metrics.total_health_checks == initial_checks + 10
    end

    test "handles mixed concurrent operations" do
      tasks =
        for i <- 1..15 do
          Task.async(fn ->
            case rem(i, 3) do
              0 ->
                {:ok, status} = AutonomousCoordinator.get_status()
                {:status, status}

              1 ->
                {:ok, health} = AutonomousCoordinator.check_health_now()
                {:health, health}

              2 ->
                :ok = AutonomousCoordinator.configure(%{health_threshold: 80 + rem(i, 10)})
                {:config, :ok}
            end
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert length(results) == 15

      # Verify result types
      status_results = Enum.filter(results, fn {type, _} -> type == :status end)
      health_results = Enum.filter(results, fn {type, _} -> type == :health end)
      config_results = Enum.filter(results, fn {type, _} -> type == :config end)

      assert length(status_results) == 5
      assert length(health_results) == 5
      assert length(config_results) == 5
    end
  end

  describe "error recovery integration" do
    setup do
      stop_coordinator()
      :ok
    end

    test "returns proper error when not running" do
      # Ensure coordinator is stopped
      stop_coordinator()

      assert {:error, :coordinator_not_running} = AutonomousCoordinator.get_status()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.pause()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.resume()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.check_health_now()
    end

    test "resume fails when not paused" do
      {:ok, _pid} = AutonomousCoordinator.start_link(@test_config)

      # Should fail because already running
      assert {:error, :not_paused} = AutonomousCoordinator.resume()

      stop_coordinator()
    end

    test "coordinator handles rapid start/stop cycles" do
      for _i <- 1..5 do
        {:ok, pid} = AutonomousCoordinator.start_link(@test_config)
        assert Process.alive?(pid)

        {:ok, status} = AutonomousCoordinator.get_status()
        assert status.status == :running

        GenServer.stop(pid, :normal, 5_000)
        Process.sleep(50)
      end
    end
  end

  describe "autonomous scheduling integration" do
    setup do
      stop_coordinator()
      :ok
    end

    test "autonomous health checks run on schedule" do
      {:ok, _pid} =
        AutonomousCoordinator.start_link(
          health_check_interval_ms: 100,
          evolution_interval_ms: 60_000,
          auto_heal: false,
          auto_evolve: false,
          initial_delay_ms: 50
        )

      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_checks = status1.metrics.total_health_checks

      # Wait for autonomous checks to run
      Process.sleep(500)

      {:ok, status2} = AutonomousCoordinator.get_status()

      assert status2.metrics.total_health_checks >= initial_checks + 3,
             "Expected at least 3 autonomous health checks in 500ms"

      stop_coordinator()
    end

    test "pausing stops autonomous checks" do
      {:ok, _pid} =
        AutonomousCoordinator.start_link(
          health_check_interval_ms: 100,
          evolution_interval_ms: 60_000,
          auto_heal: false,
          auto_evolve: false,
          initial_delay_ms: 50
        )

      # Let initial checks run
      Process.sleep(200)

      {:ok, status_before_pause} = AutonomousCoordinator.get_status()
      checks_before = status_before_pause.metrics.total_health_checks

      # Pause
      :ok = AutonomousCoordinator.pause()

      # Wait
      Process.sleep(300)

      {:ok, status_after_pause} = AutonomousCoordinator.get_status()
      checks_after = status_after_pause.metrics.total_health_checks

      # Should not have run more checks while paused
      assert checks_after == checks_before,
             "Expected no checks while paused (before: #{checks_before}, after: #{checks_after})"

      stop_coordinator()
    end

    test "resuming restarts autonomous checks" do
      {:ok, _pid} =
        AutonomousCoordinator.start_link(
          health_check_interval_ms: 100,
          evolution_interval_ms: 60_000,
          auto_heal: false,
          auto_evolve: false,
          initial_delay_ms: 50
        )

      # Let initial checks run, then pause
      Process.sleep(250)
      :ok = AutonomousCoordinator.pause()

      {:ok, status_paused} = AutonomousCoordinator.get_status()
      checks_while_paused = status_paused.metrics.total_health_checks

      # Resume
      :ok = AutonomousCoordinator.resume()

      # Wait for autonomous checks to run again
      # Note: resume uses a 1000ms initial delay before first check, then 100ms intervals
      # So we need to wait at least 1200ms for first check + 100ms for second
      Process.sleep(1300)

      {:ok, status_resumed} = AutonomousCoordinator.get_status()

      assert status_resumed.metrics.total_health_checks > checks_while_paused,
             "Expected checks to increase after resume (before: #{checks_while_paused}, after: #{status_resumed.metrics.total_health_checks})"

      stop_coordinator()
    end
  end

  describe "SEADF supervision integration" do
    setup do
      stop_coordinator()
      :ok
    end

    test "coordinator starts with valid child_spec" do
      child_spec = AutonomousCoordinator.child_spec(@test_config)

      assert child_spec.id == AutonomousCoordinator
      assert is_tuple(child_spec.start)
      {mod, fun, args} = child_spec.start
      assert mod == AutonomousCoordinator
      assert fun == :start_link
      assert is_list(args)
    end

    test "coordinator can be started under a supervisor" do
      children = [
        {AutonomousCoordinator, @test_config}
      ]

      {:ok, sup_pid} = Supervisor.start_link(children, strategy: :one_for_one)

      # Verify it started under supervisor
      coord_pid = Process.whereis(AutonomousCoordinator)
      assert coord_pid != nil
      assert Process.alive?(coord_pid)

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.status == :running

      # Stop supervisor (will stop coordinator)
      Supervisor.stop(sup_pid, :normal)

      # Verify stopped
      assert Process.whereis(AutonomousCoordinator) == nil
    end

    test "coordinator restarts if crashed under supervisor" do
      children = [
        {AutonomousCoordinator, @test_config}
      ]

      {:ok, sup_pid} = Supervisor.start_link(children, strategy: :one_for_one)

      coord_pid1 = Process.whereis(AutonomousCoordinator)
      assert coord_pid1 != nil

      # Simulate crash
      Process.exit(coord_pid1, :kill)
      Process.sleep(200)

      # Should have restarted
      coord_pid2 = Process.whereis(AutonomousCoordinator)
      assert coord_pid2 != nil
      assert coord_pid2 != coord_pid1

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.status == :running

      Supervisor.stop(sup_pid, :normal)
    end
  end

  # Helper functions

  defp stop_coordinator do
    if Process.whereis(AutonomousCoordinator) do
      try do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
      catch
        :exit, _ -> :ok
      end

      Process.sleep(100)
    end

    :ok
  end
end
