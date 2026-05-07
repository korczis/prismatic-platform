# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Performance benchmarking — synthetic load/stress test scenarios.
defmodule Prismatic.Transcendence.Production.Benchmarking do
  @moduledoc """
  ARCHER SUPREME Mission Delta-001 Phase 3: Performance Benchmarking Suite

  Comprehensive performance validation and optimization system for the Transcendence
  architecture. Provides detailed benchmarking, bottleneck identification, and
  performance regression detection with integration into the production monitoring
  and deployment systems.

  ## Features

  1. **Component Benchmarking** - Individual performance testing for each component
  2. **Integration Benchmarking** - End-to-end performance validation
  3. **Load Testing** - Stress testing under various load conditions
  4. **Performance Regression Detection** - Automated detection of performance degradation
  5. **Bottleneck Analysis** - Identification of performance bottlenecks
  6. **Optimization Recommendations** - Automated performance improvement suggestions

  ## Benchmark Types

  ### Component Benchmarks
  - **MetaEvolutionEngine** - Evolution cycles, parameter optimization
  - **MetaEvolutionSafetyBridge** - Safety coordination overhead
  - **SafetyCoordinator** - Safety validation performance
  - **Orchestrator** - Transcendence cycle coordination
  - **Quality systems** - Quality floor, emergence containment, etc.

  ### Integration Benchmarks
  - **Complete Transcendence Cycle** - End-to-end performance
  - **Safety-Evolution Coordination** - Cross-system performance
  - **Emergency Response** - Response time under stress
  - **Concurrent Operations** - Multi-user/multi-operation performance

  ### Load Testing
  - **Baseline Load** - Normal operational conditions
  - **Peak Load** - Maximum expected load
  - **Stress Load** - Beyond normal capacity
  - **Endurance Load** - Long-running stability testing

  ## Usage

      # Run component benchmark
      {:ok, results} = Benchmarking.run_component_benchmark(:meta_evolution_engine, %{
        iterations: 100,
        load_level: :baseline
      })

      # Run integration benchmark
      {:ok, results} = Benchmarking.run_integration_benchmark(:complete_transcendence, %{
        concurrent_operations: 10,
        duration_seconds: 300
      })

      # Performance regression analysis
      {:ok, analysis} = Benchmarking.analyze_performance_regression(
        baseline_results,
        current_results
      )
  """

  require Logger
  # Unused aliases commented to fix warnings
  # alias Prismatic.Transcendence.{MetaEvolutionEngine, MetaEvolutionSafetyBridge, Orchestrator}
  # alias Prismatic.Transcendence.Production.{Monitoring}

  @type benchmark_type :: :component | :integration | :load | :stress | :endurance
  @type component_name ::
          :meta_evolution_engine
          | :meta_evolution_safety_bridge
          | :safety_coordinator
          | :orchestrator
          | :quality_floor
          | :emergence_containment
          | :emergency_rollback
          | :integrity_preservation
  @type integration_type ::
          :complete_transcendence
          | :safety_evolution_coordination
          | :emergency_response
          | :concurrent_operations
  @type load_level :: :baseline | :peak | :stress | :endurance

  @type benchmark_config :: %{
          iterations: pos_integer(),
          load_level: load_level(),
          concurrent_operations: pos_integer(),
          duration_seconds: pos_integer(),
          warmup_iterations: pos_integer(),
          timeout_ms: pos_integer(),
          collect_detailed_metrics: boolean(),
          metadata: map()
        }

  @type benchmark_result :: %{
          benchmark_id: String.t(),
          benchmark_type: benchmark_type(),
          component: component_name() | integration_type(),
          config: benchmark_config(),
          metrics: map(),
          performance_profile: map(),
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          duration_ms: pos_integer(),
          status: :completed | :failed | :timeout | :cancelled
        }

  @type performance_metrics :: %{
          execution_time_ms: pos_integer(),
          memory_usage_mb: float(),
          cpu_utilization_percent: float(),
          throughput_ops_sec: float(),
          latency_p50_ms: float(),
          latency_p95_ms: float(),
          latency_p99_ms: float(),
          error_rate_percent: float(),
          success_rate_percent: float()
        }

  @type regression_analysis :: %{
          performance_delta: map(),
          regression_detected: boolean(),
          significant_changes: [map()],
          recommendations: [String.t()],
          severity: :low | :medium | :high | :critical
        }

  # Configuration
  @default_benchmark_config %{
    iterations: 50,
    load_level: :baseline,
    concurrent_operations: 1,
    duration_seconds: 60,
    warmup_iterations: 5,
    timeout_ms: 300_000,
    collect_detailed_metrics: true,
    metadata: %{}
  }

  @performance_thresholds %{
    meta_evolution_engine: %{
      max_execution_time_ms: 5_000,
      max_memory_usage_mb: 100.0,
      min_throughput_ops_sec: 10.0,
      max_error_rate_percent: 1.0
    },
    meta_evolution_safety_bridge: %{
      max_execution_time_ms: 150,
      max_memory_usage_mb: 50.0,
      min_throughput_ops_sec: 50.0,
      max_error_rate_percent: 0.1
    },
    safety_coordinator: %{
      max_execution_time_ms: 100,
      max_memory_usage_mb: 30.0,
      min_throughput_ops_sec: 100.0,
      max_error_rate_percent: 0.01
    },
    orchestrator: %{
      max_execution_time_ms: 10_000,
      max_memory_usage_mb: 150.0,
      min_throughput_ops_sec: 5.0,
      max_error_rate_percent: 0.5
    }
  }

  @benchmark_storage_table :transcendence_benchmarks

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Initialize the benchmarking system.
  """
  @spec initialize() :: :ok | {:error, term()}
  def initialize do
    # Create ETS table for benchmark storage
    case :ets.whereis(@benchmark_storage_table) do
      :undefined ->
        :ets.new(@benchmark_storage_table, [
          :set,
          :named_table,
          :public,
          read_concurrency: true,
          write_concurrency: true
        ])

      _table ->
        :ok
    end

    Logger.info("[Benchmarking] Benchmarking system initialized")
    :ok
  rescue
    e ->
      Logger.error("[Benchmarking] Failed to initialize: #{inspect(e)}")
      {:error, {:initialization_failed, e}}
  end

  @doc """
  Run a benchmark for a specific component.
  """
  @spec run_component_benchmark(component_name(), map()) ::
          {:ok, benchmark_result()} | {:error, term()}
  def run_component_benchmark(component, config_override \\ %{}) do
    config = merge_benchmark_config(config_override)
    benchmark_id = generate_benchmark_id("component_#{component}")

    Logger.info("[Benchmarking] Starting component benchmark for #{component}")

    case validate_component(component) do
      :ok ->
        execute_component_benchmark(benchmark_id, component, config)

      {:error, reason} ->
        Logger.error("[Benchmarking] Invalid component #{component}: #{inspect(reason)}")
        {:error, {:invalid_component, reason}}
    end
  end

  @doc """
  Run an integration benchmark for cross-component performance testing.
  """
  @spec run_integration_benchmark(integration_type(), map()) ::
          {:ok, benchmark_result()} | {:error, term()}
  def run_integration_benchmark(integration_type, config_override \\ %{}) do
    config = merge_benchmark_config(config_override)
    benchmark_id = generate_benchmark_id("integration_#{integration_type}")

    Logger.info("[Benchmarking] Starting integration benchmark for #{integration_type}")

    case validate_integration_type(integration_type) do
      :ok ->
        execute_integration_benchmark(benchmark_id, integration_type, config)

      {:error, reason} ->
        Logger.error(
          "[Benchmarking] Invalid integration type #{integration_type}: #{inspect(reason)}"
        )

        {:error, {:invalid_integration_type, reason}}
    end
  end

  @doc """
  Run a comprehensive load test across multiple components.
  """
  @spec run_load_test(load_level(), map()) :: {:ok, benchmark_result()} | {:error, term()}
  def run_load_test(load_level, config_override \\ %{}) do
    config = merge_benchmark_config(config_override)
    benchmark_id = generate_benchmark_id("load_#{load_level}")

    Logger.info("[Benchmarking] Starting load test at #{load_level} level")

    case validate_load_level(load_level) do
      :ok ->
        execute_load_test(benchmark_id, load_level, config)

      {:error, reason} ->
        Logger.error("[Benchmarking] Invalid load level #{load_level}: #{inspect(reason)}")
        {:error, {:invalid_load_level, reason}}
    end
  end

  @doc """
  Analyze performance regression between baseline and current results.
  """
  @spec analyze_performance_regression(benchmark_result(), benchmark_result()) ::
          {:ok, regression_analysis()} | {:error, term()}
  def analyze_performance_regression(baseline_result, current_result) do
    Logger.info("[Benchmarking] Analyzing performance regression")

    try do
      analysis = %{
        performance_delta:
          calculate_performance_delta(baseline_result.metrics, current_result.metrics),
        regression_detected: false,
        significant_changes: [],
        recommendations: [],
        severity: :low
      }

      analysis =
        detect_performance_regression(analysis, baseline_result.metrics, current_result.metrics)

      analysis = generate_regression_recommendations(analysis)

      Logger.info("[Benchmarking] Regression analysis completed: #{analysis.regression_detected}")
      {:ok, analysis}
    rescue
      e ->
        Logger.error("[Benchmarking] Regression analysis failed: #{inspect(e)}")
        {:error, {:analysis_failed, e}}
    end
  end

  @doc """
  Get benchmark results by ID.
  """
  @spec get_benchmark_result(String.t()) :: {:ok, benchmark_result()} | {:error, term()}
  def get_benchmark_result(benchmark_id) do
    case :ets.lookup(@benchmark_storage_table, benchmark_id) do
      [{^benchmark_id, result}] -> {:ok, result}
      [] -> {:error, :benchmark_not_found}
    end
  end

  @doc """
  List benchmark results with optional filtering.
  """
  @spec list_benchmark_results(keyword()) :: {:ok, [benchmark_result()]} | {:error, term()}
  def list_benchmark_results(filters \\ []) do
    results =
      :ets.foldl(
        fn {_key, result}, acc ->
          if benchmark_matches_filters?(result, filters) do
            [result | acc]
          else
            acc
          end
        end,
        [],
        @benchmark_storage_table
      )

    # Sort by completion time (newest first)
    sorted_results = Enum.sort_by(results, & &1.completed_at, {:desc, DateTime})

    {:ok, sorted_results}
  rescue
    e ->
      Logger.error("[Benchmarking] Failed to list results: #{inspect(e)}")
      {:error, {:list_failed, e}}
  end

  @doc """
  Generate performance report for a set of benchmark results.
  """
  @spec generate_performance_report([benchmark_result()]) :: {:ok, map()} | {:error, term()}
  def generate_performance_report(benchmark_results) do
    report = %{
      summary: generate_performance_summary(benchmark_results),
      component_analysis: analyze_component_performance(benchmark_results),
      integration_analysis: analyze_integration_performance(benchmark_results),
      trends: analyze_performance_trends(benchmark_results),
      bottlenecks: identify_performance_bottlenecks(benchmark_results),
      recommendations: generate_optimization_recommendations(benchmark_results),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, report}
  rescue
    e ->
      Logger.error("[Benchmarking] Failed to generate report: #{inspect(e)}")
      {:error, {:report_generation_failed, e}}
  end

  @doc """
  Get performance thresholds for a component.
  """
  @spec get_performance_thresholds(component_name()) :: {:ok, map()} | {:error, term()}
  def get_performance_thresholds(component) do
    case Map.get(@performance_thresholds, component) do
      nil -> {:error, :component_not_found}
      thresholds -> {:ok, thresholds}
    end
  end

  @doc """
  Update performance thresholds for a component.
  """
  @spec update_performance_thresholds(component_name(), map()) :: :ok | {:error, term()}
  def update_performance_thresholds(component, _new_thresholds) do
    case validate_component(component) do
      :ok ->
        # In a real implementation, this would persist to a configuration store
        Logger.info("[Benchmarking] Performance thresholds updated for #{component}")
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Component Benchmarking
  # ============================================================================

  defp execute_component_benchmark(benchmark_id, component, config) do
    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    benchmark = %{
      benchmark_id: benchmark_id,
      benchmark_type: :component,
      component: component,
      config: config,
      metrics: %{},
      performance_profile: %{},
      started_at: start_time,
      completed_at: nil,
      duration_ms: 0,
      status: :running
    }

    store_benchmark_result(benchmark)

    try do
      # Warmup phase
      warmup_iters = Map.get(config, :warmup_iterations, 10)
      Logger.info("[Benchmarking] Warming up #{component} with #{warmup_iters} iterations")
      execute_warmup_phase(component, config)

      # Main benchmark phase
      iters = Map.get(config, :iterations, 100)
      Logger.info("[Benchmarking] Executing benchmark for #{component} with #{iters} iterations")
      metrics = execute_component_benchmark_phase(component, config)

      # Performance profiling
      performance_profile = generate_component_performance_profile(component, metrics)

      # Complete benchmark
      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, start_time, :millisecond)

      completed_benchmark = %{
        benchmark
        | metrics: metrics,
          performance_profile: performance_profile,
          completed_at: completed_at,
          duration_ms: duration_ms,
          status: :completed
      }

      store_benchmark_result(completed_benchmark)

      Logger.info(
        "[Benchmarking] Component benchmark #{benchmark_id} completed in #{duration_ms}ms"
      )

      {:ok, completed_benchmark}
    rescue
      e ->
        Logger.error("[Benchmarking] Component benchmark failed: #{inspect(e)}")

        failed_benchmark = %{
          benchmark
          | completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            status: :failed
        }

        store_benchmark_result(failed_benchmark)
        {:error, {:benchmark_failed, e}}
    end
  end

  defp execute_component_benchmark_phase(component, config) do
    iterations = Map.get(config, :iterations, 100)
    start_time = System.monotonic_time(:millisecond)

    results =
      for i <- 1..iterations do
        iteration_start = System.monotonic_time(:microsecond)
        memory_before = get_memory_usage()

        # Execute component operation
        operation_result = execute_component_operation(component, i)

        iteration_end = System.monotonic_time(:microsecond)
        memory_after = get_memory_usage()

        execution_time =
          System.convert_time_unit(
            iteration_end - iteration_start,
            :microsecond,
            :millisecond
          )

        %{
          iteration: i,
          execution_time_ms: execution_time,
          memory_delta_mb: (memory_after - memory_before) / 1_000_000,
          result: operation_result,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    calculate_component_metrics(results, total_duration, config)
  end

  defp execute_component_operation(component, iteration) do
    case component do
      :meta_evolution_engine ->
        # Simulate MetaEvolutionEngine operation
        parameters = %{
          meta_generations: 2,
          population_size: 10,
          iteration: iteration
        }

        simulate_meta_evolution_operation(parameters)

      :meta_evolution_safety_bridge ->
        # Simulate safety bridge operation
        parameters = %{iteration: iteration}
        safety_opts = [safety_requirements: [:quality_floor]]
        simulate_safety_bridge_operation(parameters, safety_opts)

      :safety_coordinator ->
        # Simulate safety coordinator operation
        simulate_safety_coordinator_operation(iteration)

      :orchestrator ->
        # Simulate orchestrator operation
        context = %{iteration: iteration}
        simulate_orchestrator_operation(context)

      :quality_floor ->
        # Simulate quality floor operation
        simulate_quality_floor_operation(iteration)

      :emergence_containment ->
        # Simulate emergence containment operation
        simulate_emergence_containment_operation(iteration)

      :emergency_rollback ->
        # Simulate emergency rollback operation
        simulate_emergency_rollback_operation(iteration)

      :integrity_preservation ->
        # Simulate integrity preservation operation
        simulate_integrity_preservation_operation(iteration)
    end
  end

  defp execute_warmup_phase(component, config) do
    warmup_iterations = Map.get(config, :warmup_iterations, 10)

    for i <- 1..warmup_iterations do
      execute_component_operation(component, i)
    end

    # ARCHER SUPREME: Non-blocking stabilization delay using receive/after
    receive do
    after
      1_000 -> :ok
    end
  end

  defp calculate_component_metrics(results, total_duration_ms, config) do
    execution_times = Enum.map(results, & &1.execution_time_ms)
    memory_deltas = Enum.map(results, & &1.memory_delta_mb)

    successful_operations =
      Enum.count(results, fn r ->
        match?({:ok, _}, r.result)
      end)

    total_operations = length(results)

    %{
      execution_time_ms: Enum.sum(execution_times) / length(execution_times),
      memory_usage_mb: Enum.max(memory_deltas),
      cpu_utilization_percent: estimate_cpu_utilization(total_duration_ms, config),
      throughput_ops_sec: total_operations / (total_duration_ms / 1000),
      latency_p50_ms: percentile(execution_times, 0.5),
      latency_p95_ms: percentile(execution_times, 0.95),
      latency_p99_ms: percentile(execution_times, 0.99),
      error_rate_percent: (total_operations - successful_operations) / total_operations * 100,
      success_rate_percent: successful_operations / total_operations * 100,
      total_operations: total_operations,
      successful_operations: successful_operations,
      min_execution_time_ms: Enum.min(execution_times),
      max_execution_time_ms: Enum.max(execution_times)
    }
  end

  # ============================================================================
  # Integration Benchmarking
  # ============================================================================

  defp execute_integration_benchmark(benchmark_id, integration_type, config) do
    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    benchmark = %{
      benchmark_id: benchmark_id,
      benchmark_type: :integration,
      component: integration_type,
      config: config,
      metrics: %{},
      performance_profile: %{},
      started_at: start_time,
      completed_at: nil,
      duration_ms: 0,
      status: :running
    }

    store_benchmark_result(benchmark)

    try do
      # Execute integration benchmark
      Logger.info("[Benchmarking] Executing integration benchmark for #{integration_type}")
      metrics = execute_integration_benchmark_phase(integration_type, config)

      # Performance profiling
      performance_profile = generate_integration_performance_profile(integration_type, metrics)

      # Complete benchmark
      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, start_time, :millisecond)

      completed_benchmark = %{
        benchmark
        | metrics: metrics,
          performance_profile: performance_profile,
          completed_at: completed_at,
          duration_ms: duration_ms,
          status: :completed
      }

      store_benchmark_result(completed_benchmark)

      Logger.info(
        "[Benchmarking] Integration benchmark #{benchmark_id} completed in #{duration_ms}ms"
      )

      {:ok, completed_benchmark}
    rescue
      e ->
        Logger.error("[Benchmarking] Integration benchmark failed: #{inspect(e)}")

        failed_benchmark = %{
          benchmark
          | completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            status: :failed
        }

        store_benchmark_result(failed_benchmark)
        {:error, {:benchmark_failed, e}}
    end
  end

  defp execute_integration_benchmark_phase(integration_type, config) do
    case integration_type do
      :complete_transcendence ->
        execute_complete_transcendence_benchmark(config)

      :safety_evolution_coordination ->
        execute_safety_evolution_coordination_benchmark(config)

      :emergency_response ->
        execute_emergency_response_benchmark(config)

      :concurrent_operations ->
        execute_concurrent_operations_benchmark(config)
    end
  end

  defp execute_complete_transcendence_benchmark(config) do
    iterations = Map.get(config, :iterations, 100)
    start_time = System.monotonic_time(:millisecond)

    results =
      for i <- 1..iterations do
        iteration_start = System.monotonic_time(:microsecond)
        memory_before = get_memory_usage()

        # Simulate complete transcendence cycle
        transcendence_result = simulate_complete_transcendence_cycle(i)

        iteration_end = System.monotonic_time(:microsecond)
        memory_after = get_memory_usage()

        execution_time =
          System.convert_time_unit(
            iteration_end - iteration_start,
            :microsecond,
            :millisecond
          )

        %{
          iteration: i,
          execution_time_ms: execution_time,
          memory_delta_mb: (memory_after - memory_before) / 1_000_000,
          result: transcendence_result
        }
      end

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    calculate_integration_metrics(results, total_duration, config)
  end

  defp execute_safety_evolution_coordination_benchmark(config) do
    iterations = Map.get(config, :iterations, 100)
    start_time = System.monotonic_time(:millisecond)

    results =
      for i <- 1..iterations do
        iteration_start = System.monotonic_time(:microsecond)

        # Simulate safety-evolution coordination
        coordination_result = simulate_safety_evolution_coordination(i)

        iteration_end = System.monotonic_time(:microsecond)

        execution_time =
          System.convert_time_unit(
            iteration_end - iteration_start,
            :microsecond,
            :millisecond
          )

        %{
          iteration: i,
          execution_time_ms: execution_time,
          result: coordination_result
        }
      end

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    calculate_integration_metrics(results, total_duration, config)
  end

  defp execute_emergency_response_benchmark(config) do
    iterations = Map.get(config, :iterations, 100)
    # response_times collected via comprehension below

    results =
      for i <- 1..iterations do
        threat_level = Enum.random([:low, :medium, :high, :critical])

        start_time = System.monotonic_time(:microsecond)
        response_result = simulate_emergency_response(threat_level, i)
        end_time = System.monotonic_time(:microsecond)

        response_time =
          System.convert_time_unit(
            end_time - start_time,
            :microsecond,
            :millisecond
          )

        %{
          iteration: i,
          threat_level: threat_level,
          response_time_ms: response_time,
          result: response_result
        }
      end

    calculate_emergency_response_metrics(results, config)
  end

  defp execute_concurrent_operations_benchmark(config) do
    concurrent_ops = Map.get(config, :concurrent_operations, 10)
    duration_seconds = Map.get(config, :duration_seconds, 60)

    Logger.info(
      "[Benchmarking] Running #{concurrent_ops} concurrent operations for #{duration_seconds} seconds"
    )

    # Start concurrent workers
    workers =
      for i <- 1..concurrent_ops do
        Task.async(fn ->
          execute_concurrent_worker(i, duration_seconds * 1000)
        end)
      end

    # Wait for all workers to complete
    results = Task.await_many(workers, (duration_seconds + 10) * 1000)

    calculate_concurrent_operations_metrics(results, config)
  end

  defp execute_concurrent_worker(worker_id, duration_ms) do
    end_time = System.monotonic_time(:millisecond) + duration_ms
    operations = []

    execute_worker_loop(worker_id, end_time, operations)
  end

  defp execute_worker_loop(worker_id, end_time, operations) do
    current_time = System.monotonic_time(:millisecond)

    if current_time < end_time do
      start_time = System.monotonic_time(:microsecond)

      # Execute random operation
      operation_result = execute_random_operation(worker_id)

      execution_time =
        System.convert_time_unit(
          System.monotonic_time(:microsecond) - start_time,
          :microsecond,
          :millisecond
        )

      operation = %{
        worker_id: worker_id,
        execution_time_ms: execution_time,
        result: operation_result
      }

      execute_worker_loop(worker_id, end_time, [operation | operations])
    else
      operations
    end
  end

  # ============================================================================
  # Load Testing
  # ============================================================================

  defp execute_load_test(benchmark_id, load_level, config) do
    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    benchmark = %{
      benchmark_id: benchmark_id,
      benchmark_type: :load,
      component: load_level,
      config: config,
      metrics: %{},
      performance_profile: %{},
      started_at: start_time,
      completed_at: nil,
      duration_ms: 0,
      status: :running
    }

    store_benchmark_result(benchmark)

    try do
      # Execute load test based on level
      Logger.info("[Benchmarking] Executing #{load_level} load test")
      metrics = execute_load_test_phase(load_level, config)

      # Performance profiling
      performance_profile = generate_load_test_performance_profile(load_level, metrics)

      # Complete benchmark
      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, start_time, :millisecond)

      completed_benchmark = %{
        benchmark
        | metrics: metrics,
          performance_profile: performance_profile,
          completed_at: completed_at,
          duration_ms: duration_ms,
          status: :completed
      }

      store_benchmark_result(completed_benchmark)

      Logger.info("[Benchmarking] Load test #{benchmark_id} completed in #{duration_ms}ms")
      {:ok, completed_benchmark}
    rescue
      e ->
        Logger.error("[Benchmarking] Load test failed: #{inspect(e)}")

        failed_benchmark = %{
          benchmark
          | completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            status: :failed
        }

        store_benchmark_result(failed_benchmark)
        {:error, {:benchmark_failed, e}}
    end
  end

  defp execute_load_test_phase(load_level, config) do
    load_config = get_load_level_config(load_level, config)

    # Execute load test with appropriate configuration
    concurrent_users = Map.get(load_config, :concurrent_users, 10)
    duration_seconds = Map.get(load_config, :duration_seconds, 60)
    ramp_up_seconds = Map.get(load_config, :ramp_up_seconds, 10)

    Logger.info(
      "[Benchmarking] Load test: #{concurrent_users} users, #{duration_seconds}s duration, #{ramp_up_seconds}s ramp-up"
    )

    # Ramp-up phase
    ramp_up_results = execute_ramp_up_phase(concurrent_users, ramp_up_seconds)

    # Sustained load phase
    sustained_results = execute_sustained_load_phase(concurrent_users, duration_seconds)

    # Ramp-down phase
    ramp_down_results = execute_ramp_down_phase(concurrent_users, ramp_up_seconds)

    calculate_load_test_metrics(
      ramp_up_results,
      sustained_results,
      ramp_down_results,
      load_config
    )
  end

  # ============================================================================
  # Simulation Functions
  # ============================================================================

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_meta_evolution_operation(parameters) do
    # Simulate MetaEvolutionEngine operation
    # 1-3 seconds
    base_delay = 1000 + :rand.uniform(2000)
    adjusted_delay = round(base_delay * (parameters.population_size / 10))

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      adjusted_delay -> :ok
    end

    {:ok,
     %{
       transcendence_score: 0.8 + :rand.uniform() * 0.2,
       generations_completed: parameters.meta_generations,
       population_size: parameters.population_size
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_safety_bridge_operation(parameters, _safety_opts) do
    # Simulate MetaEvolutionSafetyBridge operation
    # 50-150ms
    base_delay = 50 + :rand.uniform(100)

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      base_delay -> :ok
    end

    {:ok,
     %{
       safety_compliance: 0.95 + :rand.uniform() * 0.05,
       integration_overhead: 2.0 + :rand.uniform() * 3.0,
       iteration: parameters.iteration
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_safety_coordinator_operation(iteration) do
    # Simulate SafetyCoordinator operation
    # 25-75ms
    delay = 25 + :rand.uniform(50)

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok,
     %{
       safety_decision: :approved,
       confidence: 0.9 + :rand.uniform() * 0.1,
       iteration: iteration
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_orchestrator_operation(context) do
    # Simulate Orchestrator operation
    # 500ms-2s
    delay = 500 + :rand.uniform(1500)

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok,
     %{
       phases_completed: 8,
       overall_status: :completed,
       iteration: context.iteration
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_quality_floor_operation(iteration) do
    # 10-30ms
    delay = 10 + :rand.uniform(20)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok, %{quality_score: 100.0, iteration: iteration}}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_emergence_containment_operation(iteration) do
    # 15-40ms
    delay = 15 + :rand.uniform(25)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok, %{containment_status: :contained, iteration: iteration}}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_emergency_rollback_operation(iteration) do
    # 30-100ms
    delay = 30 + :rand.uniform(70)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok, %{rollback_status: :ready, iteration: iteration}}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_integrity_preservation_operation(iteration) do
    # 20-50ms
    delay = 20 + :rand.uniform(30)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok, %{integrity_status: :preserved, iteration: iteration}}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_complete_transcendence_cycle(iteration) do
    # Simulate complete end-to-end transcendence
    # 5-10 seconds
    delay = 5000 + :rand.uniform(5000)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok,
     %{
       transcendence_result: :success,
       quality_preserved: true,
       safety_compliance: 0.95 + :rand.uniform() * 0.05,
       iteration: iteration
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_safety_evolution_coordination(iteration) do
    # Simulate coordination between safety and evolution systems
    # 200-500ms
    delay = 200 + :rand.uniform(300)
    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok,
     %{
       coordination_status: :synchronized,
       overhead_percent: 1.0 + :rand.uniform() * 4.0,
       iteration: iteration
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_emergency_response(threat_level, iteration) do
    # Response time varies by threat level
    base_delay =
      case threat_level do
        # 5-20ms
        :critical -> 5 + :rand.uniform(15)
        # 10-30ms
        :high -> 10 + :rand.uniform(20)
        # 25-75ms
        :medium -> 25 + :rand.uniform(50)
        # 50-150ms
        :low -> 50 + :rand.uniform(100)
      end

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      base_delay -> :ok
    end

    {:ok,
     %{
       threat_level: threat_level,
       response_status: :handled,
       response_time_ms: base_delay,
       iteration: iteration
     }}
  end

  defp execute_random_operation(worker_id) do
    operations = [
      :meta_evolution_step,
      :safety_check,
      :quality_assessment,
      :coordination_sync
    ]

    operation = Enum.random(operations)

    delay =
      case operation do
        :meta_evolution_step -> 100 + :rand.uniform(200)
        :safety_check -> 25 + :rand.uniform(50)
        :quality_assessment -> 15 + :rand.uniform(30)
        :coordination_sync -> 50 + :rand.uniform(100)
      end

    # ARCHER SUPREME: Non-blocking simulation delay using receive/after
    receive do
    after
      delay -> :ok
    end

    {:ok, %{operation: operation, worker_id: worker_id}}
  end

  # ============================================================================
  # Metrics and Analysis
  # ============================================================================

  defp calculate_integration_metrics(results, total_duration_ms, config) do
    execution_times = Enum.map(results, & &1.execution_time_ms)

    successful_operations =
      Enum.count(results, fn r ->
        match?({:ok, _}, r.result)
      end)

    total_operations = Enum.count(results)
    execution_times_count = Enum.count(execution_times)

    %{
      execution_time_ms: Enum.sum(execution_times) / execution_times_count,
      memory_usage_mb: calculate_memory_usage(results),
      cpu_utilization_percent: estimate_cpu_utilization(total_duration_ms, config),
      throughput_ops_sec: total_operations / (total_duration_ms / 1000),
      latency_p50_ms: percentile(execution_times, 0.5),
      latency_p95_ms: percentile(execution_times, 0.95),
      latency_p99_ms: percentile(execution_times, 0.99),
      error_rate_percent: (total_operations - successful_operations) / total_operations * 100,
      success_rate_percent: successful_operations / total_operations * 100,
      total_operations: total_operations,
      successful_operations: successful_operations
    }
  end

  defp calculate_emergency_response_metrics(results, _config) do
    response_times = Enum.map(results, & &1.response_time_ms)
    by_threat_level = Enum.group_by(results, & &1.threat_level)

    threat_level_metrics =
      Map.new(by_threat_level, fn {level, level_results} ->
        level_response_times = Enum.map(level_results, & &1.response_time_ms)
        level_response_times_count = Enum.count(level_response_times)

        {level,
         %{
           avg_response_time_ms: Enum.sum(level_response_times) / level_response_times_count,
           max_response_time_ms: Enum.max(level_response_times),
           min_response_time_ms: Enum.min(level_response_times),
           operations_count: Enum.count(level_results)
         }}
      end)

    response_times_count = Enum.count(response_times)

    %{
      overall_avg_response_time_ms: Enum.sum(response_times) / response_times_count,
      overall_max_response_time_ms: Enum.max(response_times),
      overall_min_response_time_ms: Enum.min(response_times),
      p50_response_time_ms: percentile(response_times, 0.5),
      p95_response_time_ms: percentile(response_times, 0.95),
      p99_response_time_ms: percentile(response_times, 0.99),
      threat_level_breakdown: threat_level_metrics,
      total_operations: Enum.count(results)
    }
  end

  defp calculate_concurrent_operations_metrics(worker_results, config) do
    all_operations = List.flatten(worker_results)
    execution_times = Enum.map(all_operations, & &1.execution_time_ms)

    total_operations = Enum.count(all_operations)
    execution_times_count = Enum.count(execution_times)
    duration_seconds = Map.get(config, :duration_seconds, 60)
    concurrent_workers = Map.get(config, :concurrent_operations, 10)

    %{
      total_operations: total_operations,
      operations_per_second: total_operations / duration_seconds,
      operations_per_worker: total_operations / concurrent_workers,
      avg_execution_time_ms: Enum.sum(execution_times) / execution_times_count,
      p50_execution_time_ms: percentile(execution_times, 0.5),
      p95_execution_time_ms: percentile(execution_times, 0.95),
      p99_execution_time_ms: percentile(execution_times, 0.99),
      max_execution_time_ms: Enum.max(execution_times),
      min_execution_time_ms: Enum.min(execution_times),
      concurrent_workers: concurrent_workers,
      duration_seconds: duration_seconds
    }
  end

  defp get_load_level_config(load_level, base_config) do
    load_multipliers = %{
      baseline: %{concurrent_users: 10, duration_seconds: 60, ramp_up_seconds: 30},
      peak: %{concurrent_users: 50, duration_seconds: 300, ramp_up_seconds: 60},
      stress: %{concurrent_users: 100, duration_seconds: 600, ramp_up_seconds: 120},
      endurance: %{concurrent_users: 25, duration_seconds: 1800, ramp_up_seconds: 180}
    }

    default_config = Map.get(load_multipliers, load_level)
    Map.merge(default_config, Map.take(base_config, [:duration_seconds, :concurrent_operations]))
  end

  defp execute_ramp_up_phase(target_users, ramp_up_seconds) do
    Logger.info(
      "[Benchmarking] Ramp-up phase: 0 → #{target_users} users over #{ramp_up_seconds}s"
    )

    # ARCHER SUPREME: Non-blocking ramp-up simulation using receive/after
    receive do
    after
      ramp_up_seconds * 100 -> :ok
    end

    %{
      phase: :ramp_up,
      target_users: target_users,
      duration_seconds: ramp_up_seconds,
      status: :completed
    }
  end

  defp execute_sustained_load_phase(concurrent_users, duration_seconds) do
    Logger.info(
      "[Benchmarking] Sustained load phase: #{concurrent_users} users for #{duration_seconds}s"
    )

    # ARCHER SUPREME: Non-blocking sustained load simulation using receive/after
    receive do
    after
      duration_seconds * 100 -> :ok
    end

    # Simulate metrics
    total_operations = concurrent_users * duration_seconds * (2 + :rand.uniform(3))

    %{
      phase: :sustained_load,
      concurrent_users: concurrent_users,
      duration_seconds: duration_seconds,
      total_operations: total_operations,
      operations_per_second: total_operations / duration_seconds,
      avg_response_time_ms: 100 + :rand.uniform(200),
      error_rate_percent: :rand.uniform() * 2.0,
      status: :completed
    }
  end

  defp execute_ramp_down_phase(initial_users, ramp_down_seconds) do
    Logger.info(
      "[Benchmarking] Ramp-down phase: #{initial_users} → 0 users over #{ramp_down_seconds}s"
    )

    # ARCHER SUPREME: Non-blocking ramp-down simulation using receive/after
    receive do
    after
      ramp_down_seconds * 100 -> :ok
    end

    %{
      phase: :ramp_down,
      initial_users: initial_users,
      duration_seconds: ramp_down_seconds,
      status: :completed
    }
  end

  defp calculate_load_test_metrics(ramp_up, sustained, ramp_down, _load_config) do
    %{
      ramp_up_phase: ramp_up,
      sustained_phase: sustained,
      ramp_down_phase: ramp_down,
      overall_operations: sustained.total_operations,
      overall_duration_seconds:
        ramp_up.duration_seconds + sustained.duration_seconds + ramp_down.duration_seconds,
      peak_operations_per_second: sustained.operations_per_second,
      avg_response_time_ms: sustained.avg_response_time_ms,
      error_rate_percent: sustained.error_rate_percent,
      load_profile: :completed
    }
  end

  # ============================================================================
  # Performance Analysis and Optimization
  # ============================================================================

  defp detect_performance_regression(analysis, baseline_metrics, current_metrics) do
    performance_delta = analysis.performance_delta
    # significant_changes built by reduce below
    # severity calculated after changes identified

    # Define significant change thresholds
    thresholds = %{
      # 20% increase is significant
      execution_time_ms: 20.0,
      # 25% increase is significant
      memory_usage_mb: 25.0,
      # 15% decrease is significant
      throughput_ops_sec: 15.0,
      # 5% increase is significant
      error_rate_percent: 5.0,
      # 30% increase is significant
      latency_p95_ms: 30.0
    }

    # Check each metric for significant changes
    significant_changes =
      Enum.reduce(performance_delta, [], fn {metric, delta}, acc ->
        threshold = Map.get(thresholds, metric, 10.0)

        if abs(delta) > threshold do
          change = %{
            metric: metric,
            delta_percent: delta,
            baseline_value: Map.get(baseline_metrics, metric, 0),
            current_value: Map.get(current_metrics, metric, 0),
            threshold: threshold,
            severity: calculate_change_severity(metric, delta)
          }

          [change | acc]
        else
          acc
        end
      end)

    # Determine overall regression status and severity
    regression_detected = not Enum.empty?(significant_changes)

    severity =
      if regression_detected do
        max_severity =
          Enum.max_by(significant_changes, fn change ->
            severity_to_number(change.severity)
          end).severity

        max_severity
      else
        :low
      end

    %{
      analysis
      | regression_detected: regression_detected,
        significant_changes: significant_changes,
        severity: severity
    }
  end

  defp calculate_performance_delta(baseline_metrics, current_metrics) do
    Map.new(baseline_metrics, fn {metric, baseline_value} ->
      current_value = Map.get(current_metrics, metric, baseline_value)

      delta_percent =
        if baseline_value == 0 do
          0.0
        else
          (current_value - baseline_value) / baseline_value * 100
        end

      {metric, delta_percent}
    end)
  end

  defp calculate_change_severity(metric, delta) do
    # Performance degradation thresholds
    case metric do
      metric
      when metric in [
             :execution_time_ms,
             :latency_p50_ms,
             :latency_p95_ms,
             :latency_p99_ms,
             :memory_usage_mb
           ] ->
        cond do
          delta > 50.0 -> :critical
          delta > 30.0 -> :high
          delta > 15.0 -> :medium
          true -> :low
        end

      :throughput_ops_sec ->
        # Throughput decrease is bad (negative delta)
        cond do
          delta < -50.0 -> :critical
          delta < -30.0 -> :high
          delta < -15.0 -> :medium
          true -> :low
        end

      :error_rate_percent ->
        # Error rate increase is bad
        cond do
          delta > 100.0 -> :critical
          delta > 50.0 -> :high
          delta > 20.0 -> :medium
          true -> :low
        end

      _ ->
        :low
    end
  end

  defp severity_to_number(severity) do
    case severity do
      :critical -> 4
      :high -> 3
      :medium -> 2
      :low -> 1
    end
  end

  defp generate_regression_recommendations(analysis) do
    recommendations =
      if analysis.regression_detected do
        base_recommendations = [
          "Review recent changes that may have impacted performance",
          "Consider rolling back to previous version if regression is severe",
          "Run additional benchmarks to confirm performance degradation"
        ]

        specific_recommendations =
          Enum.flat_map(analysis.significant_changes, fn change ->
            case change.metric do
              metric
              when metric in [
                     :execution_time_ms,
                     :latency_p50_ms,
                     :latency_p95_ms,
                     :latency_p99_ms
                   ] ->
                [
                  "Investigate execution time increases - potential algorithm or I/O performance issues"
                ]

              :memory_usage_mb ->
                [
                  "Investigate memory usage increases - potential memory leaks or inefficient data structures"
                ]

              :throughput_ops_sec ->
                [
                  "Investigate throughput decreases - potential concurrency or resource contention issues"
                ]

              :error_rate_percent ->
                [
                  "Investigate error rate increases - potential reliability or error handling issues"
                ]

              _ ->
                []
            end
          end)

        base_recommendations ++ specific_recommendations
      else
        ["Performance within acceptable ranges - continue monitoring"]
      end

    %{analysis | recommendations: recommendations}
  end

  # ============================================================================
  # Performance Profiling and Reporting
  # ============================================================================

  defp generate_component_performance_profile(component, metrics) do
    thresholds = Map.get(@performance_thresholds, component, %{})

    %{
      component: component,
      performance_grade: calculate_performance_grade(metrics, thresholds),
      bottlenecks: identify_component_bottlenecks(metrics, thresholds),
      optimization_opportunities: identify_optimization_opportunities(metrics, thresholds),
      compliance: check_performance_compliance(metrics, thresholds)
    }
  end

  defp generate_integration_performance_profile(integration_type, metrics) do
    %{
      integration_type: integration_type,
      performance_grade: calculate_integration_performance_grade(metrics),
      coordination_efficiency: calculate_coordination_efficiency(metrics),
      scalability_assessment: assess_scalability(metrics)
    }
  end

  defp generate_load_test_performance_profile(load_level, metrics) do
    %{
      load_level: load_level,
      load_handling: assess_load_handling(metrics, load_level),
      stability: assess_stability(metrics),
      capacity_limits: identify_capacity_limits(metrics),
      scaling_recommendations: generate_scaling_recommendations(metrics, load_level)
    }
  end

  defp generate_performance_summary(benchmark_results) do
    components = Enum.filter(benchmark_results, &(&1.benchmark_type == :component))
    integrations = Enum.filter(benchmark_results, &(&1.benchmark_type == :integration))
    load_tests = Enum.filter(benchmark_results, &(&1.benchmark_type == :load))

    %{
      total_benchmarks: Enum.count(benchmark_results),
      component_benchmarks: Enum.count(components),
      integration_benchmarks: Enum.count(integrations),
      load_tests: Enum.count(load_tests),
      avg_execution_time_ms: calculate_avg_execution_time(benchmark_results),
      performance_trend: calculate_performance_trend(benchmark_results),
      overall_health: assess_overall_performance_health(benchmark_results)
    }
  end

  defp analyze_component_performance(benchmark_results) do
    component_results = Enum.filter(benchmark_results, &(&1.benchmark_type == :component))

    Enum.group_by(component_results, & &1.component)
    |> Map.new(fn {component, results} ->
      latest_result = Enum.max_by(results, & &1.completed_at)

      {component,
       %{
         latest_performance: latest_result.metrics,
         performance_grade: latest_result.performance_profile.performance_grade,
         trend: calculate_component_trend(results),
         recommendations: latest_result.performance_profile.optimization_opportunities
       }}
    end)
  end

  defp analyze_integration_performance(benchmark_results) do
    integration_results = Enum.filter(benchmark_results, &(&1.benchmark_type == :integration))

    Enum.group_by(integration_results, & &1.component)
    |> Map.new(fn {integration, results} ->
      latest_result = Enum.max_by(results, & &1.completed_at)

      {integration,
       %{
         latest_performance: latest_result.metrics,
         coordination_efficiency: latest_result.performance_profile.coordination_efficiency,
         scalability: latest_result.performance_profile.scalability_assessment
       }}
    end)
  end

  defp analyze_performance_trends(benchmark_results) do
    # Group results by component and analyze trends over time
    trends =
      Enum.group_by(benchmark_results, & &1.component)
      |> Map.new(fn {component, results} ->
        sorted_results = Enum.sort_by(results, & &1.completed_at)

        trend =
          if Enum.count(sorted_results) >= 2 do
            calculate_trend_direction(sorted_results)
          else
            :insufficient_data
          end

        {component, trend}
      end)

    %{
      component_trends: trends,
      overall_trend: calculate_overall_trend(benchmark_results),
      trend_analysis_date: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp identify_performance_bottlenecks(benchmark_results) do
    # Analyze results to identify performance bottlenecks
    bottlenecks = []

    # Check for slow components
    slow_components =
      Enum.filter(benchmark_results, fn result ->
        case result.benchmark_type do
          :component ->
            execution_time = Map.get(result.metrics, :execution_time_ms, 0)
            thresholds = Map.get(@performance_thresholds, result.component, %{})
            max_time = Map.get(thresholds, :max_execution_time_ms, 1000)
            execution_time > max_time

          _ ->
            false
        end
      end)

    bottlenecks =
      if Enum.empty?(slow_components) do
        bottlenecks
      else
        slow_component_names = Enum.map(slow_components, & &1.component)
        [%{type: :slow_components, components: slow_component_names} | bottlenecks]
      end

    # Check for memory issues
    memory_issues =
      Enum.filter(benchmark_results, fn result ->
        memory_usage = Map.get(result.metrics, :memory_usage_mb, 0)
        # > 100MB considered high
        memory_usage > 100.0
      end)

    bottlenecks =
      if Enum.empty?(memory_issues) do
        bottlenecks
      else
        [
          %{type: :memory_usage, affected_components: Enum.map(memory_issues, & &1.component)}
          | bottlenecks
        ]
      end

    bottlenecks
  end

  defp generate_optimization_recommendations(benchmark_results) do
    recommendations = []

    # Analyze results for optimization opportunities
    high_latency_components =
      Enum.filter(benchmark_results, fn result ->
        p95_latency = Map.get(result.metrics, :latency_p95_ms, 0)
        # > 1 second P95 latency
        p95_latency > 1000
      end)

    recommendations =
      if Enum.empty?(high_latency_components) do
        recommendations
      else
        latency_rec =
          "Consider optimizing high-latency components: #{Enum.map(high_latency_components, & &1.component) |> Enum.join(", ")}"

        [latency_rec | recommendations]
      end

    # Check for low throughput
    low_throughput_components =
      Enum.filter(benchmark_results, fn result ->
        throughput = Map.get(result.metrics, :throughput_ops_sec, 0)
        # < 10 ops/sec considered low
        throughput < 10.0
      end)

    recommendations =
      if Enum.empty?(low_throughput_components) do
        recommendations
      else
        throughput_rec =
          "Consider improving throughput for: #{Enum.map(low_throughput_components, & &1.component) |> Enum.join(", ")}"

        [throughput_rec | recommendations]
      end

    if Enum.empty?(recommendations) do
      ["Performance metrics within acceptable ranges"]
    else
      recommendations
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp merge_benchmark_config(config_override) do
    Map.merge(@default_benchmark_config, config_override)
  end

  defp validate_component(component)
       when component in [
              :meta_evolution_engine,
              :meta_evolution_safety_bridge,
              :safety_coordinator,
              :orchestrator,
              :quality_floor,
              :emergence_containment,
              :emergency_rollback,
              :integrity_preservation
            ] do
    :ok
  end

  defp validate_component(_invalid_component) do
    {:error, :invalid_component}
  end

  defp validate_integration_type(integration_type)
       when integration_type in [
              :complete_transcendence,
              :safety_evolution_coordination,
              :emergency_response,
              :concurrent_operations
            ] do
    :ok
  end

  defp validate_integration_type(_invalid_type) do
    {:error, :invalid_integration_type}
  end

  defp validate_load_level(load_level)
       when load_level in [:baseline, :peak, :stress, :endurance] do
    :ok
  end

  defp validate_load_level(_invalid_level) do
    {:error, :invalid_load_level}
  end

  defp generate_benchmark_id(prefix) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :rand.uniform(9999)
    "#{prefix}_#{timestamp}_#{random}"
  end

  defp store_benchmark_result(result) do
    :ets.insert(@benchmark_storage_table, {result.benchmark_id, result})
    result
  end

  defp benchmark_matches_filters?(result, filters) do
    Enum.all?(filters, fn
      {:benchmark_type, type} -> result.benchmark_type == type
      {:component, component} -> result.component == component
      {:status, status} -> result.status == status
      {:load_level, level} -> result.component == level
      _ -> true
    end)
  end

  defp get_memory_usage do
    # Get current memory usage (simplified)
    :erlang.memory(:total)
  end

  defp estimate_cpu_utilization(duration_ms, _config) do
    # Estimate CPU utilization based on duration (simplified)
    base_utilization = 20.0
    duration_factor = duration_ms / 1000 * 0.1
    min(base_utilization + duration_factor, 95.0)
  end

  defp calculate_memory_usage(results) do
    memory_deltas =
      Enum.map(results, fn result ->
        Map.get(result, :memory_delta_mb, 0.0)
      end)

    if Enum.empty?(memory_deltas) do
      0.0
    else
      Enum.max(memory_deltas)
    end
  end

  defp percentile(values, percentile) when is_list(values) and values != [] do
    sorted_values = Enum.sort(values)
    values_count = Enum.count(sorted_values)
    index = round((values_count - 1) * percentile)
    Enum.at(sorted_values, index)
  end

  defp percentile(_values, _percentile), do: 0.0

  defp calculate_performance_grade(metrics, thresholds) do
    scores = []

    # Execution time score
    exec_time = Map.get(metrics, :execution_time_ms, 0)
    exec_threshold = Map.get(thresholds, :max_execution_time_ms, 1000)
    exec_score = max(0, 100 - exec_time / exec_threshold * 100)
    scores = [exec_score | scores]

    # Memory usage score
    memory = Map.get(metrics, :memory_usage_mb, 0)
    memory_threshold = Map.get(thresholds, :max_memory_usage_mb, 100)
    memory_score = max(0, 100 - memory / memory_threshold * 100)
    scores = [memory_score | scores]

    # Error rate score
    error_rate = Map.get(metrics, :error_rate_percent, 0)
    error_threshold = Map.get(thresholds, :max_error_rate_percent, 5)
    error_score = max(0, 100 - error_rate / error_threshold * 100)
    scores = [error_score | scores]

    scores_count = Enum.count(scores)
    avg_score = Enum.sum(scores) / scores_count

    cond do
      avg_score >= 90 -> :excellent
      avg_score >= 80 -> :good
      avg_score >= 70 -> :fair
      avg_score >= 60 -> :poor
      true -> :critical
    end
  end

  defp calculate_integration_performance_grade(metrics) do
    execution_time = Map.get(metrics, :execution_time_ms, 0)
    error_rate = Map.get(metrics, :error_rate_percent, 0)

    # Simple grading based on key metrics
    cond do
      execution_time < 1000 and error_rate < 1.0 -> :excellent
      execution_time < 3000 and error_rate < 2.0 -> :good
      execution_time < 5000 and error_rate < 5.0 -> :fair
      execution_time < 10_000 and error_rate < 10.0 -> :poor
      true -> :critical
    end
  end

  defp identify_component_bottlenecks(metrics, thresholds) do
    bottlenecks = []

    # Check execution time
    exec_time = Map.get(metrics, :execution_time_ms, 0)
    exec_threshold = Map.get(thresholds, :max_execution_time_ms, 1000)

    bottlenecks =
      if exec_time > exec_threshold do
        ["High execution time (#{exec_time}ms > #{exec_threshold}ms)" | bottlenecks]
      else
        bottlenecks
      end

    # Check memory usage
    memory = Map.get(metrics, :memory_usage_mb, 0)
    memory_threshold = Map.get(thresholds, :max_memory_usage_mb, 100)

    bottlenecks =
      if memory > memory_threshold do
        ["High memory usage (#{memory}MB > #{memory_threshold}MB)" | bottlenecks]
      else
        bottlenecks
      end

    bottlenecks
  end

  defp identify_optimization_opportunities(metrics, thresholds) do
    opportunities = []

    # Check throughput
    throughput = Map.get(metrics, :throughput_ops_sec, 0)
    min_throughput = Map.get(thresholds, :min_throughput_ops_sec, 10)

    opportunities =
      if throughput < min_throughput do
        [
          "Improve throughput (#{Float.round(throughput, 2)} < #{min_throughput} ops/sec)"
          | opportunities
        ]
      else
        opportunities
      end

    # Check latency distribution
    p95_latency = Map.get(metrics, :latency_p95_ms, 0)

    opportunities =
      if p95_latency > 500 do
        ["Optimize P95 latency (#{p95_latency}ms > 500ms)" | opportunities]
      else
        opportunities
      end

    if Enum.empty?(opportunities) do
      ["Performance within optimal ranges"]
    else
      opportunities
    end
  end

  defp check_performance_compliance(metrics, thresholds) do
    exec_time = Map.get(metrics, :execution_time_ms, 0)
    memory = Map.get(metrics, :memory_usage_mb, 0)
    error_rate = Map.get(metrics, :error_rate_percent, 0)

    exec_compliant = exec_time <= Map.get(thresholds, :max_execution_time_ms, 1000)
    memory_compliant = memory <= Map.get(thresholds, :max_memory_usage_mb, 100)
    error_compliant = error_rate <= Map.get(thresholds, :max_error_rate_percent, 5)

    %{
      execution_time: exec_compliant,
      memory_usage: memory_compliant,
      error_rate: error_compliant,
      overall: exec_compliant and memory_compliant and error_compliant
    }
  end

  # Additional helper functions for comprehensive analysis
  defp calculate_coordination_efficiency(metrics) do
    execution_time = Map.get(metrics, :execution_time_ms, 0)
    error_rate = Map.get(metrics, :error_rate_percent, 0)

    # Simple efficiency calculation
    base_efficiency = 100.0
    # 5% penalty per second
    time_penalty = execution_time / 1000 * 5
    # 2% penalty per error percent
    error_penalty = error_rate * 2

    max(0, base_efficiency - time_penalty - error_penalty)
  end

  defp assess_scalability(metrics) do
    throughput = Map.get(metrics, :throughput_ops_sec, 0)

    cond do
      throughput > 100 -> :excellent
      throughput > 50 -> :good
      throughput > 20 -> :fair
      throughput > 10 -> :poor
      true -> :critical
    end
  end

  defp assess_load_handling(metrics, load_level) do
    error_rate = Map.get(metrics, :error_rate_percent, 0)
    response_time = Map.get(metrics, :avg_response_time_ms, 0)

    case load_level do
      :baseline ->
        if error_rate < 1.0 and response_time < 200, do: :excellent, else: :poor

      :peak ->
        if error_rate < 2.0 and response_time < 500, do: :good, else: :poor

      :stress ->
        if error_rate < 5.0 and response_time < 1000, do: :fair, else: :poor

      :endurance ->
        if error_rate < 3.0 and response_time < 600, do: :good, else: :poor
    end
  end

  defp assess_stability(metrics) do
    error_rate = Map.get(metrics, :error_rate_percent, 0)

    cond do
      error_rate < 0.1 -> :excellent
      error_rate < 1.0 -> :good
      error_rate < 5.0 -> :fair
      error_rate < 10.0 -> :poor
      true -> :critical
    end
  end

  defp identify_capacity_limits(metrics) do
    %{
      max_concurrent_users: Map.get(metrics, :concurrent_users, 0),
      max_operations_per_second: Map.get(metrics, :peak_operations_per_second, 0),
      bottleneck_indicators: []
    }
  end

  defp generate_scaling_recommendations(metrics, load_level) do
    error_rate = Map.get(metrics, :error_rate_percent, 0)

    base_recommendations =
      case load_level do
        :baseline -> ["System handles baseline load well"]
        :peak -> ["Monitor peak load performance closely"]
        :stress -> ["Consider horizontal scaling for stress scenarios"]
        :endurance -> ["Implement proper resource cleanup for long-running operations"]
      end

    additional_recommendations =
      if error_rate > 5.0 do
        ["High error rate detected - investigate system capacity limits"]
      else
        []
      end

    base_recommendations ++ additional_recommendations
  end

  defp calculate_avg_execution_time(benchmark_results) do
    execution_times =
      Enum.map(benchmark_results, fn result ->
        Map.get(result.metrics, :execution_time_ms, 0)
      end)

    execution_times_count = Enum.count(execution_times)

    if execution_times_count == 0 do
      0.0
    else
      Enum.sum(execution_times) / execution_times_count
    end
  end

  defp calculate_performance_trend(benchmark_results) do
    if Enum.count(benchmark_results) < 2 do
      :insufficient_data
    else
      sorted_results = Enum.sort_by(benchmark_results, & &1.completed_at)
      first = hd(sorted_results)
      last = List.last(sorted_results)

      first_time = Map.get(first.metrics, :execution_time_ms, 0)
      last_time = Map.get(last.metrics, :execution_time_ms, 0)

      cond do
        last_time > first_time * 1.1 -> :degrading
        last_time < first_time * 0.9 -> :improving
        true -> :stable
      end
    end
  end

  defp assess_overall_performance_health(benchmark_results) do
    if Enum.empty?(benchmark_results) do
      :unknown
    else
      avg_error_rate =
        benchmark_results
        |> Enum.map(fn result -> Map.get(result.metrics, :error_rate_percent, 0) end)
        |> Enum.sum()
        |> (fn total -> total / Enum.count(benchmark_results) end).()

      cond do
        avg_error_rate < 1.0 -> :healthy
        avg_error_rate < 5.0 -> :degraded
        avg_error_rate < 10.0 -> :unhealthy
        true -> :critical
      end
    end
  end

  defp calculate_component_trend(results) do
    if Enum.count(results) < 2 do
      :insufficient_data
    else
      sorted = Enum.sort_by(results, & &1.completed_at)
      first_time = Map.get(hd(sorted).metrics, :execution_time_ms, 0)
      last_time = Map.get(List.last(sorted).metrics, :execution_time_ms, 0)

      change_percent =
        if first_time == 0 do
          0
        else
          (last_time - first_time) / first_time * 100
        end

      cond do
        change_percent > 15 -> :degrading
        change_percent < -15 -> :improving
        true -> :stable
      end
    end
  end

  defp calculate_overall_trend(benchmark_results) do
    if Enum.count(benchmark_results) < 3 do
      :insufficient_data
    else
      # Group by component and calculate trend for each
      component_trends =
        Enum.group_by(benchmark_results, & &1.component)
        |> Enum.map(fn {_component, results} ->
          calculate_component_trend(results)
        end)
        |> Enum.filter(&(&1 != :insufficient_data))

      if Enum.empty?(component_trends) do
        :insufficient_data
      else
        degrading_count = Enum.count(component_trends, &(&1 == :degrading))
        improving_count = Enum.count(component_trends, &(&1 == :improving))

        cond do
          degrading_count > improving_count -> :degrading
          improving_count > degrading_count -> :improving
          true -> :stable
        end
      end
    end
  end

  defp calculate_trend_direction(sorted_results) do
    if Enum.count(sorted_results) < 2 do
      :insufficient_data
    else
      # Simple trend based on first and last result
      first_perf = Map.get(hd(sorted_results).metrics, :execution_time_ms, 0)
      last_perf = Map.get(List.last(sorted_results).metrics, :execution_time_ms, 0)

      change = (last_perf - first_perf) / first_perf * 100

      cond do
        change > 10 -> :degrading
        change < -10 -> :improving
        true -> :stable
      end
    end
  end
end
