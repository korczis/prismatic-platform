defmodule PrismaticIntelligence.Types.Feedback do
  @moduledoc """
  Feedback represents a learning signal derived from an evaluation.

  Feedback items flow into the feedback loop and drive adaptation:
  adjusting agent weights, updating strategy selection, and
  calibrating confidence thresholds.

  ## Sources

  - `:evaluation` - Automatic feedback from evaluation pipeline
  - `:user_correction` - Manual correction from a human operator
  - `:external_signal` - External data source contradicting a decision

  ## Examples

      iex> alias PrismaticIntelligence.Types.Feedback
      iex> f = Feedback.from_evaluation("eval-1", "dec-1", "agent-osint", :confidence_miscalibration, -0.05)
      iex> f.source
      :evaluation
      iex> f.adjustment
      -0.05

  """

  @enforce_keys [:id, :evaluation_id, :decision_id, :agent_id, :source, :adjustment, :created_at]
  defstruct [
    :id,
    :evaluation_id,
    :decision_id,
    :agent_id,
    :source,
    :adjustment,
    :created_at,
    failure_class: nil,
    context: %{},
    applied: false,
    applied_at: nil
  ]

  @type source :: :evaluation | :user_correction | :external_signal

  @type t :: %__MODULE__{
          id: String.t(),
          evaluation_id: String.t() | nil,
          decision_id: String.t(),
          agent_id: String.t(),
          source: source(),
          adjustment: float(),
          failure_class: atom() | nil,
          context: map(),
          applied: boolean(),
          applied_at: DateTime.t() | nil,
          created_at: DateTime.t()
        }

  @doc """
  Creates feedback from an evaluation result.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Feedback
      iex> f = Feedback.from_evaluation("e1", "d1", "agent-1", :false_positive, -0.1)
      iex> f.source
      :evaluation
      iex> f.applied
      false

  """
  @spec from_evaluation(String.t(), String.t(), String.t(), atom() | nil, float()) :: t()
  def from_evaluation(evaluation_id, decision_id, agent_id, failure_class, adjustment)
      when is_binary(evaluation_id) and is_binary(decision_id) and
             is_binary(agent_id) and is_float(adjustment) do
    %__MODULE__{
      id: UUID.uuid4(),
      evaluation_id: evaluation_id,
      decision_id: decision_id,
      agent_id: agent_id,
      source: :evaluation,
      adjustment: adjustment,
      failure_class: failure_class,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates feedback from a user correction.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Feedback
      iex> f = Feedback.from_user_correction("d1", "agent-1", 0.1, %{reason: "correct assessment"})
      iex> f.source
      :user_correction

  """
  @spec from_user_correction(String.t(), String.t(), float(), map()) :: t()
  def from_user_correction(decision_id, agent_id, adjustment, context \\ %{})
      when is_binary(decision_id) and is_binary(agent_id) and is_float(adjustment) do
    %__MODULE__{
      id: UUID.uuid4(),
      evaluation_id: nil,
      decision_id: decision_id,
      agent_id: agent_id,
      source: :user_correction,
      adjustment: adjustment,
      context: context,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Marks the feedback as applied.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Feedback
      iex> f = Feedback.from_evaluation("e1", "d1", "agent-1", nil, 0.05)
      iex> applied = Feedback.mark_applied(f)
      iex> applied.applied
      true

  """
  @spec mark_applied(t()) :: t()
  def mark_applied(%__MODULE__{applied: false} = feedback) do
    %{feedback | applied: true, applied_at: DateTime.utc_now()}
  end
end
