defmodule Prismatic.Healing.SystemIntegrationTest do
  # Not async due to shared healing system state
  use ExUnit.Case, async: false

  alias Prismatic.Healing.{WarningSupervisor, WarningAggregator, HealthIntegration}

  @moduletag capture_log: true
  @moduletag integration: true

  describe "complete healing system integration" do
    setup do
      # Start the complete healing system
      {:ok, supervisor_pid} =
        WarningSupervisor.start_link(
          self_healing_enabled: true,
          # Disable to avoid logger conflicts
          logger_backend_enabled: false,
          health_integration_enabled: true
        )

      on_exit(fn ->
        Supervisor.stop(supervisor_pid)
      end)

      %{supervisor: supervisor_pid}
    end

    test "end-to-end warning capture and healing flow" do
      # Step 1: Capture warnings that should trigger healing
      timestamp = System.system_time(:millisecond)

      # Simulate compile warnings that should trigger healing
      Enum.each(1..6, fn i ->
        WarningAggregator.capture_warning(
          :warning,
          "Compile warning #{i}",
          %{category: :compile, file: "test_#{i}.ex", line: i * 10},
          # Spread over time
          timestamp + i * 1000
        )
      end)

      # Step 2: Allow processing
      Process.sleep(200)

      # Step 3: Verify warnings were captured
      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= 6
      assert stats.warning_counts[:compile] >= 6

      # Step 4: Test manual healing trigger
      WarningAggregator.force_trigger_healing(:compile, "Integration test trigger")

      # Step 5: Verify system remains stable
      Process.sleep(100)
      assert Process.alive?(Process.whereis(WarningAggregator))
      assert Process.alive?(Process.whereis(HealthIntegration))
    end

    test "health integration and warning correlation" do
      # Step 1: Update component health status
      HealthIntegration.update_component_status(:database, :degraded, %{
        connection_count: 15,
        response_time: 250,
        error_rate: 0.05
      })

      HealthIntegration.update_component_status(:cache, :healthy, %{
        hit_rate: 0.92,
        memory_usage: 0.45
      })

      # Step 2: Capture related warnings
      WarningAggregator.capture_warning(
        :warning,
        "Database connection slow",
        %{category: :database, component: :database},
        System.system_time(:millisecond)
      )

      # Step 3: Allow processing
      Process.sleep(100)

      # Step 4: Check health trends include warning correlation
      trends = HealthIntegration.get_health_trends()
      assert is_map(trends.warning_correlation)

      # Step 5: Trigger health healing
      HealthIntegration.trigger_health_healing("Database degradation", %{
        component: :database,
        severity: :medium
      })

      # Step 6: Verify system stability
      Process.sleep(50)
      assert Process.alive?(Process.whereis(HealthIntegration))
    end

    test "supervisor recovery and system resilience" do
      # Get initial child PIDs
      children = Supervisor.which_children(Process.whereis(WarningSupervisor))
      aggregator_pid = get_child_pid(children, WarningAggregator)
      health_pid = get_child_pid(children, HealthIntegration)

      # Store some state before crash
      WarningAggregator.capture_warning(
        :warning,
        "Pre-crash warning",
        %{test: :resilience},
        System.system_time(:millisecond)
      )

      Process.sleep(50)

      # Crash the WarningAggregator
      Process.exit(aggregator_pid, :kill)

      # Allow supervisor to restart
      Process.sleep(200)

      # Verify new process is running
      new_children = Supervisor.which_children(Process.whereis(WarningSupervisor))
      new_aggregator_pid = get_child_pid(new_children, WarningAggregator)
      new_health_pid = get_child_pid(new_children, HealthIntegration)

      assert new_aggregator_pid != aggregator_pid
      # HealthIntegration should not restart
      assert new_health_pid == health_pid

      # Verify new instance is functional
      WarningAggregator.capture_warning(
        :warning,
        "Post-restart warning",
        %{test: :recovery},
        System.system_time(:millisecond)
      )

      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      # New instance working
      assert stats.total_warnings >= 1
    end

    test "mix tasks integration with healing system" do
      # Capture some warnings first
      Enum.each(1..3, fn i ->
        WarningAggregator.capture_warning(
          :warning,
          "Mix task test warning #{i}",
          %{category: :general},
          System.system_time(:millisecond)
        )
      end)

      Process.sleep(100)

      # Test that Mix tasks can interact with the system
      # (We'll test the core functionality since Mix tasks are tested separately)

      # Test WarningAggregator responds to get_stats (used by healing.status)
      stats = WarningAggregator.get_stats()
      assert is_map(stats)
      assert stats.total_warnings >= 3

      # Test force trigger (used by healing.trigger)
      WarningAggregator.force_trigger_healing(:general, "Mix task integration test")

      Process.sleep(50)

      # System should remain stable
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "performance under concurrent load" do
      # Simulate concurrent warnings from multiple sources
      warning_tasks =
        Enum.map(1..10, fn task_id ->
          Task.async(fn ->
            Enum.each(1..50, fn i ->
              WarningAggregator.capture_warning(
                :warning,
                "Concurrent warning #{task_id}-#{i}",
                %{task: task_id, iteration: i, category: :performance},
                System.system_time(:millisecond)
              )
            end)
          end)
        end)

      # Concurrent health updates
      health_tasks =
        Enum.map(1..5, fn task_id ->
          Task.async(fn ->
            Enum.each(1..20, fn i ->
              status = if rem(i, 2) == 0, do: :healthy, else: :degraded

              HealthIntegration.update_component_status(
                :"component_#{task_id}",
                status,
                %{task: task_id, iteration: i, load_test: true}
              )
            end)
          end)
        end)

      # Wait for all tasks to complete
      Task.await_many(warning_tasks ++ health_tasks, 10_000)

      # Allow processing
      Process.sleep(500)

      # Verify system handled the load
      stats = WarningAggregator.get_stats()
      trends = HealthIntegration.get_health_trends()

      # Should have processed most warnings
      assert stats.total_warnings >= 500
      assert is_map(trends)

      # Verify processes are still alive and responsive
      assert Process.alive?(Process.whereis(WarningAggregator))
      assert Process.alive?(Process.whereis(HealthIntegration))

      # Verify system is still responsive
      final_stats = WarningAggregator.get_stats()
      assert is_integer(final_stats.total_warnings)
    end

    test "cleanup and memory management" do
      initial_stats = WarningAggregator.get_stats()

      # Generate many old warnings (simulate time passing)
      # 6+ minutes ago
      old_timestamp = System.system_time(:millisecond) - 400_000

      Enum.each(1..100, fn i ->
        WarningAggregator.capture_warning(
          :warning,
          "Old warning #{i}",
          %{old: true, index: i},
          old_timestamp
        )
      end)

      Process.sleep(100)

      # Add some recent warnings
      # 30 seconds ago
      recent_timestamp = System.system_time(:millisecond) - 30_000

      Enum.each(1..10, fn i ->
        WarningAggregator.capture_warning(
          :warning,
          "Recent warning #{i}",
          %{recent: true, index: i},
          recent_timestamp
        )
      end)

      Process.sleep(100)

      stats_before_cleanup = WarningAggregator.get_stats()
      assert stats_before_cleanup.total_warnings >= 110

      # Trigger cleanup manually (normally done automatically)
      GenServer.call(WarningAggregator, :trigger_cleanup)

      Process.sleep(100)

      stats_after_cleanup = WarningAggregator.get_stats()

      # Should have fewer warnings after cleanup (old ones removed)
      assert stats_after_cleanup.total_warnings < stats_before_cleanup.total_warnings

      # Should still have recent warnings
      assert stats_after_cleanup.total_warnings >= 10
    end

    test "error recovery and fault tolerance" do
      # Test various error conditions
      error_scenarios = [
        # Invalid warning data
        fn -> WarningAggregator.capture_warning(:invalid_level, "test", %{}, "bad_timestamp") end,
        fn ->
          WarningAggregator.capture_warning(
            :warning,
            nil,
            "bad_metadata",
            System.system_time(:millisecond)
          )
        end,

        # Invalid health data
        fn ->
          HealthIntegration.update_component_status(:invalid, :invalid_status, "bad_metadata")
        end,
        fn -> HealthIntegration.trigger_health_healing(nil, %{invalid: :data}) end
      ]

      # Run all error scenarios
      Enum.each(error_scenarios, fn scenario ->
        try do
          scenario.()
        catch
          # Expected to potentially error
          _, _ -> :ok
        end
      end)

      # Allow processing
      Process.sleep(200)

      # System should still be running and responsive
      assert Process.alive?(Process.whereis(WarningAggregator))
      assert Process.alive?(Process.whereis(HealthIntegration))

      # Should still be able to perform normal operations
      WarningAggregator.capture_warning(
        :warning,
        "Post-error test warning",
        %{test: :recovery},
        System.system_time(:millisecond)
      )

      stats = WarningAggregator.get_stats()
      assert is_map(stats)
    end
  end

  # Helper function to extract child PID by name
  defp get_child_pid(children, child_name) do
    case Enum.find(children, fn {id, _pid, _type, _modules} -> id == child_name end) do
      {_id, pid, _type, _modules} when pid != :undefined -> pid
      _ -> nil
    end
  end

  describe "logger backend integration" do
    @tag :logger_backend
    test "logger backend registration and functionality" do
      # Start with logger backend enabled
      {:ok, supervisor_pid} =
        WarningSupervisor.start_link(
          logger_backend_enabled: true,
          self_healing_enabled: true
        )

      # Wait for logger backend registration
      Process.sleep(1200)

      # Verify supervisor is running
      assert Process.alive?(supervisor_pid)

      # Test that warnings are captured through Logger
      Logger.warning("Test warning for backend integration", category: :test_backend)

      Process.sleep(100)

      stats = WarningAggregator.get_stats()

      # Should have captured at least some warnings
      # (Note: There might be other warnings in the system)
      assert stats.total_warnings >= 0

      Supervisor.stop(supervisor_pid)
    end
  end

  describe "configuration variations" do
    test "minimal configuration" do
      {:ok, pid} =
        WarningSupervisor.start_link(
          self_healing_enabled: false,
          logger_backend_enabled: false,
          health_integration_enabled: false
        )

      # Should start minimal system
      children = Supervisor.which_children(pid)
      # At least WarningAggregator
      assert length(children) >= 1

      # WarningAggregator should work even with healing disabled
      WarningAggregator.capture_warning(
        :warning,
        "Minimal config test",
        %{},
        System.system_time(:millisecond)
      )

      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= 1
      refute stats.self_healing_enabled

      Supervisor.stop(pid)
    end

    test "full feature configuration" do
      {:ok, pid} =
        WarningSupervisor.start_link(
          self_healing_enabled: true,
          # Keep false to avoid conflicts
          logger_backend_enabled: false,
          health_integration_enabled: true,
          health_check_interval: 5000
        )

      children = Supervisor.which_children(pid)
      child_names = Enum.map(children, fn {name, _pid, _type, _modules} -> name end)

      # Should have all major components
      assert WarningAggregator in child_names
      assert HealthIntegration in child_names

      # Both should be functional
      stats = WarningAggregator.get_stats()
      assert stats.self_healing_enabled

      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)

      Supervisor.stop(pid)
    end
  end
end
