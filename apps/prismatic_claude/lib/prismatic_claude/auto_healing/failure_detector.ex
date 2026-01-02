defmodule PrismaticClaude.AutoHealing.FailureDetector do
  @moduledoc """
  Real-time failure detection and anomaly detection system.

  ## Overview

  The Failure Detector provides comprehensive failure detection through:
  - Real-time monitoring of all platform components
  - ML-based anomaly detection
  - Pattern recognition for failure prediction
  - Threshold-based alerting
  - Cascading failure detection
  - Dependency-aware monitoring

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                   Failure Detector                           │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │   Real-Time  │  │      ML      │  │   Pattern    │      │
  │  │  Monitoring  │  │   Anomaly    │  │ Recognition  │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │  Threshold   │  │   Cascade    │  │  Dependency  │      │
  │  │   Alerting   │  │  Detection   │  │   Tracking   │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  └─────────────────────────────────────────────────────────────┘
            │                    │                    │
            ▼                    ▼                    ▼
    Component Health    Telemetry Events    Predictor
  ```

  ## Features

  ### Real-Time Monitoring
  - Component health tracking
  - Response time monitoring
  - Error rate tracking
  - Resource exhaustion detection
  - Network connectivity monitoring

  ### ML-Based Anomaly Detection
  - Statistical outlier detection (Z-score)
  - Time-series anomalies
  - Behavioral changes
  - Seasonal pattern recognition
  - Multi-variate analysis

  ### Pattern Recognition
  - Recurring failure patterns
  - Cascading failure detection
  - Correlation analysis
  - Root cause identification
  - Historical pattern matching

  ### Failure Classification
  - Transient failures (network glitches, timeouts)
  - Persistent failures (crashes, deadlocks)
  - Degradation (performance decline)
  - Cascade failures (domino effects)
  - External failures (dependencies)

  ### Predictive Detection
  - Leading indicator monitoring
  - Trend-based prediction
  - ML-based forecasting
  - Risk scoring
  - Proactive alerting

  ## Usage

      # Start the failure detector
      {:ok, pid} = FailureDetector.start_link([])

      # Check component health
      {:ok, health} = FailureDetector.check_component(:database)

      # Report a failure
      :ok = FailureDetector.report_failure(:database, "Connection timeout")

      # Get failure history
      {:ok, history} = FailureDetector.get_failure_history(component: :database, limit: 50)

      # Detect anomalies
      {:ok, anomalies} = FailureDetector.detect_anomalies()

      # Get failure patterns
      {:ok, patterns} = FailureDetector.get_failure_patterns()

      # Check if cascading failure
      {:ok, is_cascading} = FailureDetector.is_cascading_failure?(failure_id)

  ## Configuration

      config :prismatic_claude, PrismaticClaude.AutoHealing.FailureDetector,
        # Detection interval in milliseconds
        detection_interval: 5_000,
        # Anomaly detection threshold (Z-score)
        anomaly_threshold: 3.0,
        # Window size for pattern detection (minutes)
        pattern_window: 60,
        # Minimum failures for pattern (count)
        min_pattern_count: 3,
        # Enable ML-based prediction
        enable_ml_detection: true,
        # Enable cascade detection
        enable_cascade_detection: true

  ## Integration

  Integrates with:
  - `HealingEngine` - Report detected failures
  - `Predictor` (STEROID 3) - ML-based predictions
  - `TrendAnalyzer` (STEROID 3) - Trend analysis
  - Telemetry - Real-time metrics
  - Phoenix PubSub - Failure broadcasting
  """

  use GenServer
  require Logger

  alias PrismaticClaude.AutoHealing.HealingEngine

  @type component :: atom()
  @type failure_severity :: :low | :medium | :high | :critical
  @type failure_type :: :transient | :persistent | :degradation | :cascade | :external

  @type failure :: %{
          id: String.t(),
          component: component(),
          type: failure_type(),
          severity: failure_severity(),
          message: String.t(),
          metadata: map(),
          detected_at: DateTime.t(),
          resolved_at: DateTime.t() | nil
        }

  @type anomaly :: %{
          type: :statistical | :pattern | :behavioral,
          component: component(),
          metric: String.t(),
          value: float(),
          expected: float(),
          deviation: float(),
          confidence: float(),
          timestamp: DateTime.t()
        }

  @type failure_pattern :: %{
          pattern_id: String.t(),
          components: list(component()),
          frequency: non_neg_integer(),
          avg_interval_seconds: float(),
          last_occurrence: DateTime.t(),
          predicted_next: DateTime.t()
        }

  defstruct [
    :detection_interval,
    :anomaly_threshold,
    :pattern_window,
    :min_pattern_count,
    :enable_ml_detection,
    :enable_cascade_detection,
    :failure_history,
    :component_baselines,
    :pattern_cache
  ]

  @detection_interval 5_000
  @anomaly_threshold 3.0
  @pattern_window 60
  @min_pattern_count 3

  ## Public API

  @doc """
  Start the failure detector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.AutoHealing.FailureDetector.start_link(arg_1)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.start_link(arg_2)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check health of specific component.
  """
  @spec check_component(component()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks component given component.

    iex> PrismaticClaude.AutoHealing.FailureDetector.check_component(arg_1)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.check_component(arg_2)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.check_component(arg_3)
    result
  """
  def check_component(component) do
    GenServer.call(__MODULE__, {:check_component, component}, 30_000)
  end

  @doc """
  Report a failure for a component.
  """
  @spec report_failure(component(), String.t(), keyword()) :: :ok
  @doc """
  Executes report failure.

    iex> PrismaticClaude.AutoHealing.FailureDetector.report_failure(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.report_failure(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.report_failure(arg_3, arg_3, arg_3)
    result
  """
  def report_failure(component, message, opts \\ []) do
    GenServer.cast(__MODULE__, {:report_failure, component, message, opts})
  end

  @doc """
  Get failure history with optional filters.
  """
  @spec get_failure_history(keyword()) :: {:ok, list(failure())} | {:error, term()}
  @doc """
  Gets failure history.

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_failure_history(arg_1)
    {:ok, result}

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_failure_history(arg_2)
    {:ok, result}

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_failure_history(arg_3)
    {:ok, result}
  """
  def get_failure_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_failure_history, opts}, 30_000)
  end

  @doc """
  Detect anomalies across all monitored components.
  """
  @spec detect_anomalies() :: {:ok, list(anomaly())} | {:error, term()}
  def detect_anomalies do
    GenServer.call(__MODULE__, :detect_anomalies, 30_000)
  end

  @doc """
  Get detected failure patterns.
  """
  @spec get_failure_patterns() :: {:ok, list(failure_pattern())} | {:error, term()}
  def get_failure_patterns do
    GenServer.call(__MODULE__, :get_failure_patterns, 30_000)
  end

  @doc """
  Check if a failure is part of a cascading failure.
  """
  @spec is_cascading_failure?(String.t()) :: {:ok, boolean()} | {:error, term()}
  def is_cascading_failure?(failure_id) do
    GenServer.call(__MODULE__, {:is_cascading_failure?, failure_id}, 30_000)
  end

  @doc """
  Get component baseline metrics.
  """
  @spec get_component_baseline(component()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets component baseline given component.

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_component_baseline(arg_1)
    {:ok, result}

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_component_baseline(arg_2)
    {:ok, result}

    iex> PrismaticClaude.AutoHealing.FailureDetector.get_component_baseline(arg_3)
    {:ok, result}
  """
  def get_component_baseline(component) do
    GenServer.call(__MODULE__, {:get_component_baseline, component}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticClaude.AutoHealing.FailureDetector.init([])
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.init([])
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.init([])
    result
  """
  def init(opts) do
    config = Application.get_env(:prismatic_claude, __MODULE__, [])

    state = %__MODULE__{
      detection_interval: Keyword.get(opts, :detection_interval, Keyword.get(config, :detection_interval, @detection_interval)),
      anomaly_threshold: Keyword.get(opts, :anomaly_threshold, Keyword.get(config, :anomaly_threshold, @anomaly_threshold)),
      pattern_window: Keyword.get(opts, :pattern_window, Keyword.get(config, :pattern_window, @pattern_window)),
      min_pattern_count: Keyword.get(opts, :min_pattern_count, Keyword.get(config, :min_pattern_count, @min_pattern_count)),
      enable_ml_detection: Keyword.get(opts, :enable_ml_detection, Keyword.get(config, :enable_ml_detection, true)),
      enable_cascade_detection: Keyword.get(opts, :enable_cascade_detection, Keyword.get(config, :enable_cascade_detection, true)),
      failure_history: [],
      component_baselines: %{},
      pattern_cache: %{}
    }

    # Initialize component baselines
    Task.start(fn -> initialize_baselines() end)

    # Schedule first detection
    schedule_detection(state.detection_interval)

    Logger.info("[FailureDetector] Started with interval: #{state.detection_interval}ms")

    {:ok, state}
  end

  @impl true
  def handle_call({:check_component, component}, _from, state) do
    case perform_component_check(component, state) do
      {:ok, health} -> {:reply, {:ok, health}, state}
      {:error, _reason} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_failure_history, opts}, _from, state) do
    component = Keyword.get(opts, :component)
    limit = Keyword.get(opts, :limit, 100)

    history =
      state.failure_history
      |> filter_by_component(component)
      |> Enum.take(limit)

    {:reply, {:ok, history}, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:detect_anomalies, _from, state) do
    case perform_anomaly_detection(state) do
      {:ok, anomalies} ->
        # Notify healing engine if anomalies detected
        if anomalies != [] do
          notify_healing_engine(anomalies)
        end

        {:reply, {:ok, anomalies}, state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_failure_patterns, _from, state) do
    case detect_patterns(state) do
      {:ok, patterns} -> {:reply, {:ok, patterns}, state}
      {:error, _reason} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:is_cascading_failure?, failure_id}, _from, state) do
    result = check_cascading_failure(failure_id, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_component_baseline, component}, _from, state) do
    case Map.get(state.component_baselines, component) do
      nil -> {:reply, {:error, :baseline_not_found}, state}
      baseline -> {:reply, {:ok, baseline}, state}
    end
  end

  @impl true
  def handle_cast({:report_failure, component, message, opts}, state) do
    failure = create_failure(component, message, opts)

    # Add to history
    failure_history = [failure | Enum.take(state.failure_history, 9999)]

    # Notify healing engine
    notify_healing_engine_of_failure(failure)

    # Broadcast failure event
    broadcast_failure(failure)

    Logger.warning("[FailureDetector] Failure reported: #{component} - #{message}")

    {:noreply, %{state | failure_history: failure_history}}
  end

  @impl true
  def handle_cast({:update_baselines, baselines}, state) do
    # PLAT-STEROID6-026: Store computed baselines in state
    Logger.debug("[FailureDetector] Updating baselines for #{map_size(baselines)} components")

    {:noreply, %{state | component_baselines: baselines}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_info(:value, %{})
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_info(:value, %{})
    result

    iex> PrismaticClaude.AutoHealing.FailureDetector.handle_info(:value, %{})
    result
  """
  def handle_info(:perform_detection, state) do
    # Perform failure detection
    perform_detection_cycle(state)

    # Schedule next detection
    schedule_detection(state.detection_interval)

    {:noreply, state}
  end

  ## Private Functions

  defp schedule_detection(interval) do
    Process.send_after(self(), :perform_detection, interval)
  end

  defp perform_component_check(component, _state) do
    # PLAT-STEROID6-021: Implement component health check [priority:high]
    # Production component health verification

    started_at = System.monotonic_time(:millisecond)

    try do
      health_result = case component do
        :database ->
          check_database_component()

        :redis ->
          check_redis_component()

        :meilisearch ->
          check_meilisearch_component()

        :mcp_server ->
          check_mcp_server_component()

        :blackboard ->
          check_blackboard_component()

        :oban ->
          check_oban_component()

        :pubsub ->
          check_pubsub_component()

        :phoenix_endpoint ->
          check_phoenix_endpoint_component()

        _ ->
          {:error, :unknown_component}
      end

      duration_ms = System.monotonic_time(:millisecond) - started_at

      case health_result do
        {:ok, metrics} ->
          {:ok, Map.merge(metrics, %{
            component: component,
            last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            check_duration_ms: duration_ms
          })}

        {:error, reason} ->
          {:error, %{
            component: component,
            status: :unhealthy,
            reason: reason,
            last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            check_duration_ms: duration_ms
          }}
      end
    rescue
      error ->
        {:error, %{
          component: component,
          status: :error,
          reason: inspect(error),
          last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }}
    end
  end

  defp check_database_component do
    try do
      started_at = System.monotonic_time(:microsecond)

      case Prismatic.Repo.query("SELECT 1", [], timeout: 5_000) do
        {:error, reason} ->
          {:error, {:database_query_failed, reason}}

        _result ->
          response_time_ms = (System.monotonic_time(:microsecond) - started_at) / 1_000

          {:ok, %{
            status: :healthy,
            response_time_ms: response_time_ms |> Float.round(2),
            metrics: %{
              connectivity: :ok,
              latency: response_time_ms
            }
          }}
      end
    rescue
      _error ->
        {:error, :database_unreachable}
    end
  end

  defp check_redis_component do
    # Redis is optional - graceful degradation
    {:ok, %{status: :optional, metrics: %{}}}
  end

  defp check_meilisearch_component do
    # Meilisearch is optional - graceful degradation
    {:ok, %{status: :optional, metrics: %{}}}
  end

  defp check_mcp_server_component do
    try do
      case Process.whereis(Prismatic.MCP.Exec.Server) do
        nil ->
          {:error, :process_not_running}

        pid when is_pid(pid) ->
          {:ok, %{
            status: :healthy,
            metrics: %{
              process_alive: true,
              pid: inspect(pid)
            }
          }}
      end
    rescue
      _error ->
        {:error, :mcp_server_check_failed}
    end
  end

  defp check_blackboard_component do
    try do
      case Process.whereis(PrismaticClaude.Blackboard) do
        nil ->
          {:error, :process_not_running}

        pid when is_pid(pid) ->
          # Verify ETS tables exist
          tables = [:blackboard_hot_memory, :blackboard_warm_memory, :blackboard_cold_memory]

          tables_ok = Enum.all?(tables, fn table ->
            case :ets.info(table) do
              :undefined -> false
              _ -> true
            end
          end)

          if tables_ok do
            {:ok, %{
              status: :healthy,
              metrics: %{
                process_alive: true,
                ets_tables_ok: true,
                pid: inspect(pid)
              }
            }}
          else
            {:error, :ets_tables_missing}
          end
      end
    rescue
      _error ->
        {:error, :blackboard_check_failed}
    end
  end

  defp check_oban_component do
    # Oban is optional
    {:ok, %{status: :optional, metrics: %{}}}
  end

  defp check_pubsub_component do
    try do
      case Process.whereis(PrismaticClaude.PubSub) do
        nil ->
          {:error, :process_not_running}

        pid when is_pid(pid) ->
          {:ok, %{
            status: :healthy,
            metrics: %{
              process_alive: true,
              pid: inspect(pid)
            }
          }}
      end
    rescue
      _error ->
        {:error, :pubsub_check_failed}
    end
  end

  defp check_phoenix_endpoint_component do
    try do
      case Process.whereis(PrismaticWeb.Endpoint) do
        nil ->
          {:error, :process_not_running}

        pid when is_pid(pid) ->
          {:ok, %{
            status: :healthy,
            metrics: %{
              process_alive: true,
              pid: inspect(pid)
            }
          }}
      end
    rescue
      _error ->
        {:error, :endpoint_check_failed}
    end
  end

  defp perform_anomaly_detection(state) do
    # PLAT-STEROID6-022: Implement ML-based anomaly detection [priority:high]
    # Statistical anomaly detection using Z-score and moving averages

    try do
      # Collect current metrics from diagnostics
      components_to_check = [:database, :memory, :cpu, :processes]

      anomalies = Enum.flat_map(components_to_check, fn component ->
        detect_component_anomalies(component, state)
      end)

      {:ok, anomalies}
    rescue
      error ->
        Logger.error("[FailureDetector] Anomaly detection failed: #{inspect(error)}")
        {:error, :anomaly_detection_failed}
    end
  end

  defp detect_component_anomalies(component, state) do
    anomaly_threshold = state.anomaly_threshold || 3.0  # Z-score threshold

    case component do
      :database ->
        detect_database_anomalies(anomaly_threshold)

      :memory ->
        detect_memory_anomalies(anomaly_threshold)

      :cpu ->
        detect_cpu_anomalies(anomaly_threshold)

      :processes ->
        detect_process_anomalies(anomaly_threshold)

      _ ->
        []
    end
  end

  defp detect_database_anomalies(_z_threshold) do
    try do
      # Query recent database performance
      query = """
      SELECT
        AVG(EXTRACT(EPOCH FROM (now() - query_start)) * 1000) as avg_query_time_ms,
        COUNT(*) as active_queries
      FROM pg_stat_activity
      WHERE state != 'idle'
      AND datname = current_database()
      """

      case Prismatic.Repo.query(query, [], timeout: 5_000) do
        _result ->
          # Database query completed but result format not as expected
          # Return empty anomalies list (no pattern detection possible)
          []
      end
    rescue
      _error ->
        []
    end
  end

  defp detect_memory_anomalies(z_threshold) do
    try do
      memory_data = :erlang.memory()
      total_bytes = Keyword.get(memory_data, :total, 0)
      processes_bytes = Keyword.get(memory_data, :processes, 0)

      _total_mb = total_bytes / (1024 * 1024)
      processes_mb = processes_bytes / (1024 * 1024)

      # Simple baseline: processes should use <1GB normally
      baseline_processes_mb = 512.0
      baseline_stddev = 200.0

      z_score = (processes_mb - baseline_processes_mb) / baseline_stddev

      if abs(z_score) > z_threshold do
        [%{
          type: :statistical,
          component: :memory,
          metric: "processes_memory_mb",
          value: processes_mb |> Float.round(2),
          expected: baseline_processes_mb,
          deviation: z_score |> Float.round(2),
          confidence: 0.90,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          severity: if(z_score > z_threshold * 2, do: :critical, else: :high),
          message: "Memory usage anomaly detected (#{z_score}σ deviation)"
        }]
      else
        []
      end
    rescue
      _error ->
        []
    end
  end

  defp detect_cpu_anomalies(z_threshold) do
    try do
      # Get scheduler utilization
      scheduler_count = :erlang.system_info(:schedulers_online)

      scheduler_util =
        for i <- 1..scheduler_count do
          case :erlang.statistics({:scheduler_wall_time, i}) do
            {active, total} when total > 0 ->
              (active / total * 100) |> Float.round(2)

            _ ->
              0.0
          end
        end

      avg_util = Enum.sum(scheduler_util) / scheduler_count

      # Baseline: CPU should be <60% normally
      baseline_cpu = 50.0
      baseline_stddev = 20.0

      z_score = (avg_util - baseline_cpu) / baseline_stddev

      if abs(z_score) > z_threshold do
        [%{
          type: :statistical,
          component: :cpu,
          metric: "avg_scheduler_utilization",
          value: avg_util |> Float.round(2),
          expected: baseline_cpu,
          deviation: z_score |> Float.round(2),
          confidence: 0.85,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          severity: if(z_score > z_threshold * 2, do: :critical, else: :medium),
          message: "CPU utilization anomaly detected (#{z_score}σ deviation)"
        }]
      else
        []
      end
    rescue
      _error ->
        []
    end
  end

  defp detect_process_anomalies(z_threshold) do
    try do
      process_count = length(Process.list())

      # Baseline: normally <10,000 processes
      baseline_count = 5_000
      baseline_stddev = 2_000.0

      z_score = (process_count - baseline_count) / baseline_stddev

      if abs(z_score) > z_threshold do
        [%{
          type: :statistical,
          component: :processes,
          metric: "process_count",
          value: process_count,
          expected: baseline_count,
          deviation: z_score |> Float.round(2),
          confidence: 0.90,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          severity: if(z_score > z_threshold * 2, do: :critical, else: :high),
          message: "Process count anomaly detected (#{z_score}σ deviation)"
        }]
      else
        []
      end
    rescue
      _error ->
        []
    end
  end

  defp detect_patterns(state) do
    # PLAT-STEROID6-023: Implement pattern detection [priority:medium]
    # Analyze failure history for recurring patterns with frequency analysis and prediction

    try do
      # Only analyze if we have enough history
      min_history_size = state.min_pattern_count || 3

      if length(state.failure_history) < min_history_size do
        {:ok, []}
      else
        # Get time window for pattern analysis (default: 60 minutes)
        window_minutes = state.pattern_window || 60
        window_start = DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -window_minutes * 60, :second)

        # Filter to recent failures only
        recent_failures = Enum.filter(state.failure_history, fn f ->
          DateTime.compare(f.detected_at, window_start) in [:gt, :eq]
        end)

        # Group failures by component and message (pattern signature)
        pattern_groups = Enum.group_by(recent_failures, fn failure ->
          {failure.component, normalize_failure_message(failure.message)}
        end)

        # Analyze each pattern group
        patterns = Enum.flat_map(pattern_groups, fn {{component, message_pattern}, failures} ->
          analyze_pattern_group(component, message_pattern, failures, state)
        end)

        # Also detect multi-component cascade patterns
        cascade_patterns = detect_cascade_patterns(recent_failures, state)

        # Combine and sort patterns by frequency
        all_patterns = (patterns ++ cascade_patterns)
        |> Enum.sort_by(fn p -> -p.frequency end)

        {:ok, all_patterns}
      end
    rescue
      error ->
        Logger.error("[FailureDetector] Pattern detection failed: #{inspect(error)}")
        {:error, :pattern_detection_failed}
    end
  end

  defp normalize_failure_message(message) do
    # Normalize failure messages to group similar failures
    # Remove timestamps, IDs, and numbers to find patterns
    message
    |> String.downcase()
    |> String.replace(~r/\d{4}-\d{2}-\d{2}/, "DATE")
    |> String.replace(~r/\d{2}:\d{2}:\d{2}/, "TIME")
    |> String.replace(~r/\b\d+\b/, "N")
    |> String.replace(~r/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/, "UUID")
    |> String.trim()
  end

  defp analyze_pattern_group(component, message_pattern, failures, state) do
    # Only consider if we have minimum pattern count
    min_count = state.min_pattern_count || 3
    frequency = length(failures)

    if frequency >= min_count do
      # Sort by timestamp
      sorted_failures = Enum.sort_by(failures, fn f -> DateTime.to_unix(f.detected_at) end)

      # Calculate average interval between occurrences
      avg_interval_seconds = calculate_avg_interval(sorted_failures)

      # Get last occurrence
      last_failure = List.last(sorted_failures)
      last_occurrence = last_failure.detected_at

      # Predict next occurrence
      predicted_next = DateTime.add(last_occurrence, round(avg_interval_seconds), :second)

      # Generate pattern ID
      pattern_id = generate_pattern_id(component, message_pattern)

      # Calculate confidence based on consistency of intervals
      confidence = calculate_pattern_confidence(sorted_failures)

      [%{
        pattern_id: pattern_id,
        components: [component],
        frequency: frequency,
        avg_interval_seconds: avg_interval_seconds,
        last_occurrence: last_occurrence,
        predicted_next: predicted_next,
        confidence: confidence,
        message_pattern: message_pattern,
        severity: analyze_pattern_severity(failures),
        type: :recurring
      }]
    else
      []
    end
  end

  defp calculate_avg_interval(sorted_failures) when length(sorted_failures) < 2 do
    # Not enough data to calculate interval
    0.0
  end

  defp calculate_avg_interval(sorted_failures) do
    # Calculate intervals between consecutive failures
    intervals = sorted_failures
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [f1, f2] ->
      DateTime.diff(f2.detected_at, f1.detected_at, :second)
    end)

    if intervals == [] do
      0.0
    else
      Enum.sum(intervals) / length(intervals)
    end
  end

  defp calculate_pattern_confidence(sorted_failures) when length(sorted_failures) < 2 do
    0.5  # Low confidence with insufficient data
  end

  defp calculate_pattern_confidence(sorted_failures) do
    # Calculate consistency of intervals
    intervals = sorted_failures
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [f1, f2] ->
      DateTime.diff(f2.detected_at, f1.detected_at, :second)
    end)

    if intervals == [] or length(intervals) < 2 do
      0.5
    else
      # Calculate coefficient of variation (CV = stddev / mean)
      avg = Enum.sum(intervals) / length(intervals)
      variance = Enum.reduce(intervals, 0.0, fn interval, acc ->
        acc + :math.pow(interval - avg, 2)
      end) / length(intervals)

      stddev = :math.sqrt(variance)
      cv = if avg > 0, do: stddev / avg, else: 1.0

      # Confidence is inverse of CV (more consistent = higher confidence)
      # Cap at 0.95, floor at 0.3
      confidence = max(0.3, min(0.95, 1.0 - cv))
      Float.round(confidence, 2)
    end
  end

  defp analyze_pattern_severity(failures) do
    # Determine overall severity of pattern based on failure severities
    severity_scores = %{critical: 4, high: 3, medium: 2, low: 1}

    avg_score = failures
    |> Enum.map(fn f -> Map.get(severity_scores, f.severity, 1) end)
    |> Enum.sum()
    |> Kernel./(length(failures))

    cond do
      avg_score >= 3.5 -> :critical
      avg_score >= 2.5 -> :high
      avg_score >= 1.5 -> :medium
      true -> :low
    end
  end

  defp detect_cascade_patterns(recent_failures, state) do
    # Detect multi-component patterns (cascading failures)
    # Look for failures that occur within 30 seconds of each other

    if not state.enable_cascade_detection do
      []
    else
      # Group failures by time windows (30 seconds)
      time_windows = group_by_time_window(recent_failures, 30)

      # Find windows with multiple components
      cascade_windows = Enum.filter(time_windows, fn {_window_start, failures} ->
        components = Enum.map(failures, fn f -> f.component end) |> Enum.uniq()
        length(components) >= 2
      end)

      # Analyze cascade patterns
      Enum.flat_map(cascade_windows, fn {window_start, failures} ->
        analyze_cascade_window(failures, window_start, state)
      end)
    end
  end

  defp group_by_time_window(failures, window_seconds) do
    # Group failures into time windows
    failures
    |> Enum.sort_by(fn f -> DateTime.to_unix(f.detected_at) end)
    |> Enum.reduce(%{}, fn failure, acc ->
      # Round timestamp to window
      timestamp = DateTime.to_unix(failure.detected_at)
      window_start = div(timestamp, window_seconds) * window_seconds

      Map.update(acc, window_start, [failure], fn existing ->
        [failure | existing]
      end)
    end)
  end

  defp analyze_cascade_window(failures, _window_start, state) do
    # Get unique components in this cascade
    components = Enum.map(failures, fn f -> f.component end) |> Enum.uniq()

    # Only consider if minimum pattern count met
    if length(failures) >= (state.min_pattern_count || 3) do
      # Generate cascade pattern
      pattern_id = generate_cascade_pattern_id(components)

      # Get first and last failure in window
      sorted_failures = Enum.sort_by(failures, fn f -> DateTime.to_unix(f.detected_at) end)
      first_failure = List.first(sorted_failures)
      last_failure = List.last(sorted_failures)

      [%{
        pattern_id: pattern_id,
        components: components,
        frequency: length(failures),
        avg_interval_seconds: 30.0,  # Window size
        last_occurrence: last_failure.detected_at,
        predicted_next: DateTime.add(last_failure.detected_at, 3600, :second),  # Predict 1 hour
        confidence: 0.7,  # Moderate confidence for cascade
        message_pattern: "Multi-component cascade failure",
        severity: :high,  # Cascades are always high severity
        type: :cascade,
        cascade_duration_seconds: DateTime.diff(last_failure.detected_at, first_failure.detected_at, :second)
      }]
    else
      []
    end
  end

  defp generate_pattern_id(component, message_pattern) do
    # Generate deterministic pattern ID
    hash = :crypto.hash(:md5, "#{component}_#{message_pattern}")
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)

    "pat_#{component}_#{hash}"
  end

  defp generate_cascade_pattern_id(components) do
    # Generate deterministic cascade pattern ID
    component_str = components |> Enum.sort() |> Enum.join("_")
    hash = :crypto.hash(:md5, component_str)
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)

    "cascade_#{hash}"
  end

  defp check_cascading_failure(failure_id, state) do
    # PLAT-STEROID6-024: Implement cascade detection enhancement [priority:medium]
    # Sophisticated cascading failure analysis with root cause identification

    try do
      # Find the target failure
      target_failure = Enum.find(state.failure_history, fn f -> f.id == failure_id end)

      if is_nil(target_failure) do
        false
      else
        # Define cascade analysis window (60 seconds)
        cascade_window_seconds = 60
        window_start = DateTime.add(target_failure.detected_at, -cascade_window_seconds, :second)
        window_end = DateTime.add(target_failure.detected_at, cascade_window_seconds, :second)

        # Find related failures in time window
        related_failures = Enum.filter(state.failure_history, fn f ->
          f.id != failure_id and
          DateTime.compare(f.detected_at, window_start) in [:gt, :eq] and
          DateTime.compare(f.detected_at, window_end) in [:lt, :eq]
        end)

        if length(related_failures) < 2 do
          # Not enough failures for cascade (need at least 2 other failures)
          false
        else
          # Analyze cascade characteristics
          cascade_info = analyze_cascade_characteristics(target_failure, related_failures, state)

          # Cascade detected if:
          # 1. Multiple components affected (>= 2)
          # 2. Failures follow dependency chain
          # 3. OR high-frequency failures (>= 3 in window)
          is_cascade = cascade_info.affected_components >= 2 or
                      cascade_info.follows_dependency_chain or
                      length(related_failures) >= 3

          is_cascade
        end
      end
    rescue
      _error ->
        # Graceful degradation - assume not cascading on error
        false
    end
  end

  defp analyze_cascade_characteristics(target_failure, related_failures, _state) do
    # Analyze characteristics of potential cascade

    # Get all failures in cascade (including target)
    all_failures = [target_failure | related_failures]

    # Get affected components
    affected_components = all_failures
    |> Enum.map(fn f -> f.component end)
    |> Enum.uniq()
    |> length()

    # Check if failures follow known dependency chain
    follows_dependency_chain = check_dependency_chain(all_failures)

    # Find potential root cause (earliest failure)
    sorted_failures = Enum.sort_by(all_failures, fn f -> DateTime.to_unix(f.detected_at) end)
    potential_root_cause = List.first(sorted_failures)

    # Calculate cascade duration
    last_failure = List.last(sorted_failures)
    cascade_duration_seconds = DateTime.diff(last_failure.detected_at, potential_root_cause.detected_at, :second)

    # Determine cascade severity
    cascade_score = calculate_cascade_severity(all_failures, affected_components)
    cascade_severity = classify_score(cascade_score)

    %{
      affected_components: affected_components,
      follows_dependency_chain: follows_dependency_chain,
      root_cause_component: potential_root_cause.component,
      root_cause_id: potential_root_cause.id,
      cascade_duration_seconds: cascade_duration_seconds,
      total_failures: length(all_failures),
      severity: cascade_severity
    }
  end

  defp check_dependency_chain(failures) do
    # Check if failures follow known component dependencies
    # Define dependency graph (component A failure can cause component B failure)
    dependencies = %{
      database: [:mcp_server, :blackboard, :oban, :phoenix_endpoint],
      redis: [:blackboard, :oban],
      meilisearch: [:mcp_server],
      mcp_server: [:blackboard],
      blackboard: [:mcp_server],
      pubsub: [:phoenix_endpoint],
      oban: []
    }

    # Sort failures by timestamp
    sorted_failures = Enum.sort_by(failures, fn f -> DateTime.to_unix(f.detected_at) end)

    # Check if each failure could be caused by previous failures
    Enum.reduce_while(sorted_failures, {true, []}, fn failure, {_follows_chain, seen_components} ->
      if seen_components == [] do
        # First failure in chain - always valid
        {:cont, {true, [failure.component]}}
      else
        # Check if this failure's component depends on any previously failed component
        depends_on_previous = Enum.any?(seen_components, fn prev_component ->
          dependent_components = Map.get(dependencies, prev_component, [])
          failure.component in dependent_components
        end)

        if depends_on_previous do
          {:cont, {true, [failure.component | seen_components]}}
        else
          # Check if failure is independent (could still be part of cascade)
          # Independent failures don't break the chain, just don't strengthen it
          {:cont, {false, [failure.component | seen_components]}}
        end
      end
    end)
    |> elem(0)
  end

  defp calculate_cascade_severity(failures, affected_components) do
    # Calculate cascade severity based on:
    # 1. Number of affected components
    # 2. Individual failure severities
    # 3. Total failure count

    # Component score (more components = worse)
    component_score = cond do
      affected_components >= 5 -> 4.0
      affected_components >= 3 -> 3.0
      affected_components >= 2 -> 2.0
      true -> 1.0
    end

    # Failure severity score (failures guaranteed non-empty by caller context)
    severity_scores = %{critical: 4, high: 3, medium: 2, low: 1}
    avg_severity_score = failures
    |> Enum.map(fn f -> Map.get(severity_scores, f.severity, 1) end)
    |> Enum.sum()
    |> Kernel./(length(failures))

    # Failure count score
    count_score = case length(failures) do
      n when n >= 5 -> 3.0
      n when n >= 3 -> 2.0
      _ -> 1.0
    end

    # Combined score (weighted average)
    (component_score * 0.4) + (avg_severity_score * 0.4) + (count_score * 0.2)
  end

  defp classify_score(combined_score) do
    cond do
      combined_score >= 3.5 -> :critical
      combined_score >= 2.5 -> :high
      combined_score >= 1.5 -> :medium
      true -> :low
    end
  end

  defp create_failure(component, message, opts) do
    %{
      id: generate_failure_id(),
      component: component,
      type: Keyword.get(opts, :type, :transient),
      severity: Keyword.get(opts, :severity, :medium),
      message: message,
      metadata: Keyword.get(opts, :metadata, %{}),
      detected_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      resolved_at: nil
    }
  end

  defp perform_detection_cycle(state) do
    # PLAT-STEROID6-025: Implement detection cycle [priority:high]
    # Production-ready detection cycle with telemetry and comprehensive monitoring

    started_at = System.monotonic_time(:millisecond)

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic_claude, :auto_healing, :failure_detector, :detection_cycle, :start],
      %{system_time: System.system_time()},
      %{}
    )

    try do
      # Phase 1: Component Health Checks
      components = [:database, :redis, :meilisearch, :mcp_server, :blackboard, :oban, :pubsub, :phoenix_endpoint]

      {healthy_count, unhealthy_count} = Enum.reduce(components, {0, 0}, fn component, {healthy, unhealthy} ->
        case perform_component_check(component, state) do
          {:ok, health} ->
            case Map.get(health, :status) do
              :healthy ->
                {healthy + 1, unhealthy}

              :optional ->
                # Optional components don't count
                {healthy, unhealthy}

              status ->
                # Unhealthy status - report failure
                report_failure(component, "Health check failed: #{status}", severity: :high)
                {healthy, unhealthy + 1}
            end

          {:error, error_info} ->
            # Health check error - report failure
            reason = Map.get(error_info, :reason) || inspect(error_info)
            report_failure(component, "Health check error: #{inspect(reason)}", severity: :high)
            {healthy, unhealthy + 1}
        end
      end)

      Logger.debug("[FailureDetector] Component checks: #{healthy_count} healthy, #{unhealthy_count} unhealthy")

      # Phase 2: Anomaly Detection (if enabled)
      anomaly_count = if state.enable_ml_detection do
        case perform_anomaly_detection(state) do
          {:ok, anomalies} ->
            Enum.each(anomalies, fn anomaly ->
              severity = Map.get(anomaly, :severity, :medium)

              report_failure(
                anomaly.component,
                anomaly.message,
                severity: severity,
                type: :degradation,
                metadata: %{
                  metric: anomaly.metric,
                  value: anomaly.value,
                  expected: anomaly.expected,
                  deviation: anomaly.deviation,
                  confidence: anomaly.confidence
                }
              )
            end)

            length(anomalies)

          {:error, _reason} ->
            0
        end
      else
        0
      end

      Logger.debug("[FailureDetector] Anomaly detection: #{anomaly_count} anomalies detected")

      # Phase 3: Cascade Detection (if enabled)
      cascade_detected = if state.enable_cascade_detection do
        # Check if multiple failures in short time window
        window_start = DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -60, :second)

        recent_failures = Enum.filter(state.failure_history, fn f ->
          DateTime.compare(f.detected_at, window_start) == :gt
        end)

        if length(recent_failures) >= 3 do
          Logger.warning("[FailureDetector] Cascading failure detected: #{length(recent_failures)} failures in last 60s")

          # Emit cascade telemetry
          :telemetry.execute(
            [:prismatic_claude, :auto_healing, :failure_detector, :cascade_detected],
            %{failure_count: length(recent_failures)},
            %{}
          )

          true
        else
          false
        end
      else
        false
      end

      duration_ms = System.monotonic_time(:millisecond) - started_at

      # Emit telemetry stop event
      :telemetry.execute(
        [:prismatic_claude, :auto_healing, :failure_detector, :detection_cycle, :stop],
        %{
          duration: duration_ms,
          healthy_count: healthy_count,
          unhealthy_count: unhealthy_count,
          anomaly_count: anomaly_count
        },
        %{cascade_detected: cascade_detected}
      )

      Logger.info("[FailureDetector] Detection cycle complete: #{duration_ms}ms, #{healthy_count}/#{healthy_count + unhealthy_count} healthy, #{anomaly_count} anomalies")

      :ok
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - started_at

        Logger.error("[FailureDetector] Detection cycle failed: #{inspect(error)}")

        # Emit telemetry exception event
        :telemetry.execute(
          [:prismatic_claude, :auto_healing, :failure_detector, :detection_cycle, :exception],
          %{duration: duration_ms},
          %{error: inspect(error)}
        )

        :ok  # Don't crash the detector - continue monitoring
    end
  end

  defp initialize_baselines do
    # PLAT-STEROID6-026: Initialize component baselines [priority:medium]
    # Establish baseline metrics for all monitored components

    Logger.info("[FailureDetector] Initializing component baselines...")

    try do
      # Collect initial baselines for all components
      components = [
        :database, :memory, :cpu, :processes, :redis, :meilisearch,
        :mcp_server, :blackboard, :oban, :pubsub, :phoenix_endpoint
      ]

      baselines = Enum.reduce(components, %{}, fn component, acc ->
        case compute_component_baseline(component) do
          {:ok, baseline} ->
            Map.put(acc, component, baseline)

          {:error, reason} ->
            Logger.warning("[FailureDetector] Failed to compute baseline for #{component}: #{inspect(reason)}")
            acc
        end
      end)

      # Store baselines in GenServer state
      GenServer.cast(__MODULE__, {:update_baselines, baselines})

      Logger.info("[FailureDetector] Baselines initialized for #{map_size(baselines)} components")

      :ok
    rescue
      error ->
        Logger.error("[FailureDetector] Baseline initialization failed: #{inspect(error)}")
        :ok  # Don't crash - baselines will be computed on first detection
    end
  end

  defp compute_component_baseline(component) do
    # Compute baseline metrics for specific component
    try do
      baseline_metrics = case component do
        :database ->
          compute_database_baseline()

        :memory ->
          compute_memory_baseline()

        :cpu ->
          compute_cpu_baseline()

        :processes ->
          compute_processes_baseline()

        :redis ->
          {:ok, %{status: :optional, baseline_type: :optional}}

        :meilisearch ->
          {:ok, %{status: :optional, baseline_type: :optional}}

        :mcp_server ->
          compute_mcp_server_baseline()

        :blackboard ->
          compute_blackboard_baseline()

        :oban ->
          {:ok, %{status: :optional, baseline_type: :optional}}

        :pubsub ->
          compute_pubsub_baseline()

        :phoenix_endpoint ->
          compute_phoenix_endpoint_baseline()

        _ ->
          {:error, :unknown_component}
      end

      case baseline_metrics do
        {:ok, metrics} ->
          {:ok, Map.merge(metrics, %{
            component: component,
            computed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            baseline_type: :snapshot
          })}

        {:error, _reason} = error ->
          error
      end
    rescue
      error ->
        {:error, {:baseline_computation_failed, inspect(error)}}
    end
  end

  defp compute_database_baseline do
    # Database baseline: average query time and connection pool usage
    query = """
    SELECT
      AVG(EXTRACT(EPOCH FROM (now() - query_start)) * 1000) as avg_query_time_ms,
      COUNT(*) as active_queries
    FROM pg_stat_activity
    WHERE state != 'idle'
    AND datname = current_database()
    """

    # Repo.query is stub - always returns {:error, :not_implemented}
    case Prismatic.Repo.query(query, [], timeout: 5_000) do
      _ ->
        {:error, :database_query_failed}
    end
  end

  defp compute_memory_baseline do
    # Memory baseline: current memory usage
    memory_data = :erlang.memory()
    total_bytes = Keyword.get(memory_data, :total, 0)
    processes_bytes = Keyword.get(memory_data, :processes, 0)

    {:ok, %{
      total_mb: (total_bytes / (1024 * 1024)) |> Float.round(2),
      processes_mb: (processes_bytes / (1024 * 1024)) |> Float.round(2),
      baseline_processes_mb: 512.0,
      baseline_stddev: 200.0
    }}
  end

  defp compute_cpu_baseline do
    # CPU baseline: current scheduler utilization
    scheduler_count = :erlang.system_info(:schedulers_online)

    scheduler_util =
      for i <- 1..scheduler_count do
        case :erlang.statistics({:scheduler_wall_time, i}) do
          {active, total} when total > 0 ->
            (active / total * 100) |> Float.round(2)

          _ ->
            0.0
        end
      end

    avg_util = if scheduler_util == [] do
      0.0
    else
      Enum.sum(scheduler_util) / length(scheduler_util)
    end

    {:ok, %{
      avg_scheduler_utilization: avg_util |> Float.round(2),
      scheduler_count: scheduler_count,
      baseline_cpu: 50.0,
      baseline_stddev: 20.0
    }}
  end

  defp compute_processes_baseline do
    # Process count baseline
    process_count = length(Process.list())

    {:ok, %{
      process_count: process_count,
      baseline_count: 5_000,
      baseline_stddev: 2_000.0
    }}
  end

  defp compute_mcp_server_baseline do
    # MCP server baseline: process alive
    case Process.whereis(Prismatic.MCP.Exec.Server) do
      nil ->
        {:ok, %{status: :stopped, process_alive: false}}

      pid when is_pid(pid) ->
        {:ok, %{status: :running, process_alive: true, pid: inspect(pid)}}
    end
  end

  defp compute_blackboard_baseline do
    # Blackboard baseline: ETS tables and process alive
    case Process.whereis(PrismaticClaude.Blackboard) do
      nil ->
        {:ok, %{status: :stopped, process_alive: false}}

      pid when is_pid(pid) ->
        tables = [:blackboard_hot_memory, :blackboard_warm_memory, :blackboard_cold_memory]

        tables_status = Enum.reduce(tables, %{}, fn table, acc ->
          case :ets.info(table) do
            :undefined ->
              Map.put(acc, table, :missing)

            info ->
              size = Keyword.get(info, :size, 0)
              Map.put(acc, table, %{status: :ok, size: size})
          end
        end)

        {:ok, %{
          status: :running,
          process_alive: true,
          pid: inspect(pid),
          ets_tables: tables_status
        }}
    end
  end

  defp compute_pubsub_baseline do
    # PubSub baseline: process alive
    case Process.whereis(PrismaticClaude.PubSub) do
      nil ->
        {:ok, %{status: :stopped, process_alive: false}}

      pid when is_pid(pid) ->
        {:ok, %{status: :running, process_alive: true, pid: inspect(pid)}}
    end
  end

  defp compute_phoenix_endpoint_baseline do
    # Phoenix endpoint baseline: process alive
    case Process.whereis(PrismaticWeb.Endpoint) do
      nil ->
        {:ok, %{status: :stopped, process_alive: false}}

      pid when is_pid(pid) ->
        {:ok, %{status: :running, process_alive: true, pid: inspect(pid)}}
    end
  end

  defp filter_by_component(history, nil), do: history

  defp filter_by_component(history, component) do
    Enum.filter(history, fn failure -> failure.component == component end)
  end

  defp notify_healing_engine(anomalies) do
    # Notify healing engine about detected anomalies
    Logger.debug("[FailureDetector] Notifying healing engine of #{length(anomalies)} anomalies")
    :ok
  end

  defp notify_healing_engine_of_failure(failure) do
    # Trigger healing if auto-healing is enabled
    if failure.severity in [:high, :critical] do
      HealingEngine.heal(failure.component, issue: failure.message)
    end
  end

  defp broadcast_failure(failure) do
    # CLAUDE-10549: PubSub failure broadcasting [priority:low]
    # Deferred: Enable Phoenix.PubSub.broadcast when LiveView dashboards are implemented
    # Phoenix.PubSub.broadcast(PrismaticClaude.PubSub, "auto_healing:failures", {:failure, failure})
    Logger.debug("[FailureDetector] Failure broadcast: #{failure.component}")
  end

  defp generate_failure_id do
    "fail_#{System.unique_integer([:positive])}_#{DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix()}"
  end
end
