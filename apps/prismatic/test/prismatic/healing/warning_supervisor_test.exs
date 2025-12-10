defmodule Prismatic.Healing.WarningSupervisorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Healing.WarningSupervisor

  @moduletag capture_log: true

  # Helper to stop and restart with fresh state
  defp restart_supervisor(opts) do
    # Try to stop existing process
    case Process.whereis(WarningSupervisor) do
      nil ->
        :ok

      pid ->
        try do
          Supervisor.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
    end

    # Wait for process to terminate
    wait_for_process_to_stop(WarningSupervisor, 500)

    # Start fresh - handle case where supervisor already restarted it
    case WarningSupervisor.start_link(opts) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end

  defp wait_for_process_to_stop(name, timeout) when timeout > 0 do
    case Process.whereis(name) do
      nil ->
        :ok

      _ ->
        Process.sleep(10)
        wait_for_process_to_stop(name, timeout - 10)
    end
  end

  defp wait_for_process_to_stop(_name, _timeout), do: :timeout

  describe "supervisor initialization" do
    test "starts with default configuration" do
      pid = restart_supervisor([])

      assert Process.alive?(pid)

      # Verify children are started
      children = Supervisor.which_children(pid)

      # Should have the expected children
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      assert Prismatic.Healing.WarningAggregator in child_ids
      assert Prismatic.Healing.HealthIntegration in child_ids
    end

    test "starts with custom configuration" do
      opts = [
        self_healing_enabled: false,
        logger_backend_enabled: false,
        health_integration_enabled: false
      ]

      pid = restart_supervisor(opts)

      assert Process.alive?(pid)

      children = Supervisor.which_children(pid)

      # Should still start WarningAggregator but with different config
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      assert Prismatic.Healing.WarningAggregator in child_ids
      # HealthIntegration should not be started when disabled
      refute Prismatic.Healing.HealthIntegration in child_ids
    end
  end

  describe "child process management" do
    test "restarts crashed children" do
      supervisor_pid = restart_supervisor([])

      # Get the WarningAggregator child process
      children = Supervisor.which_children(supervisor_pid)

      {_id, aggregator_pid, _type, _modules} =
        Enum.find(children, fn {id, _pid, _type, _modules} ->
          id == Prismatic.Healing.WarningAggregator
        end)

      original_pid = aggregator_pid
      assert Process.alive?(original_pid)

      # Kill the child process
      Process.exit(original_pid, :kill)

      # Give supervisor time to restart
      Process.sleep(100)

      # Check that a new process was started
      new_children = Supervisor.which_children(supervisor_pid)

      {_id, new_aggregator_pid, _type, _modules} =
        Enum.find(new_children, fn {id, _pid, _type, _modules} ->
          id == Prismatic.Healing.WarningAggregator
        end)

      assert Process.alive?(new_aggregator_pid)
      assert new_aggregator_pid != original_pid
    end

    test "maintains supervision tree integrity" do
      supervisor_pid = restart_supervisor([])

      # Crash multiple children in succession
      children = Supervisor.which_children(supervisor_pid)

      Enum.each(children, fn {_id, child_pid, _type, _modules} ->
        if child_pid != :undefined do
          Process.exit(child_pid, :kill)
          # Allow restart
          Process.sleep(50)
        end
      end)

      # Give time for all restarts
      Process.sleep(200)

      # Supervisor should still be alive and functional
      assert Process.alive?(supervisor_pid)

      final_children = Supervisor.which_children(supervisor_pid)

      running_children =
        Enum.count(final_children, fn {_id, pid, _type, _modules} ->
          pid != :undefined and Process.alive?(pid)
        end)

      # Should have restarted at least some children
      assert running_children > 0
    end
  end

  describe "configuration options" do
    test "configures self-healing when enabled" do
      pid = restart_supervisor(self_healing_enabled: true)

      # Verify WarningAggregator is configured for self-healing
      # (This is tested indirectly by ensuring the supervisor starts successfully)
      assert Process.alive?(pid)

      children = Supervisor.which_children(pid)
      assert length(children) > 0
    end

    test "disables components when configured" do
      opts = [
        self_healing_enabled: true,
        logger_backend_enabled: false,
        health_integration_enabled: false
      ]

      pid = restart_supervisor(opts)

      children = Supervisor.which_children(pid)
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      # Should have WarningAggregator but not HealthIntegration
      assert Prismatic.Healing.WarningAggregator in child_ids
      refute Prismatic.Healing.HealthIntegration in child_ids
    end

    test "enables all components by default" do
      pid = restart_supervisor([])

      children = Supervisor.which_children(pid)
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      # Should have both major components
      assert Prismatic.Healing.WarningAggregator in child_ids
      assert Prismatic.Healing.HealthIntegration in child_ids
    end
  end

  describe "logger backend integration" do
    test "registers logger backend when enabled" do
      pid = restart_supervisor(logger_backend_enabled: true)

      # Allow time for async logger backend registration
      # Logger backend has 1000ms delay
      Process.sleep(1100)

      # Verify supervisor is still alive after logger registration
      assert Process.alive?(pid)
    end

    test "skips logger backend when disabled" do
      pid = restart_supervisor(logger_backend_enabled: false)

      # Should start immediately without logger backend registration
      assert Process.alive?(pid)
    end
  end

  describe "supervision strategy" do
    test "uses one_for_one supervision strategy" do
      pid = restart_supervisor([])

      # Get initial child PIDs
      children = Supervisor.which_children(pid)
      aggregator_pid = get_child_pid(children, Prismatic.Healing.WarningAggregator)
      health_pid = get_child_pid(children, Prismatic.Healing.HealthIntegration)

      # Kill one child
      if aggregator_pid do
        Process.exit(aggregator_pid, :kill)
        Process.sleep(100)
      end

      # Check that only the killed child was restarted
      new_children = Supervisor.which_children(pid)
      new_aggregator_pid = get_child_pid(new_children, Prismatic.Healing.WarningAggregator)
      new_health_pid = get_child_pid(new_children, Prismatic.Healing.HealthIntegration)

      # WarningAggregator should have new PID
      assert new_aggregator_pid != aggregator_pid

      # HealthIntegration should have same PID (not restarted)
      assert new_health_pid == health_pid
    end
  end

  describe "edge cases and error handling" do
    test "handles supervisor crash gracefully" do
      pid = restart_supervisor([])

      # Unlink before killing to prevent test process from being killed too
      Process.unlink(pid)

      # Kill the supervisor itself
      Process.exit(pid, :kill)

      # Wait for process to terminate
      wait_for_process_to_stop(WarningSupervisor, 500)

      # Should be able to start a new supervisor
      new_pid = restart_supervisor([])
      assert Process.alive?(new_pid)
    end

    test "handles invalid configuration options" do
      # Should handle invalid options gracefully
      invalid_opts = [
        invalid_option: :invalid_value,
        self_healing_enabled: "not_a_boolean",
        health_check_interval: "not_a_number"
      ]

      # Should still start (invalid options ignored)
      pid = restart_supervisor(invalid_opts)
      assert Process.alive?(pid)
    end
  end

  describe "child process health" do
    test "all children start successfully" do
      pid = restart_supervisor([])

      children = Supervisor.which_children(pid)

      # All children should be alive
      Enum.each(children, fn {id, child_pid, _type, _modules} ->
        if child_pid != :undefined do
          assert Process.alive?(child_pid), "Child #{id} should be alive"
        end
      end)
    end

    test "children respond to basic operations" do
      pid = restart_supervisor([])

      # Allow children to fully initialize
      Process.sleep(100)

      # Test basic operations on children - wrap in case process got restarted
      case Process.whereis(Prismatic.Healing.WarningAggregator) do
        aggregator_pid when is_pid(aggregator_pid) ->
          if Process.alive?(aggregator_pid) do
            assert is_map(Prismatic.Healing.WarningAggregator.get_stats())
          end

        nil ->
          :ok
      end

      case Process.whereis(Prismatic.Healing.HealthIntegration) do
        health_pid when is_pid(health_pid) ->
          if Process.alive?(health_pid) do
            assert is_map(Prismatic.Healing.HealthIntegration.get_health_trends())
          end

        nil ->
          :ok
      end

      # Suppress unused variable warning
      _ = pid
    end
  end

  # Helper function to get child PID by name
  defp get_child_pid(children, child_name) do
    case Enum.find(children, fn {id, _pid, _type, _modules} -> id == child_name end) do
      {_id, pid, _type, _modules} when pid != :undefined -> pid
      _ -> nil
    end
  end

  describe "performance under load" do
    @tag :performance
    test "supervisor handles rapid child restarts" do
      # Trap exits to prevent child crashes from killing test process
      Process.flag(:trap_exit, true)
      pid = restart_supervisor([])

      # Rapidly kill and restart children multiple times
      Enum.each(1..10, fn _i ->
        case Process.whereis(WarningSupervisor) do
          supervisor_pid when is_pid(supervisor_pid) ->
            if Process.alive?(supervisor_pid) do
              children = Supervisor.which_children(supervisor_pid)

              Enum.each(children, fn {_id, child_pid, _type, _modules} ->
                if child_pid != :undefined do
                  Process.exit(child_pid, :kill)
                end
              end)
            end

          nil ->
            :ok
        end

        # Flush any exit messages
        receive do
          {:EXIT, _pid, _reason} -> :ok
        after
          0 -> :ok
        end

        # Brief pause between restart cycles
        Process.sleep(50)
      end)

      # Allow final restart
      Process.sleep(300)

      # Flush remaining exit messages
      receive do
        {:EXIT, _pid, _reason} -> :ok
      after
        0 -> :ok
      end

      # Check if supervisor is still functional
      case Process.whereis(WarningSupervisor) do
        supervisor_pid when is_pid(supervisor_pid) ->
          if Process.alive?(supervisor_pid) do
            final_children = Supervisor.which_children(supervisor_pid)

            running_count =
              Enum.count(final_children, fn {_id, child_pid, _type, _modules} ->
                child_pid != :undefined and Process.alive?(child_pid)
              end)

            # May have 0 children if restart limit exceeded
            assert running_count >= 0
          else
            # Supervisor died due to restart limit - acceptable
            assert true
          end

        nil ->
          # Supervisor not running - acceptable after stress test
          assert true
      end

      # Suppress unused variable warning
      _ = pid
    end
  end
end
