defmodule PVM.Learning.ExecutionAnalyzer do
  @moduledoc """
  Advanced execution analysis engine for PVM learning and optimization.

  PVM 3.0 Core Component - Phase 5.1

  ## Purpose

  Analyzes execution patterns to extract actionable intelligence for:
  - Performance optimization recommendations
  - Bottleneck identification and resolution strategies
  - Resource usage pattern analysis
  - Execution path efficiency metrics
  - Predictive analytics for future executions

  ## Analysis Capabilities

  ### Statistical Analysis
  - Execution time distributions
  - Resource consumption patterns
  - Error rate analysis
  - Performance regression detection

  ### Pattern Recognition
  - Recurring execution patterns
  - Seasonal/cyclical behaviors
  - Anomaly detection
  - Performance degradation patterns

  ### Predictive Analytics
  - Future performance prediction
  - Resource requirement forecasting
  - Failure probability estimation
  - Optimization opportunity identification

  ## Architecture

  ```
  ExecutionAnalyzer
  ├── Data Collector
  │   ├── Execution traces
  │   ├── Performance metrics
  │   └── Resource usage
  ├── Statistical Engine
  │   ├── Descriptive statistics
  │   ├── Time series analysis
  │   └── Correlation analysis
  ├── Pattern Detector
  │   ├── Sequence mining
  │   ├── Clustering analysis
  │   └── Anomaly detection
  └── Intelligence Engine
      ├── Recommendation system
      ├── Predictive models
      └── Optimization strategies
  ```

  ## Example

      # Start analyzer
      {:ok, analyzer} = ExecutionAnalyzer.start_link()

      # Record execution data
      :ok = ExecutionAnalyzer.record_execution(analyzer, execution_data)

      # Get performance insights
      {:ok, insights} = ExecutionAnalyzer.analyze_performance(analyzer, session_id)

      # Get optimization recommendations
      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(analyzer)

  """

  use GenServer
  require Logger

  # ============================================================================
  # Types
  # ============================================================================

  @type execution_data :: %{
          session_id: String.t(),
          instruction_id: String.t(),
          start_time: DateTime.t(),
          end_time: DateTime.t(),
          duration_ms: non_neg_integer(),
          cpu_usage: float(),
          memory_usage: non_neg_integer(),
          cost: map(),
          result: :success | :failure | :timeout,
          error_details: String.t() | nil,
          branch_taken: boolean() | nil
        }

  @type performance_metrics :: %{
          avg_duration: float(),
          median_duration: float(),
          p95_duration: float(),
          success_rate: float(),
          error_rate: float(),
          throughput_per_second: float(),
          total_executions: non_neg_integer()
        }

  @type pattern :: %{
          type: :recurring | :seasonal | :anomaly | :bottleneck,
          description: String.t(),
          frequency: float(),
          impact: :low | :medium | :high | :critical,
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          occurrences: non_neg_integer(),
          metadata: map()
        }

  @type recommendation :: %{
          type: :optimization | :scaling | :refactoring | :monitoring,
          priority: :low | :medium | :high | :critical,
          description: String.t(),
          expected_impact: String.t(),
          implementation_effort: :trivial | :low | :medium | :high,
          confidence: float(),
          supporting_data: map()
        }

  @type analysis_config :: %{
          window_size_hours: pos_integer(),
          pattern_detection_threshold: float(),
          anomaly_detection_sensitivity: float(),
          recommendation_confidence_threshold: float()
        }

  @type state :: %{
          config: analysis_config(),
          execution_history: :ets.tid(),
          pattern_cache: :ets.tid(),
          analysis_stats: %{
            total_executions: non_neg_integer(),
            total_analysis_runs: non_neg_integer(),
            patterns_detected: non_neg_integer(),
            recommendations_generated: non_neg_integer()
          }
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_config %{
    window_size_hours: 24,
    pattern_detection_threshold: 0.05,
    anomaly_detection_sensitivity: 2.0,
    recommendation_confidence_threshold: 0.7
  }

  # Maximum execution records to keep in memory
  @max_execution_records 100_000

  # Pattern analysis frequency
  @pattern_analysis_interval_ms 300_000  # 5 minutes

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the execution analyzer.

  ## Options

  - `:window_size_hours` - Analysis window size in hours (default: 24)
  - `:pattern_detection_threshold` - Threshold for pattern detection (default: 0.05)
  - `:anomaly_detection_sensitivity` - Sensitivity for anomaly detection (default: 2.0)
  - `:name` - GenServer name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Learning.ExecutionAnalyzer.start_link(arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.start_link(arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Records execution data for analysis.
  """
  @spec record_execution(GenServer.server(), execution_data()) :: :ok
  @doc """
  Executes record execution.

    iex> PVM.Learning.ExecutionAnalyzer.record_execution(arg_1, arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.record_execution(arg_2, arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.record_execution(arg_3, arg_3)
    result
  """
  def record_execution(server, execution_data) do
    GenServer.cast(server, {:record_execution, execution_data})
  end

  @doc """
  Analyzes performance for a specific session or timeframe.
  """
  @spec analyze_performance(GenServer.server(), String.t() | :all, keyword()) ::
          {:ok, performance_metrics()} | {:error, term()}
  def analyze_performance(server, session_or_scope, opts \\ []) do
    GenServer.call(server, {:analyze_performance, session_or_scope, opts}, 10_000)
  end

  @doc """
  Detects patterns in execution data.
  """
  @spec detect_patterns(GenServer.server(), keyword()) :: {:ok, [pattern()]}
  @doc """
  Executes detect patterns.

    iex> PVM.Learning.ExecutionAnalyzer.detect_patterns(arg_1, arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.detect_patterns(arg_2, arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.detect_patterns(arg_3, arg_3)
    result
  """
  def detect_patterns(server, opts \\ []) do
    GenServer.call(server, {:detect_patterns, opts}, 10_000)
  end

  @doc """
  Gets optimization recommendations based on analysis.
  """
  @spec get_recommendations(GenServer.server(), keyword()) :: {:ok, [recommendation()]}
  @doc """
  Gets recommendations given server.

    iex> PVM.Learning.ExecutionAnalyzer.get_recommendations(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_recommendations(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_recommendations(arg_3, arg_3)
    {:ok, result}
  """
  def get_recommendations(server, opts \\ []) do
    GenServer.call(server, {:get_recommendations, opts}, 5_000)
  end

  @doc """
  Gets comprehensive analysis report.
  """
  @spec get_analysis_report(GenServer.server(), keyword()) :: {:ok, map()}
  @doc """
  Gets analysis report given server.

    iex> PVM.Learning.ExecutionAnalyzer.get_analysis_report(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_analysis_report(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_analysis_report(arg_3, arg_3)
    {:ok, result}
  """
  def get_analysis_report(server, opts \\ []) do
    GenServer.call(server, {:get_analysis_report, opts}, 10_000)
  end

  @doc """
  Gets analyzer statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  @doc """
  Gets stats given server.

    iex> PVM.Learning.ExecutionAnalyzer.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Learning.ExecutionAnalyzer.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(server) do
    GenServer.call(server, :get_stats, 1_000)
  end

  @doc """
  Clears all analysis data.
  """
  @spec clear_data(GenServer.server()) :: :ok
  @doc """
  Executes clear data.

    iex> PVM.Learning.ExecutionAnalyzer.clear_data(arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.clear_data(arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.clear_data(arg_3)
    result
  """
  def clear_data(server) do
    GenServer.call(server, :clear_data, 5_000)
  end

  @doc """
  Exports analysis data for persistence or reporting.
  """
  @spec export_data(GenServer.server()) :: {:ok, map()}
  @doc """
  Executes export data.

    iex> PVM.Learning.ExecutionAnalyzer.export_data(arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.export_data(arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.export_data(arg_3)
    result
  """
  def export_data(server) do
    GenServer.call(server, :export_data, 5_000)
  end

  @doc """
  Imports analysis data from previous exports.
  """
  @spec import_data(GenServer.server(), map()) :: :ok | {:error, term()}
  @doc """
  Executes import data.

    iex> PVM.Learning.ExecutionAnalyzer.import_data(arg_1, arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.import_data(arg_2, arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.import_data(arg_3, arg_3)
    result
  """
  def import_data(server, data) do
    GenServer.call(server, {:import_data, data}, 5_000)
  end

  @doc """
  Forces immediate pattern analysis.
  """
  @spec run_pattern_analysis(GenServer.server()) :: {:ok, [pattern()]}
  @doc """
  Runs pattern analysis given server.

    iex> PVM.Learning.ExecutionAnalyzer.run_pattern_analysis(arg_1)
    result

    iex> PVM.Learning.ExecutionAnalyzer.run_pattern_analysis(arg_2)
    result

    iex> PVM.Learning.ExecutionAnalyzer.run_pattern_analysis(arg_3)
    result
  """
  def run_pattern_analysis(server) do
    GenServer.call(server, :run_pattern_analysis, 10_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.Learning.ExecutionAnalyzer.init([])
    result

    iex> PVM.Learning.ExecutionAnalyzer.init([])
    result

    iex> PVM.Learning.ExecutionAnalyzer.init([])
    result
  """
  def init(opts) do
    config = build_config(opts)

    # Create ETS tables for data storage
    execution_history = :ets.new(:execution_history, [
      :ordered_set,
      :public,
      read_concurrency: true
    ])

    pattern_cache = :ets.new(:pattern_cache, [
      :set,
      :public,
      read_concurrency: true
    ])

    state = %{
      config: config,
      execution_history: execution_history,
      pattern_cache: pattern_cache,
      analysis_stats: %{
        total_executions: 0,
        total_analysis_runs: 0,
        patterns_detected: 0,
        recommendations_generated: 0
      }
    }

    # Schedule periodic pattern analysis
    schedule_pattern_analysis()

    Logger.info("[PVM.Learning.ExecutionAnalyzer] Started with window: #{config.window_size_hours}h")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:analyze_performance, session_or_scope, opts}, _from, state) do
    try do
      metrics = calculate_performance_metrics(session_or_scope, opts, state)
      new_stats = %{state.analysis_stats | total_analysis_runs: state.analysis_stats.total_analysis_runs + 1}
      {:reply, {:ok, metrics}, %{state | analysis_stats: new_stats}}
    rescue
      error ->
        Logger.error("[ExecutionAnalyzer] Performance analysis failed: #{inspect(error)}")
        {:reply, {:error, {:analysis_failed, error}}, state}
    end
  end

  @impl GenServer
  def handle_call({:detect_patterns, opts}, _from, state) do
    patterns = detect_execution_patterns(opts, state)
    {:reply, {:ok, patterns}, state}
  end

  @impl GenServer
  def handle_call({:get_recommendations, opts}, _from, state) do
    recommendations = generate_recommendations(opts, state)
    new_stats = %{state.analysis_stats | recommendations_generated: state.analysis_stats.recommendations_generated + length(recommendations)}
    {:reply, {:ok, recommendations}, %{state | analysis_stats: new_stats}}
  end

  @impl GenServer
  def handle_call({:get_analysis_report, opts}, _from, state) do
    report = generate_comprehensive_report(opts, state)
    {:reply, {:ok, report}, state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PVM.Learning.ExecutionAnalyzer.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.Learning.ExecutionAnalyzer.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.Learning.ExecutionAnalyzer.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats = Map.merge(state.analysis_stats, %{
      execution_records_count: :ets.info(state.execution_history, :size),
      cached_patterns_count: :ets.info(state.pattern_cache, :size),
      window_size_hours: state.config.window_size_hours
    })
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:clear_data, _from, state) do
    :ets.delete_all_objects(state.execution_history)
    :ets.delete_all_objects(state.pattern_cache)

    new_stats = %{
      total_executions: 0,
      total_analysis_runs: 0,
      patterns_detected: 0,
      recommendations_generated: 0
    }

    Logger.info("[PVM.Learning.ExecutionAnalyzer] All data cleared")
    {:reply, :ok, %{state | analysis_stats: new_stats}}
  end

  @impl GenServer
  def handle_call(:export_data, _from, state) do
    export = %{
      config: state.config,
      execution_history: :ets.tab2list(state.execution_history),
      pattern_cache: :ets.tab2list(state.pattern_cache),
      analysis_stats: state.analysis_stats,
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
    {:reply, {:ok, export}, state}
  end

  @impl GenServer
  def handle_call({:import_data, data}, _from, state) do
    try do
      # Import execution history
      Enum.each(data.execution_history || [], fn record ->
        :ets.insert(state.execution_history, record)
      end)

      # Import pattern cache
      Enum.each(data.pattern_cache || [], fn record ->
        :ets.insert(state.pattern_cache, record)
      end)

      # Update stats
      new_stats = Map.merge(state.analysis_stats, data.analysis_stats || %{})

      Logger.info("[PVM.Learning.ExecutionAnalyzer] Data imported successfully")
      {:reply, :ok, %{state | analysis_stats: new_stats}}
    rescue
      error ->
        {:reply, {:error, {:import_failed, error}}, state}
    end
  end

  @impl GenServer
  def handle_call(:run_pattern_analysis, _from, state) do
    patterns = perform_pattern_analysis(state)
    {:reply, {:ok, patterns}, state}
  end

  @impl GenServer
  def handle_cast({:record_execution, execution_data}, state) do
    # Create timestamp-based key for ordering
    timestamp = execution_data.start_time |> DateTime.to_unix(:microsecond)
    key = {timestamp, execution_data.session_id, execution_data.instruction_id}

    # Store execution record
    :ets.insert(state.execution_history, {key, execution_data})

    # Cleanup old records if exceeding limit
    cleanup_old_records(state.execution_history)

    new_stats = %{state.analysis_stats | total_executions: state.analysis_stats.total_executions + 1}

    {:noreply, %{state | analysis_stats: new_stats}}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.Learning.ExecutionAnalyzer.handle_info(:value, %{})
    result

    iex> PVM.Learning.ExecutionAnalyzer.handle_info(:value, %{})
    result

    iex> PVM.Learning.ExecutionAnalyzer.handle_info(:value, %{})
    result
  """
  def handle_info(:pattern_analysis, state) do
    perform_pattern_analysis(state)
    schedule_pattern_analysis()
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Configuration
  # ============================================================================

  defp build_config(opts) do
    %{
      window_size_hours: Keyword.get(opts, :window_size_hours, @default_config.window_size_hours),
      pattern_detection_threshold: Keyword.get(opts, :pattern_detection_threshold, @default_config.pattern_detection_threshold),
      anomaly_detection_sensitivity: Keyword.get(opts, :anomaly_detection_sensitivity, @default_config.anomaly_detection_sensitivity),
      recommendation_confidence_threshold: Keyword.get(opts, :recommendation_confidence_threshold, @default_config.recommendation_confidence_threshold)
    }
  end

  defp schedule_pattern_analysis do
    Process.send_after(self(), :pattern_analysis, @pattern_analysis_interval_ms)
  end

  # ============================================================================
  # Private Functions - Performance Analysis
  # ============================================================================

  defp calculate_performance_metrics(session_or_scope, opts, state) do
    window_start = Keyword.get(opts, :window_start, DateTime.add(DateTime.utc_now(), -state.config.window_size_hours, :hour))
    window_end = Keyword.get(opts, :window_end, DateTime.utc_now())

    executions = get_executions_in_window(session_or_scope, window_start, window_end, state)

    if Enum.empty?(executions) do
      %{
        avg_duration: 0.0,
        median_duration: 0.0,
        p95_duration: 0.0,
        success_rate: 0.0,
        error_rate: 0.0,
        throughput_per_second: 0.0,
        total_executions: 0
      }
    else
      calculate_metrics_from_executions(executions, window_start, window_end)
    end
  end

  defp get_executions_in_window(session_or_scope, window_start, window_end, state) do
    start_timestamp = DateTime.to_unix(window_start, :microsecond)
    end_timestamp = DateTime.to_unix(window_end, :microsecond)

    # Traverse ETS table in timestamp order
    :ets.foldl(fn {{timestamp, session_id, _instruction_id}, execution_data}, acc ->
      cond do
        timestamp < start_timestamp or timestamp > end_timestamp ->
          acc

        session_or_scope == :all ->
          [execution_data | acc]

        session_or_scope == session_id ->
          [execution_data | acc]

        true ->
          acc
      end
    end, [], state.execution_history)
  end

  defp calculate_metrics_from_executions(executions, window_start, window_end) do
    durations = Enum.map(executions, & &1.duration_ms)
    successes = Enum.count(executions, & &1.result == :success)
    failures = Enum.count(executions, & &1.result != :success)
    total = length(executions)

    # Calculate window duration in seconds
    window_duration_seconds = DateTime.diff(window_end, window_start, :second)
    throughput = if window_duration_seconds > 0, do: total / window_duration_seconds, else: 0.0

    %{
      avg_duration: Enum.sum(durations) / total,
      median_duration: calculate_percentile(durations, 0.5),
      p95_duration: calculate_percentile(durations, 0.95),
      success_rate: successes / total,
      error_rate: failures / total,
      throughput_per_second: throughput,
      total_executions: total
    }
  end

  defp calculate_percentile([], _percentile), do: 0.0

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    count = length(sorted)
    index = round(percentile * (count - 1))
    Enum.at(sorted, index, 0)
  end

  # ============================================================================
  # Private Functions - Pattern Detection
  # ============================================================================

  defp detect_execution_patterns(opts, state) do
    window_hours = Keyword.get(opts, :window_hours, state.config.window_size_hours)
    window_start = DateTime.add(DateTime.utc_now(), -window_hours, :hour)

    executions = get_executions_in_window(:all, window_start, DateTime.utc_now(), state)

    patterns = []
    patterns = patterns ++ detect_recurring_patterns(executions, state)
    patterns = patterns ++ detect_performance_anomalies(executions, state)
    patterns = patterns ++ detect_bottleneck_patterns(executions, state)
    patterns = patterns ++ detect_failure_patterns(executions, state)

    # Cache detected patterns
    cache_patterns(patterns, state)

    patterns
  end

  defp detect_recurring_patterns(executions, _state) do
    # Group by session and look for recurring execution sequences
    session_groups = Enum.group_by(executions, & &1.session_id)

    Enum.flat_map(session_groups, fn {session_id, session_executions} ->
      if length(session_executions) >= 5 do
        # Look for repeated instruction patterns
        instruction_sequence = Enum.map(session_executions, & &1.instruction_id)
        find_repeated_sequences(instruction_sequence, session_id, session_executions)
      else
        []
      end
    end)
  end

  defp find_repeated_sequences(sequence, session_id, executions) do
    # Simple pattern: look for sequences that repeat at least 3 times
    max_window = min(5, div(length(sequence), 3))
    patterns = if max_window >= 2 do
      for window_size <- 2..max_window do
        find_patterns_of_size(sequence, window_size, session_id, executions)
      end
    else
      []
    end

    List.flatten(patterns)
  end

  defp find_patterns_of_size(sequence, window_size, session_id, executions) do
    windows = sequence
              |> Enum.chunk_every(window_size, 1, :discard)

    window_counts = Enum.frequencies(windows)

    window_counts
    |> Enum.filter(fn {_pattern, count} -> count >= 3 end)
    |> Enum.map(fn {pattern, count} ->
      %{
        type: :recurring,
        description: "Recurring instruction pattern in session #{session_id}: #{inspect(pattern)}",
        frequency: (if windows != [], do: count / length(windows), else: 0.0),
        impact: determine_pattern_impact(count, length(executions)),
        first_seen: executions |> Enum.map(& &1.start_time) |> Enum.min(),
        last_seen: executions |> Enum.map(& &1.end_time) |> Enum.max(),
        occurrences: count,
        metadata: %{
          session_id: session_id,
          pattern: pattern,
          window_size: window_size
        }
      }
    end)
  end

  defp detect_performance_anomalies(executions, state) do
    if Enum.empty?(executions) do
      []
    else
      durations = Enum.map(executions, & &1.duration_ms)

      # Handle edge case where all durations are the same (std_dev = 0)
      if Enum.uniq(durations) |> length() == 1 do
        []
      else
        mean = Enum.sum(durations) / length(durations)
        variance = Enum.sum(Enum.map(durations, &(:math.pow(&1 - mean, 2)))) / length(durations)
        std_dev = :math.sqrt(variance)

        threshold = mean + state.config.anomaly_detection_sensitivity * std_dev

        anomalies = Enum.filter(executions, & &1.duration_ms > threshold)

        if anomalies != [] do
          [%{
            type: :anomaly,
            description: "Performance anomalies detected: #{length(anomalies)} executions significantly slower than average",
            frequency: length(anomalies) / length(executions),
            impact: determine_anomaly_impact(anomalies, mean),
            first_seen: anomalies |> Enum.map(& &1.start_time) |> Enum.min(),
            last_seen: anomalies |> Enum.map(& &1.end_time) |> Enum.max(),
            occurrences: length(anomalies),
            metadata: %{
              threshold_ms: threshold,
              mean_duration_ms: mean,
              anomaly_sessions: anomalies |> Enum.map(& &1.session_id) |> Enum.uniq()
            }
          }]
        else
          []
        end
      end
    end
  end

  defp detect_bottleneck_patterns(executions, state) do
    # Group by instruction and find consistently slow operations
    instruction_groups = Enum.group_by(executions, & &1.instruction_id)

    bottlenecks = instruction_groups
                   |> Enum.filter(fn {_instruction_id, group_executions} ->
                     length(group_executions) >= 3 and
                       consistent_slow_performance?(group_executions, state)
                   end)
                   |> Enum.map(fn {instruction_id, group_executions} ->
                     avg_duration = Enum.sum(Enum.map(group_executions, & &1.duration_ms)) / length(group_executions)

                     %{
                       type: :bottleneck,
                       description: "Consistent bottleneck detected in instruction: #{instruction_id}",
                       frequency: length(group_executions) / length(executions),
                       impact: determine_bottleneck_impact(avg_duration, group_executions),
                       first_seen: group_executions |> Enum.map(& &1.start_time) |> Enum.min(),
                       last_seen: group_executions |> Enum.map(& &1.end_time) |> Enum.max(),
                       occurrences: length(group_executions),
                       metadata: %{
                         instruction_id: instruction_id,
                         avg_duration_ms: avg_duration,
                         affected_sessions: group_executions |> Enum.map(& &1.session_id) |> Enum.uniq()
                       }
                     }
                   end)

    bottlenecks
  end

  defp consistent_slow_performance?(executions, _state) do
    durations = Enum.map(executions, & &1.duration_ms)
    avg_duration = Enum.sum(durations) / length(durations)

    # Consider slow if average duration > 200ms and all executions > 100ms
    # More reasonable thresholds for realistic test scenarios
    avg_duration > 200 and Enum.all?(durations, & &1 > 100)
  end

  defp detect_failure_patterns(executions, _state) do
    failures = Enum.filter(executions, & &1.result != :success)

    if failures != [] do
      failure_rate = length(failures) / length(executions)

      if failure_rate > 0.1 do  # More than 10% failure rate
        # Group failures by error details to find common patterns
        error_groups = Enum.group_by(failures, & &1.error_details)

        error_groups
        |> Enum.filter(fn {_error, group} -> length(group) >= 2 end)
        |> Enum.map(fn {error_details, group} ->
          %{
            type: :failure,
            description: "High failure rate pattern detected: #{error_details || "Unknown error"}",
            frequency: length(group) / length(executions),
            impact: :high,
            first_seen: group |> Enum.map(& &1.start_time) |> Enum.min(),
            last_seen: group |> Enum.map(& &1.end_time) |> Enum.max(),
            occurrences: length(group),
            metadata: %{
              error_details: error_details,
              failure_rate: failure_rate,
              affected_sessions: group |> Enum.map(& &1.session_id) |> Enum.uniq()
            }
          }
        end)
      else
        []
      end
    else
      []
    end
  end

  defp determine_pattern_impact(occurrences, total_executions) do
    frequency = occurrences / total_executions

    cond do
      frequency > 0.5 -> :critical
      frequency > 0.2 -> :high
      frequency > 0.1 -> :medium
      true -> :low
    end
  end

  defp determine_anomaly_impact(anomalies, mean_duration) do
    max_duration = anomalies |> Enum.map(& &1.duration_ms) |> Enum.max()
    slowdown_factor = max_duration / mean_duration

    cond do
      slowdown_factor > 10 -> :critical
      slowdown_factor > 5 -> :high
      slowdown_factor > 2 -> :medium
      true -> :low
    end
  end

  defp determine_bottleneck_impact(avg_duration, _executions) do
    cond do
      avg_duration > 10_000 -> :critical  # > 10 seconds
      avg_duration > 5_000 -> :high       # > 5 seconds
      avg_duration > 2_000 -> :medium     # > 2 seconds
      true -> :low
    end
  end

  # ============================================================================
  # Private Functions - Recommendations
  # ============================================================================

  defp generate_recommendations(opts, state) do
    patterns = detect_execution_patterns(opts, state)
    performance_data = calculate_performance_metrics(:all, opts, state)

    recommendations = []
    recommendations = recommendations ++ performance_based_recommendations(performance_data)
    recommendations = recommendations ++ pattern_based_recommendations(patterns)
    recommendations = recommendations ++ resource_optimization_recommendations(state)

    # Filter by confidence threshold
    Enum.filter(recommendations, & &1.confidence >= state.config.recommendation_confidence_threshold)
  end

  defp performance_based_recommendations(metrics) do
    recommendations = []

    # High error rate recommendations
    recommendations = if metrics.error_rate > 0.1 do
      [%{
        type: :monitoring,
        priority: :high,
        description: "High error rate detected (#{Float.round(metrics.error_rate * 100, 1)}%). Investigate failure patterns and implement error handling improvements.",
        expected_impact: "Reduce error rate by 50-80% through targeted fixes",
        implementation_effort: :medium,
        confidence: 0.9,
        supporting_data: %{current_error_rate: metrics.error_rate, target_error_rate: 0.05}
      } | recommendations]
    else
      recommendations
    end

    # Performance degradation recommendations
    recommendations = if metrics.p95_duration > 5000 do
      [%{
        type: :optimization,
        priority: :high,
        description: "95th percentile latency is high (#{Float.round(metrics.p95_duration, 0)}ms). Consider performance optimization.",
        expected_impact: "Reduce P95 latency by 30-60% through optimization",
        implementation_effort: :high,
        confidence: 0.8,
        supporting_data: %{current_p95_ms: metrics.p95_duration, target_p95_ms: 2000}
      } | recommendations]
    else
      recommendations
    end

    # Throughput optimization recommendations
    recommendations = if metrics.throughput_per_second < 1.0 and metrics.total_executions > 100 do
      [%{
        type: :scaling,
        priority: :medium,
        description: "Low throughput detected (#{Float.round(metrics.throughput_per_second, 2)}/sec). Consider parallelization or scaling improvements.",
        expected_impact: "Increase throughput by 2-5x through parallelization",
        implementation_effort: :high,
        confidence: 0.7,
        supporting_data: %{current_throughput: metrics.throughput_per_second, target_throughput: 5.0}
      } | recommendations]
    else
      recommendations
    end

    recommendations
  end

  defp pattern_based_recommendations(patterns) do
    Enum.flat_map(patterns, fn pattern ->
      case pattern.type do
        :recurring ->
          if pattern.impact in [:high, :critical] do
            [%{
              type: :optimization,
              priority: impact_to_priority(pattern.impact),
              description: "Optimize recurring pattern: #{pattern.description}. Consider caching or batch processing.",
              expected_impact: "Reduce execution time by 40-70% through pattern optimization",
              implementation_effort: :medium,
              confidence: 0.8,
              supporting_data: pattern.metadata
            }]
          else
            []
          end

        :bottleneck ->
          [%{
            type: :optimization,
            priority: impact_to_priority(pattern.impact),
            description: "Address bottleneck: #{pattern.description}. Consider algorithm optimization or resource scaling.",
            expected_impact: "Reduce bottleneck execution time by 50-80%",
            implementation_effort: :high,
            confidence: 0.9,
            supporting_data: pattern.metadata
          }]

        :anomaly ->
          [%{
            type: :monitoring,
            priority: impact_to_priority(pattern.impact),
            description: "Investigate anomaly: #{pattern.description}. Set up monitoring and alerting.",
            expected_impact: "Early detection and prevention of performance issues",
            implementation_effort: :low,
            confidence: 0.85,
            supporting_data: pattern.metadata
          }]

        _ ->
          []
      end
    end)
  end

  defp resource_optimization_recommendations(state) do
    execution_count = :ets.info(state.execution_history, :size)

    recommendations = []

    # Memory usage recommendations
    recommendations = if execution_count > @max_execution_records * 0.8 do
      [%{
        type: :optimization,
        priority: :medium,
        description: "High memory usage from execution history. Consider implementing data archival or retention policies.",
        expected_impact: "Reduce memory usage by 60-80% while maintaining analysis capability",
        implementation_effort: :medium,
        confidence: 0.8,
        supporting_data: %{current_records: execution_count, recommended_max: @max_execution_records}
      } | recommendations]
    else
      recommendations
    end

    recommendations
  end

  defp impact_to_priority(impact) do
    case impact do
      :critical -> :critical
      :high -> :high
      :medium -> :medium
      :low -> :low
    end
  end

  # ============================================================================
  # Private Functions - Reporting
  # ============================================================================

  defp generate_comprehensive_report(opts, state) do
    window_hours = Keyword.get(opts, :window_hours, state.config.window_size_hours)

    performance_metrics = calculate_performance_metrics(:all, opts, state)
    patterns = detect_execution_patterns(opts, state)
    recommendations = generate_recommendations(opts, state)

    %{
      analysis_window_hours: window_hours,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      performance_metrics: performance_metrics,
      patterns_detected: patterns,
      recommendations: recommendations,
      summary: %{
        total_patterns: length(patterns),
        critical_patterns: Enum.count(patterns, & &1.impact == :critical),
        high_priority_recommendations: Enum.count(recommendations, & &1.priority == :high),
        overall_health_score: calculate_health_score(performance_metrics, patterns)
      }
    }
  end

  defp calculate_health_score(metrics, patterns) do
    # Start with perfect score and deduct for issues
    score = 100.0

    # Deduct for poor performance
    score = score - (metrics.error_rate * 50)  # Error rate impact
    score = if metrics.p95_duration > 5000, do: score - 20, else: score
    score = if metrics.throughput_per_second < 1.0, do: score - 10, else: score

    # Deduct for critical patterns
    critical_patterns = Enum.count(patterns, & &1.impact == :critical)
    high_patterns = Enum.count(patterns, & &1.impact == :high)

    score = score - (critical_patterns * 15)
    score = score - (high_patterns * 5)

    max(score, 0.0)
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp perform_pattern_analysis(state) do
    try do
      patterns = detect_execution_patterns([], state)
      new_stats = %{state.analysis_stats | patterns_detected: state.analysis_stats.patterns_detected + length(patterns)}
      %{state | analysis_stats: new_stats}
    rescue
      error ->
        Logger.error("[ExecutionAnalyzer] Pattern analysis failed: #{inspect(error)}")
        state
    end
  end

  defp cache_patterns(patterns, state) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)

    Enum.each(patterns, fn pattern ->
      key = {timestamp, pattern.type, :erlang.phash2(pattern.metadata)}
      :ets.insert(state.pattern_cache, {key, pattern})
    end)
  end

  defp cleanup_old_records(execution_history) do
    current_size = :ets.info(execution_history, :size)

    if current_size > @max_execution_records do
      # Remove oldest 10% of records
      remove_count = div(current_size, 10)

      oldest_keys = :ets.foldl(fn {key, _data}, acc ->
        [key | acc]
      end, [], execution_history)
      |> Enum.sort()
      |> Enum.take(remove_count)

      Enum.each(oldest_keys, fn key ->
        :ets.delete(execution_history, key)
      end)

      Logger.debug("[ExecutionAnalyzer] Cleaned up #{remove_count} old execution records")
    end
  end
end


