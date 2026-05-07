defmodule PrismaticCore.AdaptiveSupervisorBencheeTest do
  @moduledoc """
  Performance benchmarking tests for AdaptiveSupervisor using Benchee.

  Tests performance characteristics and scalability limits of the
  revolutionary self-modifying supervision system under various loads.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.AdaptiveSupervisor

  @moduletag :benchee
  @moduletag :performance
  @moduletag timeout: 300_000  # 5 minutes for comprehensive benchmarking

  ## Test Helper Modules

  defmodule BenchSupervisor do
    use Supervisor

    def start_link(worker_count) do
      Supervisor.start_link(__MODULE__, worker_count, name: :"bench_supervisor_#{:rand.uniform(1000000)}")
    end

    @impl true
    def init(worker_count) do
      children = for i <- 1..worker_count do
        %{
          id: :"bench_worker_#{i}",
          start: {BenchWorker, :start_link, [i]},
          restart: :permanent
        }
      end

      Supervisor.init(children, strategy: :one_for_one)
    end
  end

  defmodule BenchWorker do
    use GenServer

    def start_link(worker_id) do
      GenServer.start_link(__MODULE__, worker_id)
    end

    @impl true
    def init(worker_id) do
      {:ok, %{id: worker_id, work_count: 0, cpu_usage: 0.5}}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_cast(:simulate_work, state) do
      # Simulate CPU-intensive work
      :timer.sleep(:rand.uniform(10))
      new_cpu = min(1.0, state.cpu_usage + :rand.uniform() * 0.1)
      {:noreply, %{state | work_count: state.work_count + 1, cpu_usage: new_cpu}}
    end

    def simulate_work(pid), do: GenServer.cast(pid, :simulate_work)
    def get_state(pid), do: GenServer.call(pid, :get_state, 5_000)
  end

  ## Setup

  setup do
    # Clean up any existing adaptive supervisors
    Process.whereis(AdaptiveSupervisor) && GenServer.stop(AdaptiveSupervisor)
    :ok
  end

  ## Performance Benchmarks

  describe "core operation performance" do
    test "benchmark topology evolution with varying load patterns" do
      load_patterns = generate_load_pattern_variations()
      performance_metrics = generate_performance_metrics_variations()

      Benchee.run(
        %{
          "evolve_topology_light_load" => fn ->
            AdaptiveSupervisor.evolve_topology(
              Enum.at(load_patterns, 0),
              Enum.at(performance_metrics, 0)
            )
          end,
          "evolve_topology_medium_load" => fn ->
            AdaptiveSupervisor.evolve_topology(
              Enum.at(load_patterns, 1),
              Enum.at(performance_metrics, 1)
            )
          end,
          "evolve_topology_heavy_load" => fn ->
            AdaptiveSupervisor.evolve_topology(
              Enum.at(load_patterns, 2),
              Enum.at(performance_metrics, 2)
            )
          end,
          "evolve_topology_extreme_load" => fn ->
            AdaptiveSupervisor.evolve_topology(
              Enum.at(load_patterns, 3),
              Enum.at(performance_metrics, 3)
            )
          end
        },
        time: 10,
        memory_time: 2,
        formatters: [Benchee.Formatters.Console],
        console: [extended_statistics: true]
      )

      # Validate that heavy loads don't take exponentially longer
      # This would be checked in the actual benchmark output
    end

    test "benchmark prediction algorithms with varying data sizes" do
      small_dataset = generate_usage_trends(10)
      medium_dataset = generate_usage_trends(100)
      large_dataset = generate_usage_trends(1000)
      huge_dataset = generate_usage_trends(5000)

      Benchee.run(
        %{
          "predict_scaling_10_points" => fn ->
            AdaptiveSupervisor.predict_scaling_needs(small_dataset)
          end,
          "predict_scaling_100_points" => fn ->
            AdaptiveSupervisor.predict_scaling_needs(medium_dataset)
          end,
          "predict_scaling_1000_points" => fn ->
            AdaptiveSupervisor.predict_scaling_needs(large_dataset)
          end,
          "predict_scaling_5000_points" => fn ->
            AdaptiveSupervisor.predict_scaling_needs(huge_dataset)
          end
        },
        time: 15,
        memory_time: 3,
        formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
        html: [file: "tmp/adaptive_supervisor_prediction_benchmark.html"]
      )
    end

    test "benchmark pattern detection scalability" do
      pattern_datasets = [
        generate_historical_data_with_patterns(50, :hourly),
        generate_historical_data_with_patterns(200, :hourly),
        generate_historical_data_with_patterns(1000, :daily),
        generate_historical_data_with_patterns(5000, :weekly)
      ]

      Benchee.run(
        %{
          "detect_patterns_50_points" => fn ->
            AdaptiveSupervisor.detect_patterns(Enum.at(pattern_datasets, 0))
          end,
          "detect_patterns_200_points" => fn ->
            AdaptiveSupervisor.detect_patterns(Enum.at(pattern_datasets, 1))
          end,
          "detect_patterns_1000_points" => fn ->
            AdaptiveSupervisor.detect_patterns(Enum.at(pattern_datasets, 2))
          end,
          "detect_patterns_5000_points" => fn ->
            AdaptiveSupervisor.detect_patterns(Enum.at(pattern_datasets, 3))
          end
        },
        time: 20,
        memory_time: 5,
        formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
        html: [file: "tmp/adaptive_supervisor_pattern_detection_benchmark.html"]
      )
    end

    test "benchmark telemetry learning with various event volumes" do
      small_events = generate_telemetry_events(100)
      medium_events = generate_telemetry_events(1000)
      large_events = generate_telemetry_events(10_000)
      huge_events = generate_telemetry_events(50_000)

      Benchee.run(
        %{
          "learn_telemetry_100_events" => fn ->
            AdaptiveSupervisor.learn_from_telemetry(small_events)
          end,
          "learn_telemetry_1k_events" => fn ->
            AdaptiveSupervisor.learn_from_telemetry(medium_events)
          end,
          "learn_telemetry_10k_events" => fn ->
            AdaptiveSupervisor.learn_from_telemetry(large_events)
          end,
          "learn_telemetry_50k_events" => fn ->
            AdaptiveSupervisor.learn_from_telemetry(huge_events)
          end
        },
        time: 25,
        memory_time: 5,
        reduction_time: 2,
        formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
        html: [file: "tmp/adaptive_supervisor_telemetry_learning_benchmark.html"]
      )
    end
  end

  describe "integration performance" do
    test "benchmark full adaptive supervisor lifecycle" do
      # Setup supervisors for benchmarking
      supervisor_configs = [
        {2, :one_for_one},   # Small supervisor
        {10, :one_for_one},  # Medium supervisor
        {50, :one_for_one},  # Large supervisor
        {100, :rest_for_one} # Extra large supervisor with different strategy
      ]

      supervisors = Enum.map(supervisor_configs, fn {worker_count, strategy} ->
        {:ok, sup_pid} = BenchSupervisor.start_link(worker_count)
        sup_pid
      end)

      try do
        Benchee.run(
          %{
            "adaptive_supervisor_small" => fn ->
              benchmark_adaptive_lifecycle(Enum.at(supervisors, 0), %{max_workers: 5})
            end,
            "adaptive_supervisor_medium" => fn ->
              benchmark_adaptive_lifecycle(Enum.at(supervisors, 1), %{max_workers: 20})
            end,
            "adaptive_supervisor_large" => fn ->
              benchmark_adaptive_lifecycle(Enum.at(supervisors, 2), %{max_workers: 100})
            end,
            "adaptive_supervisor_xlarge" => fn ->
              benchmark_adaptive_lifecycle(Enum.at(supervisors, 3), %{max_workers: 200})
            end
          },
          time: 30,
          memory_time: 10,
          formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
          html: [file: "tmp/adaptive_supervisor_integration_benchmark.html"]
        )
      after
        # Cleanup
        Enum.each(supervisors, fn sup_pid ->
          if Process.alive?(sup_pid), do: GenServer.stop(sup_pid)
        end)
      end
    end

    test "benchmark concurrent adaptive operations" do
      {:ok, test_supervisor} = BenchSupervisor.start_link(10)

      try do
        Benchee.run(
          %{
            "concurrent_adaptations_2x" => fn ->
              benchmark_concurrent_adaptations(test_supervisor, 2)
            end,
            "concurrent_adaptations_5x" => fn ->
              benchmark_concurrent_adaptations(test_supervisor, 5)
            end,
            "concurrent_adaptations_10x" => fn ->
              benchmark_concurrent_adaptations(test_supervisor, 10)
            end,
            "concurrent_adaptations_20x" => fn ->
              benchmark_concurrent_adaptations(test_supervisor, 20)
            end
          },
          time: 20,
          memory_time: 5,
          formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
          html: [file: "tmp/adaptive_supervisor_concurrency_benchmark.html"]
        )
      after
        if Process.alive?(test_supervisor), do: GenServer.stop(test_supervisor)
      end
    end

    test "benchmark memory usage under sustained load" do
      {:ok, test_supervisor} = BenchSupervisor.start_link(20)

      try do
        Benchee.run(
          %{
            "memory_light_load" => fn ->
              simulate_sustained_load(test_supervisor, :light, 1000)
            end,
            "memory_medium_load" => fn ->
              simulate_sustained_load(test_supervisor, :medium, 1000)
            end,
            "memory_heavy_load" => fn ->
              simulate_sustained_load(test_supervisor, :heavy, 1000)
            end
          },
          time: 15,
          memory_time: 10,
          formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
          html: [file: "tmp/adaptive_supervisor_memory_benchmark.html"]
        )
      after
        if Process.alive?(test_supervisor), do: GenServer.stop(test_supervisor)
      end
    end
  end

  describe "stress testing" do
    @tag :stress
    test "stress test adaptation under extreme conditions" do
      {:ok, stress_supervisor} = BenchSupervisor.start_link(50)

      try do
        Benchee.run(
          %{
            "stress_rapid_changes" => fn ->
              stress_test_rapid_changes(stress_supervisor)
            end,
            "stress_high_failure_rate" => fn ->
              stress_test_high_failure_rate(stress_supervisor)
            end,
            "stress_memory_pressure" => fn ->
              stress_test_memory_pressure(stress_supervisor)
            end,
            "stress_cpu_saturation" => fn ->
              stress_test_cpu_saturation(stress_supervisor)
            end
          },
          time: 60,
          memory_time: 20,
          formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
          html: [file: "tmp/adaptive_supervisor_stress_benchmark.html"]
        )
      after
        if Process.alive?(stress_supervisor), do: GenServer.stop(stress_supervisor)
      end
    end

    @tag :stress
    test "benchmark rollback performance under various conditions" do
      rollback_scenarios = generate_rollback_scenarios()

      Benchee.run(
        %{
          "rollback_single_adaptation" => fn ->
            benchmark_rollback_performance(Enum.at(rollback_scenarios, 0))
          end,
          "rollback_multiple_adaptations" => fn ->
            benchmark_rollback_performance(Enum.at(rollback_scenarios, 1))
          end,
          "rollback_complex_topology" => fn ->
            benchmark_rollback_performance(Enum.at(rollback_scenarios, 2))
          end,
          "rollback_deep_stack" => fn ->
            benchmark_rollback_performance(Enum.at(rollback_scenarios, 3))
          end
        },
        time: 30,
        memory_time: 10,
        formatters: [Benchee.Formatters.Console, Benchee.Formatters.HTML],
        html: [file: "tmp/adaptive_supervisor_rollback_benchmark.html"]
      )
    end
  end

  ## Helper Functions

  defp generate_load_pattern_variations do
    [
      # Light load
      %{
        cpu_usage: 0.3,
        memory_usage: 512.0,
        process_count: 5,
        message_queue_lengths: [2, 3, 1, 4, 2],
        failure_rate: 0.01,
        throughput: 100.0
      },
      # Medium load
      %{
        cpu_usage: 0.6,
        memory_usage: 1024.0,
        process_count: 15,
        message_queue_lengths: [10, 15, 8, 20, 12, 18, 6, 25, 14, 9],
        failure_rate: 0.03,
        throughput: 250.0
      },
      # Heavy load
      %{
        cpu_usage: 0.85,
        memory_usage: 2048.0,
        process_count: 30,
        message_queue_lengths: Enum.map(1..30, fn _ -> :rand.uniform(50) + 10 end),
        failure_rate: 0.07,
        throughput: 400.0
      },
      # Extreme load
      %{
        cpu_usage: 0.95,
        memory_usage: 4096.0,
        process_count: 50,
        message_queue_lengths: Enum.map(1..50, fn _ -> :rand.uniform(100) + 50 end),
        failure_rate: 0.15,
        throughput: 600.0
      }
    ]
  end

  defp generate_performance_metrics_variations do
    [
      # Good performance
      %{
        avg_response_time: 50.0,
        error_rate: 0.01,
        queue_depth: 5,
        resource_utilization: 0.4
      },
      # Degraded performance
      %{
        avg_response_time: 150.0,
        error_rate: 0.03,
        queue_depth: 15,
        resource_utilization: 0.7
      },
      # Poor performance
      %{
        avg_response_time: 400.0,
        error_rate: 0.08,
        queue_depth: 40,
        resource_utilization: 0.9
      },
      # Critical performance
      %{
        avg_response_time: 1000.0,
        error_rate: 0.2,
        queue_depth: 100,
        resource_utilization: 0.98
      }
    ]
  end

  defp generate_usage_trends(count) do
    base_cpu = 0.4
    trend_direction = :rand.uniform(3)  # 1=up, 2=down, 3=oscillating

    for i <- 1..count do
      cpu_adjustment = case trend_direction do
        1 -> i * 0.001  # Upward trend
        2 -> -i * 0.0005  # Downward trend
        3 -> :math.sin(i / 10) * 0.2  # Oscillating
      end

      %{
        timestamp: System.system_time(:millisecond) - (count - i) * 60_000,  # 1 minute intervals
        cpu_usage: max(0.0, min(1.0, base_cpu + cpu_adjustment + :rand.normal(0, 0.05))),
        memory_usage: 1000 + :rand.uniform(500),
        process_count: 10 + :rand.uniform(10),
        message_queue_lengths: Enum.map(1..5, fn _ -> :rand.uniform(20) end),
        failure_rate: max(0.0, 0.02 + :rand.normal(0, 0.01)),
        throughput: 200 + :rand.uniform(100)
      }
    end
  end

  defp generate_historical_data_with_patterns(count, pattern_type) do
    pattern_frequency = case pattern_type do
      :hourly -> 24
      :daily -> 7
      :weekly -> 4
    end

    for i <- 1..count do
      pattern_position = rem(i, pattern_frequency)
      pattern_amplitude = case pattern_type do
        :hourly -> 0.3 * :math.sin(2 * :math.pi * pattern_position / pattern_frequency)
        :daily -> 0.4 * :math.sin(2 * :math.pi * pattern_position / pattern_frequency)
        :weekly -> 0.2 * :math.sin(2 * :math.pi * pattern_position / pattern_frequency)
      end

      %{
        timestamp: i * 3600 * 1000,  # Hourly intervals
        cpu_usage: 0.5 + pattern_amplitude + :rand.normal(0, 0.1),
        memory_usage: 1500 + (pattern_amplitude * 500),
        process_count: 15 + round(pattern_amplitude * 10),
        message_queue_lengths: Enum.map(1..5, fn _ ->
          max(0, round(10 + pattern_amplitude * 20 + :rand.normal(0, 3)))
        end),
        failure_rate: max(0.0, 0.02 + pattern_amplitude * 0.05),
        throughput: 300 + pattern_amplitude * 100
      }
    end
  end

  defp generate_telemetry_events(count) do
    event_types = [
      [:app, :request],
      [:app, :response],
      [:app, :error],
      [:system, :cpu],
      [:system, :memory],
      [:database, :query],
      [:cache, :hit],
      [:cache, :miss]
    ]

    for i <- 1..count do
      event_type = Enum.random(event_types)

      %{
        event: event_type,
        measurements: %{
          duration: :rand.uniform(1000),
          count: 1,
          bytes: :rand.uniform(10_000)
        },
        metadata: %{
          timestamp: System.system_time(:millisecond) - :rand.uniform(3_600_000),
          type: Enum.random([:normal, :high_load, :error]),
          source: Enum.random([:web, :api, :worker, :database]),
          correlation_id: "event_#{i}"
        }
      }
    end
  end

  defp benchmark_adaptive_lifecycle(target_supervisor, config) do
    # Start adaptive supervisor
    {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(
      target_supervisor: target_supervisor,
      adaptation_config: config
    )

    try do
      # Simulate typical operations
      AdaptiveSupervisor.get_state(adaptive_pid)
      AdaptiveSupervisor.adapt_now(adaptive_pid)
      AdaptiveSupervisor.get_metrics(adaptive_pid)

      # Simulate configuration change
      AdaptiveSupervisor.update_config(adaptive_pid, %{scaling_factor: 1.8})

      # Simulate pause/resume
      AdaptiveSupervisor.pause_adaptation(adaptive_pid)
      AdaptiveSupervisor.resume_adaptation(adaptive_pid)

      :ok
    after
      if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
    end
  end

  defp benchmark_concurrent_adaptations(target_supervisor, concurrency_level) do
    {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: target_supervisor)

    try do
      # Run concurrent adaptation requests
      tasks = for _i <- 1..concurrency_level do
        Task.async(fn -> AdaptiveSupervisor.adapt_now(adaptive_pid) end)
      end

      Task.await_many(tasks, 5000)
    after
      if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
    end
  end

  defp simulate_sustained_load(target_supervisor, load_level, duration_ms) do
    {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: target_supervisor)

    try do
      start_time = System.system_time(:millisecond)

      # Generate sustained load
      while System.system_time(:millisecond) - start_time < duration_ms do
        case load_level do
          :light ->
            if :rand.uniform() < 0.1, do: AdaptiveSupervisor.get_state(adaptive_pid)

          :medium ->
            if :rand.uniform() < 0.3, do: AdaptiveSupervisor.get_metrics(adaptive_pid)
            if :rand.uniform() < 0.1, do: AdaptiveSupervisor.adapt_now(adaptive_pid)

          :heavy ->
            AdaptiveSupervisor.get_state(adaptive_pid)
            if :rand.uniform() < 0.5, do: AdaptiveSupervisor.get_metrics(adaptive_pid)
            if :rand.uniform() < 0.2, do: AdaptiveSupervisor.adapt_now(adaptive_pid)
        end

        Process.sleep(10)
      end
    after
      if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
    end
  end

  defp stress_test_rapid_changes(target_supervisor) do
    {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: target_supervisor)

    try do
      # Rapid fire configuration changes
      for i <- 1..50 do
        AdaptiveSupervisor.update_config(adaptive_pid, %{
          max_workers: 10 + rem(i, 20),
          scaling_factor: 1.0 + rem(i, 5) * 0.5
        })
        AdaptiveSupervisor.adapt_now(adaptive_pid)
      end
    after
      if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
    end
  end

  defp stress_test_high_failure_rate(target_supervisor) do
    {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: target_supervisor)

    try do
      # Simulate high failure conditions
      high_failure_load = %{
        cpu_usage: 0.95,
        memory_usage: 3000.0,
        process_count: 40,
        message_queue_lengths: Enum.map(1..40, fn _ -> :rand.uniform(200) + 100 end),
        failure_rate: 0.3,  # Very high failure rate
        throughput: 50.0  # Low throughput due to failures
      }

      high_failure_perf = %{
        avg_response_time: 2000.0,
        error_rate: 0.25,
        queue_depth: 200,
        resource_utilization: 0.98
      }

      # Stress with high failure scenario
      for _i <- 1..20 do
        AdaptiveSupervisor.evolve_topology(high_failure_load, high_failure_perf)
        Process.sleep(50)
      end
    after
      if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
    end
  end

  defp stress_test_memory_pressure(_target_supervisor) do
    # Simulate memory pressure by creating many large data structures
    large_data = for _i <- 1..1000 do
      generate_usage_trends(1000)
    end

    # Process the large dataset
    for data_chunk <- large_data do
      AdaptiveSupervisor.predict_scaling_needs(data_chunk)
    end
  end

  defp stress_test_cpu_saturation(_target_supervisor) do
    # Simulate CPU intensive operations
    for _i <- 1..100 do
      # CPU-intensive pattern detection
      complex_data = generate_historical_data_with_patterns(500, :hourly)
      AdaptiveSupervisor.detect_patterns(complex_data)
    end
  end

  defp generate_rollback_scenarios do
    [
      # Simple rollback scenario
      %{
        adaptations: 1,
        complexity: :simple,
        topology_changes: 2
      },
      # Multiple adaptations scenario
      %{
        adaptations: 5,
        complexity: :medium,
        topology_changes: 10
      },
      # Complex topology scenario
      %{
        adaptations: 3,
        complexity: :complex,
        topology_changes: 25
      },
      # Deep rollback stack scenario
      %{
        adaptations: 15,
        complexity: :deep,
        topology_changes: 50
      }
    ]
  end

  defp benchmark_rollback_performance(scenario) do
    # This would simulate the rollback scenario
    # For now, just create some load to benchmark
    load_pattern = %{
      cpu_usage: 0.7,
      memory_usage: 1500.0,
      process_count: scenario.topology_changes,
      message_queue_lengths: Enum.map(1..scenario.topology_changes, fn _ -> :rand.uniform(30) end),
      failure_rate: 0.05,
      throughput: 200.0
    }

    performance_metrics = %{
      avg_response_time: 100.0,
      error_rate: 0.02,
      queue_depth: 15,
      resource_utilization: 0.7
    }

    # Simulate rollback operations
    for _i <- 1..scenario.adaptations do
      AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)
    end
  end

  defp while(condition, func) when is_function(condition, 0) and is_function(func, 0) do
    if condition.() do
      func.()
      while(condition, func)
    end
  end
end
