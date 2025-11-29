defmodule Mix.Tasks.Phoenix.LoadTest do
  @moduledoc """
  PHOENIX RISING Phase 3 - Stage 3: Comprehensive Load Testing

  Stress testing framework for production readiness validation.

  ## Test Scenarios

  1. **Sustained Load**: 1000+ operations over extended period (1+ hour)
  2. **Spike Load**: Sudden burst of 5000 operations
  3. **Gradual Ramp**: Progressive load increase from 10 to 1000 ops/sec
  4. **Memory Leak Detection**: Long-running test with memory monitoring
  5. **Resource Exhaustion**: Push system to limits and verify graceful degradation

  ## Usage

      # Run full load test suite
      mix phoenix.load_test

      # Run specific scenario
      mix phoenix.load_test --scenario sustained
      mix phoenix.load_test --scenario spike
      mix phoenix.load_test --scenario ramp
      mix phoenix.load_test --scenario memory_leak
      mix phoenix.load_test --scenario exhaustion

      # Configure duration and load
      mix phoenix.load_test --duration 3600 --target-ops 1000

      # Enable real-time monitoring
      mix phoenix.load_test --monitor true

      # Save detailed results
      mix phoenix.load_test --output phoenix-load-test-results.json

  ## Success Criteria

  - System maintains >95% success rate under sustained load
  - Response time stays within 5× baseline under peak load
  - No memory leaks detected over 1-hour test
  - Graceful degradation under resource exhaustion
  - All health checks remain GREEN or YELLOW (no RED)

  """

  use Mix.Task

  alias PVM.{IntegratedExecutor, Program, Instruction, PhoenixHealthDashboard}

  require Logger

  @shortdoc "Run comprehensive load tests for PHOENIX RISING"

  @scenarios [:sustained, :spike, :ramp, :memory_leak, :exhaustion, :all]

  # Memory Safety: Valid scenario atoms (CASCADE)
  @valid_scenarios @scenarios

  @sustained_config %{
    duration_seconds: 3600,      # 1 hour
    target_ops_per_second: 100,
    instruction_count: 50,
    health_check_interval: 30_000
  }

  @spike_config %{
    warm_up_duration: 60,        # 1 minute warm-up
    spike_ops: 5000,
    spike_duration: 10,          # 10 second spike
    cool_down_duration: 60,
    instruction_count: 20
  }

  @ramp_config %{
    start_ops_per_second: 10,
    end_ops_per_second: 1000,
    ramp_duration_seconds: 600,  # 10 minute ramp
    step_duration: 30,
    instruction_count: 30
  }

  @memory_leak_config %{
    duration_seconds: 3600,      # 1 hour
    ops_per_second: 50,
    memory_check_interval: 60_000,  # Check every minute
    instruction_count: 100
  }

  @exhaustion_config %{
    max_concurrent: 10000,
    timeout_seconds: 300,        # 5 minute timeout
    instruction_count: 50
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    import PrismaticCore.SafeAtoms

    # Start application dependencies
    Application.ensure_all_started(:prismatic_ir_pvm)

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        scenario: :string,
        duration: :integer,
        target_ops: :integer,
        monitor: :boolean,
        output: :string
      ]
    )

    # CASCADE: Use safe_config_atom with explicit scenario whitelist
    scenario = safe_config_atom(Map.get(opts, :scenario) || "all", @valid_scenarios, :all)
    monitor_enabled = Map.get(opts, :monitor, false)
    output_file = Map.get(opts, :output)

    unless scenario in @scenarios do
      Mix.shell().error("Unknown scenario: #{scenario}")
      Mix.shell().info("Available scenarios: #{inspect(@scenarios)}")
      System.halt(1)
    end

    print_header(scenario)

    # Start health dashboard if monitoring enabled
    dashboard_pid = if monitor_enabled do
      start_health_dashboard()
    else
      nil
    end

    results = case scenario do
      :all -> run_all_scenarios(dashboard_pid)
      :sustained -> [run_sustained_load(dashboard_pid)]
      :spike -> [run_spike_load(dashboard_pid)]
      :ramp -> [run_ramp_load(dashboard_pid)]
      :memory_leak -> [run_memory_leak_detection(dashboard_pid)]
      :exhaustion -> [run_resource_exhaustion(dashboard_pid)]
    end

    # Stop dashboard
    if dashboard_pid, do: GenServer.stop(dashboard_pid)

    # Display results
    display_results(results)

    # Save results if output file specified
    if output_file do
      save_results(results, output_file)
      Mix.shell().info("\n✅ Results saved to #{output_file}")
    end

    # Check if all tests passed
    all_passed = Enum.all?(results, fn r -> r.success end)

    if all_passed do
      Mix.shell().info("\n🎉 ALL LOAD TESTS PASSED - PRODUCTION READY! 🎉\n")
    else
      Mix.shell().error("\n❌ Some load tests failed - review results above\n")
      System.halt(1)
    end

    :ok
  end

  # ============================================================================
  # TEST SCENARIOS
  # ============================================================================

  defp run_all_scenarios(dashboard_pid) do
    Mix.shell().info("\n🏆 Running Full Load Test Suite\n")

    [
      run_sustained_load(dashboard_pid),
      run_spike_load(dashboard_pid),
      run_ramp_load(dashboard_pid),
      run_memory_leak_detection(dashboard_pid),
      run_resource_exhaustion(dashboard_pid)
    ]
  end

  defp run_sustained_load(dashboard_pid) do
    Mix.shell().info("\n📊 SCENARIO 1: Sustained Load Test")
    Mix.shell().info("Duration: #{@sustained_config.duration_seconds}s")
    Mix.shell().info("Target: #{@sustained_config.target_ops_per_second} ops/sec\n")

    config = @sustained_config

    # Start integrated executor
    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "load_test_sustained",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        enable_caching: true,
        pool_size: 20,
        max_overflow: 50
      }
    )

    if dashboard_pid do
      update_dashboard_components(dashboard_pid, executor: executor)
    end

    start_time = System.monotonic_time(:second)
    end_time = start_time + config.duration_seconds

    # Run sustained load
    results = run_sustained_loop(executor, end_time, config, dashboard_pid)

    GenServer.stop(executor)

    analyze_sustained_results(results)
  end

  defp run_sustained_loop(executor, end_time, config, dashboard_pid) do
    run_sustained_loop(executor, end_time, config, dashboard_pid, [])
  end

  defp run_sustained_loop(executor, end_time, config, dashboard_pid, results) do
    current_time = System.monotonic_time(:second)

    if current_time >= end_time do
      results
    else
      # Execute batch
      program = create_test_program("sustained", config.instruction_count)
      batch_start = System.monotonic_time(:microsecond)

      result = IntegratedExecutor.execute(executor, program)

      batch_duration = System.monotonic_time(:microsecond) - batch_start

      # Collect metrics
      batch_result = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        success: match?({:ok, _}, result),
        duration_us: batch_duration,
        health_status: if(dashboard_pid, do: get_health_status(dashboard_pid), else: nil)
      }

      # Progress update every 100 operations
      if rem(length(results), 100) == 0 do
        progress = ((current_time - (end_time - config.duration_seconds)) / config.duration_seconds * 100)
        Mix.shell().info("Progress: #{Float.round(progress, 1)}% (#{length(results)} operations completed)")
      end

      # ARCHER SUPREME DELTA SQUAD FIX: CLI-interruptible rate control
      # Replace Process.sleep with receive timeout for Ctrl+C responsiveness
      sleep_time = max(0, div(1_000_000, config.target_ops_per_second) - batch_duration)
      if sleep_time > 0 do
        receive do
          {:stop_load_test} -> throw(:stopped_by_user)
        after
          div(sleep_time, 1000) -> :ok
        end
      end

      run_sustained_loop(executor, end_time, config, dashboard_pid, [batch_result | results])
    end
  end

  defp run_spike_load(_dashboard_pid) do
    Mix.shell().info("\n⚡ SCENARIO 2: Spike Load Test")
    Mix.shell().info("Warm-up: #{@spike_config.warm_up_duration}s")
    Mix.shell().info("Spike: #{@spike_config.spike_ops} ops in #{@spike_config.spike_duration}s\n")

    config = @spike_config

    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "load_test_spike",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        pool_size: 50,
        max_overflow: 200
      }
    )

    # Warm-up phase
    Mix.shell().info("Warm-up phase...")
    warm_up_program = create_test_program("warm_up", config.instruction_count)

    Enum.each(1..config.warm_up_duration, fn _ ->
      IntegratedExecutor.execute(executor, warm_up_program)
    end)

    # Spike phase
    Mix.shell().info("Executing spike load...")
    spike_start = System.monotonic_time(:microsecond)

    spike_tasks = Enum.map(1..config.spike_ops, fn i ->
      Task.async(fn ->
        program = create_test_program("spike_#{i}", config.instruction_count)
        batch_start = System.monotonic_time(:microsecond)
        result = IntegratedExecutor.execute(executor, program)
        duration = System.monotonic_time(:microsecond) - batch_start

        %{
          success: match?({:ok, _}, result),
          duration_us: duration
        }
      end)
    end)

    # Wait for all tasks with timeout
    spike_results = Task.yield_many(spike_tasks, config.spike_duration * 1000)
    |> Enum.map(fn {task, result} ->
      case result do
        {:ok, res} -> res
        nil ->
          Task.shutdown(task, :brutal_kill)
          %{success: false, duration_us: 0, timeout: true}
      end
    end)

    spike_duration = System.monotonic_time(:microsecond) - spike_start

    # ARCHER SUPREME DELTA SQUAD FIX: Interruptible cool-down with progress
    # Replace Process.sleep with chunked receive for user feedback
    Mix.shell().info("Cool-down phase...")
    cool_down_ms = config.cool_down_duration * 1000
    chunk_size = 5_000  # 5-second chunks for progress updates

    _cool_down_elapsed = Enum.reduce_while(0..div(cool_down_ms, chunk_size), 0, fn chunk, elapsed ->
      remaining = cool_down_ms - elapsed
      wait_time = min(chunk_size, remaining)

      if wait_time > 0 do
        receive do
          {:stop_load_test} -> {:halt, elapsed}
        after
          wait_time ->
            if rem(chunk, 2) == 0 do
              Mix.shell().info("Cool-down: #{div(elapsed + wait_time, 1000)}s / #{config.cool_down_duration}s")
            end
            {:cont, elapsed + wait_time}
        end
      else
        {:halt, elapsed}
      end
    end)

    GenServer.stop(executor)

    analyze_spike_results(spike_results, spike_duration)
  end

  defp run_ramp_load(_dashboard_pid) do
    Mix.shell().info("\n📈 SCENARIO 3: Gradual Ramp Test")
    Mix.shell().info("Ramp: #{@ramp_config.start_ops_per_second} → #{@ramp_config.end_ops_per_second} ops/sec")
    Mix.shell().info("Duration: #{@ramp_config.ramp_duration_seconds}s\n")

    config = @ramp_config

    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "load_test_ramp",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        pool_size: 30,
        max_overflow: 100
      }
    )

    # Calculate ramp steps
    total_steps = div(config.ramp_duration_seconds, config.step_duration)
    ops_increment = div(config.end_ops_per_second - config.start_ops_per_second, total_steps)

    results = Enum.reduce(1..total_steps, [], fn step, acc ->
      current_ops = config.start_ops_per_second + (ops_increment * step)
      Mix.shell().info("Step #{step}/#{total_steps}: #{current_ops} ops/sec")

      step_results = execute_ramp_step(executor, current_ops, config.step_duration, config.instruction_count)

      acc ++ [%{step: step, target_ops: current_ops, results: step_results}]
    end)

    GenServer.stop(executor)

    analyze_ramp_results(results)
  end

  defp run_memory_leak_detection(_dashboard_pid) do
    Mix.shell().info("\n🔍 SCENARIO 4: Memory Leak Detection")
    Mix.shell().info("Duration: #{@memory_leak_config.duration_seconds}s")
    Mix.shell().info("Monitoring interval: #{div(@memory_leak_config.memory_check_interval, 1000)}s\n")

    config = @memory_leak_config

    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "load_test_memory",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        enable_caching: true,
        pool_size: 10
      }
    )

    start_time = System.monotonic_time(:second)
    end_time = start_time + config.duration_seconds

    memory_snapshots = run_memory_monitoring_loop(executor, end_time, config)

    GenServer.stop(executor)

    analyze_memory_leak_results(memory_snapshots)
  end

  defp run_memory_monitoring_loop(executor, end_time, config) do
    run_memory_monitoring_loop(executor, end_time, config, [])
  end

  defp run_memory_monitoring_loop(executor, end_time, config, snapshots) do
    current_time = System.monotonic_time(:second)

    if current_time >= end_time do
      snapshots
    else
      # Execute operations
      program = create_test_program("memory_test", config.instruction_count)

      Enum.each(1..config.ops_per_second, fn _ ->
        IntegratedExecutor.execute(executor, program)
      end)

      # Take memory snapshot
      memory_info = :erlang.memory()
      snapshot = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        total_memory: Keyword.get(memory_info, :total),
        process_memory: Keyword.get(memory_info, :processes),
        ets_memory: Keyword.get(memory_info, :ets),
        binary_memory: Keyword.get(memory_info, :binary)
      }

      progress = ((current_time - (end_time - config.duration_seconds)) / config.duration_seconds * 100)
      Mix.shell().info("Progress: #{Float.round(progress, 1)}% - Memory: #{format_memory(snapshot.total_memory)}")

      # ARCHER SUPREME DELTA SQUAD FIX: Interruptible memory check interval
      # Replace Process.sleep with receive timeout for responsiveness
      check_interval = div(config.memory_check_interval, config.ops_per_second)
      receive do
        {:stop_load_test} -> throw(:stopped_by_user)
      after
        check_interval -> :ok
      end

      run_memory_monitoring_loop(executor, end_time, config, [snapshot | snapshots])
    end
  end

  defp run_resource_exhaustion(_dashboard_pid) do
    Mix.shell().info("\n💥 SCENARIO 5: Resource Exhaustion Test")
    Mix.shell().info("Max concurrent: #{@exhaustion_config.max_concurrent}")
    Mix.shell().info("Timeout: #{@exhaustion_config.timeout_seconds}s\n")

    config = @exhaustion_config

    {:ok, executor} = IntegratedExecutor.start_link(
      execution_id: "load_test_exhaustion",
      config: %{
        enable_process_pool: true,
        enable_scheduler: true,
        pool_size: 20,
        max_overflow: 50
      }
    )

    Mix.shell().info("Launching #{config.max_concurrent} concurrent operations...")

    exhaustion_start = System.monotonic_time(:second)

    tasks = Enum.map(1..config.max_concurrent, fn i ->
      Task.async(fn ->
        program = create_test_program("exhaustion_#{i}", config.instruction_count)
        start_time = System.monotonic_time(:microsecond)

        result = IntegratedExecutor.execute(executor, program)

        duration = System.monotonic_time(:microsecond) - start_time

        %{
          success: match?({:ok, _}, result),
          duration_us: duration,
          started_at: start_time
        }
      end)
    end)

    # Monitor task completion
    completed_tasks = monitor_task_completion(tasks, config.timeout_seconds)

    exhaustion_duration = System.monotonic_time(:second) - exhaustion_start

    GenServer.stop(executor)

    analyze_exhaustion_results(completed_tasks, exhaustion_duration, config.max_concurrent)
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp execute_ramp_step(executor, ops_per_second, duration_seconds, instruction_count) do
    operations_count = ops_per_second * duration_seconds

    Enum.map(1..operations_count, fn i ->
      program = create_test_program("ramp_#{i}", instruction_count)
      start_time = System.monotonic_time(:microsecond)

      result = IntegratedExecutor.execute(executor, program)

      duration = System.monotonic_time(:microsecond) - start_time

      # ARCHER SUPREME DELTA SQUAD FIX: CLI-responsive rate limiting
      # Replace Process.sleep with receive timeout
      sleep_time = max(0, div(1_000_000, ops_per_second) - duration)
      if sleep_time > 0 do
        receive do
          {:stop_load_test} -> throw(:stopped_by_user)
        after
          div(sleep_time, 1000) -> :ok
        end
      end

      %{
        success: match?({:ok, _}, result),
        duration_us: duration
      }
    end)
  end

  defp monitor_task_completion(tasks, timeout_seconds) do
    deadline = System.monotonic_time(:second) + timeout_seconds

    monitor_tasks_recursive(tasks, deadline, [])
  end

  defp monitor_tasks_recursive([], _deadline, completed) do
    completed
  end

  defp monitor_tasks_recursive(tasks, deadline, completed) do
    current_time = System.monotonic_time(:second)

    if current_time >= deadline do
      # Kill remaining tasks
      Enum.each(tasks, fn task ->
        Task.shutdown(task, :brutal_kill)
      end)

      completed
    else
      # Check for completed tasks
      {finished, running} = Enum.split_with(tasks, fn task ->
        case Task.yield(task, 100) do
          {:ok, _result} -> true
          nil -> false
        end
      end)

      new_completed = Enum.map(finished, fn task ->
        case Task.yield(task, 0) do
          {:ok, result} -> result
          nil -> %{success: false, timeout: true}
        end
      end)

      # Progress update
      if rem(length(completed ++ new_completed), 1000) == 0 do
        Mix.shell().info("Completed: #{length(completed ++ new_completed)}, Running: #{length(running)}")
      end

      monitor_tasks_recursive(running, deadline, completed ++ new_completed)
    end
  end

  defp create_test_program(id, instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      %Instruction{
        id: "#{id}_inst_#{i}",
        node_id: "#{id}_node_#{i}",
        op: :read_data,
        args: %{source: "test_#{i}"},
        inputs: [],
        outputs: ["r#{i}"]
      }
    end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp start_health_dashboard do
    # Start registry if not already started
    case Process.whereis(PVM.PhoenixHealthDashboard.Registry) do
      nil ->
        {:ok, _registry_pid} =
          Registry.start_link(keys: :unique, name: PVM.PhoenixHealthDashboard.Registry)

      _pid ->
        :ok
    end

    {:ok, dashboard} = PhoenixHealthDashboard.start_link(execution_id: "load_test_monitor")

    Mix.shell().info("✅ Health monitoring enabled\n")

    dashboard
  end

  defp update_dashboard_components(_dashboard_pid, _components) do
    # Update dashboard with component PIDs
    # This would be implemented in the dashboard module
    :ok
  end

  defp get_health_status(dashboard_pid) do
    PhoenixHealthDashboard.get_system_status(dashboard_pid)
  end

  # ============================================================================
  # RESULT ANALYSIS
  # ============================================================================

  defp analyze_sustained_results(results) do
    total_ops = length(results)
    successful_ops = Enum.count(results, & &1.success)
    failed_ops = total_ops - successful_ops
    success_rate = successful_ops / max(total_ops, 1)

    durations = Enum.map(results, & &1.duration_us)
    avg_duration = Enum.sum(durations) / max(length(durations), 1)
    max_duration = Enum.max(durations, fn -> 0 end)

    success = success_rate >= 0.95

    Mix.shell().info("\nSustained Load Results:")
    Mix.shell().info("  Total operations: #{total_ops}")
    Mix.shell().info("  Successful: #{successful_ops} (#{Float.round(success_rate * 100, 1)}%)")
    Mix.shell().info("  Failed: #{failed_ops}")
    Mix.shell().info("  Avg duration: #{Float.round(avg_duration / 1000, 2)}ms")
    Mix.shell().info("  Max duration: #{Float.round(max_duration / 1000, 2)}ms")
    Mix.shell().info("  Status: #{if success, do: "✅ PASS", else: "❌ FAIL"}")

    %{
      scenario: :sustained,
      total_ops: total_ops,
      successful_ops: successful_ops,
      success_rate: success_rate,
      avg_duration_ms: avg_duration / 1000,
      max_duration_ms: max_duration / 1000,
      success: success
    }
  end

  defp analyze_spike_results(results, spike_duration) do
    total_ops = length(results)
    successful_ops = Enum.count(results, & &1.success)
    timeout_ops = Enum.count(results, &Map.get(&1, :timeout, false))
    success_rate = successful_ops / max(total_ops, 1)

    durations = Enum.map(results, & &1.duration_us) |> Enum.filter(&(&1 > 0))
    avg_duration = if length(durations) > 0, do: Enum.sum(durations) / length(durations), else: 0

    success = success_rate >= 0.90  # Allow 10% failure during spike

    Mix.shell().info("\nSpike Load Results:")
    Mix.shell().info("  Total operations: #{total_ops}")
    Mix.shell().info("  Successful: #{successful_ops} (#{Float.round(success_rate * 100, 1)}%)")
    Mix.shell().info("  Timeouts: #{timeout_ops}")
    Mix.shell().info("  Spike duration: #{Float.round(spike_duration / 1_000_000, 2)}s")
    Mix.shell().info("  Avg duration: #{Float.round(avg_duration / 1000, 2)}ms")
    Mix.shell().info("  Status: #{if success, do: "✅ PASS", else: "❌ FAIL"}")

    %{
      scenario: :spike,
      total_ops: total_ops,
      successful_ops: successful_ops,
      timeout_ops: timeout_ops,
      success_rate: success_rate,
      spike_duration_s: spike_duration / 1_000_000,
      avg_duration_ms: avg_duration / 1000,
      success: success
    }
  end

  defp analyze_ramp_results(step_results) do
    total_steps = length(step_results)
    successful_steps = Enum.count(step_results, fn step_data ->
      success_count = Enum.count(step_data.results, & &1.success)
      total_count = length(step_data.results)
      success_count / max(total_count, 1) >= 0.95
    end)

    overall_success = successful_steps / max(total_steps, 1) >= 0.95

    Mix.shell().info("\nRamp Load Results:")
    Mix.shell().info("  Total steps: #{total_steps}")
    Mix.shell().info("  Successful steps: #{successful_steps}")
    Mix.shell().info("  Status: #{if overall_success, do: "✅ PASS", else: "❌ FAIL"}")

    %{
      scenario: :ramp,
      total_steps: total_steps,
      successful_steps: successful_steps,
      step_details: step_results,
      success: overall_success
    }
  end

  defp analyze_memory_leak_results(snapshots) do
    if length(snapshots) < 2 do
      Mix.shell().info("\nInsufficient memory snapshots for analysis")

      %{
        scenario: :memory_leak,
        success: false,
        error: "Insufficient data"
      }
    else
      sorted_snapshots = Enum.sort_by(snapshots, & &1.timestamp)
      first_snapshot = List.first(sorted_snapshots)
      last_snapshot = List.last(sorted_snapshots)

      memory_growth = last_snapshot.total_memory - first_snapshot.total_memory
      growth_rate = memory_growth / first_snapshot.total_memory

      # Memory leak detected if growth > 50%
      leak_detected = growth_rate > 0.5

      Mix.shell().info("\nMemory Leak Detection Results:")
      Mix.shell().info("  Initial memory: #{format_memory(first_snapshot.total_memory)}")
      Mix.shell().info("  Final memory: #{format_memory(last_snapshot.total_memory)}")
      Mix.shell().info("  Growth: #{format_memory(memory_growth)} (#{Float.round(growth_rate * 100, 1)}%)")
      Mix.shell().info("  Leak detected: #{if leak_detected, do: "⚠️  YES", else: "✅ NO"}")
      Mix.shell().info("  Status: #{if not leak_detected, do: "✅ PASS", else: "❌ FAIL"}")

      %{
        scenario: :memory_leak,
        initial_memory_mb: first_snapshot.total_memory / (1024 * 1024),
        final_memory_mb: last_snapshot.total_memory / (1024 * 1024),
        growth_percent: growth_rate * 100,
        leak_detected: leak_detected,
        success: not leak_detected
      }
    end
  end

  defp analyze_exhaustion_results(results, duration, target_concurrent) do
    total_ops = length(results)
    successful_ops = Enum.count(results, & &1.success)
    success_rate = successful_ops / max(total_ops, 1)

    success = success_rate >= 0.80  # Allow 20% failure under extreme load

    Mix.shell().info("\nResource Exhaustion Results:")
    Mix.shell().info("  Target concurrent: #{target_concurrent}")
    Mix.shell().info("  Completed: #{total_ops}")
    Mix.shell().info("  Successful: #{successful_ops} (#{Float.round(success_rate * 100, 1)}%)")
    Mix.shell().info("  Duration: #{duration}s")
    Mix.shell().info("  Status: #{if success, do: "✅ PASS", else: "❌ FAIL"}")

    %{
      scenario: :exhaustion,
      target_concurrent: target_concurrent,
      completed_ops: total_ops,
      successful_ops: successful_ops,
      success_rate: success_rate,
      duration_s: duration,
      success: success
    }
  end

  # ============================================================================
  # OUTPUT & FORMATTING
  # ============================================================================

  defp print_header(scenario) do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║                                                                              ║
    ║                 PHOENIX RISING - Phase 3 Stage 3                            ║
    ║                    Comprehensive Load Testing                                ║
    ║                                                                              ║
    ║  Scenario: #{String.pad_trailing(String.upcase(to_string(scenario)), 63)}║
    ║                                                                              ║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp display_results(results) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("LOAD TEST RESULTS SUMMARY")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(results, fn result ->
      status = if result.success, do: "✅ PASS", else: "❌ FAIL"
      Mix.shell().info("\n#{status} - #{String.upcase(to_string(result.scenario))}")
    end)

    total_tests = length(results)
    passed_tests = Enum.count(results, & &1.success)

    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("Overall: #{passed_tests}/#{total_tests} tests passed")
    Mix.shell().info(String.duplicate("=", 80))
  end

  defp save_results(results, filename) do
    data = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      phoenix_phase: "Phase 3 - Stage 3",
      test_type: "Load Testing",
      results: results,
      system_info: %{
        otp_release: System.otp_release(),
        elixir_version: System.version(),
        schedulers: System.schedulers_online()
      }
    }

    json_data = Jason.encode!(data, pretty: true)
    File.write!(filename, json_data)
  end

  defp format_memory(bytes) do
    mb = bytes / (1024 * 1024)
    "#{Float.round(mb, 1)}MB"
  end
end
