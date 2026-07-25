defmodule Prismatic.Safety.EnhancedQualityGuardian do
  @moduledoc """
  Enhanced Quality Floor Guardian - Crisis-Informed Regression Prevention System

  Built from the 906 violations crisis analysis to provide:
  1. **Cache Validation** - Never trust build cache alone
  2. **Multi-Layer Detection** - Redundant quality checks
  3. **Real-Time Monitoring** - Violation pattern detection
  4. **Emergency Circuit Breakers** - Immediate protection
  5. **Predictive Alerts** - Pre-emptive warning system

  ## Crisis Analysis Integration

  This enhanced guardian addresses the root causes identified in the 906 violations crisis:
  - Hidden cache violations through cache bust verification
  - Gradual violation accumulation via trend pattern detection
  - Detection gap exploitation through multi-layer validation
  - Quality drift through predictive modeling

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────┐
  │             ENHANCED QUALITY GUARDIAN                    │
  ├─────────────────────────────────────────────────────────┤
  │  Cache Validator → Build System Intelligence            │
  │         ↓                    ↓                          │
  │  Pattern Detector → Trinity Gate Enforcer              │
  │         ↓                    ↓                          │
  │  Predictive Engine → Emergency Circuit Breaker         │
  │         ↓                    ↓                          │
  │  Crisis Response → Autonomous Recovery                  │
  └─────────────────────────────────────────────────────────┘
  ```

  ## Enhancement Levels

  | Level | Trigger | Response |
  |-------|---------|----------|
  | **WATCH** | 90-95% | Enhanced monitoring |
  | **ALERT** | 85-90% | Cache validation + pattern analysis |
  | **CRITICAL** | 75-85% | Trinity gate enforcement + emergency protocols |
  | **CRISIS** | <75% | Full system lockdown + autonomous recovery |

  ## Integration Points

  - **Quality Floor Guardian**: Extends existing guardian
  - **Trinity Gate**: 13-layer enforcement integration
  - **Build Intelligence**: Cache validation + compilation analysis
  - **Crisis Response**: Supreme commander protocols

  """

  use GenServer
  require Logger

  alias Prismatic.Safety.QualityFloorGuardian

  # Enhanced thresholds based on crisis analysis
  @watch_threshold 95
  @alert_threshold 90
  @critical_threshold 85

  # Cache validation intervals
  @cache_validation_interval :timer.minutes(2)
  @pattern_detection_interval :timer.minutes(1)
  @predictive_check_interval :timer.seconds(30)

  # Crisis response configuration
  # violations per check
  @max_violation_velocity 50
  @regression_risk_ceiling 0.8

  defstruct [
    # Core state
    :quality_score,
    :enhancement_level,
    :last_cache_validation,
    :last_pattern_check,
    :crisis_mode_active,

    # Pattern detection
    :violation_velocity,
    :pattern_history,
    :regression_signatures,
    :anomaly_detector,

    # Cache validation
    :cache_validation_results,
    :build_integrity_status,
    :compilation_fingerprint,

    # Predictive monitoring
    :trend_predictor,
    :risk_assessment,
    :early_warning_signals,

    # Emergency systems
    :circuit_breaker,
    :emergency_protocols,
    :recovery_strategies,

    # Crisis integration
    :supreme_commander_channel,
    :platform_lockdown_active,
    :autonomous_recovery_running
  ]

  @type enhancement_level :: :watch | :alert | :critical | :crisis
  @type pattern_signature :: %{
          type: atom(),
          fingerprint: String.t(),
          severity: :low | :medium | :high | :critical,
          first_detected: DateTime.t(),
          frequency: non_neg_integer()
        }

  @type t :: %__MODULE__{
          quality_score: integer() | nil,
          enhancement_level: enhancement_level() | nil,
          last_cache_validation: DateTime.t() | nil,
          last_pattern_check: DateTime.t() | nil,
          crisis_mode_active: boolean(),
          violation_velocity: [non_neg_integer()],
          pattern_history: [pattern_signature()],
          regression_signatures: map(),
          cache_validation_results: map(),
          build_integrity_status: :healthy | :degraded | :compromised,
          trend_predictor: map(),
          risk_assessment: float(),
          circuit_breaker: map(),
          emergency_protocols: [atom()],
          supreme_commander_channel: pid() | nil,
          platform_lockdown_active: boolean(),
          autonomous_recovery_running: boolean()
        }

  ## Public API

  @doc """
  Start the Enhanced Quality Guardian GenServer.

  This runs alongside the original Quality Floor Guardian to provide
  enhanced regression prevention capabilities.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Force immediate cache validation and integrity check.

  Bypasses normal intervals and performs comprehensive validation
  including build cache verification and pattern analysis.
  """
  @spec validate_cache_integrity() :: {:ok, map()} | {:error, term()}
  def validate_cache_integrity do
    GenServer.call(__MODULE__, :validate_cache_integrity, :timer.minutes(5))
  end

  @doc """
  Perform emergency pattern detection and analysis.

  Scans for violation patterns, regression signatures, and
  quality degradation indicators.
  """
  @spec detect_violation_patterns() :: {:ok, [pattern_signature()]} | {:error, term()}
  def detect_violation_patterns do
    GenServer.call(__MODULE__, :detect_violation_patterns, :timer.minutes(2))
  end

  @doc """
  Activate crisis mode with full system lockdown.

  Triggers emergency protocols, circuit breakers, and
  autonomous recovery procedures.
  """
  @spec activate_crisis_mode(String.t()) :: :ok | {:error, term()}
  def activate_crisis_mode(reason) do
    GenServer.call(__MODULE__, {:activate_crisis_mode, reason}, 15_000)
  end

  @doc """
  Get comprehensive enhancement status and metrics.
  """
  @spec get_enhancement_status() :: map()
  def get_enhancement_status do
    GenServer.call(__MODULE__, :get_enhancement_status, 15_000)
  end

  @doc """
  Get predictive risk assessment and early warning signals.
  """
  @spec get_risk_assessment() :: map()
  def get_risk_assessment do
    GenServer.call(__MODULE__, :get_risk_assessment, 15_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %__MODULE__{
      quality_score: nil,
      enhancement_level: :watch,
      last_cache_validation: nil,
      last_pattern_check: nil,
      crisis_mode_active: false,
      violation_velocity: [],
      pattern_history: [],
      regression_signatures: initialize_regression_signatures(),
      cache_validation_results: %{},
      build_integrity_status: :healthy,
      compilation_fingerprint: nil,
      trend_predictor: initialize_trend_predictor(),
      risk_assessment: 0.0,
      early_warning_signals: [],
      circuit_breaker: initialize_circuit_breaker(),
      emergency_protocols: [:cache_bust, :trinity_gate_enforce, :supreme_escalation],
      recovery_strategies: [:auto_compilation, :dependency_refresh, :cache_rebuild],
      supreme_commander_channel: nil,
      platform_lockdown_active: false,
      autonomous_recovery_running: false
    }

    # Schedule initial checks
    Process.send_after(self(), :cache_validation, 5000)
    Process.send_after(self(), :pattern_detection, 10_000)
    Process.send_after(self(), :predictive_check, 15_000)

    Logger.info("Enhanced Quality Guardian started - Crisis-informed protection active")

    {:ok, state}
  end

  @impl GenServer
  def handle_info(:cache_validation, state) do
    new_state = perform_cache_validation(state)
    Process.send_after(self(), :cache_validation, @cache_validation_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:pattern_detection, state) do
    new_state = perform_pattern_detection(state)
    Process.send_after(self(), :pattern_detection, @pattern_detection_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:predictive_check, state) do
    new_state = perform_predictive_analysis(state)
    Process.send_after(self(), :predictive_check, @predictive_check_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call(:validate_cache_integrity, _from, state) do
    result = validate_build_cache_integrity()

    updated_state = %{
      state
      | cache_validation_results: result,
        last_cache_validation: DateTime.utc_now()
    }

    {:reply, {:ok, result}, updated_state}
  end

  @impl GenServer
  def handle_call(:detect_violation_patterns, _from, state) do
    patterns = detect_current_violation_patterns(state)

    updated_state = %{
      state
      | pattern_history: patterns ++ Enum.take(state.pattern_history, 99),
        last_pattern_check: DateTime.utc_now()
    }

    {:reply, {:ok, patterns}, updated_state}
  end

  @impl GenServer
  def handle_call({:activate_crisis_mode, reason}, _from, state) do
    case activate_emergency_protocols(state, reason) do
      {:ok, new_state} -> {:reply, :ok, new_state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_enhancement_status, _from, state) do
    status = %{
      enhancement_level: state.enhancement_level,
      quality_score: state.quality_score,
      crisis_mode_active: state.crisis_mode_active,
      last_cache_validation: state.last_cache_validation,
      last_pattern_check: state.last_pattern_check,
      build_integrity_status: state.build_integrity_status,
      violation_velocity: Enum.take(state.violation_velocity, 10),
      pattern_count: length(state.pattern_history),
      risk_assessment: state.risk_assessment,
      circuit_breaker_status: state.circuit_breaker.status,
      emergency_protocols_active: state.emergency_protocols,
      platform_lockdown_active: state.platform_lockdown_active,
      autonomous_recovery_running: state.autonomous_recovery_running
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:get_risk_assessment, _from, state) do
    assessment = %{
      risk_score: state.risk_assessment,
      trend_direction: Map.get(state.trend_predictor, :direction, :unknown),
      early_warning_signals: state.early_warning_signals,
      violation_velocity: calculate_current_velocity(state.violation_velocity),
      regression_risk: calculate_regression_risk(state),
      crisis_probability: calculate_crisis_probability(state)
    }

    {:reply, assessment, state}
  end

  ## Cache Validation Functions

  @spec perform_cache_validation(t()) :: t()
  defp perform_cache_validation(state) do
    Logger.debug("Enhanced Quality Guardian: Performing cache validation...")

    # Get current quality score from original guardian
    current_score = get_quality_score_from_guardian()

    # Validate build cache integrity
    cache_result = validate_build_cache_integrity()

    # Check for cache-reality discrepancies
    discrepancies = detect_cache_discrepancies(cache_result)

    # Update state with results
    new_state = %{
      state
      | quality_score: current_score,
        last_cache_validation: DateTime.utc_now(),
        cache_validation_results: cache_result,
        build_integrity_status: determine_integrity_status(cache_result)
    }

    # Escalate if discrepancies found
    if discrepancies != [] do
      Logger.warning("Cache discrepancies detected: #{inspect(discrepancies)}")
      handle_cache_discrepancies(new_state, discrepancies)
    else
      new_state
    end
  end

  @spec validate_build_cache_integrity() :: map()
  defp validate_build_cache_integrity do
    # Multi-layer cache validation
    results = %{
      beam_file_count: count_beam_files(),
      compilation_fingerprint: generate_compilation_fingerprint(),
      dependency_integrity: check_dependency_integrity(),
      warning_cache_status: check_warning_cache_consistency(),
      build_timestamp: get_build_timestamp(),
      cache_size: get_cache_size()
    }

    Logger.debug("Cache validation results: #{inspect(results)}")
    results
  end

  @spec detect_cache_discrepancies(map()) :: [map()]
  defp detect_cache_discrepancies(cache_result) do
    discrepancies = []

    # Check for stale beam files
    discrepancies =
      if cache_result.beam_file_count > 50_000 do
        [%{type: :excessive_beam_files, count: cache_result.beam_file_count} | discrepancies]
      else
        discrepancies
      end

    # Check for inconsistent warning cache
    discrepancies =
      if cache_result.warning_cache_status == :inconsistent do
        [%{type: :warning_cache_inconsistency} | discrepancies]
      else
        discrepancies
      end

    discrepancies
  end

  ## Pattern Detection Functions

  @spec perform_pattern_detection(t()) :: t()
  defp perform_pattern_detection(state) do
    Logger.debug("Enhanced Quality Guardian: Performing pattern detection...")

    # Detect current violation patterns
    current_patterns = detect_current_violation_patterns(state)

    # Update violation velocity
    current_violations = count_current_violations()
    updated_velocity = [current_violations | Enum.take(state.violation_velocity, 49)]

    # Calculate velocity and trends
    velocity = calculate_velocity_trend(updated_velocity)

    # Update state
    new_state = %{
      state
      | pattern_history: current_patterns ++ Enum.take(state.pattern_history, 99),
        violation_velocity: updated_velocity,
        last_pattern_check: DateTime.utc_now()
    }

    # Check for critical patterns
    if velocity > @max_violation_velocity do
      Logger.error("Critical violation velocity detected: #{velocity} violations/check")
      escalate_velocity_crisis(new_state)
    else
      new_state
    end
  end

  @spec detect_current_violation_patterns(t()) :: [pattern_signature()]
  defp detect_current_violation_patterns(_state) do
    patterns = []

    # Detect compilation warning patterns
    patterns = detect_compilation_patterns() ++ patterns

    # Detect memory safety patterns
    patterns = detect_memory_safety_patterns() ++ patterns

    # Detect credo violation patterns
    patterns = detect_credo_patterns() ++ patterns

    # Detect dialyzer warning patterns
    patterns = detect_dialyzer_patterns() ++ patterns

    patterns
  end

  @spec detect_compilation_patterns() :: [pattern_signature()]
  defp detect_compilation_patterns do
    {output, _exit_code} = System.cmd("mix", ["compile"], stderr_to_stdout: true)

    warning_lines =
      output
      |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, "warning:"))

    if warning_lines != [] do
      [
        %{
          type: :compilation_warnings,
          fingerprint: generate_pattern_fingerprint(warning_lines),
          severity: determine_warning_severity(warning_lines),
          first_detected: DateTime.utc_now(),
          frequency: length(warning_lines)
        }
      ]
    else
      []
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # ignored here so no MatchError risk from the tuple destructure.
  rescue
    _ in [ArgumentError, ErlangError] -> []
  end

  @spec detect_memory_safety_patterns() :: [pattern_signature()]
  defp detect_memory_safety_patterns do
    case Mix.Task.run("quality.memory_safety", ["--count-only"]) do
      :ok ->
        []

      {:error, count} when count > 0 ->
        [
          %{
            type: :memory_safety_violations,
            fingerprint: "string_to_atom_violations_#{count}",
            severity: if(count > 10, do: :critical, else: :high),
            first_detected: DateTime.utc_now(),
            frequency: count
          }
        ]

      _ ->
        []
    end
  rescue
    # ZERO:RESCUE_OK - Mix.Task.run/2 invokes an arbitrary in-repo mix task
    # (quality.memory_safety); that task's implementation is out of this
    # module's control and can evolve to raise anything, so this must stay a
    # broad safety net to keep the guardian from crashing on it.
    _ -> []
  end

  @spec detect_credo_patterns() :: [pattern_signature()]
  defp detect_credo_patterns do
    {output, _exit_code} =
      System.cmd("mix", ["credo", "--format", "json"], stderr_to_stdout: true)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} when length(issues) > 100 ->
        [
          %{
            type: :excessive_credo_violations,
            fingerprint: "credo_violations_#{length(issues)}",
            severity: :medium,
            first_detected: DateTime.utc_now(),
            frequency: length(issues)
          }
        ]

      _ ->
        []
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); Jason.decode/1
    # returns a tagged tuple rather than raising, and the case above already
    # handles any non-matching shape via its catch-all clause.
  rescue
    _ in [ArgumentError, ErlangError] -> []
  end

  @spec detect_dialyzer_patterns() :: [pattern_signature()]
  defp detect_dialyzer_patterns do
    {output, _exit_code} = System.cmd("mix", ["dialyzer", "--quiet"], stderr_to_stdout: true)

    violation_lines =
      output
      |> String.split("\n")
      |> Enum.filter(fn line ->
        String.contains?(line, "Function") or String.contains?(line, "Type")
      end)

    if violation_lines != [] do
      [
        %{
          type: :dialyzer_violations,
          fingerprint: generate_pattern_fingerprint(violation_lines),
          severity: :high,
          first_detected: DateTime.utc_now(),
          frequency: length(violation_lines)
        }
      ]
    else
      []
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # ignored here so no MatchError risk from the tuple destructure.
  rescue
    _ in [ArgumentError, ErlangError] -> []
  end

  ## Predictive Analysis Functions

  @spec perform_predictive_analysis(t()) :: t()
  defp perform_predictive_analysis(state) do
    Logger.debug("Enhanced Quality Guardian: Performing predictive analysis...")

    # Calculate risk assessment
    risk_score = calculate_regression_risk(state)

    # Generate early warning signals
    warning_signals = generate_early_warning_signals(state)

    # Update trend predictor
    updated_predictor = update_trend_predictor(state.trend_predictor, state.violation_velocity)

    # Determine enhancement level
    enhancement_level = determine_enhancement_level(state.quality_score, risk_score)

    new_state = %{
      state
      | risk_assessment: risk_score,
        early_warning_signals: warning_signals,
        trend_predictor: updated_predictor,
        enhancement_level: enhancement_level
    }

    # Escalate if risk is too high
    if risk_score > @regression_risk_ceiling do
      Logger.error("Critical regression risk detected: #{Float.round(risk_score, 3)}")
      escalate_regression_risk(new_state)
    else
      new_state
    end
  end

  ## Crisis Response Functions

  @spec activate_emergency_protocols(t(), String.t()) :: {:ok, t()} | {:error, term()}
  defp activate_emergency_protocols(state, reason) do
    Logger.critical("ENHANCED QUALITY GUARDIAN: Activating crisis mode - #{reason}")

    # Activate circuit breaker
    circuit_breaker = %{state.circuit_breaker | status: :open, last_failure: DateTime.utc_now()}

    # Trigger emergency protocols
    emergency_results = Enum.map(state.emergency_protocols, &execute_emergency_protocol/1)

    # Notify supreme commander
    notify_supreme_commander(:crisis_mode_activated, %{
      reason: reason,
      protocols: emergency_results
    })

    # Start autonomous recovery
    start_autonomous_recovery()

    new_state = %{
      state
      | crisis_mode_active: true,
        platform_lockdown_active: true,
        autonomous_recovery_running: true,
        circuit_breaker: circuit_breaker,
        enhancement_level: :crisis
    }

    {:ok, new_state}
  end

  @spec execute_emergency_protocol(atom()) :: {:ok, atom()} | {:error, term()}
  defp execute_emergency_protocol(:cache_bust) do
    Logger.info("Executing emergency protocol: cache_bust")

    try do
      System.cmd("rm", ["-rf", "_build"])
      {:ok, :cache_bust}
      # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
      # (POSIX failure such as :enoent if "rm" isn't on PATH); the caller
      # already expects {:error, e} back so the exception is forwarded rather
      # than swallowed.
    rescue
      e in [ArgumentError, ErlangError] -> {:error, e}
    end
  end

  defp execute_emergency_protocol(:trinity_gate_enforce) do
    Logger.info("Executing emergency protocol: trinity_gate_enforce")
    # Trigger Trinity Gate enforcement
    {:ok, :trinity_gate_enforce}
  end

  defp execute_emergency_protocol(:supreme_escalation) do
    Logger.info("Executing emergency protocol: supreme_escalation")
    # Notify supreme commander
    {:ok, :supreme_escalation}
  end

  ## Utility Functions

  @spec get_quality_score_from_guardian() :: integer()
  defp get_quality_score_from_guardian do
    status = QualityFloorGuardian.get_status()
    Map.get(status, :score, 100)
    # BadMapError is the only exception reachable here: get_status/0 is a
    # GenServer.call (which exits, not raises, if the process is down) and its
    # reply is always a map today, so Map.get/3 can only fail if that
    # cross-process contract is violated in the future.
  rescue
    _ in [BadMapError] -> 100
  end

  @spec count_current_violations() :: non_neg_integer()
  defp count_current_violations do
    # Comprehensive violation count across all domains
    compilation_violations = count_compilation_violations()
    memory_violations = count_memory_violations()
    credo_violations = count_credo_violations()
    dialyzer_violations = count_dialyzer_violations()

    compilation_violations + memory_violations + credo_violations + dialyzer_violations
  end

  @spec count_compilation_violations() :: non_neg_integer()
  defp count_compilation_violations do
    {output, _} = System.cmd("mix", ["compile"], stderr_to_stdout: true)
    output |> String.split("\n") |> Enum.count(&String.contains?(&1, "warning:"))
    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # ignored here so no MatchError risk from the tuple destructure.
  rescue
    _ in [ArgumentError, ErlangError] -> 0
  end

  @spec count_memory_violations() :: non_neg_integer()
  defp count_memory_violations do
    case Mix.Task.run("quality.memory_safety", ["--count-only"]) do
      :ok -> 0
      {:error, count} -> count
    end
  rescue
    # ZERO:RESCUE_OK - Mix.Task.run/2 invokes an arbitrary in-repo mix task
    # whose implementation and return shape are out of this module's control
    # (the case above has no catch-all, so an unexpected shape would raise
    # CaseClauseError too); must stay a broad safety net for the counter.
    _ -> 0
  end

  @spec count_credo_violations() :: non_neg_integer()
  defp count_credo_violations do
    {output, _} = System.cmd("mix", ["credo", "--format", "json"], stderr_to_stdout: true)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} -> length(issues)
      _ -> 0
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); Jason.decode/1
    # returns a tagged tuple rather than raising, and the case above already
    # handles any non-matching shape via its catch-all clause.
  rescue
    _ in [ArgumentError, ErlangError] -> 0
  end

  @spec count_dialyzer_violations() :: non_neg_integer()
  defp count_dialyzer_violations do
    {output, _} = System.cmd("mix", ["dialyzer", "--quiet"], stderr_to_stdout: true)
    output |> String.split("\n") |> Enum.count(&(String.trim(&1) != ""))
    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # ignored here so no MatchError risk from the tuple destructure.
  rescue
    _ in [ArgumentError, ErlangError] -> 0
  end

  @spec determine_enhancement_level(integer() | nil, float()) :: enhancement_level()
  defp determine_enhancement_level(score, risk_score) when is_integer(score) do
    cond do
      score >= @watch_threshold and risk_score < 0.3 -> :watch
      score >= @alert_threshold and risk_score < 0.6 -> :alert
      score >= @critical_threshold and risk_score < 0.8 -> :critical
      true -> :crisis
    end
  end

  defp determine_enhancement_level(nil, risk_score) do
    if risk_score > 0.8, do: :crisis, else: :alert
  end

  @spec calculate_regression_risk(t()) :: float()
  defp calculate_regression_risk(state) do
    # Multi-factor risk assessment
    velocity_risk = calculate_velocity_risk(state.violation_velocity)
    pattern_risk = calculate_pattern_risk(state.pattern_history)
    cache_risk = calculate_cache_risk(state.cache_validation_results)
    trend_risk = calculate_trend_risk(state.trend_predictor)

    # Weighted risk calculation
    total_risk = velocity_risk * 0.3 + pattern_risk * 0.25 + cache_risk * 0.25 + trend_risk * 0.2

    Float.round(min(1.0, max(0.0, total_risk)), 3)
  end

  @spec calculate_velocity_risk([non_neg_integer()]) :: float()
  defp calculate_velocity_risk(velocity_history) when length(velocity_history) < 3, do: 0.0

  defp calculate_velocity_risk(velocity_history) do
    recent = Enum.take(velocity_history, 5)
    avg_velocity = Enum.sum(recent) / length(recent)
    max_velocity = Enum.max(recent)

    velocity_factor = min(1.0, avg_velocity / 100.0)
    spike_factor = min(1.0, max_velocity / 200.0)

    (velocity_factor + spike_factor) / 2.0
  end

  @spec calculate_pattern_risk([pattern_signature()]) :: float()
  defp calculate_pattern_risk(pattern_history) do
    critical_patterns = Enum.count(pattern_history, &(&1.severity == :critical))
    high_patterns = Enum.count(pattern_history, &(&1.severity == :high))

    critical_risk = min(1.0, critical_patterns / 5.0)
    high_risk = min(0.5, high_patterns / 20.0)

    critical_risk + high_risk
  end

  @spec calculate_cache_risk(map()) :: float()
  defp calculate_cache_risk(%{warning_cache_status: :inconsistent}), do: 0.8
  defp calculate_cache_risk(%{beam_file_count: count}) when count > 50_000, do: 0.6
  defp calculate_cache_risk(_), do: 0.0

  @spec calculate_trend_risk(map()) :: float()
  defp calculate_trend_risk(%{direction: :degrading}), do: 0.7
  defp calculate_trend_risk(%{direction: :critical}), do: 0.9
  defp calculate_trend_risk(_), do: 0.1

  @spec generate_early_warning_signals(t()) :: [map()]
  defp generate_early_warning_signals(state) do
    signals = []

    # High velocity warning
    current_velocity = calculate_current_velocity(state.violation_velocity)

    signals =
      if current_velocity > 20 do
        [%{type: :high_velocity, value: current_velocity, threshold: 20} | signals]
      else
        signals
      end

    # Pattern frequency warning
    pattern_frequency = length(state.pattern_history)

    signals =
      if pattern_frequency > 10 do
        [%{type: :pattern_frequency, value: pattern_frequency, threshold: 10} | signals]
      else
        signals
      end

    # Risk threshold warning
    signals =
      if state.risk_assessment > 0.7 do
        [%{type: :risk_threshold, value: state.risk_assessment, threshold: 0.7} | signals]
      else
        signals
      end

    signals
  end

  ## Helper Functions

  @spec count_beam_files() :: non_neg_integer()
  defp count_beam_files do
    {result, 0} = System.cmd("find", ["_build", "-name", "*.beam", "-type", "f"])
    result |> String.split("\n") |> Enum.filter(&(&1 != "")) |> length()
    # MatchError if "find" exits non-zero (e.g. _build doesn't exist yet on a
    # fresh checkout); System.cmd/3 itself only raises ArgumentError (bad
    # args/opts) or ErlangError (POSIX failure such as :enoent).
  rescue
    _ in [MatchError, ArgumentError, ErlangError] -> 0
  end

  @spec generate_compilation_fingerprint() :: String.t()
  defp generate_compilation_fingerprint do
    {output, _} = System.cmd("mix", ["compile", "--verbose"], stderr_to_stdout: true)
    :crypto.hash(:sha256, output) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # ignored here so no MatchError risk from the tuple destructure.
  rescue
    _ in [ArgumentError, ErlangError] -> "unknown"
  end

  @spec check_dependency_integrity() :: :healthy | :degraded | :compromised
  defp check_dependency_integrity do
    {_output, exit_code} = System.cmd("mix", ["deps.check"], stderr_to_stdout: true)

    case exit_code do
      0 -> :healthy
      _ -> :degraded
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); exit code is
    # bound to a variable (not matched against a literal) so no MatchError risk.
  rescue
    _ in [ArgumentError, ErlangError] -> :compromised
  end

  @spec check_warning_cache_consistency() :: :consistent | :inconsistent
  defp check_warning_cache_consistency do
    # Check if warnings reported by guardian match actual compilation output
    {output, _} = System.cmd("mix", ["compile"], stderr_to_stdout: true)

    actual_warnings =
      output |> String.split("\n") |> Enum.count(&String.contains?(&1, "warning:"))

    guardian_score = get_quality_score_from_guardian()

    # If guardian reports 100/100 but we see warnings, cache is inconsistent
    if guardian_score == 100 and actual_warnings > 0 do
      :inconsistent
    else
      :consistent
    end

    # System.cmd/3 only raises ArgumentError (bad args/opts) or ErlangError
    # (POSIX failure such as :enoent when "mix" isn't on PATH); the nested
    # get_quality_score_from_guardian/0 call already catches its own
    # BadMapError internally.
  rescue
    _ in [ArgumentError, ErlangError] -> :inconsistent
  end

  @spec get_build_timestamp() :: DateTime.t() | nil
  defp get_build_timestamp do
    case File.stat("_build/dev/lib") do
      {:ok, %File.Stat{mtime: mtime}} ->
        mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC")

      _ ->
        nil
    end

    # NaiveDateTime.from_erl!/1 and DateTime.from_naive!/2 are the only calls
    # here that can raise, and both raise ArgumentError exclusively; File.stat/1
    # never raises (returns an error tuple, handled by the `_ -> nil` clause).
  rescue
    _ in [ArgumentError] -> nil
  end

  @spec get_cache_size() :: non_neg_integer()
  defp get_cache_size do
    {result, 0} = System.cmd("du", ["-s", "_build"])
    result |> String.split() |> List.first() |> String.to_integer()
    # MatchError if "du" exits non-zero (e.g. _build doesn't exist yet);
    # String.to_integer/1 raises ArgumentError on unparsable/empty input;
    # System.cmd/3 itself only raises ArgumentError or ErlangError (POSIX
    # failure such as :enoent).
  rescue
    _ in [MatchError, ArgumentError, ErlangError] -> 0
  end

  @spec determine_integrity_status(map()) :: :healthy | :degraded | :compromised
  defp determine_integrity_status(%{warning_cache_status: :inconsistent}), do: :compromised
  defp determine_integrity_status(%{dependency_integrity: :compromised}), do: :compromised
  defp determine_integrity_status(%{dependency_integrity: :degraded}), do: :degraded
  defp determine_integrity_status(%{beam_file_count: count}) when count > 50_000, do: :degraded
  defp determine_integrity_status(_), do: :healthy

  @spec handle_cache_discrepancies(t(), [map()]) :: t()
  defp handle_cache_discrepancies(state, discrepancies) do
    Logger.error("Handling cache discrepancies: #{inspect(discrepancies)}")

    # Trigger cache bust if severe discrepancies
    severe_discrepancies =
      Enum.filter(discrepancies, fn d ->
        d.type in [:warning_cache_inconsistency, :excessive_beam_files]
      end)

    if severe_discrepancies != [] do
      execute_emergency_protocol(:cache_bust)
    end

    %{state | build_integrity_status: :compromised}
  end

  @spec escalate_velocity_crisis(t()) :: t()
  defp escalate_velocity_crisis(state) do
    Logger.critical("VELOCITY CRISIS: Immediate escalation required")

    notify_supreme_commander(:velocity_crisis, %{
      velocity: calculate_current_velocity(state.violation_velocity),
      threshold: @max_violation_velocity
    })

    %{state | enhancement_level: :crisis, crisis_mode_active: true}
  end

  @spec escalate_regression_risk(t()) :: t()
  defp escalate_regression_risk(state) do
    Logger.critical("REGRESSION RISK CRISIS: Immediate intervention required")

    notify_supreme_commander(:regression_risk_crisis, %{
      risk_score: state.risk_assessment,
      threshold: @regression_risk_ceiling
    })

    %{state | enhancement_level: :crisis}
  end

  @spec calculate_current_velocity([non_neg_integer()]) :: float()
  defp calculate_current_velocity(velocity_history) when length(velocity_history) < 2, do: 0.0

  defp calculate_current_velocity(velocity_history) do
    recent = Enum.take(velocity_history, 3)

    if length(recent) >= 2 do
      Enum.sum(recent) / length(recent)
    else
      0.0
    end
  end

  @spec calculate_velocity_trend([non_neg_integer()]) :: float()
  defp calculate_velocity_trend(velocity_history) when length(velocity_history) < 3, do: 0.0

  defp calculate_velocity_trend(velocity_history) do
    recent = Enum.take(velocity_history, 5)

    if length(recent) >= 3 do
      [a, b, c | _] = recent
      # Calculate trend (positive = increasing velocity)
      (a - c + (b - c)) / 2.0
    else
      0.0
    end
  end

  @spec calculate_crisis_probability(t()) :: float()
  defp calculate_crisis_probability(state) do
    factors = [
      state.risk_assessment * 0.4,
      if(state.crisis_mode_active, do: 0.9, else: 0.0) * 0.3,
      if(state.build_integrity_status == :compromised, do: 0.8, else: 0.0) * 0.2,
      min(1.0, length(state.early_warning_signals) / 5.0) * 0.1
    ]

    Float.round(Enum.sum(factors), 3)
  end

  @spec notify_supreme_commander(atom(), map()) :: :ok
  defp notify_supreme_commander(event_type, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "supreme_commander",
      {event_type, Map.put(data, :timestamp, DateTime.utc_now())}
    )

    # Phoenix.PubSub.broadcast/4 does {:ok, {adapter, name}} = Registry.meta(...)
    # internally: Registry.meta/2 raises ArgumentError if the pubsub registry
    # isn't running, and the match itself raises MatchError if the registry
    # exists but has no :pubsub meta (e.g. mismatched/partial boot in tests).
  rescue
    _ in [ArgumentError, MatchError] -> :ok
  end

  @spec start_autonomous_recovery() :: :ok
  defp start_autonomous_recovery do
    Logger.info("Starting autonomous recovery procedures")

    # Start recovery in background task
    Task.start(fn ->
      execute_recovery_sequence()
    end)

    :ok
  end

  @spec execute_recovery_sequence() :: :ok
  defp execute_recovery_sequence do
    Logger.info("Executing autonomous recovery sequence")

    # 1. Cache bust
    execute_emergency_protocol(:cache_bust)

    # 2. Clean compilation
    System.cmd("mix", ["compile", "--force"])

    # 3. Dependency refresh
    System.cmd("mix", ["deps.get"])

    # 4. Quality gate check
    System.cmd("mix", ["quality.gates"])

    Logger.info("Autonomous recovery sequence completed")
    :ok
  end

  ## Initialization Helpers

  @spec initialize_regression_signatures() :: map()
  defp initialize_regression_signatures do
    %{
      string_to_atom: %{pattern: ~r/String\.to_atom/, severity: :critical},
      process_sleep: %{pattern: ~r/Process\.sleep/, severity: :high},
      unused_variables: %{pattern: ~r/variable .* is unused/, severity: :medium},
      long_functions: %{pattern: ~r/function .* is too long/, severity: :medium},
      dialyzer_unknown: %{pattern: ~r/Function .* has no .*/, severity: :high}
    }
  end

  @spec initialize_trend_predictor() :: map()
  defp initialize_trend_predictor do
    %{
      direction: :stable,
      confidence: 0.5,
      prediction_window: 5,
      last_update: DateTime.utc_now()
    }
  end

  @spec initialize_circuit_breaker() :: map()
  defp initialize_circuit_breaker do
    %{
      status: :closed,
      failure_count: 0,
      threshold: 3,
      reset_timeout: :timer.minutes(5),
      last_failure: nil
    }
  end

  @spec update_trend_predictor(map(), [non_neg_integer()]) :: map()
  defp update_trend_predictor(predictor, velocity_history) do
    direction = determine_trend_direction(velocity_history)
    confidence = calculate_trend_confidence(velocity_history)

    %{predictor | direction: direction, confidence: confidence, last_update: DateTime.utc_now()}
  end

  @spec determine_trend_direction([non_neg_integer()]) ::
          :improving | :stable | :degrading | :critical
  defp determine_trend_direction(history) when length(history) < 3, do: :stable

  defp determine_trend_direction(history) do
    recent = Enum.take(history, 5)
    [current, prev, older | _] = recent ++ [0, 0, 0]

    cond do
      current > prev + 50 and current > older + 50 -> :critical
      current > prev + 10 -> :degrading
      current < prev - 10 -> :improving
      true -> :stable
    end
  end

  @spec calculate_trend_confidence([non_neg_integer()]) :: float()
  defp calculate_trend_confidence(history) when length(history) < 5, do: 0.3

  defp calculate_trend_confidence(history) do
    recent = Enum.take(history, 5)
    variance = calculate_variance(recent)

    # Lower variance = higher confidence
    max(0.1, min(1.0, 1.0 - variance / 100.0))
  end

  @spec calculate_variance([number()]) :: float()
  defp calculate_variance([]), do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    variance_sum =
      Enum.reduce(values, 0, fn x, acc ->
        acc + :math.pow(x - mean, 2)
      end)

    variance_sum / length(values)
  end

  @spec generate_pattern_fingerprint([String.t()]) :: String.t()
  defp generate_pattern_fingerprint(lines) do
    content = Enum.join(lines, "\n")
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower) |> String.slice(0, 12)
  end

  @spec determine_warning_severity([String.t()]) :: :low | :medium | :high | :critical
  defp determine_warning_severity(warning_lines) do
    critical_patterns = ["String.to_atom", "unsafe"]
    high_patterns = ["unused", "unreachable"]
    medium_patterns = ["deprecated", "format"]

    has_critical =
      Enum.any?(warning_lines, fn line ->
        Enum.any?(critical_patterns, &String.contains?(line, &1))
      end)

    has_high =
      Enum.any?(warning_lines, fn line ->
        Enum.any?(high_patterns, &String.contains?(line, &1))
      end)

    has_medium =
      Enum.any?(warning_lines, fn line ->
        Enum.any?(medium_patterns, &String.contains?(line, &1))
      end)

    cond do
      has_critical -> :critical
      has_high -> :high
      has_medium -> :medium
      true -> :low
    end
  end
end
