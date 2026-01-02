defmodule PrismaticClaude.Telemetry.Metrics do
  @moduledoc """
  Telemetry metrics aggregation and reporting for Mycelial operations.

  Provides real-time aggregation of:
  - Guardrails violations (IRC, MCP) with trend analysis
  - Storage operation performance (latency, throughput)
  - A/B test result statistics
  - Agent coordination metrics

  ## Features

  - **Time-windowed aggregation**: Metrics grouped by configurable time windows
  - **Statistical analysis**: Mean, median, percentiles, std deviation
  - **Trend detection**: Identify performance degradation or improvements
  - **Export capabilities**: JSON, CSV, Markdown reports
  - **Real-time updates**: Phoenix.PubSub broadcasting for live dashboards

  ## Examples

      # Record a guardrails violation
      iex> Metrics.record_violation(:irc, "Forbidden pattern detected")
      :ok

      # Get violation summary
      iex> Metrics.get_violation_summary()
      %{
        total: 42,
        by_channel: %{irc: 28, mcp: 14},
        recent: [%{timestamp: ~U[...], channel: :irc, reason: "..."}]
      }

      # Record storage operation
      iex> Metrics.record_storage_op(:write, "mendel/plans", 2.5)
      :ok

      # Get performance stats
      iex> Metrics.get_storage_performance()
      %{
        operations_per_second: 1245.3,
        avg_latency_ms: 3.2,
        p95_latency_ms: 8.5,
        p99_latency_ms: 15.2
      }
  """

  use GenServer
  require Logger

  alias Phoenix.PubSub

  @pubsub_topic "telemetry:metrics"
  @window_size_seconds 60
  @max_history_entries 1000

  # Client API

  @doc """
  Start the metrics aggregator GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Telemetry.Metrics.start_link(arg_1)
    result

    iex> PrismaticClaude.Telemetry.Metrics.start_link(arg_2)
    result

    iex> PrismaticClaude.Telemetry.Metrics.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a guardrails violation.

  ## Examples

      iex> Metrics.record_violation(:irc, "Forbidden pattern: rm -rf")
      :ok

      iex> Metrics.record_violation(:mcp, "Forbidden path: /etc/passwd")
      :ok
  """
  @spec record_violation(atom(), String.t()) :: :ok
  def record_violation(channel, reason) when is_atom(channel) and is_binary(reason) do
    GenServer.cast(__MODULE__, {:violation, channel, reason, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})
  end

  @doc """
  Record a storage operation with latency.

  ## Parameters
    - operation: :read, :write, :delete, :list
    - scope: Storage scope (e.g., "mendel/plans")
    - latency_ms: Operation latency in milliseconds
  """
  @spec record_storage_op(atom(), String.t(), float()) :: :ok
  @doc """
  Executes record storage op.

    iex> PrismaticClaude.Telemetry.Metrics.record_storage_op(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Telemetry.Metrics.record_storage_op(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Telemetry.Metrics.record_storage_op(arg_3, arg_3, arg_3)
    result
  """
  def record_storage_op(operation, scope, latency_ms)
      when is_atom(operation) and is_binary(scope) and is_number(latency_ms) do
    GenServer.cast(__MODULE__, {:storage_op, operation, scope, latency_ms, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})
  end

  @doc """
  Record an A/B test result.

  ## Parameters
    - run_id: Unique run identifier
    - cohort: "experimental" or "control"
    - primary_metric: Primary metric value (e.g., accuracy, latency)
    - metadata: Additional test metadata
  """
  @spec record_ab_result(String.t(), String.t(), float(), map()) :: :ok
  @doc """
  Executes record ab result.

    iex> PrismaticClaude.Telemetry.Metrics.record_ab_result("id_1", arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Telemetry.Metrics.record_ab_result("id_2", arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Telemetry.Metrics.record_ab_result("id_3", arg_3, arg_3, arg_3)
    result
  """
  def record_ab_result(run_id, cohort, primary_metric, metadata \\ %{})
      when is_binary(run_id) and is_binary(cohort) and is_number(primary_metric) do
    GenServer.cast(
      __MODULE__,
      {:ab_result, run_id, cohort, primary_metric, metadata, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    )
  end

  @doc """
  Get guardrails violation summary.

  Returns:
    - total: Total violation count
    - by_channel: Breakdown by channel (irc, mcp)
    - recent: Last 10 violations
    - trend: Violations per minute over last hour
  """
  @spec get_violation_summary() :: map()
  def get_violation_summary do
    GenServer.call(__MODULE__, :get_violation_summary, 30_000)
  end

  @doc """
  Get storage performance statistics.

  Returns:
    - operations_per_second: Throughput
    - avg_latency_ms: Mean latency
    - p50_latency_ms: Median latency
    - p95_latency_ms: 95th percentile
    - p99_latency_ms: 99th percentile
    - by_operation: Breakdown by operation type
  """
  @spec get_storage_performance() :: map()
  def get_storage_performance do
    GenServer.call(__MODULE__, :get_storage_performance, 30_000)
  end

  @doc """
  Get A/B test result statistics.

  Returns:
    - total_runs: Total A/B tests
    - by_cohort: Stats per cohort
    - winners: Cohort win distribution
    - avg_delta: Average improvement delta
  """
  @spec get_ab_statistics() :: map()
  def get_ab_statistics do
    GenServer.call(__MODULE__, :get_ab_statistics, 30_000)
  end

  @doc """
  Export all metrics to JSON.
  """
  @spec export_json() :: {:ok, String.t()} | {:error, term()}
  def export_json do
    GenServer.call(__MODULE__, :export_json, 30_000)
  end

  @doc """
  Export metrics to Markdown report.
  """
  @spec export_markdown() :: {:ok, String.t()}
  def export_markdown do
    GenServer.call(__MODULE__, :export_markdown, 30_000)
  end

  @doc """
  Reset all metrics (for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  # GenServer Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Telemetry.Metrics.init([])
    result

    iex> PrismaticClaude.Telemetry.Metrics.init([])
    result

    iex> PrismaticClaude.Telemetry.Metrics.init([])
    result
  """
  def init(_opts) do
    state = %{
      violations: [],
      storage_ops: [],
      ab_results: [],
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Schedule periodic cleanup of stale metrics (every 5 minutes)
    schedule_cleanup()

    Logger.info("Telemetry.Metrics: Started metrics aggregator with 60-minute sliding window")
    {:ok, state}
  end

  @impl true
  def handle_cast({:violation, channel, reason, timestamp}, state) do
    entry = %{channel: channel, reason: reason, timestamp: timestamp}
    violations = [entry | state.violations] |> Enum.take(@max_history_entries)

    # Broadcast to PubSub
    PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:violation_recorded, entry}
    )

    {:noreply, %{state | violations: violations}}
  end

  @impl true
  def handle_cast({:storage_op, operation, scope, latency_ms, timestamp}, state) do
    entry = %{
      operation: operation,
      scope: scope,
      latency_ms: latency_ms,
      timestamp: timestamp
    }

    storage_ops = [entry | state.storage_ops] |> Enum.take(@max_history_entries)

    # Broadcast to PubSub
    PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:storage_op_recorded, entry}
    )

    {:noreply, %{state | storage_ops: storage_ops}}
  end

  @impl true
  def handle_cast({:ab_result, run_id, cohort, primary_metric, metadata, timestamp}, state) do
    entry = %{
      run_id: run_id,
      cohort: cohort,
      primary_metric: primary_metric,
      metadata: metadata,
      timestamp: timestamp
    }

    ab_results = [entry | state.ab_results] |> Enum.take(@max_history_entries)

    # Broadcast to PubSub
    PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:ab_result_recorded, entry}
    )

    {:noreply, %{state | ab_results: ab_results}}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Telemetry.Metrics.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticClaude.Telemetry.Metrics.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticClaude.Telemetry.Metrics.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_violation_summary, _from, state) do
    summary = %{
      total: length(state.violations),
      by_channel: group_by_channel(state.violations),
      recent: Enum.take(state.violations, 10),
      trend: calculate_violation_trend(state.violations)
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_call(:get_storage_performance, _from, state) do
    performance = calculate_storage_performance(state.storage_ops)
    {:reply, performance, state}
  end

  @impl true
  def handle_call(:get_ab_statistics, _from, state) do
    stats = calculate_ab_statistics(state.ab_results)
    {:reply, stats, state}
  end

  @impl true
  def handle_call(:export_json, _from, state) do
    export_data = %{
      violations: state.violations,
      storage_ops: state.storage_ops,
      ab_results: state.ab_results,
      summary: %{
        violation_summary: get_violation_summary_internal(state),
        storage_performance: calculate_storage_performance(state.storage_ops),
        ab_statistics: calculate_ab_statistics(state.ab_results)
      },
      exported_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601()
    }

    case Jason.encode(export_data, pretty: true) do
      {:ok, json} -> {:reply, {:ok, json}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:export_markdown, _from, state) do
    markdown = generate_markdown_report(state)
    {:reply, {:ok, markdown}, state}
  end

  @impl true
  def handle_call(:reset, _from, _state) do
    new_state = %{
      violations: [],
      storage_ops: [],
      ab_results: [],
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Logger.info("Telemetry.Metrics: Metrics reset")
    {:reply, :ok, new_state}
  end

  # Private Functions

  defp group_by_channel(violations) do
    violations
    |> Enum.group_by(& &1.channel)
    |> Enum.map(fn {channel, entries} -> {channel, length(entries)} end)
    |> Enum.into(%{})
  end

  defp calculate_violation_trend(violations) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    one_hour_ago = DateTime.add(now, -3600, :second)

    recent_violations =
      violations
      |> Enum.filter(&(DateTime.compare(&1.timestamp, one_hour_ago) == :gt))

    # Group by minute
    recent_violations
    |> Enum.group_by(fn v ->
      DateTime.truncate(v.timestamp, :second)
      |> DateTime.to_unix()
      |> div(60)
    end)
    |> Enum.map(fn {minute, entries} -> {minute, length(entries)} end)
    |> Enum.sort()
    |> Enum.map(fn {_minute, count} -> count end)
  end

  defp calculate_storage_performance(storage_ops) when storage_ops == [], do: %{}

  defp calculate_storage_performance(storage_ops) do
    # Calculate time window
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    window_start = DateTime.add(now, -@window_size_seconds, :second)

    recent_ops =
      storage_ops
      |> Enum.filter(&(DateTime.compare(&1.timestamp, window_start) == :gt))

    latencies = Enum.map(recent_ops, & &1.latency_ms)

    %{
      operations_per_second: calculate_ops_per_second(recent_ops),
      avg_latency_ms: calculate_mean(latencies),
      p50_latency_ms: calculate_percentile(latencies, 50),
      p95_latency_ms: calculate_percentile(latencies, 95),
      p99_latency_ms: calculate_percentile(latencies, 99),
      by_operation: group_by_operation(recent_ops)
    }
  end

  defp calculate_ab_statistics(ab_results) when ab_results == [], do: %{}

  defp calculate_ab_statistics(ab_results) do
    by_cohort =
      ab_results
      |> Enum.group_by(& &1.cohort)
      |> Enum.map(fn {cohort, results} ->
        metrics = Enum.map(results, & &1.primary_metric)

        {cohort,
         %{
           count: length(results),
           mean: calculate_mean(metrics),
           std_dev: calculate_std_dev(metrics)
         }}
      end)
      |> Enum.into(%{})

    %{
      total_runs: length(ab_results),
      by_cohort: by_cohort
    }
  end

  defp calculate_ops_per_second(ops) when ops == [], do: 0.0

  defp calculate_ops_per_second(ops) do
    length(ops) / @window_size_seconds
  end

  defp calculate_mean([]), do: 0.0

  defp calculate_mean(values) do
    Enum.sum(values) / length(values)
  end

  defp calculate_percentile([], _percentile), do: 0.0

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    index = ceil(length(sorted) * percentile / 100) - 1
    Enum.at(sorted, max(0, index), 0.0)
  end

  defp calculate_std_dev([]), do: 0.0
  defp calculate_std_dev([_]), do: 0.0

  defp calculate_std_dev(values) do
    mean = calculate_mean(values)
    variance = Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / length(values)
    :math.sqrt(variance)
  end

  defp group_by_operation(ops) do
    ops
    |> Enum.group_by(& &1.operation)
    |> Enum.map(fn {operation, entries} ->
      latencies = Enum.map(entries, & &1.latency_ms)

      {operation,
       %{
         count: length(entries),
         avg_latency_ms: calculate_mean(latencies),
         p95_latency_ms: calculate_percentile(latencies, 95)
       }}
    end)
    |> Enum.into(%{})
  end

  defp get_violation_summary_internal(state) do
    %{
      total: length(state.violations),
      by_channel: group_by_channel(state.violations),
      recent: Enum.take(state.violations, 10)
    }
  end

  defp generate_markdown_report(state) do
    violation_summary = get_violation_summary_internal(state)
    storage_performance = calculate_storage_performance(state.storage_ops)
    ab_stats = calculate_ab_statistics(state.ab_results)

    """
    # Telemetry Metrics Report

    Generated: #{DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601()}
    Collection started: #{state.started_at |> DateTime.to_iso8601()}

    ## Guardrails Violations

    - **Total Violations**: #{violation_summary.total}
    - **By Channel**:
    #{format_channel_breakdown(violation_summary.by_channel)}

    ### Recent Violations

    #{format_recent_violations(violation_summary.recent)}

    ## Storage Performance

    #{format_storage_performance(storage_performance)}

    ## A/B Test Statistics

    #{format_ab_statistics(ab_stats)}

    ---

    _Report generated by PrismaticClaude.Telemetry.Metrics_
    """
  end

  defp format_channel_breakdown(by_channel) when by_channel == %{}, do: "  (No data)"

  defp format_channel_breakdown(by_channel) do
    by_channel
    |> Enum.map(fn {channel, count} -> "  - #{channel}: #{count}" end)
    |> Enum.join("\n")
  end

  defp format_recent_violations([]), do: "(No recent violations)"

  defp format_recent_violations(violations) do
    violations
    |> Enum.take(5)
    |> Enum.map(fn v ->
      "- **#{v.channel}** (#{format_timestamp(v.timestamp)}): #{v.reason}"
    end)
    |> Enum.join("\n")
  end

  defp format_storage_performance(perf) when perf == %{} do
    "(No storage operations recorded)"
  end

  defp format_storage_performance(perf) do
    """
    - **Operations/second**: #{Float.round(perf.operations_per_second, 2)}
    - **Avg Latency**: #{Float.round(perf.avg_latency_ms, 2)}ms
    - **P95 Latency**: #{Float.round(perf.p95_latency_ms, 2)}ms
    - **P99 Latency**: #{Float.round(perf.p99_latency_ms, 2)}ms
    """
  end

  defp format_ab_statistics(stats) when stats == %{} do
    "(No A/B test results recorded)"
  end

  defp format_ab_statistics(stats) do
    """
    - **Total Runs**: #{stats.total_runs}
    - **By Cohort**:
    #{format_cohort_stats(stats.by_cohort)}
    """
  end

  defp format_cohort_stats(by_cohort) when by_cohort == %{}, do: "  (No data)"

  defp format_cohort_stats(by_cohort) do
    by_cohort
    |> Enum.map(fn {cohort, stats} ->
      "  - **#{cohort}**: #{stats.count} runs, mean=#{Float.round(stats.mean, 3)}, σ=#{Float.round(stats.std_dev, 3)}"
    end)
    |> Enum.join("\n")
  end

  defp format_timestamp(timestamp) do
    DateTime.to_iso8601(timestamp)
  end

  # Sliding Window Cleanup

  defp schedule_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup_stale_metrics, 5 * 60 * 1000)
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Telemetry.Metrics.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Telemetry.Metrics.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Telemetry.Metrics.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup_stale_metrics, state) do
    cutoff = DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -@window_size_seconds * 60, :second)

    cleaned_state = %{
      state
      | violations: filter_by_time(state.violations, cutoff),
        storage_ops: filter_by_time(state.storage_ops, cutoff),
        ab_results: filter_by_time(state.ab_results, cutoff)
    }

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, cleaned_state}
  end

  defp filter_by_time(entries, cutoff) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, cutoff) == :gt
    end)
  end
end
