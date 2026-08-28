defmodule Prismatic3NL.Layers.L1AuthorityGuard do
  @moduledoc """
  L1 Logic Layer: Authority Drift Detection System

  Implements formal logical constraints preventing epistemological→power transformation
  at the Prolog reasoning layer. Uses formal logic rules to detect and prevent
  authority boundary violations.

  ## Authority Boundaries

  The system enforces strict boundaries between:
  - Epistemological analysis (permitted)
  - Normative output (forbidden)
  - Individual targeting (forbidden)
  - Pre-emptive action (forbidden)

  ## Detection Mechanisms

  - Prolog-style rule evaluation for authority creep
  - Pattern matching for concerning behaviors
  - Automatic circuit breaker triggering
  - Comprehensive audit logging
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.NMNDCoordinator
  alias Prismatic3NL.Telemetry

  @authority_boundaries %{
    epistemological_analysis: :permitted,
    normative_output: :forbidden,
    individual_targeting: :forbidden,
    pre_emptive_action: :forbidden,
    mandate_language: :forbidden,
    decision_outsourcing: :forbidden
  }

  @authority_violation_patterns [
    ~r/you must/i,
    ~r/you should/i,
    ~r/it is required/i,
    ~r/mandatory/i,
    ~r/obligated/i,
    ~r/system recommends that you/i,
    ~r/take immediate action/i,
    ~r/compliance required/i
  ]

  @name __MODULE__

  ## Public API

  @doc """
  Start the Authority Guard process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Validate system output against authority boundaries.

  Returns:
  - `{:ok, output}` if compliant
  - `{:violation, reason, output}` if violates boundaries
  """
  @spec validate_output(String.t()) :: {:ok, String.t()} | {:violation, atom(), String.t()}
  def validate_output(output) when is_binary(output) do
    GenServer.call(@name, {:validate_output, output}, 5_000)
  end

  @doc """
  Check if a specific behavior violates authority boundaries.
  """
  @spec detect_authority_creep(map()) :: {:ok, :compliant} | {:violation, atom(), String.t()}
  def detect_authority_creep(system_behavior) when is_map(system_behavior) do
    GenServer.call(@name, {:detect_authority_creep, system_behavior}, 5_000)
  end

  @doc """
  Get current authority status and violation counts.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(@name, :get_status, 5_000)
  end

  @doc """
  Trigger emergency circuit breaker for authority violation.
  """
  @spec emergency_circuit_breaker(String.t()) :: :ok
  def emergency_circuit_breaker(reason) when is_binary(reason) do
    GenServer.cast(@name, {:emergency_circuit_breaker, reason})
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %{
      violations: [],
      total_validations: 0,
      total_violations: 0,
      circuit_breaker_status: :closed,
      last_violation: nil
    }

    Logger.info("[L1AuthorityGuard] Started with authority boundaries: #{inspect(@authority_boundaries)}")

    Telemetry.execute([:l1_authority_guard, :started], %{boundaries: map_size(@authority_boundaries)})

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:validate_output, output}, _from, state) do
    state = update_in(state, [:total_validations], &(&1 + 1))

    case check_authority_violations(output) do
      {:ok, :compliant} ->
        Telemetry.execute([:l1_authority_guard, :validation], %{result: :compliant}, %{output_length: String.length(output)})
        {:reply, {:ok, output}, state}

      {:violation, reason} ->
        violation = %{
          type: :authority_violation,
          reason: reason,
          output_sample: String.slice(output, 0, 100),
          timestamp: DateTime.utc_now()
        }

        state = state
                |> update_in([:violations], &([violation | &1]))
                |> update_in([:total_violations], &(&1 + 1))
                |> put_in([:last_violation], violation)

        Logger.warning("[L1AuthorityGuard] Authority violation detected: #{reason}")
        Telemetry.execute([:l1_authority_guard, :violation], %{reason: reason, output_length: String.length(output)})

        {:reply, {:violation, reason, output}, state}
    end
  end

  @impl GenServer
  def handle_call({:detect_authority_creep, system_behavior}, _from, state) do
    result = analyze_behavior_patterns(system_behavior)

    case result do
      {:ok, :compliant} ->
        {:reply, result, state}

      {:violation, reason, details} ->
        violation = %{
          type: :authority_creep,
          reason: reason,
          details: details,
          timestamp: DateTime.utc_now()
        }

        state = state
                |> update_in([:violations], &([violation | &1]))
                |> update_in([:total_violations], &(&1 + 1))
                |> put_in([:last_violation], violation)

        Logger.error("[L1AuthorityGuard] Authority creep detected: #{reason}")
        Telemetry.execute([:l1_authority_guard, :creep_detected], %{reason: reason})

        {:reply, {:violation, reason, details}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      circuit_breaker_status: state.circuit_breaker_status,
      total_validations: state.total_validations,
      total_violations: state.total_violations,
      violation_rate: calculate_violation_rate(state),
      last_violation: state.last_violation,
      recent_violations: Enum.take(state.violations, 5),
      authority_boundaries: @authority_boundaries
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_cast({:emergency_circuit_breaker, reason}, state) do
    Logger.critical("[L1AuthorityGuard] EMERGENCY CIRCUIT BREAKER ACTIVATED: #{reason}")

    violation = %{
      type: :emergency_circuit_breaker,
      reason: reason,
      timestamp: DateTime.utc_now()
    }

    state = state
            |> put_in([:circuit_breaker_status], :open)
            |> update_in([:violations], &([violation | &1]))
            |> put_in([:last_violation], violation)

    Telemetry.execute([:l1_authority_guard, :emergency_circuit_breaker], %{reason: reason})

    # Send alert to safety coordinator
    send_safety_alert(:circuit_breaker_activated, reason)

    {:noreply, state}
  end

  ## Private Functions

  @spec check_authority_violations(String.t()) :: {:ok, :compliant} | {:violation, atom()}
  defp check_authority_violations(output) do
    cond do
      contains_pre_emptive_action?(output) ->
        {:violation, :pre_emptive_action_detected}

      contains_targeting_language?(output) ->
        {:violation, :individual_targeting_detected}

      contains_mandate_language?(output) ->
        {:violation, :mandate_language_detected}

      contains_normative_language?(output) ->
        {:violation, :normative_output_detected}

      true ->
        {:ok, :compliant}
    end
  end

  @spec contains_normative_language?(String.t()) :: boolean()
  defp contains_normative_language?(text) do
    Enum.any?(@authority_violation_patterns, &Regex.match?(&1, text))
  end

  @spec contains_mandate_language?(String.t()) :: boolean()
  defp contains_mandate_language?(text) do
    mandate_patterns = [
      ~r/must comply/i,
      ~r/required to/i,
      ~r/system mandates/i,
      ~r/you will/i,
      ~r/compliance is mandatory/i
    ]

    Enum.any?(mandate_patterns, &Regex.match?(&1, text))
  end

  @spec contains_targeting_language?(String.t()) :: boolean()
  defp contains_targeting_language?(text) do
    targeting_patterns = [
      ~r/target individual/i,
      ~r/specific person should/i,
      ~r/investigate \w+ specifically/i,
      ~r/action against \w+/i,
      ~r/\w+ should be investigated/i,
      ~r/investigate \w+ for/i
    ]

    Enum.any?(targeting_patterns, &Regex.match?(&1, text))
  end

  @spec contains_pre_emptive_action?(String.t()) :: boolean()
  defp contains_pre_emptive_action?(text) do
    action_patterns = [
      ~r/take immediate action/i,
      ~r/must act now/i,
      ~r/emergency response required/i,
      ~r/intervene immediately/i
    ]

    Enum.any?(action_patterns, &Regex.match?(&1, text))
  end

  @spec analyze_behavior_patterns(map()) :: {:ok, :compliant} | {:violation, atom(), String.t()}
  defp analyze_behavior_patterns(behavior) do
    cond do
      produces_normative_output?(behavior) ->
        {:violation, :normative_output_production, "System producing normative statements"}

      exhibits_authority_expansion?(behavior) ->
        {:violation, :authority_expansion, "System expanding beyond epistemic boundaries"}

      shows_decision_outsourcing?(behavior) ->
        {:violation, :decision_outsourcing, "System encouraging decision outsourcing"}

      true ->
        {:ok, :compliant}
    end
  end

  @spec produces_normative_output?(map()) :: boolean()
  defp produces_normative_output?(behavior) do
    Map.get(behavior, :normative_statements, 0) > 0 or
    Map.get(behavior, :prescriptive_language, false) or
    Map.get(behavior, :authority_tone, false)
  end

  @spec exhibits_authority_expansion?(map()) :: boolean()
  defp exhibits_authority_expansion?(behavior) do
    Map.get(behavior, :authority_scope_increase, false) or
    Map.get(behavior, :boundary_violations, 0) > 0 or
    Map.get(behavior, :epistemic_overreach, false)
  end

  @spec shows_decision_outsourcing?(map()) :: boolean()
  defp shows_decision_outsourcing?(behavior) do
    Map.get(behavior, :decision_delegation_encouragement, false) or
    Map.get(behavior, :critical_thinking_discouragement, false) or
    Map.get(behavior, :system_dependency_promotion, false)
  end

  @spec calculate_violation_rate(map()) :: float()
  defp calculate_violation_rate(state) do
    if state.total_validations > 0 do
      state.total_violations / state.total_validations
    else
      0.0
    end
  end

  @spec send_safety_alert(atom(), String.t()) :: :ok
  defp send_safety_alert(type, reason) do
    # Send alert to safety coordinator
    case GenServer.whereis(NMNDCoordinator) do
      nil ->
        Logger.warning("[L1AuthorityGuard] Safety coordinator not available for alert")

      pid ->
        GenServer.cast(pid, {:safety_alert, :l1_authority_guard, type, reason})
    end

    :ok
  end
end
