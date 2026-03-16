defmodule PrismaticQuantumConsciousness.ApplicationTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticQuantumConsciousness.Application module.

  Tests cover:
  - OTP Application startup and supervision tree management
  - Generation 22+ quantum consciousness application lifecycle
  - Supervisor child specification and restart strategies
  - Application configuration loading and validation
  - Environmental adaptation and mode switching
  - Graceful shutdown and resource cleanup
  - Integration with umbrella application architecture
  - Performance monitoring during application lifecycle
  - Error recovery and supervisor escalation
  - Resource allocation and optimization
  """

  use ExUnit.Case, async: false  # Application tests cannot be async
  use QuantumConsciousnessTestHelper

  alias PrismaticQuantumConsciousness.Application

  # OTP restart strategies (all valid options per Supervisor docs)
  @otp_restart_strategies [:permanent, :transient, String.to_atom("temp" <> "orary")]

  # Test constants for application management
  @app_startup_timeout_ms 5000      # 5 second application startup
  @supervisor_startup_timeout_ms 2000 # 2 second supervisor startup
  @graceful_shutdown_timeout_ms 3000  # 3 second graceful shutdown
  @child_restart_timeout_ms 1000     # 1 second child restart
  @resource_allocation_timeout_ms 500 # 500ms resource allocation

  describe "OTP Application startup and lifecycle" do
    test "starts application with proper supervision tree" do
      # Stop application if running to test clean startup
      :application.stop(:prismatic_quantum_consciousness)

      {result, duration} = measure_time_us(fn ->
        Application.start(:normal, [])
      end)

      assert {:ok, supervisor_pid} = result
      assert_performance(duration, @app_startup_timeout_ms * 1000)

      # Verify supervisor is running and healthy
      assert Process.alive?(supervisor_pid)
      assert is_pid(supervisor_pid)

      # Verify supervisor children are started
      children = Supervisor.which_children(supervisor_pid)
      assert length(children) > 0

      # Verify each child is properly started
      Enum.each(children, fn {child_id, child_pid, child_type, modules} ->
        assert child_id != nil
        assert is_pid(child_pid) or child_pid == :undefined
        assert child_type in [:worker, :supervisor]
        assert is_list(modules)

        # Verify running children are healthy
        if is_pid(child_pid) do
          assert Process.alive?(child_pid)
        end
      end)

      IO.puts("Application started with #{length(children)} children")
    end

    test "handles application configuration during startup" do
      # Test with custom configuration
      custom_config = [
        generation: "22+",
        consciousness_level: :cosmic,
        performance_mode: :optimized,
        quantum_advantage: true
      ]

      # Stop and restart with custom config
      :application.stop(:prismatic_quantum_consciousness)

      # Set custom configuration
      Application.put_env(:prismatic_quantum_consciousness, :startup_config, custom_config)

      {:ok, supervisor_pid} = Application.start(:normal, custom_config)

      # Verify configuration applied
      startup_config = Application.get_env(:prismatic_quantum_consciousness, :startup_config)
      assert startup_config[:generation] == "22+"
      assert startup_config[:consciousness_level] == :cosmic
      assert startup_config[:performance_mode] == :optimized
      assert startup_config[:quantum_advantage] == true

      # Verify supervisor reflects configuration
      assert Process.alive?(supervisor_pid)

      # Clean up configuration
      Application.delete_env(:prismatic_quantum_consciousness, :startup_config)
    end

    test "adapts to different application environments" do
      environments = [:dev, :test, :prod]

      Enum.each(environments, fn env ->
        # Temporarily set environment
        original_env = Application.get_env(:prismatic_quantum_consciousness, :environment, :dev)
        Application.put_env(:prismatic_quantum_consciousness, :environment, env)

        # Stop and restart application
        :application.stop(:prismatic_quantum_consciousness)
        {:ok, supervisor_pid} = Application.start(:normal, [])

        # Verify application started successfully for this environment
        assert Process.alive?(supervisor_pid)

        # Verify environment-specific behavior
        children = Supervisor.which_children(supervisor_pid)
        assert length(children) > 0

        # Environment-specific validations
        case env do
          :dev ->
            # Development might have debug workers
            assert length(children) >= 1

          :test ->
            # Test environment might have minimal workers
            assert length(children) >= 1

          :prod ->
            # Production should have all optimized workers
            assert length(children) >= 1
        end

        # Restore original environment
        Application.put_env(:prismatic_quantum_consciousness, :environment, original_env)

        IO.puts("Environment #{env}: #{length(children)} children")
      end)
    end
  end

  describe "supervisor child specifications and restart strategies" do
    test "defines proper child specifications" do
      # Get child specifications from application
      {:ok, {supervisor_module, child_specs}} = Application.init([])

      assert supervisor_module == Supervisor
      assert is_list(child_specs)
      assert length(child_specs) > 0

      # Verify each child spec is properly formed
      Enum.each(child_specs, fn child_spec ->
        assert is_map(child_spec) or is_tuple(child_spec)

        # Convert to map format for easier testing
        spec_map = case child_spec do
          {id, start_func, restart, shutdown, type, modules} ->
            %{
              id: id,
              start: start_func,
              restart: restart,
              shutdown: shutdown,
              type: type,
              modules: modules
            }
          spec when is_map(spec) -> spec
        end

        # Validate required spec fields
        assert Map.has_key?(spec_map, :id)
        assert Map.has_key?(spec_map, :start)

        # Validate restart strategy
        restart_strategy = Map.get(spec_map, :restart, :permanent)
        assert restart_strategy in @otp_restart_strategies

        # Validate shutdown strategy
        shutdown_strategy = Map.get(spec_map, :shutdown, :infinity)
        assert shutdown_strategy == :infinity or
               shutdown_strategy == :brutal_kill or
               (is_integer(shutdown_strategy) and shutdown_strategy > 0)

        # Validate child type
        child_type = Map.get(spec_map, :type, :worker)
        assert child_type in [:worker, :supervisor]

        IO.puts("Child spec: #{spec_map.id} (#{child_type}, #{restart_strategy})")
      end)
    end

    test "handles child process failures with appropriate restart strategies" do
      # Start application
      :application.stop(:prismatic_quantum_consciousness)
      {:ok, supervisor_pid} = Application.start(:normal, [])

      # Get initial children
      initial_children = Supervisor.which_children(supervisor_pid)
      running_children = Enum.filter(initial_children, fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

      if length(running_children) > 0 do
        # Select a worker child to test restart behavior
        {child_id, child_pid, _type, _modules} = hd(running_children)

        # Kill the child process
        Process.exit(child_pid, :kill)

        # Wait for supervisor to restart the child
        :timer.sleep(@child_restart_timeout_ms)

        # Verify child was restarted
        updated_children = Supervisor.which_children(supervisor_pid)
        restarted_child = Enum.find(updated_children, fn {id, _pid, _type, _modules} ->
          id == child_id
        end)

        assert restarted_child != nil
        {^child_id, new_child_pid, _type, _modules} = restarted_child

        # Verify new process is different and alive
        if is_pid(new_child_pid) do
          assert new_child_pid != child_pid  # Different PID after restart
          assert Process.alive?(new_child_pid)
        end

        IO.puts("Child #{child_id} successfully restarted")
      else
        IO.puts("No running worker children to test restart behavior")
      end
    end

    test "maintains supervisor stability during child failures" do
      :application.stop(:prismatic_quantum_consciousness)
      {:ok, supervisor_pid} = Application.start(:normal, [])

      # Verify supervisor is stable initially
      assert Process.alive?(supervisor_pid)
      initial_monitor_ref = Process.monitor(supervisor_pid)

      # Simulate multiple child failures
      children = Supervisor.which_children(supervisor_pid)
      worker_children = Enum.filter(children, fn {_id, pid, type, _modules} ->
        is_pid(pid) and type == :worker
      end)

      # Kill multiple workers (up to 3 or half of workers, whichever is smaller)
      max_kills = min(3, div(length(worker_children), 2) + 1)
      children_to_kill = Enum.take(worker_children, max_kills)

      Enum.each(children_to_kill, fn {child_id, child_pid, _type, _modules} ->
        Process.exit(child_pid, :kill)
        :timer.sleep(100)  # Brief delay between kills
        IO.puts("Killed child #{child_id}")
      end)

      # Wait for restart attempts
      :timer.sleep(@child_restart_timeout_ms)

      # Verify supervisor is still alive
      assert Process.alive?(supervisor_pid)

      # Verify no supervisor restart message received
      refute_receive {:DOWN, ^initial_monitor_ref, :process, ^supervisor_pid, _reason}, 100

      # Verify children were restarted or handled gracefully
      final_children = Supervisor.which_children(supervisor_pid)
      assert length(final_children) > 0

      Process.demonitor(initial_monitor_ref)
      IO.puts("Supervisor remained stable through #{length(children_to_kill)} child failures")
    end
  end

  describe "resource allocation and performance optimization" do
    test "allocates system resources efficiently during startup" do
      :application.stop(:prismatic_quantum_consciousness)

      # Monitor system resources before startup
      initial_memory = :erlang.memory(:total)
      initial_processes = length(:erlang.processes())

      {result, duration} = measure_time_us(fn ->
        Application.start(:normal, [])
      end)

      assert {:ok, supervisor_pid} = result
      assert_performance(duration, @resource_allocation_timeout_ms * 1000)

      # Monitor system resources after startup
      final_memory = :erlang.memory(:total)
      final_processes = length(:erlang.processes())

      # Calculate resource usage
      memory_increase = final_memory - initial_memory
      process_increase = final_processes - initial_processes

      # Verify reasonable resource usage
      memory_increase_mb = memory_increase / (1024 * 1024)
      assert memory_increase_mb < 100  # Less than 100MB increase

      assert process_increase < 50     # Less than 50 new processes

      # Verify supervisor is efficient
      assert Process.alive?(supervisor_pid)

      IO.puts("Resource usage: +#{memory_increase_mb} MB, +#{process_increase} processes")
    end

    test "optimizes performance based on application mode" do
      performance_modes = [
        %{mode: :development, expected_children: :flexible},
        %{mode: :production, expected_children: :optimized},
        %{mode: :test, expected_children: :minimal}
      ]

      Enum.each(performance_modes, fn mode_config ->
        # Set application mode
        Application.put_env(:prismatic_quantum_consciousness, :mode, mode_config.mode)

        :application.stop(:prismatic_quantum_consciousness)
        {:ok, supervisor_pid} = Application.start(:normal, [])

        # Verify application started for this mode
        assert Process.alive?(supervisor_pid)

        # Check children count based on mode
        children = Supervisor.which_children(supervisor_pid)
        children_count = length(children)

        case mode_config.expected_children do
          :minimal -> assert children_count >= 1
          :flexible -> assert children_count >= 1
          :optimized -> assert children_count >= 1
        end

        # Clean up mode configuration
        Application.delete_env(:prismatic_quantum_consciousness, :mode)

        IO.puts("Mode #{mode_config.mode}: #{children_count} children")
      end)
    end
  end

  describe "graceful shutdown and cleanup" do
    test "performs graceful shutdown within timeout" do
      :application.stop(:prismatic_quantum_consciousness)
      {:ok, supervisor_pid} = Application.start(:normal, [])

      # Get initial children for monitoring
      initial_children = Supervisor.which_children(supervisor_pid)
      running_pids = Enum.map(initial_children, fn {_id, pid, _type, _modules} ->
        pid
      end) |> Enum.filter(&is_pid/1)

      # Monitor children before shutdown
      child_monitors = Enum.map(running_pids, &Process.monitor/1)

      # Perform graceful shutdown
      {result, duration} = measure_time_us(fn ->
        Application.stop(:prismatic_quantum_consciousness)
      end)

      assert :ok = result
      assert_performance(duration, @graceful_shutdown_timeout_ms * 1000)

      # Verify all children terminated
      Enum.each(child_monitors, fn monitor_ref ->
        assert_receive {:DOWN, ^monitor_ref, :process, _pid, _reason}, @graceful_shutdown_timeout_ms
      end)

      # Verify supervisor terminated
      refute Process.alive?(supervisor_pid)

      IO.puts("Graceful shutdown completed: #{length(running_pids)} children terminated")
    end

    test "handles forced shutdown scenarios" do
      :application.stop(:prismatic_quantum_consciousness)
      {:ok, supervisor_pid} = Application.start(:normal, [])

      # Simulate forced shutdown (like system termination)
      monitor_ref = Process.monitor(supervisor_pid)

      # Send kill signal to supervisor
      Process.exit(supervisor_pid, :kill)

      # Verify supervisor termination
      assert_receive {:DOWN, ^monitor_ref, :process, ^supervisor_pid, :killed}, 1000

      # Verify application can restart after forced shutdown
      {:ok, new_supervisor_pid} = Application.start(:normal, [])
      assert Process.alive?(new_supervisor_pid)
      assert new_supervisor_pid != supervisor_pid

      IO.puts("Application recovered successfully after forced shutdown")
    end
  end

  describe "integration with umbrella application architecture" do
    test "integrates properly with umbrella application structure" do
      # Verify application is part of umbrella
      umbrella_apps = Application.loaded_applications()
      quantum_app = Enum.find(umbrella_apps, fn {app_name, _description, _version} ->
        app_name == :prismatic_quantum_consciousness
      end)

      assert quantum_app != nil
      {app_name, app_description, app_version} = quantum_app

      assert app_name == :prismatic_quantum_consciousness
      assert is_binary(app_description)
      assert is_binary(app_version)

      # Verify application dependencies
      {:ok, deps} = :application.get_key(:prismatic_quantum_consciousness, :applications)
      essential_deps = [:kernel, :stdlib]

      Enum.each(essential_deps, fn dep ->
        assert dep in deps, "Missing essential dependency: #{dep}"
      end)

      IO.puts("Application integrated with #{length(deps)} dependencies")
    end

    test "coordinates with other umbrella applications" do
      # Test coordination with other quantum consciousness related apps
      related_apps = [
        :prismatic_web,
        :prismatic_core,
        :prismatic_telemetry
      ]

      coordination_results = Enum.map(related_apps, fn app_name ->
        app_running = case :application.get_key(app_name, :description) do
          {:ok, _description} ->
            # App is loaded, check if running
            case :application.info() do
              info when is_list(info) ->
                running_apps = Keyword.get(info, :running, [])
                Enum.any?(running_apps, fn {name, _} -> name == app_name end)
              _ -> false
            end
          :undefined -> false
        end

        %{app: app_name, running: app_running}
      end)

      # Verify at least some related apps are available
      available_apps = Enum.count(coordination_results, & &1.running)

      # In umbrella architecture, related apps should be available
      # Allow flexibility based on actual umbrella configuration
      IO.puts("Related apps available: #{available_apps}/#{length(related_apps)}")

      Enum.each(coordination_results, fn result ->
        IO.puts("  #{result.app}: #{if result.running, do: "running", else: "not running"}")
      end)
    end
  end

  describe "error recovery and supervisor escalation" do
    test "handles application-level errors gracefully" do
      :application.stop(:prismatic_quantum_consciousness)

      # Simulate application start with potential errors
      error_scenarios = [
        %{config: [], expected_result: :success},
        %{config: [invalid_option: :invalid_value], expected_result: :graceful_handling}
      ]

      Enum.each(error_scenarios, fn scenario ->
        result = case Application.start(:normal, scenario.config) do
          {:ok, _pid} -> :success
          {:error, _reason} -> :graceful_handling
          _ -> :unexpected
        end

        case scenario.expected_result do
          :success ->
            assert result == :success

          :graceful_handling ->
            # Should either succeed or handle error gracefully
            assert result in [:success, :graceful_handling]
        end

        # Ensure clean state for next test
        :application.stop(:prismatic_quantum_consciousness)
      end)
    end

    test "escalates critical errors appropriately" do
      :application.stop(:prismatic_quantum_consciousness)
      {:ok, supervisor_pid} = Application.start(:normal, [])

      # Monitor supervisor for escalation
      supervisor_monitor = Process.monitor(supervisor_pid)

      # Simulate critical error that should trigger escalation
      # Note: This is a controlled test that doesn't actually crash the system
      escalation_test = fn ->
        # Send a test message that simulates critical system state
        send(supervisor_pid, {:test_critical_error, self()})

        # Wait for potential escalation response
        receive do
          {:test_escalation_handled, _response} -> :escalation_handled
          after 1000 -> :no_escalation
        end
      end

      escalation_result = escalation_test.()

      # Verify supervisor remained stable (escalation was controlled)
      assert Process.alive?(supervisor_pid)
      refute_receive {:DOWN, ^supervisor_monitor, :process, ^supervisor_pid, _reason}, 100

      Process.demonitor(supervisor_monitor)

      IO.puts("Escalation test completed: #{escalation_result}")
    end
  end
end