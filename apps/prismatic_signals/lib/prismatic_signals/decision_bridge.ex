defmodule PrismaticSignals.DecisionBridge do
  @moduledoc """
  Bridge to integrate PrismaticSignals with PrismaticBifurcation.DecisionEnvelope.

  This module provides decision gating invariants that consume weak signals
  and turbulence measures to influence decision integrity without overriding
  core decision logic.

  ## Integration Philosophy

  PrismaticSignals acts as a SENSOR layer that provides additional evidence
  to the Decision Integrity Layer. It does NOT make decisions but influences
  decision timing and confidence through:

  - **Turbulence Gating**: HOLD/DEFER during high epistemic turbulence
  - **Consensus Requirements**: Require multiscale confirmation for escalations
  - **Cooldown Enforcement**: Prevent rapid decision oscillations post-bifurcation

  ## Invariants Implemented

  1. **Turbulence Gate**: No escalation during high turbulence periods
  2. **Consensus Gate**: Major decisions require weak signal consensus
  3. **Bifurcation Cooldown**: Stability period after regime change detection
  4. **Evidence Support**: High-confidence claims need signal backing

  ## Examples

      # Check if decision should be gated
      context = "analysis_session_123"
      decision_proposal = %{type: :escalate, confidence: 0.9}

      case DecisionBridge.gate_decision(context, decision_proposal) do
        {:proceed, metadata} ->
          # Decision can proceed normally
          {:ok, decision_with_metadata}

        {:defer, reason} ->
          # Defer decision due to turbulence/lack of consensus
          {:defer, reason}

        {:hold, reason} ->
          # Hold decision until conditions improve
          {:hold, reason}
      end

  """

  alias PrismaticSignals.{Types}

  require Logger

  @typedoc "Decision proposal from higher-level systems"
  @type decision_proposal :: %{
          type: atom(),
          confidence: float(),
          payload: term(),
          metadata: map()
        }

  @typedoc "Gating decision result"
  @type gate_result ::
          {:proceed, map()}
          | {:defer, String.t()}
          | {:hold, String.t()}

  @typedoc "Gating configuration"
  @type gate_config :: %{
          turbulence_threshold: float(),
          consensus_requirement: float(),
          cooldown_window_ms: non_neg_integer(),
          high_confidence_threshold: float()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Gate a decision proposal based on current signal state.

  This is the main integration point between PrismaticSignals and the
  Decision Integrity Layer. It analyzes current weak signals and turbulence
  to determine if a decision should proceed, be deferred, or be held.

  ## Parameters

  - `context_id` - Signal context to analyze
  - `decision_proposal` - Proposed decision from higher system
  - `opts` - Gating configuration options

  ## Returns

  - `{:proceed, metadata}` - Decision can proceed with additional metadata
  - `{:defer, reason}` - Decision should be deferred due to conditions
  - `{:hold, reason}` - Decision should be held until conditions improve

  ## Examples

      # High-confidence decision during calm period
      result = DecisionBridge.gate_decision("session_1", %{
        type: :classification,
        confidence: 0.85,
        payload: %{class: :positive}
      })
      # => {:proceed, %{signal_support: :confirmed, turbulence: :low}}

      # Decision during turbulent period
      result = DecisionBridge.gate_decision("session_2", %{
        type: :escalation,
        confidence: 0.95,
        payload: %{severity: :high}
      })
      # => {:defer, "High turbulence detected: epistemic instability"}

  """
  @spec gate_decision(Types.context_id(), decision_proposal(), keyword()) :: gate_result()
  def gate_decision(context_id, decision_proposal, opts \\ []) do
    config = build_gate_config(opts)

    # Get current signal state
    turbulence = PrismaticSignals.turbulence(context_id)
    weak_signals = PrismaticSignals.weak_signals(context_id, limit: 10)

    # Apply gating invariants
    with {:ok, turb_metadata} <- check_turbulence_gate(turbulence, config, decision_proposal),
         {:ok, consensus_metadata} <- check_consensus_gate(weak_signals, config, decision_proposal),
         {:ok, cooldown_metadata} <- check_cooldown_gate(context_id, weak_signals, config),
         {:ok, evidence_metadata} <- check_evidence_support(decision_proposal, weak_signals, turbulence, config) do

      # All gates passed - compile metadata
      metadata = %{
        signal_support: determine_signal_support(weak_signals, turbulence),
        turbulence_level: if(turbulence, do: turbulence.level, else: :unknown),
        weak_signals_count: length(weak_signals),
        gates_passed: [:turbulence, :consensus, :cooldown, :evidence],
        gating_metadata: %{
          turbulence: turb_metadata,
          consensus: consensus_metadata,
          cooldown: cooldown_metadata,
          evidence: evidence_metadata
        }
      }

      {:proceed, metadata}
    else
      {:defer, reason} -> {:defer, reason}
      {:hold, reason} -> {:hold, reason}
    end
  end

  @doc """
  Create Decision Integrity metadata for inclusion in DecisionEnvelope.

  Produces structured metadata that can be attached to DecisionEnvelope
  instances to preserve signal-based evidence and gating decisions.
  """
  @spec create_decision_metadata(Types.context_id()) :: map()
  def create_decision_metadata(context_id) do
    turbulence = PrismaticSignals.turbulence(context_id)
    weak_signals = PrismaticSignals.weak_signals(context_id, limit: 5)

    %{
      signal_context_id: context_id,
      turbulence_snapshot: turbulence,
      weak_signals_snapshot: Enum.map(weak_signals, &serialize_weak_signal/1),
      signal_timestamp: DateTime.utc_now(),
      signal_version: "1.0.0"
    }
  end

  @doc """
  Check if context is currently in bifurcation cooldown period.

  Returns true if recent weak signals indicate a regime change and
  the system should avoid rapid decision changes.
  """
  @spec in_cooldown?(Types.context_id(), non_neg_integer()) :: boolean()
  def in_cooldown?(context_id, cooldown_ms \\ 30_000) do
    since_time = DateTime.add(DateTime.utc_now(), -cooldown_ms, :millisecond)

    recent_signals = PrismaticSignals.weak_signals(context_id,
      since: since_time,
      min_strength: 0.6
    )

    # Check for high-strength signals indicating regime change
    regime_change_signals = Enum.filter(recent_signals, fn signal ->
      signal.strength > 0.8 and length(signal.scales) >= 3
    end)

    length(regime_change_signals) > 0
  end

  # ============================================================================
  # Private Functions - Gate Implementation
  # ============================================================================

  defp build_gate_config(opts) do
    %{
      turbulence_threshold: Keyword.get(opts, :turbulence_threshold, 0.6),
      consensus_requirement: Keyword.get(opts, :consensus_requirement, 0.5),
      cooldown_window_ms: Keyword.get(opts, :cooldown_window_ms, 30_000),
      high_confidence_threshold: Keyword.get(opts, :high_confidence_threshold, 0.85)
    }
  end

  defp check_turbulence_gate(nil, _config, _proposal) do
    {:ok, %{turbulence_level: :unknown, gate_status: :no_data}}
  end

  defp check_turbulence_gate(turbulence, config, proposal) do
    case turbulence.level do
      :critical ->
        {:hold, "Critical turbulence detected: #{turbulence.value} - system unstable"}

      :high when proposal.type in [:escalation, :major_decision] ->
        {:defer, "High turbulence detected: #{turbulence.value} - defer major decisions"}

      :high when proposal.confidence > config.high_confidence_threshold ->
        {:defer, "High turbulence with high-confidence claim: evidence insufficiency risk"}

      _ ->
        {:ok, %{
          turbulence_level: turbulence.level,
          turbulence_value: turbulence.value,
          gate_status: :passed
        }}
    end
  end

  defp check_consensus_gate(weak_signals, config, proposal) do
    case proposal.type do
      type when type in [:escalation, :major_decision, :classification] ->
        # Require signal consensus for important decisions
        consensus_signals = Enum.filter(weak_signals, fn signal ->
          signal.strength > 0.5 and signal.evidence.consensus > config.consensus_requirement
        end)

        if length(consensus_signals) > 0 do
          {:ok, %{
            consensus_signals: length(consensus_signals),
            gate_status: :passed,
            strongest_consensus: Enum.max_by(consensus_signals, & &1.evidence.consensus, fn -> %{evidence: %{consensus: 0.0}} end).evidence.consensus
          }}
        else
          {:defer, "Insufficient multiscale consensus for decision type: #{proposal.type}"}
        end

      _ ->
        # No consensus requirement for minor decisions
        {:ok, %{gate_status: :not_required}}
    end
  end

  defp check_cooldown_gate(context_id, weak_signals, config) do
    if in_cooldown?(context_id, config.cooldown_window_ms) do
      recent_regime_change = Enum.find(weak_signals, fn signal ->
        signal.strength > 0.8 and length(signal.scales) >= 3
      end)

      case recent_regime_change do
        nil ->
          {:ok, %{gate_status: :passed}}

        signal ->
          time_since_detection = DateTime.diff(DateTime.utc_now(), signal.detected_at, :millisecond)

          if time_since_detection < config.cooldown_window_ms do
            {:defer, "Bifurcation cooldown active: #{config.cooldown_window_ms - time_since_detection}ms remaining"}
          else
            {:ok, %{gate_status: :passed}}
          end
      end
    else
      {:ok, %{gate_status: :passed}}
    end
  end

  defp check_evidence_support(proposal, weak_signals, turbulence, config) do
    if proposal.confidence > config.high_confidence_threshold do
      # High-confidence claims need signal support
      supporting_signals = Enum.filter(weak_signals, fn signal ->
        signal.strength > 0.3
      end)

      turbulence_support =
        case turbulence do
          %{level: level} when level in [:low, :medium] -> true
          _ -> false
        end

      has_support = length(supporting_signals) > 0 or turbulence_support

      if has_support do
        {:ok, %{
          support_type: if(length(supporting_signals) > 0, do: :weak_signals, else: :low_turbulence),
          supporting_signals: length(supporting_signals),
          gate_status: :passed
        }}
      else
        {:defer, "High-confidence claim lacks weak signal or turbulence support"}
      end
    else
      {:ok, %{gate_status: :not_required}}
    end
  end

  # ============================================================================
  # Private Functions - Metadata Generation
  # ============================================================================

  defp determine_signal_support(weak_signals, turbulence) do
    strong_signals = Enum.count(weak_signals, fn signal -> signal.strength > 0.6 end)

    turbulence_level = if turbulence, do: turbulence.level, else: :unknown

    cond do
      strong_signals >= 2 -> :strong_consensus
      strong_signals >= 1 -> :confirmed
      turbulence_level == :low -> :stable
      turbulence_level in [:medium, :high] -> :turbulent
      true -> :insufficient
    end
  end

  defp serialize_weak_signal(signal) do
    # Create a serializable version for metadata storage
    %{
      channel_id: signal.channel_id,
      t0: signal.t0,
      t1: signal.t1,
      strength: signal.strength,
      scales: signal.scales,
      evidence_summary: %{
        peaks: signal.evidence.peaks,
        consensus: signal.evidence.consensus,
        persistence: signal.evidence.persistence
      },
      detected_at: DateTime.to_iso8601(signal.detected_at)
    }
  end
end