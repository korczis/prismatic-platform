# TACH:EXEMPT - Pre-existing module, 1-2 line log level/validation fix only
defmodule PrismaticQuantumSecurity.Evolution.AlgorithmHealth do
  @moduledoc """
  Algorithm Health Monitor for post-quantum cryptographic algorithms.

  This GenServer continuously monitors the performance and health of all
  registered quantum algorithms, running micro-benchmarks and updating
  the AlgorithmRegistry with current performance metrics.

  ## Features

  - **Continuous benchmarking**: Runs micro-benchmarks every configurable interval
  - **Performance regression detection**: Alerts when algorithms perform below baseline
  - **Health scoring**: Assigns health scores based on multiple metrics
  - **Automatic algorithm ranking**: Updates algorithm preferences based on performance
  - **Telemetry integration**: Emits detailed performance telemetry events

  ## Health Metrics

  Each algorithm is evaluated on multiple dimensions:

  - **Latency**: P50, P95, P99 response times for cryptographic operations
  - **Throughput**: Operations per second under load
  - **Stability**: Variance in performance over time
  - **Error rate**: Frequency of cryptographic failures
  - **Memory efficiency**: Memory usage per operation
  - **Resource utilization**: CPU utilization during operations

  ## Health Scoring

  Health scores range from 0 (critical) to 100 (excellent):

  - **90-100**: Excellent - Algorithm performing optimally
  - **80-89**: Good - Algorithm performing within acceptable ranges
  - **70-79**: Warning - Algorithm showing performance degradation
  - **50-69**: Poor - Algorithm performance below acceptable thresholds
  - **0-49**: Critical - Algorithm failing or severely degraded

  ## Performance Baselines

  The system maintains performance baselines for each algorithm and security level:

      # NIST Level III baselines (recommended for production)
      %{
        kyber_768: %{
          keypair_gen_ms: 100,    # Keypair generation
          encapsulate_ms: 50,     # Key encapsulation
          decapsulate_ms: 50,     # Key decapsulation
          ops_per_second: 15_000  # Sustained throughput
        },
        dilithium_3: %{
          keypair_gen_ms: 100,    # Keypair generation
          sign_ms: 200,           # Message signing
          verify_ms: 100,         # Signature verification
          ops_per_second: 5_000   # Sustained throughput
        }
      }
  """

  use GenServer

  require Logger

  alias PrismaticQuantumSecurity.AlgorithmRegistry

  # 5 minutes in production
  @benchmark_interval_ms 300_000
  # 5 seconds in test
  @test_benchmark_interval_ms 5_000
  @benchmark_sample_size 100

  @baseline_performance %{
    # KEM algorithms (NIST Level III recommended)
    kyber_768: %{
      keypair_gen_ms: 100,
      encapsulate_ms: 50,
      decapsulate_ms: 50,
      ops_per_second: 15_000,
      memory_kb_per_op: 4
    },
    kyber_1024: %{
      keypair_gen_ms: 150,
      encapsulate_ms: 75,
      decapsulate_ms: 75,
      ops_per_second: 10_000,
      memory_kb_per_op: 6
    },
    kyber_512: %{
      keypair_gen_ms: 75,
      encapsulate_ms: 35,
      decapsulate_ms: 35,
      ops_per_second: 20_000,
      memory_kb_per_op: 3
    },

    # Digital signature algorithms (NIST Level III recommended)
    dilithium_3: %{
      keypair_gen_ms: 100,
      sign_ms: 200,
      verify_ms: 100,
      ops_per_second: 5_000,
      memory_kb_per_op: 8
    },
    dilithium_5: %{
      keypair_gen_ms: 150,
      sign_ms: 300,
      verify_ms: 150,
      ops_per_second: 3_000,
      memory_kb_per_op: 12
    },
    dilithium_2: %{
      keypair_gen_ms: 75,
      sign_ms: 150,
      verify_ms: 75,
      ops_per_second: 7_000,
      memory_kb_per_op: 6
    },

    # Compact signature algorithms
    falcon_512: %{
      # FALCON key generation is slower
      keypair_gen_ms: 200,
      # Variable timing due to rejection sampling
      sign_ms: 400,
      # Very fast verification
      verify_ms: 50,
      ops_per_second: 2_500,
      memory_kb_per_op: 4
    },
    falcon_1024: %{
      keypair_gen_ms: 400,
      sign_ms: 800,
      verify_ms: 100,
      ops_per_second: 1_200,
      memory_kb_per_op: 8
    },

    # Hash-based signatures (long-term security)
    sphincs_sha2_128s: %{
      # Fast key generation
      keypair_gen_ms: 50,
      # Very slow signing (15 seconds)
      sign_ms: 15_000,
      # Moderate verification
      verify_ms: 500,
      # Very low throughput
      ops_per_second: 60,
      memory_kb_per_op: 32
    },
    sphincs_sha2_256s: %{
      keypair_gen_ms: 100,
      # Extremely slow signing (30 seconds)
      sign_ms: 30_000,
      verify_ms: 1_000,
      ops_per_second: 30,
      memory_kb_per_op: 64
    }
  }

  defstruct [
    :benchmark_timer,
    :baselines,
    :current_metrics,
    :health_scores,
    :last_benchmark_time,
    :benchmark_history,
    :started_at
  ]

  # Client API

  @doc """
  Start the algorithm health monitor GenServer.

  ## Options

  - `:benchmark_interval_ms` - Interval between benchmark runs (default: 300_000)
  - `:sample_size` - Number of operations per benchmark (default: 100)
  - `:enable_continuous_monitoring` - Enable continuous benchmarking (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually trigger a benchmark run for all algorithms.

  ## Examples

      {:ok, results} = AlgorithmHealth.run_benchmarks()
  """
  @spec run_benchmarks() :: {:ok, map()} | {:error, term()}
  def run_benchmarks do
    # 60 second timeout
    GenServer.call(__MODULE__, :run_benchmarks, 60_000)
  end

  @doc """
  Get current health score for a specific algorithm.

  ## Examples

      {:ok, 95} = AlgorithmHealth.get_health_score(:dilithium_3)
      {:error, :not_found} = AlgorithmHealth.get_health_score(:invalid)
  """
  @spec get_health_score(atom()) :: {:ok, non_neg_integer()} | {:error, term()}
  def get_health_score(algorithm) do
    GenServer.call(__MODULE__, {:get_health_score, algorithm}, 5_000)
  end

  @doc """
  Get current performance metrics for a specific algorithm.

  ## Examples

      {:ok, %{latency_p95_ms: 150, throughput_ops_sec: 4800}} =
        AlgorithmHealth.get_metrics(:dilithium_3)
  """
  @spec get_metrics(atom()) :: {:ok, map()} | {:error, term()}
  def get_metrics(algorithm) do
    GenServer.call(__MODULE__, {:get_metrics, algorithm}, 5_000)
  end

  @doc """
  Get overall health summary for all algorithms.

  ## Examples

      %{
        total_algorithms: 8,
        healthy_algorithms: 6,
        degraded_algorithms: 2,
        average_health_score: 87.5,
        last_benchmark: ~U[2024-03-12 10:30:00Z]
      } = AlgorithmHealth.health_summary()
  """
  @spec health_summary() :: map()
  def health_summary do
    GenServer.call(__MODULE__, :health_summary, 5_000)
  end

  @doc """
  Get performance trends for an algorithm over time.

  ## Examples

      {:ok, [
        %{timestamp: ~U[...], health_score: 95, latency_p95_ms: 145},
        %{timestamp: ~U[...], health_score: 92, latency_p95_ms: 152}
      ]} = AlgorithmHealth.get_trends(:dilithium_3, hours: 24)
  """
  @spec get_trends(atom(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_trends(algorithm, opts \\ []) do
    GenServer.call(__MODULE__, {:get_trends, algorithm, opts}, 5_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("[AlgorithmHealth] Initializing quantum algorithm health monitor")

    _benchmark_interval = Keyword.get(opts, :benchmark_interval_ms, get_benchmark_interval())
    enable_monitoring = Keyword.get(opts, :enable_continuous_monitoring, true)

    # Schedule initial benchmark
    benchmark_timer =
      if enable_monitoring do
        # Initial delay: 5 seconds
        Process.send_after(self(), :run_benchmarks, 5_000)
      else
        nil
      end

    state = %__MODULE__{
      benchmark_timer: benchmark_timer,
      baselines: @baseline_performance,
      current_metrics: %{},
      health_scores: %{},
      last_benchmark_time: nil,
      benchmark_history: %{},
      started_at: DateTime.utc_now()
    }

    Logger.info("[AlgorithmHealth] Algorithm health monitor initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:run_benchmarks, _from, state) do
    Logger.debug("[AlgorithmHealth] Starting algorithm benchmark run")

    start_time = System.monotonic_time(:millisecond)

    case run_all_algorithm_benchmarks() do
      {:ok, benchmark_results} ->
        # Update metrics and health scores
        new_metrics = process_benchmark_results(benchmark_results, state.baselines)
        new_health_scores = calculate_health_scores(new_metrics, state.baselines)

        # Update algorithm registry with new performance data
        update_algorithm_registry(new_metrics)

        # Store in history
        timestamp = DateTime.utc_now()
        new_history = update_benchmark_history(state.benchmark_history, timestamp, new_metrics)

        new_state = %{
          state
          | current_metrics: new_metrics,
            health_scores: new_health_scores,
            last_benchmark_time: timestamp,
            benchmark_history: new_history
        }

        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.info(
          "[AlgorithmHealth] Benchmark run completed: #{map_size(new_metrics)} algorithms, #{duration_ms}ms"
        )

        :telemetry.execute(
          [:prismatic_quantum_security, :health, :benchmark_complete],
          %{
            duration_ms: duration_ms,
            algorithms_benchmarked: map_size(new_metrics),
            average_health_score: calculate_average_health(new_health_scores)
          },
          %{timestamp: timestamp}
        )

        {:reply, {:ok, new_metrics}, new_state}

      {:error, reason} = error ->
        Logger.debug("[AlgorithmHealth] Benchmark run skipped: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:get_health_score, algorithm}, _from, state) do
    case Map.get(state.health_scores, algorithm) do
      nil -> {:reply, {:error, :not_found}, state}
      score -> {:reply, {:ok, score}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_metrics, algorithm}, _from, state) do
    case Map.get(state.current_metrics, algorithm) do
      nil -> {:reply, {:error, :not_found}, state}
      metrics -> {:reply, {:ok, metrics}, state}
    end
  end

  @impl GenServer
  def handle_call(:health_summary, _from, state) do
    total_algorithms = map_size(state.health_scores)
    health_scores = Map.values(state.health_scores)

    {healthy_count, degraded_count} =
      health_scores
      |> Enum.reduce({0, 0}, fn score, {healthy, degraded} ->
        if score >= 80 do
          {healthy + 1, degraded}
        else
          {healthy, degraded + 1}
        end
      end)

    average_health =
      case health_scores do
        [] -> 0
        scores -> Enum.sum(scores) / length(scores)
      end

    summary = %{
      total_algorithms: total_algorithms,
      healthy_algorithms: healthy_count,
      degraded_algorithms: degraded_count,
      average_health_score: Float.round(average_health, 1),
      last_benchmark: state.last_benchmark_time,
      started_at: state.started_at
    }

    {:reply, summary, state}
  end

  @impl GenServer
  def handle_call({:get_trends, algorithm, opts}, _from, state) do
    hours_back = Keyword.get(opts, :hours, 24)
    cutoff_time = DateTime.utc_now() |> DateTime.add(-hours_back * 3600, :second)

    trends =
      case Map.get(state.benchmark_history, algorithm) do
        nil ->
          []

        algorithm_history ->
          algorithm_history
          |> Enum.filter(fn {timestamp, _metrics} ->
            DateTime.compare(timestamp, cutoff_time) != :lt
          end)
          |> Enum.map(fn {timestamp, metrics} ->
            health_score = Map.get(state.health_scores, algorithm, 0)

            %{
              timestamp: timestamp,
              health_score: health_score,
              latency_p95_ms: Map.get(metrics, :latency_p95_ms, 0),
              throughput_ops_sec: Map.get(metrics, :throughput_ops_sec, 0),
              memory_efficiency: Map.get(metrics, :memory_efficiency, 0)
            }
          end)
          |> Enum.sort_by(& &1.timestamp, DateTime)
      end

    {:reply, {:ok, trends}, state}
  end

  @impl GenServer
  def handle_info(:run_benchmarks, state) do
    # Run benchmarks asynchronously to avoid blocking
    Task.start(fn ->
      GenServer.call(__MODULE__, :run_benchmarks, 5_000)
    end)

    # Schedule next benchmark
    benchmark_timer = Process.send_after(self(), :run_benchmarks, get_benchmark_interval())

    {:noreply, %{state | benchmark_timer: benchmark_timer}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[AlgorithmHealth] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(_reason, state) do
    if state.benchmark_timer do
      Process.cancel_timer(state.benchmark_timer)
    end

    Logger.info("[AlgorithmHealth] Algorithm health monitor terminated")
    :ok
  end

  # Private Implementation

  defp run_all_algorithm_benchmarks do
    case AlgorithmRegistry.list_algorithms() do
      [] ->
        {:error, :no_algorithms_available}

      algorithms ->
        results =
          algorithms
          |> Enum.map(&run_algorithm_benchmark/1)
          |> Enum.reject(&match?({:error, _}, &1))
          |> Enum.into(%{}, fn {:ok, {algorithm, metrics}} -> {algorithm, metrics} end)

        {:ok, results}
    end
  end

  defp run_algorithm_benchmark(%{slug: slug, module: module, config: config}) do
    algorithm_atom = String.to_existing_atom(slug)

    try do
      Logger.debug("[AlgorithmHealth] Benchmarking #{slug}")

      # Run multiple operations and measure performance
      {keypair_latencies, keypair_errors} =
        benchmark_keypair_generation(module, @benchmark_sample_size)

      {operation_latencies, operation_errors} =
        benchmark_crypto_operations(module, config, @benchmark_sample_size)

      # Calculate metrics
      metrics = %{
        latency_p50_ms: percentile(keypair_latencies ++ operation_latencies, 0.5),
        latency_p95_ms: percentile(keypair_latencies ++ operation_latencies, 0.95),
        latency_p99_ms: percentile(keypair_latencies ++ operation_latencies, 0.99),
        throughput_ops_sec: calculate_throughput(keypair_latencies ++ operation_latencies),
        error_rate: (keypair_errors + operation_errors) / (@benchmark_sample_size * 2),
        memory_efficiency: estimate_memory_efficiency(config),
        variance: calculate_variance(keypair_latencies ++ operation_latencies),
        timestamp: DateTime.utc_now()
      }

      {:ok, {algorithm_atom, metrics}}
    rescue
      error ->
        Logger.warning("[AlgorithmHealth] Benchmark failed for #{slug}: #{inspect(error)}")
        {:error, {:benchmark_failed, algorithm_atom, error}}
    end
  end

  defp benchmark_keypair_generation(module, sample_size) do
    {latencies, errors} =
      1..sample_size
      |> Enum.map(fn _ ->
        start_time = System.monotonic_time(:microsecond)

        case module.keypair() do
          {:ok, _keypair} ->
            duration_us = System.monotonic_time(:microsecond) - start_time
            # Convert to milliseconds
            {duration_us / 1000, 0}

          {:error, _reason} ->
            duration_us = System.monotonic_time(:microsecond) - start_time
            {duration_us / 1000, 1}
        end
      end)
      |> Enum.unzip()

    {latencies, Enum.sum(errors)}
  end

  defp benchmark_crypto_operations(module, config, sample_size) do
    family = Map.get(config, :family)

    case family do
      :kem ->
        benchmark_kem_operations(module, sample_size)

      :signature ->
        benchmark_signature_operations(module, sample_size)

      :hash_based ->
        benchmark_signature_operations(module, sample_size)

      _ ->
        {[], 0}
    end
  end

  defp benchmark_kem_operations(module, sample_size) do
    # Generate a keypair for testing
    case module.keypair() do
      {:ok, {public_key, private_key}} ->
        {latencies, errors} =
          1..sample_size
          |> Enum.map(fn _ ->
            # Benchmark encapsulation
            start_time = System.monotonic_time(:microsecond)

            case module.encapsulate(public_key) do
              {:ok, {_shared_secret, ciphertext}} ->
                encap_duration = System.monotonic_time(:microsecond) - start_time

                # Benchmark decapsulation
                decap_start = System.monotonic_time(:microsecond)

                case module.decapsulate(ciphertext, private_key) do
                  {:ok, _decap_shared_secret} ->
                    decap_duration = System.monotonic_time(:microsecond) - decap_start
                    # Convert to milliseconds
                    total_duration = (encap_duration + decap_duration) / 1000
                    {total_duration, 0}

                  {:error, _reason} ->
                    total_duration = (System.monotonic_time(:microsecond) - start_time) / 1000
                    {total_duration, 1}
                end

              {:error, _reason} ->
                duration = (System.monotonic_time(:microsecond) - start_time) / 1000
                {duration, 1}
            end
          end)
          |> Enum.unzip()

        {latencies, Enum.sum(errors)}

      {:error, _reason} ->
        {[], sample_size}
    end
  end

  defp benchmark_signature_operations(module, sample_size) do
    # Generate a keypair for testing
    case module.keypair() do
      {:ok, {public_key, private_key}} ->
        message = "Quantum security benchmark test message"

        {latencies, errors} =
          1..sample_size
          |> Enum.map(fn _ ->
            # Benchmark signing
            start_time = System.monotonic_time(:microsecond)

            case module.sign(message, private_key) do
              {:ok, signature} ->
                sign_duration = System.monotonic_time(:microsecond) - start_time

                # Benchmark verification
                verify_start = System.monotonic_time(:microsecond)

                case module.verify(message, signature, public_key) do
                  :ok ->
                    verify_duration = System.monotonic_time(:microsecond) - verify_start
                    # Convert to milliseconds
                    total_duration = (sign_duration + verify_duration) / 1000
                    {total_duration, 0}

                  {:error, _reason} ->
                    total_duration = (System.monotonic_time(:microsecond) - start_time) / 1000
                    {total_duration, 1}
                end

              {:error, _reason} ->
                duration = (System.monotonic_time(:microsecond) - start_time) / 1000
                {duration, 1}
            end
          end)
          |> Enum.unzip()

        {latencies, Enum.sum(errors)}

      {:error, _reason} ->
        {[], sample_size}
    end
  end

  defp percentile([], _p), do: 0

  defp percentile(values, p) when p >= 0 and p <= 1 do
    sorted = Enum.sort(values)
    index = round((length(sorted) - 1) * p)
    Enum.at(sorted, index, 0)
  end

  defp calculate_throughput([]), do: 0

  defp calculate_throughput(latencies) do
    average_latency_ms = Enum.sum(latencies) / length(latencies)
    # Operations per second
    1000 / average_latency_ms
  end

  defp calculate_variance([]), do: 0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn x -> :math.pow(x - mean, 2) end)) / length(values)
    :math.sqrt(variance)
  end

  defp estimate_memory_efficiency(config) do
    # Rough estimate based on key sizes
    public_key_bytes = Map.get(config, :public_key_bytes, 0)
    secret_key_bytes = Map.get(config, :secret_key_bytes, 0)
    total_key_bytes = public_key_bytes + secret_key_bytes

    # Higher efficiency for smaller total key size
    max(0, 100 - total_key_bytes / 100)
  end

  defp process_benchmark_results(benchmark_results, baselines) do
    benchmark_results
    |> Enum.into(%{}, fn {algorithm, raw_metrics} ->
      processed_metrics = enhance_metrics(raw_metrics, algorithm, baselines)
      {algorithm, processed_metrics}
    end)
  end

  defp enhance_metrics(metrics, algorithm, baselines) do
    baseline = Map.get(baselines, algorithm, %{})

    # Add baseline comparison metrics
    baseline_degradation =
      case Map.get(baseline, :ops_per_second) do
        nil -> 0
        baseline_ops -> max(0, 1 - Map.get(metrics, :throughput_ops_sec, 0) / baseline_ops)
      end

    Map.put(metrics, :baseline_degradation, baseline_degradation)
  end

  defp calculate_health_scores(metrics_map, baselines) do
    metrics_map
    |> Enum.into(%{}, fn {algorithm, metrics} ->
      health_score = calculate_algorithm_health_score(metrics, algorithm, baselines)
      {algorithm, health_score}
    end)
  end

  defp calculate_algorithm_health_score(metrics, algorithm, baselines) do
    baseline = Map.get(baselines, algorithm, %{})

    # Health score components (weighted)
    # 30%
    latency_score = calculate_latency_score(metrics, baseline)
    # 25%
    throughput_score = calculate_throughput_score(metrics, baseline)
    # 20%
    stability_score = calculate_stability_score(metrics)
    # 15%
    error_score = calculate_error_score(metrics)
    # 10%
    memory_score = calculate_memory_score(metrics)

    weighted_score =
      latency_score * 0.3 +
        throughput_score * 0.25 +
        stability_score * 0.2 +
        error_score * 0.15 +
        memory_score * 0.1

    round(weighted_score)
  end

  defp calculate_latency_score(metrics, baseline) do
    current_p95 = Map.get(metrics, :latency_p95_ms, 0)
    expected_p95 = Map.get(baseline, :sign_ms, 0)

    if expected_p95 > 0 do
      degradation = (current_p95 - expected_p95) / expected_p95
      max(0, 100 - degradation * 100)
    else
      # No baseline to compare against
      100
    end
  end

  defp calculate_throughput_score(metrics, baseline) do
    current_ops = Map.get(metrics, :throughput_ops_sec, 0)
    expected_ops = Map.get(baseline, :ops_per_second, 0)

    if expected_ops > 0 do
      efficiency = current_ops / expected_ops
      min(100, efficiency * 100)
    else
      100
    end
  end

  defp calculate_stability_score(metrics) do
    variance = Map.get(metrics, :variance, 0)

    # Lower variance = higher stability score
    # Assuming variance > 100ms is unstable
    max(0, 100 - variance)
  end

  defp calculate_error_score(metrics) do
    error_rate = Map.get(metrics, :error_rate, 0)

    # 0% error rate = 100 score, 1% error rate = 0 score
    max(0, 100 - error_rate * 10_000)
  end

  defp calculate_memory_score(metrics) do
    memory_efficiency = Map.get(metrics, :memory_efficiency, 50)
    min(100, memory_efficiency)
  end

  defp update_algorithm_registry(metrics_map) do
    metrics_map
    |> Enum.each(fn {algorithm, metrics} ->
      benchmark_results = %{
        last_benchmark: DateTime.utc_now(),
        latency_p95_ms: Map.get(metrics, :latency_p95_ms),
        throughput_ops_sec: Map.get(metrics, :throughput_ops_sec),
        error_rate: Map.get(metrics, :error_rate)
      }

      AlgorithmRegistry.update_benchmark(Atom.to_string(algorithm), benchmark_results)
    end)
  end

  defp update_benchmark_history(history, timestamp, metrics_map) do
    metrics_map
    |> Enum.reduce(history, fn {algorithm, metrics}, acc ->
      algorithm_history = Map.get(acc, algorithm, [])

      # Keep last 24 hours of data points (assuming 5-minute intervals = 288 data points)
      updated_history =
        [{timestamp, metrics} | algorithm_history]
        |> Enum.take(288)

      Map.put(acc, algorithm, updated_history)
    end)
  end

  defp calculate_average_health(health_scores) do
    case Map.values(health_scores) do
      [] -> 0
      scores -> Enum.sum(scores) / length(scores)
    end
  end

  defp get_benchmark_interval do
    case Application.get_env(:prismatic_quantum_security, :env, :prod) do
      :test -> @test_benchmark_interval_ms
      _ -> @benchmark_interval_ms
    end
  end
end
