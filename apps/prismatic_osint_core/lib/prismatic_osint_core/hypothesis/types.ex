defmodule PrismaticOsintCore.Hypothesis.Types do
  @moduledoc """
  Type definitions for the Hypothesis-driven OSINT engine.

  ## Hypothesis Types (LOCKED)

  - `:existence` - Does this entity exist?
  - `:identity` - Is this entity who they claim to be?
  - `:relation` - Is there a relationship between entities?
  - `:control` - Does entity A control entity B?
  - `:behavior` - Does the entity exhibit this behavior?
  - `:risk` - Is there a risk associated with this entity?

  ## Epistemic States

  - `:seeded` - Hypothesis created, no evidence yet
  - `:accumulating` - Evidence being gathered
  - `:conflicted` - Contradictory evidence exists
  - `:held` - Trinity Gate has put hypothesis on hold
  - `:escalated` - Requires human review
  - `:dropped` - Hypothesis falsified (SUCCESS)
  - `:archived` - TTL expired or manually archived
  """

  @typedoc "Hypothesis type classification"
  @type hypothesis_type ::
          :existence
          | :identity
          | :relation
          | :control
          | :behavior
          | :risk

  @typedoc "Epistemic state of a hypothesis"
  @type epistemic_state ::
          :seeded
          | :accumulating
          | :conflicted
          | :held
          | :escalated
          | :dropped
          | :archived

  @typedoc "Trinity Gate decision"
  @type gate_decision ::
          :hold
          | :drop
          | :escalate

  @typedoc "Trinity Gate layer"
  @type gate_layer ::
          :kuzu
          | :prolog
          | :lean

  @typedoc "Tool availability status"
  @type tool_status ::
          :available
          | :unavailable
          | :degraded

  @typedoc "Evidence parsing status"
  @type parse_status ::
          :parsed
          | :raw
          | :failed

  @typedoc "Subject identifier (entity reference)"
  @type subject :: String.t()

  @typedoc "Tenant identifier"
  @type tenant_id :: String.t()

  @typedoc "Case identifier"
  @type case_id :: String.t()

  @typedoc "Hypothesis identifier"
  @type hypothesis_id :: String.t()

  @typedoc "Evidence identifier"
  @type evidence_id :: String.t()

  @typedoc "Trust level (0.0 = no trust, 1.0 = full trust)"
  @type trust_level :: float()

  @doc "All valid hypothesis types"
  @spec hypothesis_types() :: [hypothesis_type()]
  def hypothesis_types do
    [:existence, :identity, :relation, :control, :behavior, :risk]
  end

  @doc "All valid epistemic states"
  @spec epistemic_states() :: [epistemic_state()]
  def epistemic_states do
    [:seeded, :accumulating, :conflicted, :held, :escalated, :dropped, :archived]
  end

  @doc "Terminal states (no further transitions allowed)"
  @spec terminal_states() :: [epistemic_state()]
  def terminal_states do
    [:dropped, :archived]
  end

  @doc "Check if state is terminal"
  @spec terminal?(epistemic_state()) :: boolean()
  def terminal?(state) when state in [:dropped, :archived], do: true
  def terminal?(_), do: false

  @doc "Valid state transitions"
  @spec valid_transition?(epistemic_state(), epistemic_state()) :: boolean()
  def valid_transition?(from, to) do
    transitions = %{
      seeded: [:accumulating, :dropped, :archived],
      accumulating: [:conflicted, :held, :escalated, :dropped, :archived],
      conflicted: [:held, :escalated, :dropped, :archived],
      held: [:accumulating, :escalated, :dropped, :archived],
      escalated: [:held, :dropped, :archived],
      dropped: [],
      archived: []
    }

    to in Map.get(transitions, from, [])
  end
end
