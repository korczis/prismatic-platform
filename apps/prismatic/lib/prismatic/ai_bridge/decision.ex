defmodule Prismatic.AIBridge.Decision do
  @moduledoc """
  A recorded architectural or process decision within a mission.

  Decisions capture the question, the choice, rationale, considered
  alternatives, and supporting evidence, plus an optional supersession link so
  the decision history is auditable.
  """

  alias Prismatic.AIBridge.ID

  @type status :: :proposed | :accepted | :superseded | :rejected

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          question: String.t(),
          decision: String.t(),
          rationale: String.t(),
          alternatives: [String.t()],
          evidence: [String.t()],
          decided_by: ID.t() | nil,
          status: status(),
          supersedes_decision_id: ID.t() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :question, :decision]
  defstruct id: nil,
            mission_id: nil,
            question: nil,
            decision: nil,
            rationale: "",
            alternatives: [],
            evidence: [],
            decided_by: nil,
            status: :accepted,
            supersedes_decision_id: nil,
            metadata: %{}

  @doc """
  Build a decision.

  ## Examples

      iex> d = Prismatic.AIBridge.Decision.new("Where?", "prismatic app")
      iex> d.status
      :accepted
  """
  @spec new(String.t(), String.t(), keyword() | map()) :: t()
  def new(question, decision, attrs \\ []) do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      question: question,
      decision: decision,
      rationale: Map.get(attrs, :rationale, ""),
      alternatives: Map.get(attrs, :alternatives, []),
      evidence: Map.get(attrs, :evidence, []),
      decided_by: Map.get(attrs, :decided_by),
      status: Map.get(attrs, :status, :accepted),
      supersedes_decision_id: Map.get(attrs, :supersedes_decision_id),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end
end
