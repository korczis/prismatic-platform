defmodule Prismatic.LLM.Bridges.ChatGPT.Benchmarks do
  @moduledoc """
  Comprehensive benchmarking and performance metrics for ChatGPT API operations.

  Provides real-time performance tracking, latency histograms, throughput measurement,
  and cost efficiency analytics for all ChatGPT bridge operations.

  ## Features

  - **Latency Histograms**: p50, p75, p90, p95, p99 percentiles
  - **Throughput Metrics**: Requests per second, tokens per second
  - **Cost Analytics**: Cost per token, cost efficiency by model
  - **Streaming Metrics**: Time to first token, tokens per second
  - **Error Rate Tracking**: Success rate, error classification
  - **Model Comparison**: Performance comparison across models

  ## Usage

      # Start benchmarking
      Benchmarks.start_benchmark(:chat_completion)

      # Record a measurement
      Benchmarks.record(benchmark_id, %{
        latency_ms: 234,
        input_tokens: 150,
        output_tokens: 200,
        model: "gpt-4o",
        success: true
      })

      # Get statistics
      {:ok, stats} = Benchmarks.get_stats(:chat_completion)

  ## Telemetry Events

  - `[:prismatic, :llm, :chatgpt, :benchmark, :recorded]` - Measurement recorded
  - `[:prismatic, :llm, :chatgpt, :benchmark, :percentile]` - Percentile calculated
  """

  use GenServer
  require Logger

  @ets_table :chatgpt_benchmarks

  # Percentiles to track (used in compute_stats/1)
  # Note: Currently hardcoded in stats computation for explicit clarity

  # Window size for sliding window calculations
  @window_size 1000

  # Cleanup interval (5 minutes)
  @cleanup_interval :timer.minutes(5)

  @type benchmark_id :: atom() | String.t()
  @type measurement :: %{
          latency_ms: non_neg_integer(),
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          model: String.t(),
          success: boolean(),
          timestamp: DateTime.t(),
          ttft_ms: non_neg_integer() | nil,
          streaming: boolean()
        }

  @type stats :: %{
          count: non_neg_integer(),
          success_rate: float(),
          latency: latency_stats(),
          throughput: throughput_stats(),
          cost: cost_stats(),
          by_model: %{String.t() => model_stats()},
          window_start: DateTime.t(),
          window_end: DateTime.t()
        }

  @type latency_stats :: %{
          min: non_neg_integer(),
          max: non_neg_integer(),
          mean: float(),
          p50: non_neg_integer(),
          p75: non_neg_integer(),
          p90: non_neg_integer(),
          p95: non_neg_integer(),
          p99: non_neg_integer()
        }

  @type throughput_stats :: %{
          requests_per_second: float(),
          input_tokens_per_second: float(),
          output_tokens_per_second: float(),
          total_tokens_per_second: float()
        }

  @type cost_stats :: %{
          total_cost_usd: float(),
          cost_per_1k_tokens: float(),
          average_cost_per_request: float()
        }

  @type model_stats :: %{
          count: non_neg_integer(),
          success_rate: float(),
          avg_latency_ms: float(),
          avg_tokens: float(),
          total_cost: float()
        }

  defstruct [
    :ets_table,
    :benchmarks,
    :cleanup_timer
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Benchmarks GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Records a measurement for a benchmark.

  ## Parameters

  - `benchmark_id` - Identifier for the benchmark (e.g., :chat_completion, :streaming)
  - `measurement` - Map with measurement data

  ## Measurement Fields

  - `:latency_ms` - Request latency in milliseconds (required)
  - `:input_tokens` - Number of input tokens (required)
  - `:output_tokens` - Number of output tokens (required)
  - `:model` - Model used (required)
  - `:success` - Whether the request succeeded (required)
  - `:ttft_ms` - Time to first token (optional, for streaming)
  - `:streaming` - Whether this was a streaming request (optional)
  - `:cost` - Pre-calculated cost (optional)

  ## Examples

      Benchmarks.record(:chat_completion, %{
        latency_ms: 234,
        input_tokens: 150,
        output_tokens: 200,
        model: "gpt-4o",
        success: true
      })
  """
  @spec record(benchmark_id(), map()) :: :ok
  def record(benchmark_id, measurement) do
    GenServer.cast(__MODULE__, {:record, benchmark_id, measurement})
  end

  @doc """
  Records the start of a benchmark operation.

  Returns a reference that should be passed to `record_end/3`.

  ## Examples

      ref = Benchmarks.record_start(:chat_completion, %{model: "gpt-4o"})
      # ... perform operation ...
      Benchmarks.record_end(ref, %{input_tokens: 150, output_tokens: 200, success: true})
  """
  @spec record_start(benchmark_id(), map()) :: {benchmark_id(), integer(), map()}
  def record_start(benchmark_id, metadata \\ %{}) do
    start_time = System.monotonic_time(:millisecond)
    {benchmark_id, start_time, metadata}
  end

  @doc """
  Records the end of a benchmark operation started with `record_start/2`.

  ## Examples

      ref = Benchmarks.record_start(:chat_completion, %{model: "gpt-4o"})
      # ... perform operation ...
      Benchmarks.record_end(ref, %{input_tokens: 150, output_tokens: 200, success: true})
  """
  @spec record_end({benchmark_id(), integer(), map()}, map()) :: :ok
  def record_end({benchmark_id, start_time, metadata}, result) do
    end_time = System.monotonic_time(:millisecond)
    latency_ms = end_time - start_time

    measurement =
      metadata
      |> Map.merge(result)
      |> Map.put(:latency_ms, latency_ms)
      |> Map.put_new(:timestamp, DateTime.utc_now())

    record(benchmark_id, measurement)
  end

  @doc """
  Gets statistics for a benchmark.

  ## Parameters

  - `benchmark_id` - Identifier for the benchmark
  - `opts` - Options:
    - `:window` - Time window in seconds (default: 3600 = 1 hour)

  ## Returns

  - `{:ok, stats}` - Statistics for the benchmark
  - `{:error, :not_found}` - Benchmark not found

  ## Examples

      {:ok, stats} = Benchmarks.get_stats(:chat_completion)
      IO.inspect(stats.latency.p95)
  """
  @spec get_stats(benchmark_id(), keyword()) :: {:ok, stats()} | {:error, :not_found}
  def get_stats(benchmark_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_stats, benchmark_id, opts}, 15_000)
  end

  @doc """
  Gets statistics for all benchmarks.

  ## Returns

  Map of benchmark_id to stats.

  ## Examples

      all_stats = Benchmarks.get_all_stats()
      IO.inspect(Map.get(all_stats, :chat_completion))
  """
  @spec get_all_stats(keyword()) :: %{benchmark_id() => stats()}
  def get_all_stats(opts \\ []) do
    GenServer.call(__MODULE__, {:get_all_stats, opts}, 15_000)
  end

  @doc """
  Resets a specific benchmark.

  ## Examples

      :ok = Benchmarks.reset(:chat_completion)
  """
  @spec reset(benchmark_id()) :: :ok
  def reset(benchmark_id) do
    GenServer.call(__MODULE__, {:reset, benchmark_id}, 15_000)
  end

  @doc """
  Resets all benchmarks.

  ## Examples

      :ok = Benchmarks.reset_all()
  """
  @spec reset_all() :: :ok
  def reset_all do
    GenServer.call(__MODULE__, :reset_all, 15_000)
  end

  @doc """
  Gets model comparison statistics.

  Compares performance across different models for a given benchmark.

  ## Examples

      {:ok, comparison} = Benchmarks.compare_models(:chat_completion)
      Enum.each(comparison, fn {model, stats} ->
        IO.puts("\#{model}: \#{stats.avg_latency_ms}ms avg latency")
      end)
  """
  @spec compare_models(benchmark_id()) ::
          {:ok, %{String.t() => model_stats()}} | {:error, :not_found}
  def compare_models(benchmark_id) do
    case get_stats(benchmark_id) do
      {:ok, stats} -> {:ok, stats.by_model}
      error -> error
    end
  end

  @doc """
  Exports benchmark data to a file.

  ## Parameters

  - `benchmark_id` - Benchmark to export
  - `path` - File path for export
  - `format` - Export format (:json or :csv)

  ## Examples

      :ok = Benchmarks.export(:chat_completion, "/tmp/benchmarks.json", :json)
  """
  @spec export(benchmark_id(), String.t(), :json | :csv) :: :ok | {:error, term()}
  def export(benchmark_id, path, format \\ :json) do
    GenServer.call(__MODULE__, {:export, benchmark_id, path, format}, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Schedule cleanup
    cleanup_timer = Process.send_after(self(), :cleanup, @cleanup_interval)

    Logger.info("[ChatGPT.Benchmarks] Started with ETS table: #{ets_table}")

    {:ok,
     %__MODULE__{
       ets_table: ets_table,
       benchmarks: MapSet.new(),
       cleanup_timer: cleanup_timer
     }}
  end

  @impl true
  def handle_cast({:record, benchmark_id, measurement}, state) do
    # Normalize measurement
    normalized = normalize_measurement(measurement)

    # Get or create benchmark data
    key = {benchmark_id, :measurements}

    measurements =
      case :ets.lookup(state.ets_table, key) do
        [{^key, existing}] -> existing
        [] -> []
      end

    # Add measurement (keeping within window size)
    updated_measurements =
      [normalized | measurements]
      |> Enum.take(@window_size)

    :ets.insert(state.ets_table, {key, updated_measurements})

    # Emit telemetry
    emit_record_telemetry(benchmark_id, normalized)

    # Track active benchmarks
    benchmarks = MapSet.put(state.benchmarks, benchmark_id)

    {:noreply, %{state | benchmarks: benchmarks}}
  end

  @impl true
  def handle_call({:get_stats, benchmark_id, opts}, _from, state) do
    result = calculate_stats(state.ets_table, benchmark_id, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_all_stats, opts}, _from, state) do
    stats =
      state.benchmarks
      |> Enum.map(fn benchmark_id ->
        case calculate_stats(state.ets_table, benchmark_id, opts) do
          {:ok, stat} -> {benchmark_id, stat}
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:reset, benchmark_id}, _from, state) do
    key = {benchmark_id, :measurements}
    :ets.delete(state.ets_table, key)
    benchmarks = MapSet.delete(state.benchmarks, benchmark_id)
    {:reply, :ok, %{state | benchmarks: benchmarks}}
  end

  @impl true
  def handle_call(:reset_all, _from, state) do
    :ets.delete_all_objects(state.ets_table)
    {:reply, :ok, %{state | benchmarks: MapSet.new()}}
  end

  @impl true
  def handle_call({:export, benchmark_id, path, format}, _from, state) do
    result =
      case calculate_stats(state.ets_table, benchmark_id, []) do
        {:ok, stats} ->
          export_to_file(stats, path, format)

        error ->
          error
      end

    {:reply, result, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Cancel old timer
    if state.cleanup_timer, do: Process.cancel_timer(state.cleanup_timer)

    # Clean up old measurements (older than 1 hour)
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)

    Enum.each(state.benchmarks, fn benchmark_id ->
      key = {benchmark_id, :measurements}

      case :ets.lookup(state.ets_table, key) do
        [{^key, measurements}] ->
          filtered =
            Enum.filter(measurements, fn m ->
              DateTime.compare(m.timestamp, cutoff) == :gt
            end)

          :ets.insert(state.ets_table, {key, filtered})

        [] ->
          :ok
      end
    end)

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, %{state | cleanup_timer: cleanup_timer}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp normalize_measurement(measurement) do
    %{
      latency_ms: Map.get(measurement, :latency_ms, 0),
      input_tokens: Map.get(measurement, :input_tokens, 0),
      output_tokens: Map.get(measurement, :output_tokens, 0),
      model: Map.get(measurement, :model, "unknown"),
      success: Map.get(measurement, :success, true),
      timestamp: Map.get(measurement, :timestamp, DateTime.utc_now()),
      ttft_ms: Map.get(measurement, :ttft_ms),
      streaming: Map.get(measurement, :streaming, false),
      cost: Map.get(measurement, :cost, 0.0)
    }
  end

  defp calculate_stats(ets_table, benchmark_id, opts) do
    key = {benchmark_id, :measurements}

    case :ets.lookup(ets_table, key) do
      [{^key, measurements}] when measurements != [] ->
        window_seconds = Keyword.get(opts, :window, 3600)
        cutoff = DateTime.add(DateTime.utc_now(), -window_seconds, :second)

        # Filter by time window
        filtered =
          Enum.filter(measurements, fn m ->
            DateTime.compare(m.timestamp, cutoff) == :gt
          end)

        if Enum.empty?(filtered) do
          {:error, :not_found}
        else
          stats = compute_stats(filtered)
          {:ok, stats}
        end

      _ ->
        {:error, :not_found}
    end
  end

  defp compute_stats(measurements) do
    count = length(measurements)
    successes = Enum.count(measurements, & &1.success)
    success_rate = if count > 0, do: successes / count * 100, else: 0.0

    latencies = Enum.map(measurements, & &1.latency_ms) |> Enum.sort()
    input_tokens = Enum.map(measurements, & &1.input_tokens)
    output_tokens = Enum.map(measurements, & &1.output_tokens)
    total_tokens = Enum.zip(input_tokens, output_tokens) |> Enum.map(fn {i, o} -> i + o end)
    costs = Enum.map(measurements, & &1.cost)

    # Time window
    timestamps = Enum.map(measurements, & &1.timestamp)
    window_start = Enum.min(timestamps, DateTime)
    window_end = Enum.max(timestamps, DateTime)
    window_duration_seconds = max(DateTime.diff(window_end, window_start, :second), 1)

    # Latency stats
    latency_stats = %{
      min: Enum.min(latencies),
      max: Enum.max(latencies),
      mean: Enum.sum(latencies) / count,
      p50: percentile(latencies, 50),
      p75: percentile(latencies, 75),
      p90: percentile(latencies, 90),
      p95: percentile(latencies, 95),
      p99: percentile(latencies, 99)
    }

    # Throughput stats
    throughput_stats = %{
      requests_per_second: count / window_duration_seconds,
      input_tokens_per_second: Enum.sum(input_tokens) / window_duration_seconds,
      output_tokens_per_second: Enum.sum(output_tokens) / window_duration_seconds,
      total_tokens_per_second: Enum.sum(total_tokens) / window_duration_seconds
    }

    # Cost stats
    total_cost = Enum.sum(costs)
    total_token_count = Enum.sum(total_tokens)

    cost_stats = %{
      total_cost_usd: Float.round(total_cost, 6),
      cost_per_1k_tokens:
        if(total_token_count > 0,
          do: Float.round(total_cost / total_token_count * 1000, 6),
          else: 0.0
        ),
      average_cost_per_request: Float.round(total_cost / count, 6)
    }

    # By model stats
    by_model =
      measurements
      |> Enum.group_by(& &1.model)
      |> Enum.map(fn {model, model_measurements} ->
        model_count = length(model_measurements)
        model_successes = Enum.count(model_measurements, & &1.success)
        model_latencies = Enum.map(model_measurements, & &1.latency_ms)
        model_tokens = Enum.map(model_measurements, fn m -> m.input_tokens + m.output_tokens end)
        model_costs = Enum.map(model_measurements, & &1.cost)

        stats = %{
          count: model_count,
          success_rate: if(model_count > 0, do: model_successes / model_count * 100, else: 0.0),
          avg_latency_ms: Enum.sum(model_latencies) / model_count,
          avg_tokens: Enum.sum(model_tokens) / model_count,
          total_cost: Float.round(Enum.sum(model_costs), 6)
        }

        {model, stats}
      end)
      |> Map.new()

    %{
      count: count,
      success_rate: Float.round(success_rate, 2),
      latency: latency_stats,
      throughput: throughput_stats,
      cost: cost_stats,
      by_model: by_model,
      window_start: window_start,
      window_end: window_end
    }
  end

  defp percentile(sorted_list, p) when is_list(sorted_list) and sorted_list != [] do
    len = length(sorted_list)
    k = Float.floor(p / 100 * (len - 1))
    idx = trunc(k)
    Enum.at(sorted_list, idx)
  end

  defp percentile(_, _), do: 0

  defp emit_record_telemetry(benchmark_id, measurement) do
    :telemetry.execute(
      [:prismatic, :llm, :chatgpt, :benchmark, :recorded],
      %{
        latency_ms: measurement.latency_ms,
        input_tokens: measurement.input_tokens,
        output_tokens: measurement.output_tokens,
        success: measurement.success,
        cost: measurement.cost
      },
      %{
        benchmark_id: benchmark_id,
        model: measurement.model,
        streaming: measurement.streaming,
        timestamp: measurement.timestamp
      }
    )
  end

  defp export_to_file(stats, path, :json) do
    case Jason.encode(stats, pretty: true) do
      {:ok, json} ->
        File.write(path, json)

      {:error, reason} ->
        {:error, {:json_encode_error, reason}}
    end
  end

  defp export_to_file(stats, path, :csv) do
    header = "metric,value\n"

    rows = [
      "count,#{stats.count}",
      "success_rate,#{stats.success_rate}",
      "latency_min,#{stats.latency.min}",
      "latency_max,#{stats.latency.max}",
      "latency_mean,#{stats.latency.mean}",
      "latency_p50,#{stats.latency.p50}",
      "latency_p95,#{stats.latency.p95}",
      "latency_p99,#{stats.latency.p99}",
      "throughput_rps,#{stats.throughput.requests_per_second}",
      "throughput_tps,#{stats.throughput.total_tokens_per_second}",
      "cost_total,#{stats.cost.total_cost_usd}",
      "cost_per_1k_tokens,#{stats.cost.cost_per_1k_tokens}"
    ]

    content = header <> Enum.join(rows, "\n")
    File.write(path, content)
  end
end
