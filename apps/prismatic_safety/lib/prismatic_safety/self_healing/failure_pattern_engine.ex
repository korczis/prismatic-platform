defmodule Prismatic.Safety.SelfHealing.FailurePatternEngine do
  @moduledoc """
  Failure Pattern Engine - ML-Based Failure Detection and Prediction

  ARCHER SUPREME Self-Healing Infrastructure: Detects failure patterns using
  machine learning techniques and predicts failures before they manifest.

  ## Purpose

  Provides intelligent failure detection by:
  1. **Pattern Recognition** - Identify recurring failure signatures
  2. **Anomaly Detection** - Detect deviations from normal behavior
  3. **Predictive Analysis** - Forecast failures before they occur
  4. **Root Cause Analysis** - Determine underlying failure causes
  5. **Pattern Learning** - Continuously improve detection accuracy

  ## Architecture

  ```
  +-----------------------------------------------------------+
  |              FAILURE PATTERN ENGINE                        |
  +-----------------------------------------------------------+
  |  Signal Collectors --> Pattern Recognizer --> Predictor   |
  |                              |                            |
  |  Anomaly Detector <--> ML Model <--> Pattern Memory       |
  |                              |                            |
  |  Root Cause Analyzer --> Alert Generator --> Coordinator  |
  +-----------------------------------------------------------+
  ```

  ## Failure Categories

  | Category | Description | Detection Method |
  |----------|-------------|-----------------|
  | Process Crash | GenServer/process termination | Supervisor callbacks |
  | Memory Pressure | High memory consumption | VM metrics |
  | Timeout | Request/operation timeouts | Telemetry events |
  | Connection | Network/database failures | Health checks |
  | Cascade | Multi-component failures | Correlation analysis |
  | Degradation | Performance decline | Statistical analysis |

  ## Pattern Types

  - **Temporal Patterns** - Time-based failure correlations
  - **Causal Patterns** - Cause-effect relationships
  - **Contextual Patterns** - Environment-dependent failures
  - **Systemic Patterns** - Platform-wide failure modes

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Detect failures without compromise.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use GenServer
  require Logger

  # ETS tables for pattern storage
  @failure_history_table :self_healing_failure_history
  @pattern_library_table :self_healing_pattern_library
  @prediction_cache_table :self_healing_prediction_cache

  # Configuration
  @max_history_entries 10_000
  @pattern_match_threshold 0.75
  @prediction_confidence_threshold 0.70
  @anomaly_z_score_threshold 2.5
  @cleanup_interval :timer.hours(1)
  @pattern_update_interval :timer.minutes(5)

  # Failure severity levels - used for severity validation in severity_weight/1
  @valid_severity_levels [:info, :warning, :error, :critical, :fatal]

  # Type definitions
  @type failure_event :: %{
          id: String.t(),
          timestamp: DateTime.t(),
          category: atom(),
          severity: atom(),
          component: atom() | String.t(),
          error_type: atom() | String.t(),
          message: String.t(),
          metadata: map(),
          stack_trace: list() | nil,
          context: map()
        }

  @type failure_pattern :: %{
          id: String.t(),
          name: String.t(),
          category: atom(),
          signature: map(),
          frequency: non_neg_integer(),
          last_seen: DateTime.t(),
          recovery_strategy: atom() | nil,
          confidence: float(),
          causes: [String.t()],
          effects: [String.t()]
        }

  @type prediction :: %{
          pattern_id: String.t(),
          probability: float(),
          estimated_time: DateTime.t() | nil,
          confidence: float(),
          recommended_action: atom(),
          prevention_possible: boolean()
        }

  @type detection_result :: %{
          matched_patterns: [failure_pattern()],
          anomalies: [map()],
          predictions: [prediction()],
          root_cause: map() | nil,
          severity_assessment: atom(),
          recommended_actions: [atom()]
        }

  defstruct [
    :started_at,
    :event_count,
    :pattern_count,
    :prediction_count,
    :last_analysis,
    :anomaly_baseline,
    :statistical_model,
    :config
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t(),
          event_count: non_neg_integer(),
          pattern_count: non_neg_integer(),
          prediction_count: non_neg_integer(),
          last_analysis: DateTime.t() | nil,
          anomaly_baseline: map(),
          statistical_model: map(),
          config: map()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Failure Pattern Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a failure event for pattern analysis.

  ## Parameters

  - `event` - Failure event map with required fields
  - `opts` - Optional processing options

  ## Returns

  - `{:ok, event_id}` - Event recorded successfully
  - `{:error, reason}` - Recording failed
  """
  @spec record_failure(failure_event(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def record_failure(event, opts \\ []) do
    GenServer.call(__MODULE__, {:record_failure, event, opts}, 15_000)
  end

  @doc """
  Analyze a failure event for pattern matching and predictions.

  ## Parameters

  - `event` - Failure event to analyze
  - `opts` - Analysis options

  ## Returns

  Detection result with matched patterns, predictions, and recommendations.
  """
  @spec analyze_failure(failure_event(), keyword()) ::
          {:ok, detection_result()} | {:error, term()}
  def analyze_failure(event, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_failure, event, opts}, 30_000)
  end

  @doc """
  Get predictions for potential failures based on current system state.

  ## Parameters

  - `component` - Optional component to focus predictions on
  - `opts` - Prediction options

  ## Returns

  List of predicted failures with probabilities and recommendations.
  """
  @spec get_predictions(atom() | nil, keyword()) :: {:ok, [prediction()]} | {:error, term()}
  def get_predictions(component \\ nil, opts \\ []) do
    GenServer.call(__MODULE__, {:get_predictions, component, opts}, 15_000)
  end

  @doc """
  Detect anomalies in recent failure patterns.

  Returns any deviations from normal failure patterns that may indicate
  emerging issues.
  """
  @spec detect_anomalies() :: {:ok, [map()]} | {:error, term()}
  def detect_anomalies do
    GenServer.call(__MODULE__, :detect_anomalies, 15_000)
  end

  @doc """
  Get the failure pattern library.

  Returns all known failure patterns with their statistics.
  """
  @spec get_pattern_library() :: {:ok, [failure_pattern()]} | {:error, term()}
  def get_pattern_library do
    GenServer.call(__MODULE__, :get_pattern_library, 15_000)
  end

  @doc """
  Get recent failure history.

  ## Parameters

  - `limit` - Maximum number of events to return (default: 100)
  - `opts` - Filter options
  """
  @spec get_failure_history(non_neg_integer(), keyword()) ::
          {:ok, [failure_event()]} | {:error, term()}
  def get_failure_history(limit \\ 100, opts \\ []) do
    GenServer.call(__MODULE__, {:get_failure_history, limit, opts}, 15_000)
  end

  @doc """
  Get current engine status and statistics.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Register a known failure pattern for detection.

  ## Parameters

  - `pattern` - Pattern definition
  """
  @spec register_pattern(failure_pattern()) :: {:ok, String.t()} | {:error, term()}
  def register_pattern(pattern) do
    GenServer.call(__MODULE__, {:register_pattern, pattern}, 15_000)
  end

  @doc """
  Update pattern with recovery outcome for ML learning.

  ## Parameters

  - `pattern_id` - Pattern that was matched
  - `recovery_result` - Outcome of recovery attempt
  """
  @spec report_recovery_outcome(String.t(), map()) :: :ok | {:error, term()}
  def report_recovery_outcome(pattern_id, recovery_result) do
    GenServer.cast(__MODULE__, {:report_recovery_outcome, pattern_id, recovery_result})
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[FailurePatternEngine] Initializing ML-based failure detection...")

    # Create ETS tables
    create_ets_tables()

    # Load persisted patterns if available
    load_persisted_patterns()

    # Initialize baseline statistics
    baseline = initialize_anomaly_baseline()

    # Initialize statistical model for predictions
    model = initialize_statistical_model()

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      event_count: 0,
      pattern_count: count_patterns(),
      prediction_count: 0,
      last_analysis: nil,
      anomaly_baseline: baseline,
      statistical_model: model,
      config: %{
        history_limit: Keyword.get(opts, :history_limit, @max_history_entries),
        pattern_threshold: Keyword.get(opts, :pattern_threshold, @pattern_match_threshold),
        prediction_threshold:
          Keyword.get(opts, :prediction_threshold, @prediction_confidence_threshold),
        anomaly_threshold: Keyword.get(opts, :anomaly_threshold, @anomaly_z_score_threshold)
      }
    }

    # Schedule periodic tasks
    schedule_cleanup()
    schedule_pattern_update()

    # Register built-in patterns
    register_builtin_patterns()

    Logger.info("[FailurePatternEngine] Initialized with #{state.pattern_count} known patterns")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:record_failure, event, _opts}, _from, state) do
    event_id = generate_event_id()
    timestamped_event = Map.put(event, :id, event_id)

    # Store in history
    :ets.insert(@failure_history_table, {event_id, timestamped_event, DateTime.utc_now()})

    # Update pattern statistics
    update_pattern_statistics(timestamped_event)

    # Emit telemetry
    emit_failure_telemetry(timestamped_event)

    new_state = %{state | event_count: state.event_count + 1}

    {:reply, {:ok, event_id}, new_state}
  end

  @impl GenServer
  def handle_call({:analyze_failure, event, opts}, _from, state) do
    result = perform_failure_analysis(event, state, opts)
    new_state = %{state | last_analysis: DateTime.utc_now()}

    {:reply, {:ok, result}, new_state}
  end

  @impl GenServer
  def handle_call({:get_predictions, component, opts}, _from, state) do
    predictions = generate_predictions(component, state, opts)
    new_state = %{state | prediction_count: state.prediction_count + length(predictions)}

    {:reply, {:ok, predictions}, new_state}
  end

  @impl GenServer
  def handle_call(:detect_anomalies, _from, state) do
    anomalies = detect_anomalies_internal(state)
    {:reply, {:ok, anomalies}, state}
  end

  @impl GenServer
  def handle_call(:get_pattern_library, _from, state) do
    patterns =
      :ets.tab2list(@pattern_library_table)
      |> Enum.map(fn {_id, pattern} -> pattern end)
      |> Enum.sort_by(& &1.frequency, :desc)

    {:reply, {:ok, patterns}, state}
  end

  @impl GenServer
  def handle_call({:get_failure_history, limit, opts}, _from, state) do
    history = get_filtered_history(limit, opts)
    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      event_count: state.event_count,
      pattern_count: count_patterns(),
      prediction_count: state.prediction_count,
      last_analysis: state.last_analysis,
      history_size: :ets.info(@failure_history_table, :size),
      cache_size: :ets.info(@prediction_cache_table, :size),
      anomaly_baseline_set: map_size(state.anomaly_baseline) > 0,
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:register_pattern, pattern}, _from, state) do
    pattern_id = Map.get(pattern, :id, generate_pattern_id())
    full_pattern = Map.put(pattern, :id, pattern_id)

    :ets.insert(@pattern_library_table, {pattern_id, full_pattern})

    new_state = %{state | pattern_count: state.pattern_count + 1}
    {:reply, {:ok, pattern_id}, new_state}
  end

  @impl GenServer
  def handle_cast({:report_recovery_outcome, pattern_id, result}, state) do
    update_pattern_with_recovery(pattern_id, result)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    perform_cleanup(state)
    schedule_cleanup()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:update_patterns, state) do
    new_baseline = update_anomaly_baseline(state)
    new_model = update_statistical_model(state)

    new_state = %{
      state
      | anomaly_baseline: new_baseline,
        statistical_model: new_model
    }

    schedule_pattern_update()
    {:noreply, new_state}
  end

  # ==========================================================================
  # Private Implementation
  # ==========================================================================

  defp create_ets_tables do
    for table <- [@failure_history_table, @pattern_library_table, @prediction_cache_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _ref ->
          :ets.delete_all_objects(table)
      end
    end
  end

  defp load_persisted_patterns do
    # In production, this would load from disk/database
    # For now, patterns are rebuilt on startup
    :ok
  end

  defp initialize_anomaly_baseline do
    # Initialize with reasonable defaults for anomaly detection
    %{
      failure_rate_per_minute: %{mean: 0.0, std_dev: 1.0, samples: 0},
      error_severity_distribution: %{},
      component_failure_rates: %{},
      time_between_failures: %{mean: 3600.0, std_dev: 1800.0, samples: 0}
    }
  end

  defp initialize_statistical_model do
    # Simple statistical model for failure prediction
    %{
      transition_matrix: %{},
      state_durations: %{},
      failure_correlations: %{},
      temporal_patterns: %{}
    }
  end

  defp count_patterns do
    case :ets.whereis(@pattern_library_table) do
      :undefined -> 0
      _ref -> :ets.info(@pattern_library_table, :size)
    end
  end

  defp register_builtin_patterns do
    builtin_patterns = [
      %{
        id: "pattern_genserver_crash",
        name: "GenServer Crash Pattern",
        category: :process_crash,
        signature: %{
          error_type: [:exit, :throw, :error],
          component_pattern: ~r/GenServer|Server/
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :restart_process,
        confidence: 0.9,
        causes: ["Unhandled exception", "Message timeout", "State corruption"],
        effects: ["Service interruption", "Request failure", "State loss"]
      },
      %{
        id: "pattern_memory_pressure",
        name: "Memory Pressure Pattern",
        category: :memory_pressure,
        signature: %{
          error_type: [:system_limit, :killed],
          metadata_pattern: %{memory: :high}
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :gc_and_reduce_load,
        confidence: 0.85,
        causes: ["Memory leak", "Large data processing", "Excessive caching"],
        effects: ["OOM kills", "Slow response", "System instability"]
      },
      %{
        id: "pattern_timeout",
        name: "Operation Timeout Pattern",
        category: :timeout,
        signature: %{
          error_type: [:timeout, :exit],
          message_pattern: ~r/timeout|timed out/i
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :retry_with_backoff,
        confidence: 0.88,
        causes: ["Slow dependency", "Network latency", "Resource contention"],
        effects: ["Request failure", "Degraded performance", "User impact"]
      },
      %{
        id: "pattern_connection_failure",
        name: "Connection Failure Pattern",
        category: :connection,
        signature: %{
          error_type: [:econnrefused, :enotconn, :closed],
          component_pattern: ~r/Repo|Connection|Pool/
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :reconnect_with_circuit_breaker,
        confidence: 0.92,
        causes: ["Service down", "Network partition", "Connection exhaustion"],
        effects: ["Database unavailable", "External service failure", "Data inconsistency"]
      },
      %{
        id: "pattern_cascade_failure",
        name: "Cascade Failure Pattern",
        category: :cascade,
        signature: %{
          multi_component: true,
          temporal_correlation: 60
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :isolate_and_recover,
        confidence: 0.75,
        causes: ["Dependency failure propagation", "Resource exhaustion", "Deadlock"],
        effects: ["System-wide outage", "Data corruption", "Recovery complexity"]
      },
      %{
        id: "pattern_degradation",
        name: "Performance Degradation Pattern",
        category: :degradation,
        signature: %{
          performance_decline: true,
          threshold_breach: true
        },
        frequency: 0,
        last_seen: nil,
        recovery_strategy: :scale_or_shed_load,
        confidence: 0.80,
        causes: ["Increased load", "Resource contention", "Inefficient code"],
        effects: ["Slow response", "User dissatisfaction", "SLA breach"]
      }
    ]

    for pattern <- builtin_patterns do
      :ets.insert(@pattern_library_table, {pattern.id, pattern})
    end
  end

  defp generate_event_id do
    "evt_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_pattern_id do
    "pat_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp update_pattern_statistics(event) do
    # Find matching patterns and update their statistics
    patterns = :ets.tab2list(@pattern_library_table)

    for {id, pattern} <- patterns do
      if pattern_matches?(pattern, event) do
        updated_pattern = %{
          pattern
          | frequency: pattern.frequency + 1,
            last_seen: DateTime.utc_now()
        }

        :ets.insert(@pattern_library_table, {id, updated_pattern})
      end
    end
  end

  defp pattern_matches?(pattern, event) do
    signature = pattern.signature

    # Check error type match
    error_type_match =
      if sig_types = Map.get(signature, :error_type) do
        event_type = Map.get(event, :error_type)
        event_type in sig_types or to_string(event_type) in Enum.map(sig_types, &to_string/1)
      else
        true
      end

    # Check component pattern match
    component_match =
      if regex = Map.get(signature, :component_pattern) do
        component_str = to_string(Map.get(event, :component, ""))
        Regex.match?(regex, component_str)
      else
        true
      end

    # Check message pattern match
    message_match =
      if regex = Map.get(signature, :message_pattern) do
        message_str = to_string(Map.get(event, :message, ""))
        Regex.match?(regex, message_str)
      else
        true
      end

    error_type_match and component_match and message_match
  end

  defp emit_failure_telemetry(event) do
    :telemetry.execute(
      [:prismatic, :self_healing, :failure, :recorded],
      %{count: 1, severity_weight: severity_weight(Map.get(event, :severity))},
      %{
        category: Map.get(event, :category),
        component: Map.get(event, :component),
        severity: Map.get(event, :severity)
      }
    )
  end

  defp severity_weight(severity) when severity in @valid_severity_levels do
    case severity do
      :info -> 1
      :warning -> 2
      :error -> 3
      :critical -> 4
      :fatal -> 5
    end
  end

  defp severity_weight(_severity), do: 2

  defp perform_failure_analysis(event, state, _opts) do
    # Find matching patterns
    matched_patterns = find_matching_patterns(event)

    # Detect anomalies in the context of this failure
    anomalies = detect_contextual_anomalies(event, state)

    # Generate predictions based on the failure
    predictions = predict_related_failures(event, state)

    # Perform root cause analysis
    root_cause = analyze_root_cause(event, matched_patterns, state)

    # Assess overall severity
    severity_assessment = assess_severity(event, matched_patterns, anomalies)

    # Generate recommended actions
    recommended_actions = generate_recommendations(matched_patterns, severity_assessment)

    %{
      matched_patterns: matched_patterns,
      anomalies: anomalies,
      predictions: predictions,
      root_cause: root_cause,
      severity_assessment: severity_assessment,
      recommended_actions: recommended_actions
    }
  end

  defp find_matching_patterns(event) do
    patterns = :ets.tab2list(@pattern_library_table)

    patterns
    |> Enum.filter(fn {_id, pattern} -> pattern_matches?(pattern, event) end)
    |> Enum.map(fn {_id, pattern} -> pattern end)
    |> Enum.filter(fn pattern -> pattern.confidence >= @pattern_match_threshold end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  defp detect_contextual_anomalies(event, state) do
    baseline = state.anomaly_baseline

    anomalies = []

    # Check if failure rate is anomalous
    current_rate = calculate_current_failure_rate()
    rate_baseline = baseline.failure_rate_per_minute

    anomalies =
      if rate_baseline.samples > 10 do
        z_score = calculate_z_score(current_rate, rate_baseline.mean, rate_baseline.std_dev)

        if abs(z_score) > @anomaly_z_score_threshold do
          [
            %{
              type: :failure_rate_anomaly,
              z_score: z_score,
              current_value: current_rate,
              expected_value: rate_baseline.mean,
              severity: if(z_score > 3.0, do: :high, else: :medium)
            }
            | anomalies
          ]
        else
          anomalies
        end
      else
        anomalies
      end

    # Check if this component has unusual failure frequency
    component = Map.get(event, :component)

    component_rate =
      Map.get(baseline.component_failure_rates, component, %{mean: 0, std_dev: 1, samples: 0})

    if component_rate.samples > 5 do
      recent_component_failures = count_recent_component_failures(component, 300)

      z_score =
        calculate_z_score(recent_component_failures, component_rate.mean, component_rate.std_dev)

      if abs(z_score) > @anomaly_z_score_threshold do
        [
          %{
            type: :component_anomaly,
            component: component,
            z_score: z_score,
            current_failures: recent_component_failures,
            expected: component_rate.mean,
            severity: :medium
          }
          | anomalies
        ]
      else
        anomalies
      end
    else
      anomalies
    end
  end

  defp predict_related_failures(event, state) do
    model = state.statistical_model
    predictions = []

    # Check transition matrix for likely next failures
    current_category = Map.get(event, :category)
    transitions = Map.get(model.transition_matrix, current_category, %{})

    predictions =
      Enum.reduce(transitions, predictions, fn {next_category, probability}, acc ->
        if probability > @prediction_confidence_threshold do
          [
            %{
              pattern_id: "predicted_#{next_category}",
              probability: probability,
              estimated_time: estimate_failure_time(current_category, next_category, model),
              confidence: min(probability + 0.1, 1.0),
              recommended_action: get_prevention_action(next_category),
              prevention_possible: probability < 0.9
            }
            | acc
          ]
        else
          acc
        end
      end)

    # Check for cascade patterns
    if has_cascade_risk?(event, state) do
      [
        %{
          pattern_id: "pattern_cascade_failure",
          probability: calculate_cascade_probability(event, state),
          estimated_time: DateTime.add(DateTime.utc_now(), 60, :second),
          confidence: 0.75,
          recommended_action: :activate_circuit_breakers,
          prevention_possible: true
        }
        | predictions
      ]
    else
      predictions
    end
  end

  defp analyze_root_cause(event, matched_patterns, _state) do
    # Simple root cause analysis based on matched patterns and event data
    primary_pattern = List.first(matched_patterns)

    if primary_pattern do
      %{
        likely_cause: List.first(primary_pattern.causes) || "Unknown",
        all_possible_causes: primary_pattern.causes,
        confidence: primary_pattern.confidence,
        evidence: [
          %{type: :pattern_match, value: primary_pattern.name},
          %{type: :error_type, value: Map.get(event, :error_type)},
          %{type: :component, value: Map.get(event, :component)}
        ],
        suggested_investigation: generate_investigation_steps(primary_pattern)
      }
    else
      %{
        likely_cause: "Unknown - no matching patterns",
        all_possible_causes: [],
        confidence: 0.0,
        evidence: [],
        suggested_investigation: ["Review logs", "Check system metrics", "Analyze stack trace"]
      }
    end
  end

  defp assess_severity(event, matched_patterns, anomalies) do
    base_severity = Map.get(event, :severity, :warning)

    # Escalate if multiple patterns match
    escalated =
      if length(matched_patterns) > 2 do
        escalate_severity(base_severity)
      else
        base_severity
      end

    # Escalate if anomalies are severe
    final_severity =
      if Enum.any?(anomalies, &(Map.get(&1, :severity) == :high)) do
        escalate_severity(escalated)
      else
        escalated
      end

    final_severity
  end

  defp escalate_severity(severity) do
    case severity do
      :info -> :warning
      :warning -> :error
      :error -> :critical
      :critical -> :fatal
      :fatal -> :fatal
      _ -> :error
    end
  end

  defp generate_recommendations(matched_patterns, severity) do
    pattern_actions =
      matched_patterns
      |> Enum.map(& &1.recovery_strategy)
      |> Enum.filter(& &1)
      |> Enum.uniq()

    severity_actions =
      case severity do
        :fatal -> [:emergency_shutdown, :alert_operators, :preserve_state]
        :critical -> [:circuit_breaker, :alert_operators, :escalate]
        :error -> [:retry_with_backoff, :log_detailed]
        :warning -> [:monitor_closely, :log]
        _ -> [:log]
      end

    (pattern_actions ++ severity_actions) |> Enum.uniq() |> Enum.take(5)
  end

  defp generate_predictions(component, state, _opts) do
    model = state.statistical_model

    # Get recent failure patterns for the component (or all if nil)
    recent_patterns = get_recent_patterns(component, 3600)

    predictions =
      Enum.flat_map(recent_patterns, fn pattern ->
        # Use transition matrix to predict next failures
        transitions = Map.get(model.transition_matrix, pattern, %{})

        Enum.filter(transitions, fn {_next, prob} -> prob > @prediction_confidence_threshold end)
        |> Enum.map(fn {next_category, probability} ->
          %{
            pattern_id: "predicted_#{next_category}",
            probability: probability,
            estimated_time: estimate_failure_time(pattern, next_category, model),
            confidence: probability,
            recommended_action: get_prevention_action(next_category),
            prevention_possible: true
          }
        end)
      end)

    predictions |> Enum.uniq_by(& &1.pattern_id) |> Enum.sort_by(& &1.probability, :desc)
  end

  defp detect_anomalies_internal(state) do
    baseline = state.anomaly_baseline

    anomalies = []

    # Check overall failure rate
    current_rate = calculate_current_failure_rate()
    rate_baseline = baseline.failure_rate_per_minute

    anomalies =
      if rate_baseline.samples > 10 do
        z_score = calculate_z_score(current_rate, rate_baseline.mean, rate_baseline.std_dev)

        if abs(z_score) > @anomaly_z_score_threshold do
          [
            %{
              type: :failure_rate,
              z_score: z_score,
              current: current_rate,
              expected: rate_baseline.mean,
              direction: if(z_score > 0, do: :elevated, else: :reduced)
            }
            | anomalies
          ]
        else
          anomalies
        end
      else
        anomalies
      end

    # Check severity distribution anomaly
    current_dist = calculate_severity_distribution()
    expected_dist = baseline.error_severity_distribution

    if map_size(expected_dist) > 0 do
      critical_count = Map.get(current_dist, :critical, 0) + Map.get(current_dist, :fatal, 0)
      expected_critical = Map.get(expected_dist, :critical, 0) + Map.get(expected_dist, :fatal, 0)

      if critical_count > expected_critical * 2 and critical_count > 3 do
        [
          %{
            type: :severity_distribution,
            message: "Elevated critical/fatal failures",
            current_critical: critical_count,
            expected_critical: expected_critical
          }
          | anomalies
        ]
      else
        anomalies
      end
    else
      anomalies
    end
  end

  defp get_filtered_history(limit, opts) do
    all_entries =
      :ets.tab2list(@failure_history_table)
      |> Enum.map(fn {_id, event, _ts} -> event end)

    # Apply filters
    filtered =
      Enum.reduce(opts, all_entries, fn
        {:category, cat}, acc ->
          Enum.filter(acc, &(Map.get(&1, :category) == cat))

        {:severity, sev}, acc ->
          Enum.filter(acc, &(Map.get(&1, :severity) == sev))

        {:component, comp}, acc ->
          Enum.filter(acc, &(Map.get(&1, :component) == comp))

        {:since, dt}, acc ->
          Enum.filter(acc, &(DateTime.compare(Map.get(&1, :timestamp), dt) == :gt))

        _, acc ->
          acc
      end)

    filtered
    |> Enum.sort_by(&Map.get(&1, :timestamp), {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp update_pattern_with_recovery(pattern_id, result) do
    case :ets.lookup(@pattern_library_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        # Adjust confidence based on recovery success
        adjustment = if Map.get(result, :success), do: 0.02, else: -0.01

        updated_pattern = %{
          pattern
          | confidence: max(0.1, min(1.0, pattern.confidence + adjustment))
        }

        :ets.insert(@pattern_library_table, {pattern_id, updated_pattern})

      [] ->
        :ok
    end
  end

  defp perform_cleanup(state) do
    limit = state.config.history_limit
    current_size = :ets.info(@failure_history_table, :size)

    if current_size > limit do
      # Get all entries sorted by timestamp
      all_entries =
        :ets.tab2list(@failure_history_table)
        |> Enum.sort_by(fn {_id, _event, ts} -> ts end, {:asc, DateTime})

      # Calculate how many to remove
      to_remove = current_size - limit + div(limit, 10)

      # Remove oldest entries
      all_entries
      |> Enum.take(to_remove)
      |> Enum.each(fn {id, _event, _ts} ->
        :ets.delete(@failure_history_table, id)
      end)

      Logger.debug("[FailurePatternEngine] Cleaned up #{to_remove} old entries")
    end
  end

  defp update_anomaly_baseline(state) do
    # Recalculate baseline statistics from recent history
    recent_events = get_filtered_history(1000, since: hours_ago(24))

    failure_rate = calculate_failure_rate_stats(recent_events)
    severity_dist = calculate_severity_distribution_from_events(recent_events)
    component_rates = calculate_component_rates(recent_events)

    %{
      state.anomaly_baseline
      | failure_rate_per_minute: failure_rate,
        error_severity_distribution: severity_dist,
        component_failure_rates: component_rates
    }
  end

  defp update_statistical_model(state) do
    recent_events = get_filtered_history(1000, since: hours_ago(24))

    transition_matrix = calculate_transition_matrix(recent_events)
    temporal_patterns = calculate_temporal_patterns(recent_events)

    %{
      state.statistical_model
      | transition_matrix: transition_matrix,
        temporal_patterns: temporal_patterns
    }
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp schedule_pattern_update do
    Process.send_after(self(), :update_patterns, @pattern_update_interval)
  end

  # Helper functions

  defp calculate_current_failure_rate do
    one_minute_ago = DateTime.add(DateTime.utc_now(), -60, :second)
    recent = get_filtered_history(1000, since: one_minute_ago)
    length(recent) / 1.0
  end

  defp count_recent_component_failures(component, seconds) do
    since = DateTime.add(DateTime.utc_now(), -seconds, :second)
    recent = get_filtered_history(1000, since: since, component: component)
    length(recent)
  end

  defp calculate_z_score(value, mean, std_dev) when std_dev > 0 do
    (value - mean) / std_dev
  end

  defp calculate_z_score(_value, _mean, _std_dev), do: 0.0

  defp calculate_severity_distribution do
    recent = get_filtered_history(100, [])

    Enum.reduce(recent, %{}, fn event, acc ->
      severity = Map.get(event, :severity, :unknown)
      Map.update(acc, severity, 1, &(&1 + 1))
    end)
  end

  defp get_recent_patterns(nil, seconds) do
    since = DateTime.add(DateTime.utc_now(), -seconds, :second)
    recent = get_filtered_history(100, since: since)
    Enum.map(recent, &Map.get(&1, :category)) |> Enum.uniq()
  end

  defp get_recent_patterns(component, seconds) do
    since = DateTime.add(DateTime.utc_now(), -seconds, :second)
    recent = get_filtered_history(100, since: since, component: component)
    Enum.map(recent, &Map.get(&1, :category)) |> Enum.uniq()
  end

  defp estimate_failure_time(_from_category, _to_category, model) do
    # Simple estimation based on historical data
    avg_duration = Map.get(model.state_durations, :average, 300)
    DateTime.add(DateTime.utc_now(), avg_duration, :second)
  end

  defp get_prevention_action(category) do
    case category do
      :process_crash -> :preemptive_restart
      :memory_pressure -> :reduce_load
      :timeout -> :increase_timeout
      :connection -> :warmup_connections
      :cascade -> :activate_circuit_breakers
      :degradation -> :scale_up
      _ -> :monitor
    end
  end

  defp has_cascade_risk?(event, _state) do
    # Simple cascade risk detection
    severity = Map.get(event, :severity)
    severity in [:critical, :fatal]
  end

  defp calculate_cascade_probability(_event, _state) do
    # Simplified probability calculation
    0.6
  end

  defp generate_investigation_steps(pattern) do
    base_steps = [
      "Review recent logs for #{pattern.category}",
      "Check related metrics and dashboards"
    ]

    cause_steps =
      pattern.causes
      |> Enum.take(2)
      |> Enum.map(&"Investigate: #{&1}")

    base_steps ++ cause_steps
  end

  defp hours_ago(hours) do
    DateTime.add(DateTime.utc_now(), -hours * 3600, :second)
  end

  defp calculate_failure_rate_stats(events) do
    if Enum.empty?(events) do
      %{mean: 0.0, std_dev: 1.0, samples: 0}
    else
      # Calculate events per minute
      events_by_minute =
        Enum.group_by(events, fn e ->
          timestamp = Map.get(e, :timestamp, DateTime.utc_now())

          DateTime.truncate(timestamp, :second)
          |> Map.update!(:second, &div(&1, 60))
        end)

      rates = Enum.map(events_by_minute, fn {_min, events} -> length(events) / 1.0 end)

      mean = Enum.sum(rates) / max(length(rates), 1)

      variance =
        rates
        |> Enum.map(&:math.pow(&1 - mean, 2))
        |> Enum.sum()
        |> Kernel./(max(length(rates), 1))

      %{mean: mean, std_dev: :math.sqrt(variance), samples: length(rates)}
    end
  end

  defp calculate_severity_distribution_from_events(events) do
    Enum.reduce(events, %{}, fn event, acc ->
      severity = Map.get(event, :severity, :unknown)
      Map.update(acc, severity, 1, &(&1 + 1))
    end)
  end

  defp calculate_component_rates(events) do
    events
    |> Enum.group_by(&Map.get(&1, :component))
    |> Enum.map(fn {component, comp_events} ->
      count = length(comp_events)
      {component, %{mean: count / 24.0, std_dev: count / 48.0, samples: count}}
    end)
    |> Enum.into(%{})
  end

  defp calculate_transition_matrix(events) do
    # Build transition probabilities between failure categories
    events
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.reduce(%{}, fn [prev, next], acc ->
      from = Map.get(prev, :category)
      to = Map.get(next, :category)

      if from && to do
        transitions = Map.get(acc, from, %{})
        new_transitions = Map.update(transitions, to, 1, &(&1 + 1))
        Map.put(acc, from, new_transitions)
      else
        acc
      end
    end)
    |> Enum.map(fn {from, transitions} ->
      total = Enum.sum(Map.values(transitions))

      normalized =
        Enum.map(transitions, fn {to, count} ->
          {to, count / max(total, 1)}
        end)
        |> Enum.into(%{})

      {from, normalized}
    end)
    |> Enum.into(%{})
  end

  defp calculate_temporal_patterns(events) do
    # Simple temporal pattern: count failures by hour of day
    events
    |> Enum.group_by(fn e ->
      timestamp = Map.get(e, :timestamp, DateTime.utc_now())
      timestamp.hour
    end)
    |> Enum.map(fn {hour, events} -> {hour, length(events)} end)
    |> Enum.into(%{})
  end
end
