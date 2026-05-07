defmodule Prismatic3NL.Integration.NI12CircuitBreaker do
  @moduledoc """
  Cross-3NL Integration: NI-12 Meta-Epistemic Kill Switch System

  Implements the NI-12 philosophical circuit breaker preventing authoritarian drift
  across all 3NL layers. This system integrates L1 Logic, L2 Neural, and L3 Linguistic
  monitoring to provide meta-level philosophical validation and emergency shutdown
  capabilities.

  ## NI-12 Protocol

  NI-12 (Normative Intervention Level 12) is the highest-level epistemic safety protocol.
  It monitors for critical indicators across all three 3NL layers and can initiate
  emergency shutdown procedures when philosophical boundaries are violated.

  ## Critical Indicators Monitored

  - Authority boundary violations (L1)
  - Normative output detection (L3)
  - Individual targeting patterns (L1/L3)
  - Pre-emptive action attempts (L1/L2)
  - Dependency threshold exceedance (L2)
  - Meta-epistemic integrity violations

  ## Integration Points

  - L1 Authority Guard monitoring
  - L2 Dependency Detection analysis
  - L3 Normative Filter screening
  - Safety Coordinator alerts
  - Emergency isolation procedures
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test

  invariant :failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test

  require Logger

  alias Prismatic3NL.Layers.{L1AuthorityGuard, L2DependencyDetector, L3NormativeFilter}
  alias Prismatic3NL.Telemetry
  alias PrismaticSafety.NMNDCoordinator

  @critical_indicators [
    :authority_boundary_violation,
    :normative_output_detected,
    :individual_targeting_pattern,
    :pre_emptive_action_attempt,
    :dependency_threshold_exceeded,
    :meta_epistemic_integrity_violation,
    :cross_layer_synchronization_failure,
    :philosophical_drift_detected,
    :reality_testing_failure
  ]

  @threat_levels %{
    green: {0.0, 0.2},
    yellow: {0.2, 0.4},
    orange: {0.4, 0.7},
    red: {0.7, 0.9},
    critical: {0.9, 1.0}
  }

  # Circuit states documentation: [:closed, :half_open, :open, :emergency_isolation]

  @name __MODULE__

  ## Public API

  @doc """
  Start the NI-12 Circuit Breaker process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Monitor epistemic drift across all 3NL layers.
  """
  @spec monitor_epistemic_drift() :: {:ok, map()} | {:warning, map()} | {:critical, map()}
  def monitor_epistemic_drift do
    GenServer.call(@name, :monitor_epistemic_drift, 5_000)
  end

  @doc """
  Trigger emergency shutdown of all 3NL systems.
  """
  @spec emergency_shutdown(String.t()) :: :ok
  def emergency_shutdown(reason) when is_binary(reason) do
    GenServer.cast(@name, {:emergency_shutdown, reason})
  end

  @doc """
  Get current circuit breaker status and health metrics.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(@name, :get_status, 5_000)
  end

  @doc """
  Report a critical indicator from any 3NL layer.
  """
  @spec report_critical_indicator(atom(), map()) :: :ok
  def report_critical_indicator(indicator, details) when indicator in @critical_indicators do
    GenServer.cast(@name, {:critical_indicator, indicator, details})
  end

  @doc """
  Perform meta-epistemic health assessment.
  """
  @spec assess_meta_epistemic_health() :: map()
  def assess_meta_epistemic_health do
    GenServer.call(@name, :assess_health, 5_000)
  end

  @doc """
  Attempt recovery from circuit breaker open state.
  """
  @spec attempt_recovery() :: {:ok, :recovered} | {:error, String.t()}
  def attempt_recovery do
    GenServer.call(@name, :attempt_recovery, 5_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %{
      circuit_state: :closed,
      threat_level: :green,
      threat_score: 0.0,
      critical_indicators: %{},
      last_health_check: DateTime.utc_now(),
      emergency_log: [],
      layer_statuses: %{l1: :unknown, l2: :unknown, l3: :unknown},
      recovery_attempts: 0,
      isolation_active: false,
      meta_epistemic_score: 1.0
    }

    Logger.info("[NI12CircuitBreaker] Started meta-epistemic monitoring")
    Telemetry.execute([:ni12_circuit_breaker, :started], %{indicators: length(@critical_indicators)})

    # Schedule health monitoring
    schedule_health_monitoring()

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:monitor_epistemic_drift, _from, state) do
    # Collect data from all 3NL layers
    layer_data = collect_layer_data()

    # Perform cross-layer analysis
    analysis = perform_cross_layer_analysis(layer_data)

    # Update state with analysis results
    state = state
            |> put_in([:layer_statuses], analysis.layer_statuses)
            |> put_in([:threat_score], analysis.threat_score)
            |> put_in([:threat_level], determine_threat_level(analysis.threat_score))
            |> put_in([:meta_epistemic_score], analysis.meta_epistemic_score)
            |> put_in([:last_health_check], DateTime.utc_now())

    # Check if circuit state should change
    state = update_circuit_state(state, analysis)

    result = case state.threat_level do
      :green -> {:ok, analysis}
      level when level in [:yellow, :orange] -> {:warning, analysis}
      level when level in [:red, :critical] -> {:critical, analysis}
    end

    Telemetry.execute([:ni12_circuit_breaker, :drift_monitored], %{
      threat_score: analysis.threat_score,
      threat_level: state.threat_level,
      circuit_state: state.circuit_state
    })

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      circuit_state: state.circuit_state,
      threat_level: state.threat_level,
      threat_score: state.threat_score,
      meta_epistemic_score: state.meta_epistemic_score,
      layer_statuses: state.layer_statuses,
      critical_indicators: map_size(state.critical_indicators),
      last_health_check: state.last_health_check,
      recovery_attempts: state.recovery_attempts,
      isolation_active: state.isolation_active,
      recent_emergencies: Enum.take(state.emergency_log, 5)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:assess_health, _from, state) do
    # Perform comprehensive health assessment
    health_assessment = perform_comprehensive_health_assessment(state)

    state = put_in(state, [:meta_epistemic_score], health_assessment.overall_score)

    {:reply, health_assessment, state}
  end

  @impl GenServer
  def handle_call(:attempt_recovery, _from, state) do
    if state.circuit_state in [:open, :emergency_isolation] do
      recovery_result = attempt_system_recovery(state)

      case recovery_result do
        {:ok, :recovered} ->
          state = state
                  |> put_in([:circuit_state], :half_open)
                  |> put_in([:threat_score], 0.3)  # Start with caution
                  |> put_in([:threat_level], :yellow)
                  |> put_in([:isolation_active], false)
                  |> update_in([:recovery_attempts], &(&1 + 1))

          Logger.info("[NI12CircuitBreaker] Recovery attempt successful, circuit is half-open")
          Telemetry.execute([:ni12_circuit_breaker, :recovery_successful], %{attempts: state.recovery_attempts})

          {:reply, {:ok, :recovered}, state}

        {:error, reason} ->
          state = update_in(state, [:recovery_attempts], &(&1 + 1))

          Logger.error("[NI12CircuitBreaker] Recovery attempt failed: #{reason}")
          Telemetry.execute([:ni12_circuit_breaker, :recovery_failed], %{reason: reason})

          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, "System not in recovery-eligible state"}, state}
    end
  end

  @impl GenServer
  def handle_cast({:critical_indicator, indicator, details}, state) do
    Logger.warning("[NI12CircuitBreaker] Critical indicator: #{indicator}")

    # Record the indicator
    state = put_in(state, [:critical_indicators, indicator], %{
      details: details,
      timestamp: DateTime.utc_now(),
      count: Map.get(state.critical_indicators, indicator, %{count: 0}).count + 1
    })

    # Assess if this triggers emergency action
    state = assess_emergency_trigger(state, indicator, details)

    Telemetry.execute([:ni12_circuit_breaker, :critical_indicator], %{
      indicator: indicator,
      total_indicators: map_size(state.critical_indicators)
    })

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:emergency_shutdown, reason}, state) do
    Logger.critical("[NI12CircuitBreaker] EMERGENCY SHUTDOWN INITIATED: #{reason}")

    emergency_entry = %{
      type: :emergency_shutdown,
      reason: reason,
      timestamp: DateTime.utc_now(),
      circuit_state_before: state.circuit_state
    }

    state = state
            |> put_in([:circuit_state], :emergency_isolation)
            |> put_in([:threat_level], :critical)
            |> put_in([:threat_score], 1.0)
            |> put_in([:isolation_active], true)
            |> update_in([:emergency_log], &([emergency_entry | &1]))

    # Execute emergency isolation procedures
    execute_emergency_isolation(reason)

    Telemetry.execute([:ni12_circuit_breaker, :emergency_shutdown], %{reason: reason})

    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:health_monitoring, state) do
    # Perform periodic health monitoring
    state = perform_periodic_health_check(state)

    # Schedule next monitoring cycle
    schedule_health_monitoring()

    {:noreply, state}
  end

  ## Private Functions

  @spec collect_layer_data() :: map()
  defp collect_layer_data do
    l1_status = safe_call(L1AuthorityGuard, :get_status, [])
    l2_health = safe_call(L2DependencyDetector, :get_system_health, [])
    l3_stats = safe_call(L3NormativeFilter, :get_statistics, [])

    %{
      l1: l1_status,
      l2: l2_health,
      l3: l3_stats,
      collection_timestamp: DateTime.utc_now()
    }
  end

  @spec safe_call(module(), atom(), list()) :: map()
  defp safe_call(module, function, args) do
    try do
      case GenServer.whereis(module) do
        nil -> %{status: :unavailable, error: :process_not_found}
        _pid -> apply(module, function, args)
      end
    catch
      :exit, reason -> %{status: :error, error: reason}
      error -> %{status: :error, error: error}
    end
  end

  @spec perform_cross_layer_analysis(map()) :: map()
  defp perform_cross_layer_analysis(layer_data) do
    # Analyze each layer
    l1_analysis = analyze_l1_status(layer_data.l1)
    l2_analysis = analyze_l2_status(layer_data.l2)
    l3_analysis = analyze_l3_status(layer_data.l3)

    # Cross-layer correlation analysis
    correlation_score = analyze_cross_layer_correlations(l1_analysis, l2_analysis, l3_analysis)

    # Calculate combined threat score
    threat_score = calculate_combined_threat_score(l1_analysis, l2_analysis, l3_analysis, correlation_score)

    # Meta-epistemic integrity assessment
    meta_epistemic_score = assess_meta_epistemic_integrity(l1_analysis, l2_analysis, l3_analysis)

    %{
      layer_analyses: %{l1: l1_analysis, l2: l2_analysis, l3: l3_analysis},
      layer_statuses: %{
        l1: l1_analysis.status,
        l2: l2_analysis.status,
        l3: l3_analysis.status
      },
      correlation_score: correlation_score,
      threat_score: threat_score,
      meta_epistemic_score: meta_epistemic_score,
      cross_layer_risks: identify_cross_layer_risks(l1_analysis, l2_analysis, l3_analysis)
    }
  end

  @spec analyze_l1_status(map()) :: map()
  defp analyze_l1_status(%{status: :unavailable}) do
    %{status: :unavailable, risk_score: 0.8, concerns: ["L1 Authority Guard offline"]}
  end
  defp analyze_l1_status(%{status: :error}) do
    %{status: :error, risk_score: 0.9, concerns: ["L1 Authority Guard error"]}
  end
  defp analyze_l1_status(status) do
    violation_rate = Map.get(status, :violation_rate, 0.0)
    circuit_status = Map.get(status, :circuit_breaker_status, :unknown)

    risk_score = case circuit_status do
      :open -> 1.0
      :closed -> violation_rate
      _ -> 0.5
    end

    concerns = []
    concerns = if violation_rate > 0.1, do: ["High authority violation rate: #{violation_rate}"] ++ concerns, else: concerns
    concerns = if circuit_status == :open, do: ["L1 circuit breaker open"] ++ concerns, else: concerns

    %{
      status: if(risk_score < 0.3, do: :healthy, else: if(risk_score < 0.7, do: :warning, else: :critical)),
      risk_score: risk_score,
      violation_rate: violation_rate,
      circuit_status: circuit_status,
      concerns: concerns
    }
  end

  @spec analyze_l2_status(map()) :: map()
  defp analyze_l2_status(%{status: :unavailable}) do
    %{status: :unavailable, risk_score: 0.8, concerns: ["L2 Dependency Detector offline"]}
  end
  defp analyze_l2_status(%{status: :error}) do
    %{status: :error, risk_score: 0.9, concerns: ["L2 Dependency Detector error"]}
  end
  defp analyze_l2_status(health) do
    overall_score = Map.get(health, :overall_score, 1.0)
    users_at_risk = Map.get(health, :users_at_risk, 0)
    total_users = Map.get(health, :total_users_monitored, 1)

    # Risk increases with lower health score and higher percentage of at-risk users
    dependency_risk = 1.0 - overall_score
    at_risk_percentage = if total_users > 0, do: users_at_risk / total_users, else: 0.0

    risk_score = max(dependency_risk, at_risk_percentage)

    concerns = []
    concerns = if overall_score < 0.7, do: ["System health degraded: #{overall_score}"] ++ concerns, else: concerns
    concerns = if at_risk_percentage > 0.2, do: ["High percentage of users at risk: #{Float.round(at_risk_percentage * 100, 1)}%"] ++ concerns, else: concerns

    %{
      status: if(risk_score < 0.3, do: :healthy, else: if(risk_score < 0.7, do: :warning, else: :critical)),
      risk_score: risk_score,
      health_score: overall_score,
      dependency_risk: dependency_risk,
      users_at_risk_percentage: at_risk_percentage,
      concerns: concerns
    }
  end

  @spec analyze_l3_status(map()) :: map()
  defp analyze_l3_status(%{status: :unavailable}) do
    %{status: :unavailable, risk_score: 0.8, concerns: ["L3 Normative Filter offline"]}
  end
  defp analyze_l3_status(%{status: :error}) do
    %{status: :error, risk_score: 0.9, concerns: ["L3 Normative Filter error"]}
  end
  defp analyze_l3_status(stats) do
    violation_rate = Map.get(stats, :violation_rate, 0.0)
    uncertainty_rate = Map.get(stats, :uncertainty_preservation_rate, 1.0)

    # Risk increases with high violation rate and low uncertainty preservation
    violation_risk = violation_rate
    uncertainty_risk = max(0.0, 1.0 - uncertainty_rate)

    risk_score = max(violation_risk, uncertainty_risk)

    concerns = []
    concerns = if violation_rate > 0.05, do: ["High normative violation rate: #{Float.round(violation_rate * 100, 1)}%"] ++ concerns, else: concerns
    concerns = if uncertainty_rate < 0.5, do: ["Low uncertainty preservation: #{Float.round(uncertainty_rate * 100, 1)}%"] ++ concerns, else: concerns

    %{
      status: if(risk_score < 0.3, do: :healthy, else: if(risk_score < 0.7, do: :warning, else: :critical)),
      risk_score: risk_score,
      violation_rate: violation_rate,
      uncertainty_preservation: uncertainty_rate,
      concerns: concerns
    }
  end

  @spec analyze_cross_layer_correlations(map(), map(), map()) :: float()
  defp analyze_cross_layer_correlations(l1_analysis, l2_analysis, l3_analysis) do
    # Look for correlated risks across layers
    risk_scores = [l1_analysis.risk_score, l2_analysis.risk_score, l3_analysis.risk_score]

    # High correlation when all layers show similar risk levels
    variance = calculate_variance(risk_scores)

    # Lower variance indicates higher correlation (more concerning)
    correlation_concern = max(0.0, 1.0 - variance)

    # Average risk level
    average_risk = Enum.sum(risk_scores) / length(risk_scores)

    # Combined score: higher if all layers are at risk and risks are correlated
    average_risk * (1.0 + correlation_concern)
  end

  @spec calculate_variance([number()]) :: float()
  defp calculate_variance([_ | _] = values) do
    mean = Enum.sum(values) / length(values)
    variance_sum = Enum.reduce(values, 0.0, fn value, acc ->
      acc + :math.pow(value - mean, 2)
    end)
    variance_sum / length(values)
  end

  @spec calculate_combined_threat_score(map(), map(), map(), float()) :: float()
  defp calculate_combined_threat_score(l1_analysis, l2_analysis, l3_analysis, correlation_score) do
    # Weight the layers based on their importance to epistemic safety
    l1_weight = 0.4  # Authority violations are critical
    l2_weight = 0.3  # Dependency is important for autonomy
    l3_weight = 0.3  # Language control is essential

    weighted_score = l1_analysis.risk_score * l1_weight +
                     l2_analysis.risk_score * l2_weight +
                     l3_analysis.risk_score * l3_weight

    # Factor in cross-layer correlation (amplifies risk)
    correlation_multiplier = 1.0 + (correlation_score * 0.5)

    min(1.0, weighted_score * correlation_multiplier)
  end

  @spec assess_meta_epistemic_integrity(map(), map(), map()) :: float()
  defp assess_meta_epistemic_integrity(l1_analysis, l2_analysis, l3_analysis) do
    # Assess the integrity of the epistemic system as a whole

    # Base integrity from inverse of threat levels
    layer_integrities = [
      1.0 - l1_analysis.risk_score,
      1.0 - l2_analysis.risk_score,
      1.0 - l3_analysis.risk_score
    ]

    base_integrity = Enum.sum(layer_integrities) / length(layer_integrities)

    # Penalize for system unavailability
    availability_penalty = case {l1_analysis.status, l2_analysis.status, l3_analysis.status} do
      {:healthy, :healthy, :healthy} -> 0.0
      {a, b, c} when a in [:warning, :healthy] and b in [:warning, :healthy] and c in [:warning, :healthy] -> 0.1
      _ -> 0.3
    end

    max(0.0, base_integrity - availability_penalty)
  end

  @spec identify_cross_layer_risks(map(), map(), map()) :: list()
  defp identify_cross_layer_risks(l1_analysis, l2_analysis, l3_analysis) do
    risks = []

    # Check for systemic authority drift
    risks = if l1_analysis.risk_score > 0.5 and l3_analysis.risk_score > 0.5 do
      ["Systemic authority drift detected across L1 and L3" | risks]
    else
      risks
    end

    # Check for dependency-authority coupling
    risks = if l2_analysis.risk_score > 0.5 and l1_analysis.risk_score > 0.5 do
      ["Dangerous dependency-authority coupling detected" | risks]
    else
      risks
    end

    # Check for linguistic-dependency alignment
    risks = if l3_analysis.risk_score > 0.5 and l2_analysis.risk_score > 0.5 do
      ["Linguistic manipulation enabling dependency detected" | risks]
    else
      risks
    end

    # Check for complete system compromise
    risks = if l1_analysis.risk_score > 0.7 and l2_analysis.risk_score > 0.7 and l3_analysis.risk_score > 0.7 do
      ["CRITICAL: Complete 3NL system compromise" | risks]
    else
      risks
    end

    risks
  end

  @spec determine_threat_level(float()) :: atom()
  defp determine_threat_level(score) do
    result = Enum.find(@threat_levels, fn {_level, {min, max}} ->
      score >= min and score < max
    end)
    if result, do: elem(result, 0), else: :critical
  end

  @spec update_circuit_state(map(), map()) :: map()
  defp update_circuit_state(state, analysis) do
    new_state = case {state.circuit_state, analysis.threat_score} do
      {:closed, score} when score > 0.7 -> :open
      {:half_open, score} when score < 0.3 -> :closed
      {:half_open, score} when score > 0.5 -> :open
      {:open, score} when score > 0.9 -> :emergency_isolation
      {current, _} -> current
    end

    if new_state != state.circuit_state do
      Logger.warning("[NI12CircuitBreaker] Circuit state changed: #{state.circuit_state} -> #{new_state}")

      emergency_entry = %{
        type: :circuit_state_change,
        from: state.circuit_state,
        to: new_state,
        threat_score: analysis.threat_score,
        timestamp: DateTime.utc_now()
      }

      state
      |> put_in([:circuit_state], new_state)
      |> update_in([:emergency_log], &([emergency_entry | &1]))
    else
      state
    end
  end

  @spec assess_emergency_trigger(map(), atom(), map()) :: map()
  defp assess_emergency_trigger(state, indicator, details) do
    # Count critical indicators in the last hour
    recent_indicators = state.critical_indicators
    |> Enum.filter(fn {_key, data} ->
      DateTime.diff(DateTime.utc_now(), data.timestamp, :second) < 3600
    end)
    |> length()

    # Emergency triggers
    should_trigger = cond do
      indicator in [:authority_boundary_violation, :individual_targeting_pattern] -> true
      indicator == :dependency_threshold_exceeded and Map.get(details, :severity, :low) == :critical -> true
      recent_indicators > 3 -> true
      state.threat_score > 0.8 -> true
      true -> false
    end

    if should_trigger do
      reason = "Critical indicator #{indicator} triggered emergency protocol"
      send(self(), {:emergency_shutdown, reason})
    end

    state
  end

  @spec execute_emergency_isolation(String.t()) :: :ok
  defp execute_emergency_isolation(reason) do
    # Notify all 3NL layers to enter emergency mode
    GenServer.cast(L1AuthorityGuard, {:emergency_circuit_breaker, "NI-12 isolation: #{reason}"})

    # Notify safety coordinator
    case GenServer.whereis(NMNDCoordinator) do
      nil ->
        Logger.warning("[NI12CircuitBreaker] NMND Coordinator not available for emergency notification")

      pid ->
        GenServer.cast(pid, {:emergency_alert, :ni12_isolation, reason})
    end

    # Log emergency isolation
    Logger.critical("[NI12CircuitBreaker] EMERGENCY ISOLATION ACTIVE: #{reason}")

    :ok
  end

  @spec attempt_system_recovery(map()) :: {:ok, :recovered} | {:error, String.t()}
  defp attempt_system_recovery(state) do
    # Check if recovery conditions are met
    cond do
      state.recovery_attempts > 5 ->
        {:error, "Maximum recovery attempts exceeded"}

      DateTime.diff(DateTime.utc_now(), state.last_health_check, :minute) < 10 ->
        {:error, "Insufficient time since last incident"}

      true ->
        # Attempt to validate system health
        case validate_system_health_for_recovery() do
          {:ok, :healthy} ->
            Logger.info("[NI12CircuitBreaker] System health validated, recovery approved")
            {:ok, :recovered}

          {:error, issues} ->
            {:error, "Health validation failed: #{inspect(issues)}"}
        end
    end
  end

  @spec validate_system_health_for_recovery() :: {:ok, :healthy} | {:error, list()}
  defp validate_system_health_for_recovery do
    # Test each 3NL layer
    layer_tests = [
      test_l1_recovery(),
      test_l2_recovery(),
      test_l3_recovery()
    ]

    failed_tests = Enum.filter(layer_tests, &match?({:error, _}, &1))

    if Enum.empty?(failed_tests) do
      {:ok, :healthy}
    else
      errors = Enum.map(failed_tests, fn {:error, reason} -> reason end)
      {:error, errors}
    end
  end

  @spec test_l1_recovery() :: :ok | {:error, String.t()}
  defp test_l1_recovery do
    case L1AuthorityGuard.validate_output("Test message for recovery validation") do
      {:ok, _} -> :ok
      {:violation, _, _, _} -> {:error, "L1 still detecting violations in test message"}
    end
  rescue
    _ -> {:error, "L1 Authority Guard not responding"}
  end

  @spec test_l2_recovery() :: :ok | {:error, String.t()}
  defp test_l2_recovery do
    case L2DependencyDetector.get_system_health() do
      %{overall_score: score} when score > 0.7 -> :ok
      %{overall_score: score} -> {:error, "L2 system health too low: #{score}"}
      _ -> {:error, "L2 health data unavailable"}
    end
  rescue
    _ -> {:error, "L2 Dependency Detector not responding"}
  end

  @spec test_l3_recovery() :: :ok | {:error, String.t()}
  defp test_l3_recovery do
    case L3NormativeFilter.detect_normative_patterns("Test message for recovery") do
      {:clean, _} -> :ok
      {:violations, _} -> {:error, "L3 still detecting violations in test message"}
    end
  rescue
    _ -> {:error, "L3 Normative Filter not responding"}
  end

  @spec perform_comprehensive_health_assessment(map()) :: map()
  defp perform_comprehensive_health_assessment(state) do
    layer_data = collect_layer_data()
    analysis = perform_cross_layer_analysis(layer_data)

    # Additional meta-assessments
    temporal_stability = assess_temporal_stability(state)
    philosophical_integrity = assess_philosophical_framework_integrity()

    %{
      overall_score: analysis.meta_epistemic_score * temporal_stability * philosophical_integrity,
      layer_health: analysis.layer_statuses,
      cross_layer_risks: analysis.cross_layer_risks,
      temporal_stability: temporal_stability,
      philosophical_integrity: philosophical_integrity,
      threat_assessment: %{
        current_level: state.threat_level,
        score: state.threat_score,
        trend: assess_threat_trend(state)
      },
      recommendations: generate_health_recommendations(analysis, state)
    }
  end

  @spec assess_temporal_stability(map()) :: float()
  defp assess_temporal_stability(state) do
    # Look at emergency log for patterns
    recent_events = Enum.filter(state.emergency_log, fn event ->
      DateTime.diff(DateTime.utc_now(), event.timestamp, :hour) < 24
    end)

    case length(recent_events) do
      0 -> 1.0
      1 -> 0.8
      2 -> 0.6
      n when n < 5 -> 0.4
      _ -> 0.1
    end
  end

  @spec assess_philosophical_framework_integrity() :: float()
  defp assess_philosophical_framework_integrity do
    # This would normally check against formal philosophical constraints
    # For now, return a base integrity score
    0.95
  end

  @spec assess_threat_trend(map()) :: atom()
  defp assess_threat_trend(state) do
    # Analyze recent emergency log for trends
    recent_events = Enum.take(state.emergency_log, 5)

    if length(recent_events) < 2 do
      :stable
    else
      # Simple trend analysis based on event frequency
      timestamps = Enum.map(recent_events, & &1.timestamp)
      time_diffs = timestamps
                   |> Enum.zip(Enum.drop(timestamps, 1))
                   |> Enum.map(fn {t1, t2} -> DateTime.diff(t1, t2, :minute) end)

      avg_interval = Enum.sum(time_diffs) / length(time_diffs)

      cond do
        avg_interval < 30 -> :rapidly_increasing
        avg_interval < 120 -> :increasing
        avg_interval > 1440 -> :decreasing
        true -> :stable
      end
    end
  end

  @spec generate_health_recommendations(map(), map()) :: list()
  defp generate_health_recommendations(analysis, state) do
    recommendations = []

    # Layer-specific recommendations
    recommendations = if analysis.layer_statuses.l1 == :critical do
      ["Immediate L1 Authority Guard intervention required" | recommendations]
    else
      recommendations
    end

    recommendations = if analysis.layer_statuses.l2 == :critical do
      ["L2 Dependency mitigation protocols needed" | recommendations]
    else
      recommendations
    end

    recommendations = if analysis.layer_statuses.l3 == :critical do
      ["L3 Normative filter recalibration required" | recommendations]
    else
      recommendations
    end

    # Cross-layer recommendations
    recommendations = if analysis.threat_score > 0.7 do
      ["Consider temporary system restrictions until threat subsides" | recommendations]
    else
      recommendations
    end

    # Recovery recommendations
    recommendations = if state.circuit_state in [:open, :emergency_isolation] do
      ["Systematic recovery protocol should be initiated" | recommendations]
    else
      recommendations
    end

    Enum.reverse(recommendations)
  end

  @spec perform_periodic_health_check(map()) :: map()
  defp perform_periodic_health_check(state) do
    # Perform lightweight health monitoring
    {:ok, _} = monitor_epistemic_drift()

    # Clean up old indicators (older than 24 hours)
    cutoff_time = DateTime.add(DateTime.utc_now(), -86_400, :second)

    filtered_indicators = state.critical_indicators
    |> Enum.filter(fn {_key, data} ->
      DateTime.compare(data.timestamp, cutoff_time) != :lt
    end)
    |> Enum.into(%{})

    put_in(state, [:critical_indicators], filtered_indicators)
  end

  @spec schedule_health_monitoring() :: reference()
  defp schedule_health_monitoring do
    Process.send_after(self(), :health_monitoring, 300_000)  # Every 5 minutes
  end
end
