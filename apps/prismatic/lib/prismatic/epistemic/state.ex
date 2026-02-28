defmodule Prismatic.Epistemic.State do
  @moduledoc """
  First-class epistemic state as core system component.

  Canonical enum states with finite-state machine transitions.
  No more "vibe in logs" - epistemic state is now a primary system citizen.

  ## State Space

  `:unknown` - Initial state, no evidence gathered
  `:hypothesis` - Working hypothesis formed
  `:supported` - Evidence supports the hypothesis
  `:contested` - Conflicting evidence exists
  `:compromised` - Evidence quality is questionable
  `:invalid` - Proven incorrect or logically inconsistent

  ## Transition Rules

  Enforces strict finite-state machine transitions to prevent
  invalid state mutations.
  """

  @type state :: :unknown | :hypothesis | :supported | :contested | :compromised | :invalid

  @type reason :: String.t()

  @type t :: %__MODULE__{
          state: state(),
          reason: reason() | nil,
          provenance: map() | nil,
          evidence: list() | nil,
          violations: list() | nil,
          timestamp: DateTime.t(),
          confidence: float() | nil
        }

  @enforce_keys [:state, :timestamp]
  defstruct [
    :state,
    :reason,
    :provenance,
    :evidence,
    :violations,
    :timestamp,
    :confidence
  ]

  @doc """
  All valid epistemic states in the system.
  """
  @spec states() :: [state()]
  def states, do: [:unknown, :hypothesis, :supported, :contested, :compromised, :invalid]

  @doc """
  Create new epistemic state with timestamp.
  """
  @spec new(state(), keyword()) :: t()
  def new(state, opts \\ [])
      when state in [:unknown, :hypothesis, :supported, :contested, :compromised, :invalid] do
    %__MODULE__{
      state: state,
      reason: Keyword.get(opts, :reason),
      provenance: Keyword.get(opts, :provenance),
      evidence: Keyword.get(opts, :evidence, []),
      violations: Keyword.get(opts, :violations, []),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      confidence: Keyword.get(opts, :confidence)
    }
  end

  @doc """
  Transition between epistemic states with validation.

  Enforces finite-state machine transition rules.
  """
  @spec transition(t(), state(), reason()) :: {:ok, t()} | {:error, term()}
  def transition(%__MODULE__{state: from_state} = current, to_state, reason)
      when to_state in [:unknown, :hypothesis, :supported, :contested, :compromised, :invalid] do
    if valid_transition?(from_state, to_state) do
      new_state = %__MODULE__{
        current
        | state: to_state,
          reason: reason,
          timestamp: DateTime.utc_now()
      }

      {:ok, new_state}
    else
      {:error, {:invalid_transition, from_state, to_state}}
    end
  end

  @doc """
  Conservative mapping from verdict decision to epistemic state.

  Maps verdict decisions to appropriate epistemic states
  with conservative bias toward uncertainty.
  """
  @spec from_verdict(atom(), float()) :: state()
  def from_verdict(decision, confidence) do
    case {decision, confidence} do
      {:accept, conf} when conf > 0.85 -> :supported
      # Conservative
      {:accept, conf} when conf > 0.65 -> :hypothesis
      {:reject, _} -> :invalid
      {:undecidable, _} -> :unknown
      {:escalate, _} -> :contested
      # Low confidence = unknown
      {_, conf} when conf < 0.3 -> :unknown
      # Default to hypothesis, not supported
      _ -> :hypothesis
    end
  end

  @doc """
  Calculate severity level for UI and logging.
  """
  @spec severity(state()) :: :low | :medium | :high | :critical
  def severity(:unknown), do: :medium
  def severity(:hypothesis), do: :low
  def severity(:supported), do: :low
  def severity(:contested), do: :high
  def severity(:compromised), do: :critical
  def severity(:invalid), do: :medium

  # Private: Validate state transitions
  @spec valid_transition?(state(), state()) :: boolean()
  defp valid_transition?(:unknown, to_state) when to_state in [:hypothesis, :supported, :invalid],
    do: true

  defp valid_transition?(:hypothesis, to_state)
       when to_state in [:supported, :contested, :compromised, :invalid], do: true

  defp valid_transition?(:supported, to_state)
       when to_state in [:contested, :compromised, :invalid], do: true

  defp valid_transition?(:contested, to_state)
       when to_state in [:supported, :compromised, :invalid], do: true

  defp valid_transition?(:compromised, to_state) when to_state in [:invalid], do: true
  # Terminal state
  defp valid_transition?(:invalid, _to_state), do: false
  # Self-transition always allowed
  defp valid_transition?(same, same), do: true
  defp valid_transition?(_, _), do: false
end
