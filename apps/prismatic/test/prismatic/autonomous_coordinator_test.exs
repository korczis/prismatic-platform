defmodule Prismatic.AutonomousCoordinatorTest do
  @moduledoc """
  Tests for the Autonomous Coordinator GenServer.

  The AutonomousCoordinator provides fully autonomous platform maintenance by:
  - Continuously monitoring platform health
  - Automatically triggering self-healing when issues are detected
  - Automatically triggering evolution when opportunities are identified
  - Creating feedback loops between healing and evolution
  """

  use ExUnit.Case, async: false

  alias Prismatic.AutonomousCoordinator

  @moduletag :autonomous_coordinator

  describe "start_link/1" do
    test "starts the coordinator with default configuration" do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      assert {:ok, pid} = AutonomousCoordinator.start_link([])
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(AutonomousCoordinator, :normal, 5_000)
    end

    test "starts with custom configuration" do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      opts = [
        health_check_interval_ms: 60_000,
        evolution_interval_ms: 600_000,
        health_threshold: 90,
        auto_heal: false,
        auto_evolve: false
      ]

      assert {:ok, pid} = AutonomousCoordinator.start_link(opts)
      assert Process.alive?(pid)

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.config.health_check_interval_ms == 60_000
      assert status.config.evolution_interval_ms == 600_000
      assert status.config.health_threshold == 90
      assert status.config.auto_heal == false
      assert status.config.auto_evolve == false

      # Clean up
      GenServer.stop(AutonomousCoordinator, :normal, 5_000)
    end
  end

  describe "get_status/0" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "returns current status" do
      {:ok, status} = AutonomousCoordinator.get_status()

      assert status.status == :running
      assert status.health_score == 100
      assert status.healing_count == 0
      assert status.evolution_count == 0
      assert is_integer(status.uptime_seconds)
      assert is_map(status.config)
      assert is_map(status.metrics)
    end

    test "tracks uptime correctly" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      Process.sleep(1100)
      {:ok, status2} = AutonomousCoordinator.get_status()

      assert status2.uptime_seconds >= status1.uptime_seconds + 1
    end
  end

  describe "pause/0 and resume/0" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "pause stops autonomous operations" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      assert status1.status == :running

      :ok = AutonomousCoordinator.pause()

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.status == :paused
    end

    test "resume restarts autonomous operations" do
      :ok = AutonomousCoordinator.pause()
      {:ok, status1} = AutonomousCoordinator.get_status()
      assert status1.status == :paused

      :ok = AutonomousCoordinator.resume()

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.status == :running
    end

    test "resume fails when not paused" do
      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.status == :running

      assert {:error, :not_paused} = AutonomousCoordinator.resume()
    end
  end

  describe "check_health_now/0" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "performs immediate health check" do
      {:ok, health_result} = AutonomousCoordinator.check_health_now()

      assert is_map(health_result)
      assert Map.has_key?(health_result, :score)
      assert Map.has_key?(health_result, :status)
    end

    test "updates metrics after health check" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_checks = status1.metrics.total_health_checks

      {:ok, _health_result} = AutonomousCoordinator.check_health_now()

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.metrics.total_health_checks == initial_checks + 1
    end
  end

  describe "configure/1" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "updates configuration dynamically" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      original_threshold = status1.config.health_threshold

      :ok = AutonomousCoordinator.configure(%{health_threshold: 95})

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.config.health_threshold == 95
      assert status2.config.health_threshold != original_threshold
    end

    test "can disable auto_heal" do
      :ok = AutonomousCoordinator.configure(%{auto_heal: false})

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.config.auto_heal == false
    end

    test "can disable auto_evolve" do
      :ok = AutonomousCoordinator.configure(%{auto_evolve: false})

      {:ok, status} = AutonomousCoordinator.get_status()
      assert status.config.auto_evolve == false
    end
  end

  describe "heal_now/0" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "performs immediate healing cycle" do
      {:ok, healing_result} = AutonomousCoordinator.heal_now()

      assert is_map(healing_result)
      assert Map.has_key?(healing_result, :status)
    end

    test "updates healing count after heal" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_count = status1.healing_count

      {:ok, _healing_result} = AutonomousCoordinator.heal_now()

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.healing_count == initial_count + 1
    end
  end

  describe "evolve_now/0" do
    setup do
      # Stop if already running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      {:ok, _pid} = AutonomousCoordinator.start_link([])

      on_exit(fn ->
        if Process.whereis(AutonomousCoordinator) do
          GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        end
      end)

      :ok
    end

    test "performs immediate evolution cycle" do
      {:ok, evolution_result} = AutonomousCoordinator.evolve_now()

      assert is_map(evolution_result)
      assert Map.has_key?(evolution_result, :status)
    end

    test "updates evolution count after evolve" do
      {:ok, status1} = AutonomousCoordinator.get_status()
      initial_count = status1.evolution_count

      {:ok, _evolution_result} = AutonomousCoordinator.evolve_now()

      {:ok, status2} = AutonomousCoordinator.get_status()
      assert status2.evolution_count == initial_count + 1
    end
  end

  describe "error handling" do
    test "returns error when coordinator not running" do
      # Ensure coordinator is not running
      if Process.whereis(AutonomousCoordinator) do
        GenServer.stop(AutonomousCoordinator, :normal, 5_000)
        Process.sleep(100)
      end

      assert {:error, :coordinator_not_running} = AutonomousCoordinator.get_status()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.pause()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.resume()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.check_health_now()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.evolve_now()
      assert {:error, :coordinator_not_running} = AutonomousCoordinator.heal_now()
    end
  end
end
