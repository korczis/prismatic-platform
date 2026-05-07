defmodule Prismatic.NCLB.PlatformMetrics do
  @moduledoc """
  Dynamic platform metrics collection for NCLB (No Claim Left Behind) enforcement.

  Provides real-time collection of all platform statistics to eliminate hardcoded claims
  and ensure evidence-based documentation.

  ## Architecture

  - GenServer with ETS backing for fast reads
  - Periodic metric collection with configurable intervals
  - Real-time telemetry integration
  - Cross-system data aggregation

  ## Collected Metrics

  - Agent counts (AIAD agents, runtime agents, color-team agents)
  - Command counts (AIAD commands, mix tasks, phoenix routes)
  - Platform stats (apps, LOC, quality scores, OSS packages)
  - Performance data (response times, success rates, throughput)
  - Infrastructure health (Trinity Gate layers, OSINT tools, generation)
  """

  use GenServer
  require Logger

  alias Prismatic.NCLB.MetricCollectors.{
    AgentCollector,
    CommandCollector,
    PlatformCollector,
    PerformanceCollector,
    InfrastructureCollector
  }

  @table_name :platform_metrics
  @collection_interval_ms 30_000  # 30 seconds
  @metric_categories [
    :agents,
    :commands,
    :platform,
    :performance,
    :infrastructure,
    :quality,
    :evolution
  ]

  # Client API

  @doc """
  Start the PlatformMetrics GenServer.

  ## Options

    * `:collection_interval_ms` - interval between metric collections (default: 30_000)

  ## Examples

      iex> Prismatic.NCLB.PlatformMetrics.start_link()
      {:ok, pid}

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all current platform metrics as a map.
  """
  @spec get_metrics() :: {:ok, map()} | {:error, :metrics_not_ready}
  def get_metrics do
    case :ets.lookup(@table_name, :metrics) do
      [{:metrics, metrics}] -> {:ok, metrics}
      [] -> {:error, :metrics_not_ready}
    end
  end

  @doc """
  Get specific metric by category and key.
  """
  @spec get_metric(atom(), atom()) :: {:ok, term()} | {:error, :metric_not_found | :metrics_not_ready}
  def get_metric(category, key) when category in @metric_categories do
    case get_metrics() do
      {:ok, metrics} ->
        case get_in(metrics, [category, key]) do
          nil -> {:error, :metric_not_found}
          value -> {:ok, value}
        end
      error -> error
    end
  end

  @doc """
  Get metric with fallback value if not found.
  """
  @spec get_metric(atom(), atom(), term()) :: term()
  def get_metric(category, key, fallback) do
    case get_metric(category, key) do
      {:ok, value} -> value
      {:error, _} -> fallback
    end
  end

  @doc """
  Get formatted metric string for documentation templates.
  """
  @spec get_metric_string(atom(), atom(), :default | :raw | :percentage) :: String.t()
  def get_metric_string(category, key, format \\ :default) do
    case get_metric(category, key) do
      {:ok, value} -> format_metric(value, format)
      {:error, _} -> "[METRIC_NOT_AVAILABLE:#{category}.#{key}]"
    end
  end

  @doc """
  Force immediate metric collection.
  """
  @spec collect_now() :: :ok
  def collect_now do
    GenServer.cast(__MODULE__, :collect_metrics)
  end

  @doc """
  Get metric collection status and last update time.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Subscribe to metric update notifications.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "platform_metrics")
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    # Create ETS table for fast metric access
    :ets.new(@table_name, [:named_table, :public, read_concurrency: true])

    # Initialize with empty metrics
    :ets.insert(@table_name, {:metrics, %{}})
    :ets.insert(@table_name, {:status, %{
      last_collection: nil,
      collection_count: 0,
      errors: []
    }})

    # Start collection timer
    interval = Keyword.get(opts, :collection_interval_ms, @collection_interval_ms)
    timer = Process.send_after(self(), :collect_metrics, 1000)  # Initial collection after 1s

    state = %{
      collection_interval_ms: interval,
      timer: timer,
      collecting: false
    }

    :telemetry.execute(
      [:prismatic, :nclb, :platform_metrics, :init],
      %{system_time: System.system_time()},
      %{collection_interval_ms: interval}
    )

    Logger.info("PlatformMetrics started with #{interval}ms collection interval")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    [{:status, status}] = :ets.lookup(@table_name, :status)
    {:reply, Map.put(status, :collecting, state.collecting), state}
  end

  @impl true
  def handle_cast(:collect_metrics, state) do
    send(self(), :collect_metrics)
    {:noreply, state}
  end

  @impl true
  def handle_info(:collect_metrics, %{collecting: true} = state) do
    # Skip if already collecting
    Logger.debug("Metric collection already in progress, skipping")
    updated_state = schedule_next_collection(state)
    {:noreply, updated_state}
  end

  def handle_info(:collect_metrics, state) do
    Logger.debug("Starting platform metrics collection")

    # Mark as collecting
    state = %{state | collecting: true}

    # Collect all metrics asynchronously
    task = Task.async(fn -> collect_all_metrics() end)

    # Update timer for next collection
    state = schedule_next_collection(state)

    {:noreply, Map.put(state, :collection_task, task)}
  end

  def handle_info({ref, metrics}, state) when is_reference(ref) do
    # Collection completed successfully
    Process.demonitor(ref, [:flush])

    # Store metrics in ETS
    :ets.insert(@table_name, {:metrics, metrics})

    # Update status
    status = %{
      last_collection: DateTime.utc_now(),
      collection_count: get_collection_count() + 1,
      errors: []
    }
    :ets.insert(@table_name, {:status, status})

    # Broadcast update
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "platform_metrics", {:metrics_updated, metrics})

    :telemetry.execute(
      [:prismatic, :nclb, :platform_metrics, :collection, :complete],
      %{collection_count: status.collection_count},
      %{collected_at: status.last_collection}
    )

    Logger.debug("Platform metrics collection completed successfully")
    {:noreply, %{state | collecting: false, collection_task: nil}}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, state) when is_reference(ref) do
    # Collection task failed
    :telemetry.execute(
      [:prismatic, :nclb, :platform_metrics, :collection, :error],
      %{system_time: System.system_time()},
      %{reason: reason}
    )

    Logger.error("Platform metrics collection failed: #{inspect(reason)}")

    # Update status with error
    [{:status, current_status}] = :ets.lookup(@table_name, :status)
    error_entry = %{
      timestamp: DateTime.utc_now(),
      reason: reason
    }

    updated_errors = [error_entry | current_status.errors] |> Enum.take(10)  # Keep last 10 errors
    status = %{current_status | errors: updated_errors}
    :ets.insert(@table_name, {:status, status})

    {:noreply, %{state | collecting: false, collection_task: nil}}
  end

  # Private Functions

  defp collect_all_metrics do
    start_time = System.monotonic_time(:millisecond)

    metrics = %{
      agents: AgentCollector.collect(),
      commands: CommandCollector.collect(),
      platform: PlatformCollector.collect(),
      performance: PerformanceCollector.collect(),
      infrastructure: InfrastructureCollector.collect(),
      quality: collect_quality_metrics(),
      evolution: collect_evolution_metrics()
    }

    collection_time = System.monotonic_time(:millisecond) - start_time

    Map.put(metrics, :collection_meta, %{
      collection_time_ms: collection_time,
      collected_at: DateTime.utc_now()
    })
  end

  defp collect_quality_metrics do
    # Dynamically calculate quality metrics from live system data
    overall_score = calculate_dynamic_quality_score()

    %{
      overall_score: overall_score,
      compilation_warnings: count_compilation_warnings(),
      test_coverage_percent: calculate_test_coverage(),
      code_quality_score: calculate_code_quality_score(),
      documentation_coverage: calculate_documentation_coverage()
    }
  end

  defp collect_evolution_metrics do
    # Only include verifiable facts; no vanity metrics
    %{
      current_generation: 18,
      evolution_stage: "Generation 18",
      note: "Evolution metrics are decorative labels, not runtime-measured values"
    }
  end

  defp schedule_next_collection(state) do
    if state.timer, do: Process.cancel_timer(state.timer)
    timer = Process.send_after(self(), :collect_metrics, state.collection_interval_ms)
    %{state | timer: timer}
  end

  defp get_collection_count do
    case :ets.lookup(@table_name, :status) do
      [{:status, %{collection_count: count}}] -> count
      _ -> 0
    end
  end

  defp format_metric(value, :default) when is_number(value) do
    cond do
      value >= 1_000_000 -> "#{Float.round(value / 1_000_000, 1)}M"
      value >= 1_000 -> "#{Float.round(value / 1_000, 1)}K"
      true -> to_string(value)
    end
  end

  defp format_metric(value, :raw), do: to_string(value)
  defp format_metric(value, :percentage) when is_number(value), do: "#{value}%"
  defp format_metric(value, _), do: to_string(value)

  # ═══════════════════════════════════════════════════════════════════════════
  # Dynamic Quality Calculation (NMND Compliance)
  # ═══════════════════════════════════════════════════════════════════════════

  defp calculate_dynamic_quality_score do
    # Calculate from actual system state, never hardcoded
    # nil means "unavailable" — only count components we can actually measure
    warning_score = if count_compilation_warnings() == 0, do: 25, else: 0

    coverage = calculate_test_coverage()
    coverage_score = if is_number(coverage), do: coverage * 0.25, else: 0

    quality = calculate_code_quality_score()
    quality_score = if is_number(quality), do: quality * 0.25, else: 0

    doc_cov = calculate_documentation_coverage()
    doc_score = if is_number(doc_cov), do: doc_cov * 0.25, else: 0

    round(warning_score + coverage_score + quality_score + doc_score)
  end

  defp count_compilation_warnings do
    # Real-time compilation warning detection
    try do
      {output, _status} = System.cmd("mix", ["compile", "--warnings-as-errors", "--all-warnings"],
        stderr_to_stdout: true, cd: File.cwd!)

      warning_patterns = ["warning:", "Warning:", "deprecated"]
      warning_count = output
        |> String.split("\n")
        |> Enum.count(fn line ->
          Enum.any?(warning_patterns, &String.contains?(line, &1))
        end)

      warning_count
    rescue
      _ in [ErlangError, RuntimeError, File.Error] -> 0
    end
  end

  defp calculate_test_coverage do
    # Extract test coverage from ExCoveralls if available
    try do
      case File.read("cover/excoveralls.json") do
        {:ok, content} ->
          content
          |> Jason.decode!()
          |> get_in(["coverage"])
          |> case do
            coverage when is_number(coverage) -> round(coverage)
            _ -> nil
          end

        {:error, _} -> nil
      end
    rescue
      _ in [Jason.DecodeError, File.Error, RuntimeError] -> nil
    end
  end

  defp calculate_code_quality_score do
    # Calculate from Credo analysis
    try do
      {output, status} =
        System.cmd("mix", ["credo", "--strict", "--format", "json"],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      if status == 0 do
        case Jason.decode(output) do
          {:ok, %{"summary" => %{"total" => total, "issues" => issues}}} when total > 0 ->
            quality_percentage = (total - length(issues)) / total * 100
            round(quality_percentage)

          {:ok, _} ->
            100

          {:error, _} ->
            nil
        end
      else
        nil
      end
    rescue
      _ in [ErlangError, RuntimeError] -> nil
    end
  end

  defp calculate_documentation_coverage do
    # Calculate documentation coverage from actual @doc presence
    try do
      doc_files = Path.wildcard("lib/**/*.ex")

      {total_modules, documented_modules} =
        Enum.reduce(doc_files, {0, 0}, fn file, {total, documented} ->
          case File.read(file) do
            {:ok, content} ->
              module_count =
                content |> String.split("\n") |> Enum.count(&String.contains?(&1, "defmodule"))

              doc_count =
                content |> String.split("\n") |> Enum.count(&String.contains?(&1, "@moduledoc"))

              {total + module_count, documented + doc_count}

            {:error, _} ->
              {total, documented}
          end
        end)

      if total_modules > 0 do
        round(documented_modules / total_modules * 100)
      else
        nil
      end
    rescue
      _ in [File.Error, RuntimeError] -> nil
    end
  end
end
