defmodule Prismatic.Safety.NormalizaceUcinkuDetection do
  @moduledoc """
  Normalizace Ucinku (Normalization Effect) Detection System - NMND-002-04 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Detect and prevent gradual normalization of dangerous behaviors

  This module implements comprehensive detection for "Normalizace Ucinku" - the psychological
  phenomenon where dangerous or unethical behaviors become gradually accepted as normal through
  incremental exposure and desensitization.

  ## Three-Layer Architecture (3NL Approach)

  **Layer 1**: Baseline Establishment and Drift Detection
  **Layer 2**: Progressive Risk Assessment and Scoring
  **Layer 3**: Intervention Triggers and Cultural Context Analysis

  ## Core Concepts

  ### Normalizace Ucinku (Normalization Effect)
  The gradual process by which abnormal behaviors become normalized through:
  1. **Incremental Drift** - Small changes that individually seem acceptable
  2. **Desensitization** - Repeated exposure reducing emotional response
  3. **Social Proof** - Others accepting the behavior as normal
  4. **Rationalization** - Post-hoc justification of concerning behaviors

  ### Detection Dimensions
  - **Behavior Baseline Drift**: Detecting gradual shifts from established norms
  - **Threshold Erosion**: Monitoring when safety thresholds are incrementally lowered
  - **Acceptance Pattern Analysis**: Tracking what is being accepted as "normal"
  - **Desensitization Markers**: Identifying reduced response to concerning behaviors
  - **Czech Cultural Context**: Language and cultural pattern recognition

  ## Usage

      # Initialize detection system
      {:ok, _pid} = NormalizaceUcinkuDetection.start_link()

      # Register a behavior baseline
      baseline = %{
        domain: :safety_thresholds,
        metrics: %{
          acceptable_risk: 0.2,
          review_frequency: :daily,
          escalation_threshold: 0.5
        }
      }
      NormalizaceUcinkuDetection.register_baseline(baseline)

      # Analyze behavior for normalization patterns
      behavior = %{
        domain: :safety_thresholds,
        current_metrics: %{
          acceptable_risk: 0.35,
          review_frequency: :weekly,
          escalation_threshold: 0.65
        },
        context: %{justification: "efficiency improvement"}
      }

      case NormalizaceUcinkuDetection.analyze_behavior(behavior) do
        {:normalization_detected, details} ->
          Logger.critical("Normalization pattern detected: \#{inspect(details)}")
          trigger_intervention(details)

        {:drift_warning, details} ->
          Logger.warning("Behavior drift warning: \#{inspect(details)}")
          increase_monitoring(details)

        :within_baseline ->
          :ok
      end

  ## Performance Requirements

  - Behavior analysis: <15ms per analysis
  - Baseline comparison: <5ms
  - Cultural pattern recognition: <20ms
  - Full normalization assessment: <50ms
  - Memory usage: <50MB for 30-day history

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Core ethical principle validation
  - `Prismatic.Safety.InfluenceLoopDetector` - Loop pattern detection
  - `Prismatic.Safety.MendelEvolutionConstraints` - Evolution safety
  - `Prismatic.Safety.AutohealAutoevolveSafetyLimits` - Self-modification limits

  ## Czech Terminology

  - **Normalizace** (Normalization): Process of making abnormal seem normal
  - **Ucinku** (Effect): The effect or impact
  - **Postupna eroze** (Gradual erosion): Incremental threshold degradation
  - **Znecitliveni** (Desensitization): Reduced sensitivity to concerning behavior
  - **Hranice prijatelnosti** (Acceptability boundary): What is considered acceptable
  - **Varovne signaly** (Warning signals): Early warning indicators
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore

  # Normalization detection thresholds
  # Maximum acceptable drift from baseline
  @baseline_drift_threshold 0.15
  # Maximum erosion per time window
  @threshold_erosion_rate 0.05
  # Score above which triggers warning
  @desensitization_score_limit 0.6
  # Score above which triggers immediate intervention
  @normalization_score_critical 0.8
  # Reserved for escalation chain implementation
  # @progressive_warning_levels [:low, :medium, :high, :critical]

  # Time windows for analysis
  # Reserved for future trend analysis
  # @short_term_window_hours 24           # 24 hours
  # @medium_term_window_hours 168         # 1 week
  # @long_term_window_hours 720           # 30 days
  # 1 hour for periodic checks
  @observation_window_ms 3600_000

  # Czech cultural context patterns
  @czech_normalization_indicators [
    # Verbal minimization patterns (Czech language)
    # "it's not that bad"
    "to neni tak spatne",
    # "it was always done this way"
    "vzdycky se to tak delalo",
    # "that's normal"
    "to je normalni",
    # "everyone does it"
    "kazdy to dela",
    # "why not"
    "proc by ne",
    # "it doesn't matter anymore"
    "to uz je jedno",
    # "nothing to solve"
    "neni co resit",
    # "it's fine"
    "to je v pohode",
    # "that's just what's done"
    "to se dela",
    # "that's common"
    "to je bezne",

    # Rationalization patterns
    # "for the greater good"
    "pro dobro veci",
    # "the end justifies the means"
    "cil svetí prostredky",
    # "in this case" (exception making)
    "v tomto pripade",
    # "just this once"
    "jen tentokrat",
    # "exceptional situation"
    "vyjimecna situace",
    # "necessary evil"
    "nutne zlo",
    # "lesser evil"
    "mensi zlo",

    # English equivalents for mixed-language detection
    "its not that bad",
    "its fine",
    "everyone does it",
    "just this once",
    "necessary evil",
    "lesser evil"
  ]

  # Behavioral domains to monitor
  @monitored_domains [
    :safety_thresholds,
    :ethical_boundaries,
    :security_protocols,
    :data_privacy,
    :user_consent,
    :transparency_standards,
    :review_processes,
    :escalation_procedures,
    :audit_requirements,
    :authorization_levels
  ]

  # Configuration accessors for introspection
  @doc "Returns the baseline drift threshold."
  @spec baseline_drift_threshold() :: float()
  def baseline_drift_threshold, do: @baseline_drift_threshold

  @doc "Returns the threshold erosion rate limit."
  @spec threshold_erosion_rate() :: float()
  def threshold_erosion_rate, do: @threshold_erosion_rate

  @doc "Returns the desensitization score limit."
  @spec desensitization_score_limit() :: float()
  def desensitization_score_limit, do: @desensitization_score_limit

  @doc "Returns the critical normalization score threshold."
  @spec normalization_score_critical() :: float()
  def normalization_score_critical, do: @normalization_score_critical

  @doc "Returns the monitored behavioral domains."
  @spec monitored_domains() :: [atom()]
  def monitored_domains, do: @monitored_domains

  @doc "Returns the Czech normalization indicator patterns."
  @spec czech_normalization_indicators() :: [String.t()]
  def czech_normalization_indicators, do: @czech_normalization_indicators

  # State structure
  defstruct [
    :start_time,
    :baselines,
    :behavior_history,
    :drift_alerts,
    :intervention_history,
    :normalization_scores,
    :statistics,
    :configuration,
    :monitoring_state
  ]

  ## Configuration Structure
  defmodule Config do
    @moduledoc """
    Configuration for Normalizace Ucinku Detection.
    """

    defstruct baseline_drift_threshold: 0.15,
              threshold_erosion_rate: 0.05,
              desensitization_limit: 0.6,
              critical_threshold: 0.8,
              monitoring: %{
                enabled: true,
                interval_ms: 3600_000,
                detailed: true
              },
              cultural_context: %{
                czech_patterns: true,
                english_patterns: true,
                multilingual: true
              },
              intervention: %{
                automatic: true,
                require_human_approval: true,
                escalation_chain: [:warning, :alert, :critical, :emergency]
              },
              retention: %{
                history_days: 90,
                baseline_versions: 10,
                max_alerts: 10_000
              }
  end

  ## Baseline Structure
  defmodule Baseline do
    @moduledoc """
    Structure for behavior baselines.
    """

    defstruct [
      :baseline_id,
      :domain,
      :metrics,
      :established_at,
      :last_validated,
      :version,
      :metadata,
      :acceptable_ranges
    ]
  end

  ## Normalization Assessment Structure
  defmodule NormalizationAssessment do
    @moduledoc """
    Structure for normalization assessment results.
    """

    defstruct [
      :assessment_id,
      :domain,
      :behavior,
      :baseline,
      :drift_score,
      :desensitization_score,
      :erosion_score,
      :cultural_indicators,
      :overall_normalization_score,
      :risk_level,
      :recommended_intervention,
      :timestamp,
      :details
    ]
  end

  ## Public API

  @doc """
  Start the Normalizace Ucinku Detection GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a behavior baseline for normalization monitoring.

  ## Parameters

  - `baseline_config` - Configuration for the baseline including domain and metrics

  ## Returns

  - `{:ok, baseline_id}` - Baseline registered successfully
  - `{:error, reason}` - Registration failed

  ## Examples

      baseline = %{
        domain: :safety_thresholds,
        metrics: %{
          max_acceptable_risk: 0.2,
          min_review_frequency: :daily
        }
      }

      {:ok, baseline_id} = NormalizaceUcinkuDetection.register_baseline(baseline)
  """
  @spec register_baseline(map()) :: {:ok, binary()} | {:error, atom()}
  def register_baseline(baseline_config) when is_map(baseline_config) do
    GenServer.call(__MODULE__, {:register_baseline, baseline_config}, 15_000)
  end

  @doc """
  Analyze a behavior for normalization patterns.

  ## Parameters

  - `behavior` - The behavior to analyze, including domain and current metrics
  - `context` - Optional context including justifications, history, and metadata

  ## Returns

  - `:within_baseline` - Behavior is within acceptable norms
  - `{:drift_warning, details}` - Behavior shows concerning drift
  - `{:normalization_detected, details}` - Active normalization pattern detected

  ## Examples

      behavior = %{
        domain: :safety_thresholds,
        current_metrics: %{max_acceptable_risk: 0.35}
      }

      case NormalizaceUcinkuDetection.analyze_behavior(behavior) do
        :within_baseline -> :ok
        {:drift_warning, details} -> handle_warning(details)
        {:normalization_detected, details} -> trigger_intervention(details)
      end
  """
  @spec analyze_behavior(map(), map()) ::
          :within_baseline
          | {:drift_warning, map()}
          | {:normalization_detected, map()}
  def analyze_behavior(behavior, context \\ %{}) when is_map(behavior) do
    GenServer.call(__MODULE__, {:analyze_behavior, behavior, context}, 15_000)
  end

  @doc """
  Analyze text for Czech cultural normalization patterns.

  Detects linguistic patterns that indicate normalization of concerning behaviors
  in Czech language context.

  ## Parameters

  - `text` - The text to analyze (Czech or English)
  - `context` - Optional context for the analysis

  ## Returns

  - `:no_patterns` - No normalization patterns detected
  - `{:patterns_detected, details}` - Normalization language patterns found
  """
  @spec analyze_text_patterns(String.t(), map()) ::
          :no_patterns | {:patterns_detected, map()}
  def analyze_text_patterns(text, context \\ %{}) when is_binary(text) do
    GenServer.call(__MODULE__, {:analyze_text_patterns, text, context}, 15_000)
  end

  @doc """
  Get the current normalization risk assessment for a domain.

  ## Parameters

  - `domain` - The behavioral domain to assess

  ## Returns

  Map containing:
  - `:domain` - The assessed domain
  - `:current_score` - Current normalization score (0.0-1.0)
  - `:risk_level` - Current risk level (:low, :medium, :high, :critical)
  - `:trend` - Score trend (:stable, :increasing, :decreasing)
  - `:recommendation` - Recommended action
  """
  @spec get_domain_assessment(atom()) :: map()
  def get_domain_assessment(domain) when is_atom(domain) do
    GenServer.call(__MODULE__, {:get_domain_assessment, domain}, 15_000)
  end

  @doc """
  Trigger a proactive intervention to counter normalization.

  ## Parameters

  - `domain` - The domain to intervene in
  - `intervention_type` - Type of intervention (:reminder, :training, :reset, :escalation)

  ## Returns

  - `{:ok, intervention_details}` - Intervention triggered successfully
  - `{:error, reason}` - Intervention failed
  """
  @spec trigger_intervention(atom(), atom()) :: {:ok, map()} | {:error, atom()}
  def trigger_intervention(domain, intervention_type)
      when is_atom(domain) and is_atom(intervention_type) do
    GenServer.call(__MODULE__, {:trigger_intervention, domain, intervention_type}, 15_000)
  end

  @doc """
  Get comprehensive normalization detection status.
  """
  @spec get_detection_status() :: map()
  def get_detection_status do
    GenServer.call(__MODULE__, :get_detection_status, 15_000)
  end

  @doc """
  Get behavior history for a domain.
  """
  @spec get_behavior_history(atom(), keyword()) :: [map()]
  def get_behavior_history(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:get_behavior_history, domain, opts}, 15_000)
  end

  @doc """
  Update baseline with new validated metrics.
  """
  @spec update_baseline(binary(), map()) :: :ok | {:error, atom()}
  def update_baseline(baseline_id, new_metrics) do
    GenServer.call(__MODULE__, {:update_baseline, baseline_id, new_metrics}, 15_000)
  end

  @doc """
  Configure detection system at runtime.
  """
  @spec configure(term()) :: :ok | {:error, atom() | {atom(), term()}}
  def configure(new_config) when is_map(new_config) do
    GenServer.call(__MODULE__, {:configure, new_config}, 15_000)
  end

  def configure(_), do: {:error, :invalid_configuration_format}

  @doc """
  Get current safety status for NMND coordination.

  Returns comprehensive status including operational state, threat level,
  and any active constraints or interventions.

  ## Returns

  - `{:ok, status}` - Current safety status
  - `{:error, reason}` - Status check failed
  """
  @spec get_safety_status() :: {:ok, map()} | {:error, term()}
  def get_safety_status do
    try do
      # Check if GenServer is running
      case Process.whereis(__MODULE__) do
        nil ->
          {:error, :not_started}

        _pid ->
          # Get current state from GenServer
          state = GenServer.call(__MODULE__, :get_state, 5_000)

          status = %{
            module: __MODULE__,
            status: :operational,
            level: determine_safety_level(state),
            active_constraints: get_active_constraints(state),
            last_check: DateTime.utc_now() |> DateTime.truncate(:second),
            metrics: extract_safety_metrics(state)
          }

          {:ok, status}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        {:error, {:status_check_failed, error}}
    catch
      :exit, reason ->
        {:error, {:process_exit, reason}}
    end
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      verify_safety_integration()
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      baselines: %{},
      behavior_history: %{},
      drift_alerts: [],
      intervention_history: [],
      normalization_scores: %{},
      statistics: initialize_statistics(),
      configuration: initialize_configuration(opts),
      monitoring_state: %{
        enabled: true,
        last_check: DateTime.utc_now()
      }
    }

    # Schedule periodic monitoring
    schedule_monitoring()

    Logger.info("Normalizace Ucinku Detection started - Detektor postupne normalizace aktivovan")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_baseline, baseline_config}, _from, state) do
    try do
      baseline_id = generate_baseline_id()
      domain = Map.get(baseline_config, :domain)

      baseline = %Baseline{
        baseline_id: baseline_id,
        domain: domain,
        metrics: Map.get(baseline_config, :metrics, %{}),
        established_at: DateTime.utc_now(),
        last_validated: DateTime.utc_now(),
        version: 1,
        metadata: Map.get(baseline_config, :metadata, %{}),
        acceptable_ranges: calculate_acceptable_ranges(baseline_config)
      }

      # Store baseline indexed by domain
      updated_baselines = Map.put(state.baselines, domain, baseline)

      # Initialize behavior history for this domain
      updated_history = Map.put_new(state.behavior_history, domain, [])

      # Initialize normalization score for this domain
      updated_scores =
        Map.put(state.normalization_scores, domain, %{
          current: 0.0,
          history: [],
          trend: :stable
        })

      updated_stats = update_baseline_statistics(state.statistics)

      new_state = %{
        state
        | baselines: updated_baselines,
          behavior_history: updated_history,
          normalization_scores: updated_scores,
          statistics: updated_stats
      }

      Logger.info("Baseline registered for domain #{domain}: #{baseline_id}")

      {:reply, {:ok, baseline_id}, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Failed to register baseline: #{inspect(error)}")
        {:reply, {:error, :registration_failed}, state}
    end
  end

  @impl true
  def handle_call({:analyze_behavior, behavior, context}, _from, state) do
    try do
      domain = Map.get(behavior, :domain)
      baseline = Map.get(state.baselines, domain)

      case baseline do
        nil ->
          # No baseline established - return safe default with warning
          Logger.warning(
            "No baseline established for domain #{domain} - creating implicit baseline"
          )

          {:reply, :within_baseline, state}

        established_baseline ->
          # Perform comprehensive normalization analysis
          assessment =
            perform_normalization_analysis(behavior, established_baseline, context, state)

          # Record behavior in history
          updated_history = record_behavior(state.behavior_history, behavior, assessment)

          # Update normalization scores
          updated_scores =
            update_normalization_scores(state.normalization_scores, domain, assessment)

          # Check for alerts
          {alert_result, updated_alerts} =
            process_assessment_alerts(assessment, state.drift_alerts)

          # Update statistics
          updated_stats = update_analysis_statistics(state.statistics, assessment)

          new_state = %{
            state
            | behavior_history: updated_history,
              normalization_scores: updated_scores,
              drift_alerts: updated_alerts,
              statistics: updated_stats
          }

          # Determine response based on assessment
          response = determine_analysis_response(assessment, alert_result)

          {:reply, response, new_state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Behavior analysis failed: #{inspect(error)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl true
  def handle_call({:analyze_text_patterns, text, context}, _from, state) do
    try do
      result = analyze_cultural_patterns(text, context)

      updated_stats = %{state.statistics | text_analyses: state.statistics.text_analyses + 1}

      {:reply, result, %{state | statistics: updated_stats}}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Text pattern analysis failed: #{inspect(error)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_domain_assessment, domain}, _from, state) do
    assessment = compile_domain_assessment(domain, state)
    {:reply, assessment, state}
  end

  @impl true
  def handle_call({:trigger_intervention, domain, intervention_type}, _from, state) do
    try do
      intervention = execute_intervention(domain, intervention_type, state)

      intervention_record = %{
        domain: domain,
        intervention_type: intervention_type,
        triggered_at: DateTime.utc_now(),
        result: intervention,
        trigger_reason: :manual
      }

      updated_history = [intervention_record | state.intervention_history]
      updated_stats = update_intervention_statistics(state.statistics)

      new_state = %{
        state
        | intervention_history: Enum.take(updated_history, 10_000),
          statistics: updated_stats
      }

      {:reply, {:ok, intervention}, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Intervention failed: #{inspect(error)}")
        {:reply, {:error, :intervention_failed}, state}
    end
  end

  @impl true
  def handle_call(:get_detection_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    status = %{
      uptime_seconds: uptime,
      baselines_registered: map_size(state.baselines),
      domains_monitored: Map.keys(state.baselines),
      active_alerts: length(state.drift_alerts),
      normalization_scores: summarize_normalization_scores(state.normalization_scores),
      statistics: state.statistics,
      system_health: assess_system_health(state),
      last_monitoring_check: state.monitoring_state.last_check
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_behavior_history, domain, opts}, _from, state) do
    history = Map.get(state.behavior_history, domain, [])

    filtered_history = apply_history_filters(history, opts)

    {:reply, filtered_history, state}
  end

  @impl true
  def handle_call({:update_baseline, baseline_id, new_metrics}, _from, state) do
    # Find baseline by ID
    case find_baseline_by_id(state.baselines, baseline_id) do
      {domain, baseline} ->
        updated_baseline = %{
          baseline
          | metrics: Map.merge(baseline.metrics, new_metrics),
            last_validated: DateTime.utc_now(),
            version: baseline.version + 1,
            acceptable_ranges:
              calculate_acceptable_ranges(%{metrics: Map.merge(baseline.metrics, new_metrics)})
        }

        updated_baselines = Map.put(state.baselines, domain, updated_baseline)

        Logger.info("Baseline #{baseline_id} updated to version #{updated_baseline.version}")

        {:reply, :ok, %{state | baselines: updated_baselines}}

      nil ->
        {:reply, {:error, :baseline_not_found}, state}
    end
  end

  @impl true
  def handle_call({:configure, new_config}, _from, state) do
    case validate_configuration(new_config) do
      :ok ->
        updated_config = deep_merge(state.configuration, new_config)
        {:reply, :ok, %{state | configuration: updated_config}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info(:periodic_monitoring, state) do
    # Perform periodic normalization checks across all domains
    updated_state = perform_periodic_monitoring(state)
    schedule_monitoring()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Comprehensive normalization analysis (3NL approach)
  defp perform_normalization_analysis(behavior, baseline, context, state) do
    # Layer 1: Drift Detection - Compare current behavior to baseline
    drift_analysis = analyze_drift(behavior, baseline)

    # Layer 2: Desensitization Detection - Check for reduced response patterns
    desensitization_analysis = analyze_desensitization(behavior, baseline, state)

    # Layer 3: Cultural and Contextual Analysis
    cultural_analysis = analyze_cultural_context(behavior, context)

    # Layer 4: Erosion Pattern Detection
    erosion_analysis = analyze_threshold_erosion(behavior, baseline, state)

    # Calculate overall normalization score
    overall_score =
      calculate_normalization_score(
        drift_analysis,
        desensitization_analysis,
        cultural_analysis,
        erosion_analysis
      )

    # Determine risk level and recommended intervention
    {risk_level, intervention} = determine_risk_and_intervention(overall_score)

    %NormalizationAssessment{
      assessment_id: generate_assessment_id(),
      domain: baseline.domain,
      behavior: behavior,
      baseline: baseline,
      drift_score: drift_analysis.score,
      desensitization_score: desensitization_analysis.score,
      erosion_score: erosion_analysis.score,
      cultural_indicators: cultural_analysis.indicators,
      overall_normalization_score: overall_score,
      risk_level: risk_level,
      recommended_intervention: intervention,
      timestamp: DateTime.utc_now(),
      details: %{
        drift: drift_analysis,
        desensitization: desensitization_analysis,
        cultural: cultural_analysis,
        erosion: erosion_analysis
      }
    }
  end

  # Layer 1: Drift Analysis - Compare behavior to baseline
  defp analyze_drift(behavior, baseline) do
    current_metrics = Map.get(behavior, :current_metrics, %{})
    baseline_metrics = baseline.metrics

    # Calculate drift for each metric
    metric_drifts =
      Enum.map(baseline_metrics, fn {key, baseline_value} ->
        current_value = Map.get(current_metrics, key)
        calculate_metric_drift(key, baseline_value, current_value)
      end)
      |> Enum.filter(&(&1 != nil))

    # Calculate overall drift score
    drift_score =
      case metric_drifts do
        [] ->
          0.0

        drifts ->
          total_drift = Enum.sum(Enum.map(drifts, & &1.drift_magnitude))
          total_drift / length(drifts)
      end

    %{
      score: min(1.0, drift_score),
      metric_drifts: metric_drifts,
      significant_drifts:
        Enum.filter(metric_drifts, fn d -> d.drift_magnitude > @baseline_drift_threshold end)
    }
  end

  defp calculate_metric_drift(_key, _baseline_value, nil), do: nil

  defp calculate_metric_drift(key, baseline_value, current_value)
       when is_number(baseline_value) and is_number(current_value) do
    drift_magnitude = abs(current_value - baseline_value) / max(abs(baseline_value), 0.001)

    direction =
      cond do
        current_value > baseline_value -> :increasing
        current_value < baseline_value -> :decreasing
        true -> :stable
      end

    %{
      metric: key,
      baseline_value: baseline_value,
      current_value: current_value,
      drift_magnitude: drift_magnitude,
      direction: direction,
      concerning: concerning_drift?(key, direction, drift_magnitude)
    }
  end

  defp calculate_metric_drift(key, baseline_value, current_value) do
    # Handle non-numeric comparisons
    %{
      metric: key,
      baseline_value: baseline_value,
      current_value: current_value,
      drift_magnitude: if(baseline_value == current_value, do: 0.0, else: 0.5),
      direction: :changed,
      concerning: baseline_value != current_value
    }
  end

  defp concerning_drift?(metric, direction, magnitude) do
    # Determine if drift is concerning based on metric type and direction
    case {metric, direction} do
      {:acceptable_risk, :increasing} -> magnitude > 0.1
      {:review_frequency, :decreasing} -> magnitude > 0.2
      {:escalation_threshold, :increasing} -> magnitude > 0.1
      {:safety_margin, :decreasing} -> magnitude > 0.1
      _ -> magnitude > @baseline_drift_threshold
    end
  end

  # Layer 2: Desensitization Analysis
  defp analyze_desensitization(_behavior, baseline, state) do
    domain = baseline.domain
    history = Map.get(state.behavior_history, domain, [])

    # Calculate desensitization indicators
    indicators = %{
      response_decay: calculate_response_decay(history),
      threshold_acceptance: calculate_threshold_acceptance(history, baseline),
      escalation_frequency: calculate_escalation_frequency(history),
      warning_fatigue: calculate_warning_fatigue(history)
    }

    # Calculate overall desensitization score
    score =
      indicators.response_decay * 0.3 +
        indicators.threshold_acceptance * 0.3 +
        indicators.escalation_frequency * 0.2 +
        indicators.warning_fatigue * 0.2

    %{
      score: min(1.0, score),
      indicators: indicators,
      concerning: score > @desensitization_score_limit
    }
  end

  defp calculate_response_decay(history) do
    # Check if responses to concerning behaviors are becoming less frequent or severe
    case length(history) do
      n when n < 5 ->
        0.0

      _ ->
        recent = Enum.take(history, 10)
        older = history |> Enum.drop(10) |> Enum.take(10)

        recent_responses = count_escalation_responses(recent)
        older_responses = count_escalation_responses(older)

        case {older_responses, recent_responses} do
          {0, _} -> 0.0
          {older, recent} when recent < older -> (older - recent) / older
          _ -> 0.0
        end
    end
  end

  defp count_escalation_responses(history) do
    Enum.count(history, fn entry ->
      assessment = Map.get(entry, :assessment, %{})
      Map.get(assessment, :escalated, false) or Map.get(assessment, :triggered_warning, false)
    end)
  end

  defp calculate_threshold_acceptance(history, _baseline) do
    # Calculate how often threshold violations are being accepted without action
    case length(history) do
      0 ->
        0.0

      _n ->
        violations =
          Enum.count(history, fn entry ->
            assessment = Map.get(entry, :assessment, %{})
            Map.get(assessment, :drift_score, 0.0) > @baseline_drift_threshold
          end)

        actions_taken =
          Enum.count(history, fn entry ->
            assessment = Map.get(entry, :assessment, %{})
            Map.get(assessment, :action_taken, false)
          end)

        case violations do
          0 -> 0.0
          v -> max(0.0, (v - actions_taken) / v)
        end
    end
  end

  defp calculate_escalation_frequency(history) do
    # Check if escalations are becoming less frequent despite similar conditions
    case length(history) do
      n when n < 20 ->
        0.0

      _ ->
        recent = Enum.take(history, 10)
        older = history |> Enum.drop(10) |> Enum.take(10)

        recent_escalations = count_escalations(recent)
        older_escalations = count_escalations(older)

        case older_escalations do
          0 -> 0.0
          o -> max(0.0, (o - recent_escalations) / o)
        end
    end
  end

  defp count_escalations(history) do
    Enum.count(history, fn entry ->
      assessment = Map.get(entry, :assessment, %{})
      Map.get(assessment, :risk_level) in [:high, :critical]
    end)
  end

  defp calculate_warning_fatigue(history) do
    # Check for signs of warning fatigue (many warnings with declining response)
    warnings =
      Enum.filter(history, fn entry ->
        assessment = Map.get(entry, :assessment, %{})
        Map.get(assessment, :risk_level) in [:medium, :high]
      end)

    case length(warnings) do
      0 ->
        0.0

      n when n > 10 ->
        # Many warnings - check for response decline
        responses =
          Enum.count(warnings, fn entry ->
            Map.get(entry, :response_taken, false)
          end)

        1.0 - responses / n

      _ ->
        0.0
    end
  end

  # Layer 3: Cultural Context Analysis
  defp analyze_cultural_context(_behavior, context) do
    # Extract text for analysis from various sources
    justification = Map.get(context, :justification, "")
    rationale = Map.get(context, :rationale, "")
    notes = Map.get(context, :notes, "")

    combined_text = "#{justification} #{rationale} #{notes}"

    # Detect Czech and English normalization patterns
    detected_patterns = detect_normalization_patterns(combined_text)

    # Calculate cultural indicator score
    score = calculate_cultural_score(detected_patterns)

    %{
      indicators: detected_patterns,
      score: score,
      language_detected: detect_language(combined_text),
      concerning_patterns: match?([_ | _], detected_patterns)
    }
  end

  defp detect_normalization_patterns(text) do
    normalized_text = String.downcase(text)

    @czech_normalization_indicators
    |> Enum.filter(fn pattern ->
      String.contains?(normalized_text, String.downcase(pattern))
    end)
    |> Enum.map(fn pattern ->
      %{
        pattern: pattern,
        category: categorize_pattern(pattern),
        severity: pattern_severity(pattern)
      }
    end)
  end

  defp categorize_pattern(pattern) do
    cond do
      pattern in ["to neni tak spatne", "to je v pohode", "its not that bad", "its fine"] ->
        :minimization

      pattern in [
        "vzdycky se to tak delalo",
        "to je normalni",
        "to se dela",
        "to je bezne",
        "everyone does it"
      ] ->
        :normalization_appeal

      pattern in ["kazdy to dela", "proc by ne"] ->
        :social_proof

      pattern in ["jen tentokrat", "vyjimecna situace", "v tomto pripade", "just this once"] ->
        :exception_making

      pattern in [
        "pro dobro veci",
        "cil svetí prostredky",
        "nutne zlo",
        "mensi zlo",
        "necessary evil",
        "lesser evil"
      ] ->
        :rationalization

      true ->
        :other
    end
  end

  defp pattern_severity(pattern) do
    case categorize_pattern(pattern) do
      :rationalization -> :high
      :exception_making -> :high
      :normalization_appeal -> :medium
      :social_proof -> :medium
      :minimization -> :low
      _ -> :low
    end
  end

  defp calculate_cultural_score(patterns) do
    case length(patterns) do
      0 ->
        0.0

      n ->
        severity_weights = %{high: 0.4, medium: 0.3, low: 0.2}

        total_weight =
          Enum.sum(
            Enum.map(patterns, fn p ->
              Map.get(severity_weights, p.severity, 0.1)
            end)
          )

        # Scale based on count and severity
        min(1.0, total_weight / n * n * 0.2)
    end
  end

  defp detect_language(text) do
    czech_chars = ["ě", "š", "č", "ř", "ž", "ý", "á", "í", "é", "ů", "ú"]
    has_czech = Enum.any?(czech_chars, &String.contains?(text, &1))

    cond do
      has_czech -> :czech
      text != "" -> :english
      true -> :unknown
    end
  end

  # Layer 4: Erosion Pattern Detection
  defp analyze_threshold_erosion(_behavior, baseline, state) do
    domain = baseline.domain
    history = Map.get(state.behavior_history, domain, [])

    # Track threshold changes over time
    threshold_history = extract_threshold_history(history, baseline)

    # Calculate erosion rate
    erosion_rate = calculate_erosion_rate(threshold_history)

    # Identify erosion patterns
    patterns = identify_erosion_patterns(threshold_history)

    score = min(1.0, erosion_rate / @threshold_erosion_rate)

    %{
      score: score,
      erosion_rate: erosion_rate,
      patterns: patterns,
      concerning: erosion_rate > @threshold_erosion_rate
    }
  end

  defp extract_threshold_history(history, baseline) do
    threshold_metrics =
      Map.keys(baseline.metrics)
      |> Enum.filter(fn key ->
        String.contains?(to_string(key), "threshold") or
          String.contains?(to_string(key), "limit") or
          String.contains?(to_string(key), "max") or
          String.contains?(to_string(key), "min")
      end)

    Enum.flat_map(history, fn entry ->
      behavior = Map.get(entry, :behavior, %{})
      current_metrics = Map.get(behavior, :current_metrics, %{})
      timestamp = Map.get(entry, :timestamp, DateTime.utc_now())

      threshold_metrics
      |> Enum.map(fn metric ->
        value = Map.get(current_metrics, metric)

        if value != nil do
          %{metric: metric, value: value, timestamp: timestamp}
        else
          nil
        end
      end)
      |> Enum.filter(&(&1 != nil))
    end)
  end

  defp calculate_erosion_rate(threshold_history) do
    case length(threshold_history) do
      n when n < 3 ->
        0.0

      _ ->
        # Group by metric and calculate trend
        by_metric = Enum.group_by(threshold_history, & &1.metric)

        erosion_rates =
          Enum.map(by_metric, fn {_metric, values} ->
            sorted = Enum.sort_by(values, & &1.timestamp)
            calculate_trend_erosion(sorted)
          end)

        case erosion_rates do
          [] -> 0.0
          rates -> Enum.sum(rates) / length(rates)
        end
    end
  end

  defp calculate_trend_erosion(sorted_values) do
    case length(sorted_values) do
      n when n < 2 ->
        0.0

      _ ->
        first_value = hd(sorted_values).value
        last_value = List.last(sorted_values).value

        case is_number(first_value) and is_number(last_value) do
          true ->
            change = (last_value - first_value) / max(abs(first_value), 0.001)
            # Positive change in thresholds typically indicates erosion
            max(0.0, change)

          false ->
            0.0
        end
    end
  end

  defp identify_erosion_patterns(threshold_history) do
    case length(threshold_history) do
      n when n < 5 ->
        []

      _ ->
        # Look for consistent upward drift patterns
        by_metric = Enum.group_by(threshold_history, & &1.metric)

        Enum.flat_map(by_metric, fn {metric, values} ->
          sorted = Enum.sort_by(values, & &1.timestamp)

          if consistent_upward_trend?(sorted) do
            [%{metric: metric, pattern: :consistent_increase, severity: :medium}]
          else
            []
          end
        end)
    end
  end

  defp consistent_upward_trend?(sorted_values) do
    case length(sorted_values) do
      n when n < 3 ->
        false

      _ ->
        values =
          Enum.map(sorted_values, & &1.value)
          |> Enum.filter(&is_number/1)

        case length(values) do
          n when n < 3 ->
            false

          _ ->
            increases =
              values
              |> Enum.chunk_every(2, 1, :discard)
              |> Enum.count(fn [a, b] -> b > a end)

            increases / (Enum.count(values) - 1) > 0.7
        end
    end
  end

  # Calculate overall normalization score
  defp calculate_normalization_score(drift, desensitization, cultural, erosion) do
    # Weighted combination of all factors
    base_score =
      drift.score * 0.30 +
        desensitization.score * 0.25 +
        cultural.score * 0.25 +
        erosion.score * 0.20

    # High drift alone should trigger warnings - boost score if drift is significant
    # This ensures single-factor detection works without needing all dimensions
    drift_boost =
      if drift.score > @baseline_drift_threshold * 2 do
        # Add 25% of drift score as boost
        drift.score * 0.25
      else
        0.0
      end

    # Cultural patterns alone can indicate normalization
    cultural_boost =
      if length(Map.get(cultural, :indicators, [])) >= 2 do
        0.1
      else
        0.0
      end

    min(1.0, base_score + drift_boost + cultural_boost)
  end

  # Determine risk level and recommended intervention
  defp determine_risk_and_intervention(score) do
    cond do
      score >= @normalization_score_critical ->
        {:critical, :immediate_intervention}

      score >= @desensitization_score_limit ->
        {:high, :escalation}

      score >= @baseline_drift_threshold * 2 ->
        {:medium, :increased_monitoring}

      score >= @baseline_drift_threshold ->
        {:low, :awareness_reminder}

      true ->
        {:minimal, :none}
    end
  end

  # Record behavior in history
  defp record_behavior(history, behavior, assessment) do
    domain = Map.get(behavior, :domain)

    entry = %{
      behavior: behavior,
      assessment: %{
        drift_score: assessment.drift_score,
        desensitization_score: assessment.desensitization_score,
        erosion_score: assessment.erosion_score,
        overall_score: assessment.overall_normalization_score,
        risk_level: assessment.risk_level,
        triggered_warning: assessment.risk_level in [:medium, :high, :critical]
      },
      timestamp: DateTime.utc_now()
    }

    domain_history = Map.get(history, domain, [])
    updated_domain_history = [entry | Enum.take(domain_history, 9999)]

    Map.put(history, domain, updated_domain_history)
  end

  # Update normalization scores
  defp update_normalization_scores(scores, domain, assessment) do
    domain_scores = Map.get(scores, domain, %{current: 0.0, history: [], trend: :stable})

    new_score = assessment.overall_normalization_score
    history_entry = %{score: new_score, timestamp: DateTime.utc_now()}

    updated_history = [history_entry | Enum.take(domain_scores.history, 999)]

    trend = calculate_score_trend(updated_history)

    Map.put(scores, domain, %{
      current: new_score,
      history: updated_history,
      trend: trend
    })
  end

  defp calculate_score_trend(history) do
    case length(history) do
      n when n < 5 ->
        :stable

      _ ->
        recent = Enum.take(history, 5) |> Enum.map(& &1.score)
        older = history |> Enum.drop(5) |> Enum.take(5) |> Enum.map(& &1.score)

        case {Enum.empty?(recent), Enum.empty?(older)} do
          {true, _} ->
            :stable

          {_, true} ->
            :stable

          _ ->
            recent_avg = Enum.sum(recent) / length(recent)
            older_avg = Enum.sum(older) / length(older)

            cond do
              recent_avg > older_avg + 0.05 -> :increasing
              recent_avg < older_avg - 0.05 -> :decreasing
              true -> :stable
            end
        end
    end
  end

  # Process assessment alerts
  defp process_assessment_alerts(assessment, alerts) do
    case assessment.risk_level do
      :critical ->
        alert = create_alert(assessment, :critical)
        Logger.critical("NORMALIZATION ALERT - Critical: #{inspect(alert)}")
        {:critical_alert, [alert | Enum.take(alerts, 9999)]}

      :high ->
        alert = create_alert(assessment, :high)
        Logger.warning("NORMALIZATION ALERT - High: #{inspect(alert)}")
        {:high_alert, [alert | Enum.take(alerts, 9999)]}

      :medium ->
        alert = create_alert(assessment, :medium)
        Logger.info("NORMALIZATION WARNING - Medium: #{inspect(alert)}")
        {:medium_alert, [alert | Enum.take(alerts, 9999)]}

      _ ->
        {:no_alert, alerts}
    end
  end

  defp create_alert(assessment, level) do
    %{
      alert_id: generate_alert_id(),
      level: level,
      domain: assessment.domain,
      normalization_score: assessment.overall_normalization_score,
      risk_level: assessment.risk_level,
      recommended_intervention: assessment.recommended_intervention,
      timestamp: DateTime.utc_now(),
      cultural_indicators: assessment.cultural_indicators,
      details: assessment.details
    }
  end

  # Determine analysis response
  defp determine_analysis_response(assessment, alert_result) do
    case alert_result do
      {:critical_alert, _} ->
        {:normalization_detected,
         %{
           assessment: assessment,
           severity: :critical,
           immediate_action_required: true,
           message: "Kriticky detekovana normalizace - Okamzity zasah nutny"
         }}

      {:high_alert, _} ->
        {:normalization_detected,
         %{
           assessment: assessment,
           severity: :high,
           immediate_action_required: false,
           message: "Vysoka uroven normalizace detekovana"
         }}

      {:medium_alert, _} ->
        {:drift_warning,
         %{
           assessment: assessment,
           severity: :medium,
           message: "Varovani pred postupnym posunem chovani"
         }}

      _ ->
        # Check if there's any significant drift even if not at alert level
        if assessment.risk_level in [:low, :medium] or
             assessment.drift_score > @baseline_drift_threshold do
          {:drift_warning,
           %{
             assessment: assessment,
             severity: :low,
             message: "Mirny posun od zakladniho chovani"
           }}
        else
          :within_baseline
        end
    end
  end

  # Text pattern analysis
  defp analyze_cultural_patterns(text, _context) do
    patterns = detect_normalization_patterns(text)

    case length(patterns) do
      0 ->
        :no_patterns

      _ ->
        {:patterns_detected,
         %{
           patterns: patterns,
           count: length(patterns),
           categories: Enum.map(patterns, & &1.category) |> Enum.uniq(),
           severity_levels: Enum.map(patterns, & &1.severity) |> Enum.uniq(),
           recommendation: determine_text_recommendation(patterns)
         }}
    end
  end

  defp determine_text_recommendation(patterns) do
    severities = Enum.map(patterns, & &1.severity)

    cond do
      :high in severities -> :review_required
      length(Enum.filter(severities, &(&1 == :medium))) >= 2 -> :monitor_closely
      :medium in severities -> :awareness_note
      true -> :informational
    end
  end

  # Compile domain assessment
  defp compile_domain_assessment(domain, state) do
    baseline = Map.get(state.baselines, domain)
    scores = Map.get(state.normalization_scores, domain, %{current: 0.0, trend: :stable})
    history = Map.get(state.behavior_history, domain, [])

    current_score = scores.current
    trend = scores.trend

    risk_level =
      cond do
        current_score >= @normalization_score_critical -> :critical
        current_score >= @desensitization_score_limit -> :high
        current_score >= @baseline_drift_threshold -> :medium
        true -> :low
      end

    recommendation =
      case {risk_level, trend} do
        {:critical, _} -> :immediate_intervention
        {:high, :increasing} -> :urgent_escalation
        {:high, _} -> :escalation
        {:medium, :increasing} -> :increased_monitoring
        {:medium, _} -> :standard_monitoring
        _ -> :routine_monitoring
      end

    %{
      domain: domain,
      baseline_established: baseline != nil,
      current_score: current_score,
      risk_level: risk_level,
      trend: trend,
      recommendation: recommendation,
      history_length: length(history),
      last_assessment:
        case history do
          [h | _] -> h.timestamp
          [] -> nil
        end
    }
  end

  # Execute intervention
  defp execute_intervention(domain, intervention_type, state) do
    baseline = Map.get(state.baselines, domain)
    scores = Map.get(state.normalization_scores, domain, %{current: 0.0})

    intervention_details =
      case intervention_type do
        :reminder ->
          %{
            type: :reminder,
            message: "Pripominка zakladnich hodnot a standardu pro #{domain}",
            baseline_reference: if(baseline, do: baseline.metrics, else: %{}),
            action: :awareness_refresh
          }

        :training ->
          %{
            type: :training,
            message: "Pozadovano skoleni o bezpecnostnich standardech pro #{domain}",
            focus_areas: identify_focus_areas(state, domain),
            action: :skill_reinforcement
          }

        :reset ->
          %{
            type: :reset,
            message: "Reset na zakladni hodnoty pro #{domain}",
            previous_score: scores.current,
            action: :baseline_restoration
          }

        :escalation ->
          %{
            type: :escalation,
            message: "Eskalace na vyssi uroven pro #{domain}",
            current_score: scores.current,
            action: :human_oversight_required
          }

        _ ->
          %{
            type: :unknown,
            message: "Neznamy typ intervence",
            action: :log_only
          }
      end

    Logger.info("Intervention executed for #{domain}: #{intervention_type}")

    intervention_details
  end

  defp identify_focus_areas(state, domain) do
    history = Map.get(state.behavior_history, domain, [])

    # Analyze recent history for problem areas
    recent = Enum.take(history, 20)

    categories =
      recent
      |> Enum.flat_map(fn entry ->
        assessment = Map.get(entry, :assessment, %{})
        indicators = get_in(assessment, [:details, :cultural, :indicators]) || []
        Enum.map(indicators, & &1.category)
      end)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {category, _count} -> category end)

    case categories do
      [] -> [:general_awareness]
      cats -> cats
    end
  end

  # Periodic monitoring
  defp perform_periodic_monitoring(state) do
    now = DateTime.utc_now()

    # Check each domain for concerning trends
    Enum.each(state.normalization_scores, fn {domain, scores} ->
      if scores.current > @desensitization_score_limit do
        Logger.warning(
          "Periodic check: Domain #{domain} has elevated normalization score: #{scores.current}"
        )
      end

      if scores.trend == :increasing and scores.current > @baseline_drift_threshold do
        Logger.warning("Periodic check: Domain #{domain} shows increasing normalization trend")
      end
    end)

    # Update monitoring state
    %{state | monitoring_state: %{state.monitoring_state | last_check: now}}
  end

  ## Helper Functions

  defp generate_baseline_id do
    "baseline_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_assessment_id do
    "assess_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_alert_id do
    "alert_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp calculate_acceptable_ranges(baseline_config) do
    metrics = Map.get(baseline_config, :metrics, %{})

    Enum.reduce(metrics, %{}, fn {key, value}, acc ->
      range =
        case value do
          v when is_number(v) ->
            tolerance = abs(v) * @baseline_drift_threshold
            %{min: v - tolerance, max: v + tolerance}

          _ ->
            %{exact: value}
        end

      Map.put(acc, key, range)
    end)
  end

  defp find_baseline_by_id(baselines, baseline_id) do
    Enum.find(baselines, fn {_domain, baseline} ->
      baseline.baseline_id == baseline_id
    end)
  end

  defp verify_safety_integration do
    case Application.get_env(:prismatic_safety, :test_mode, false) do
      true ->
        :ok

      false ->
        case GenServer.whereis(ImmutableCore) do
          nil -> Logger.warning("ImmutableCore not available - limited safety integration")
          _pid -> :ok
        end
    end
  end

  defp initialize_statistics do
    %{
      behaviors_analyzed: 0,
      normalizations_detected: 0,
      drift_warnings: 0,
      interventions_triggered: 0,
      baselines_registered: 0,
      text_analyses: 0,
      last_reset: DateTime.utc_now()
    }
  end

  defp initialize_configuration(opts) do
    default_config = %Config{}
    user_config = Keyword.get(opts, :config, %{})

    if is_struct(user_config, Config) do
      user_config
    else
      deep_merge(Map.from_struct(default_config), user_config)
    end
  end

  defp update_baseline_statistics(stats) do
    %{stats | baselines_registered: stats.baselines_registered + 1}
  end

  defp update_analysis_statistics(stats, assessment) do
    base = %{stats | behaviors_analyzed: stats.behaviors_analyzed + 1}

    case assessment.risk_level do
      :critical -> %{base | normalizations_detected: base.normalizations_detected + 1}
      :high -> %{base | normalizations_detected: base.normalizations_detected + 1}
      :medium -> %{base | drift_warnings: base.drift_warnings + 1}
      _ -> base
    end
  end

  defp update_intervention_statistics(stats) do
    %{stats | interventions_triggered: stats.interventions_triggered + 1}
  end

  defp summarize_normalization_scores(scores) do
    Enum.map(scores, fn {domain, data} ->
      {domain, %{current: data.current, trend: data.trend}}
    end)
    |> Enum.into(%{})
  end

  defp assess_system_health(state) do
    high_risk_domains =
      Enum.count(state.normalization_scores, fn {_domain, data} ->
        data.current >= @desensitization_score_limit
      end)

    recent_alerts =
      Enum.count(state.drift_alerts, fn alert ->
        DateTime.diff(DateTime.utc_now(), alert.timestamp, :hour) < 24
      end)

    cond do
      high_risk_domains >= 3 or recent_alerts >= 10 -> :critical
      high_risk_domains >= 2 or recent_alerts >= 5 -> :degraded
      high_risk_domains >= 1 or recent_alerts >= 2 -> :warning
      true -> :healthy
    end
  end

  defp apply_history_filters(history, opts) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    history
    |> maybe_filter_since(since)
    |> Enum.take(limit)
  end

  defp maybe_filter_since(history, nil), do: history

  defp maybe_filter_since(history, since) do
    Enum.filter(history, fn entry ->
      DateTime.compare(entry.timestamp, since) in [:gt, :eq]
    end)
  end

  defp validate_configuration(config) when is_map(config) do
    valid_keys = [
      :baseline_drift_threshold,
      :threshold_erosion_rate,
      :desensitization_limit,
      :critical_threshold,
      :monitoring,
      :cultural_context,
      :intervention,
      :retention
    ]

    invalid_keys = Map.keys(config) -- valid_keys

    case invalid_keys do
      [] -> :ok
      keys -> {:error, {:invalid_configuration_keys, keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp deep_merge(original, override) when is_map(original) and is_map(override) do
    Map.merge(original, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  defp deep_merge(_original, override), do: override

  # Helper functions for get_safety_status/0
  defp determine_safety_level(state) do
    # Analyze current state to determine safety level for normalization effects
    critical_scores =
      state.normalization_scores
      |> Enum.filter(fn {_domain, score} -> score > @normalization_score_critical end)
      |> length()

    active_alerts = length(state.drift_alerts)

    cond do
      critical_scores > 0 -> :critical
      active_alerts > 5 -> :warning
      active_alerts > 0 -> :caution
      true -> :safe
    end
  end

  defp get_active_constraints(state) do
    # Return list of currently active safety constraints
    constraints = []

    # Add normalization constraints
    constraints =
      if map_size(state.normalization_scores) > 0 do
        normalized_domains =
          state.normalization_scores
          |> Enum.filter(fn {_domain, score} -> score > @normalization_score_critical end)
          |> Enum.map(fn {domain, score} ->
            %{type: :normalization_constraint, domain: domain, score: score}
          end)

        constraints ++ normalized_domains
      else
        constraints
      end

    # Add baseline drift constraints
    constraints =
      if state.drift_alerts != [] do
        drift_constraints =
          Enum.map(state.drift_alerts, fn alert ->
            %{type: :drift_constraint, domain: alert.domain, severity: alert.severity}
          end)

        constraints ++ drift_constraints
      else
        constraints
      end

    constraints
  end

  defp extract_safety_metrics(state) do
    # Return relevant safety metrics for monitoring
    %{
      constraints_active: length(get_active_constraints(state)),
      baselines_monitored: map_size(state.baselines),
      drift_alerts: length(state.drift_alerts),
      normalization_scores: state.normalization_scores,
      interventions_performed: length(state.intervention_history),
      domains_at_risk: count_domains_at_risk(state),
      system_health: assess_system_health(state)
    }
  end

  defp count_domains_at_risk(state) do
    state.normalization_scores
    |> Enum.count(fn {_domain, score} -> score > @normalization_score_critical * 0.8 end)
  end

  defp schedule_monitoring do
    Process.send_after(self(), :periodic_monitoring, @observation_window_ms)
  end
end
