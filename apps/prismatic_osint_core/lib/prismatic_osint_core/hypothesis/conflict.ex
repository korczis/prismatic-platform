defmodule PrismaticOsintCore.Hypothesis.Conflict do
  @moduledoc """
  Conflict struct representing contradictory evidence.

  ## Philosophy

  Contradictions are GOOD. They reveal uncertainty and prevent false confidence.
  A conflict does NOT invalidate a hypothesis - it enriches our epistemic state.

  ## DSL Format

  ```
  C{for=H-001}: contradicts(E-101,E-102)
  ```

  ## Conflict Types

  - `:direct` - Evidence directly contradicts each other
  - `:temporal` - Evidence conflicts due to timing
  - `:source` - Different sources provide conflicting data
  - `:logical` - Logical inconsistency detected
  """

  alias PrismaticOsintCore.Hypothesis.Types

  @type conflict_type :: :direct | :temporal | :source | :logical

  @enforce_keys [:id, :hypothesis_id, :evidence_ids]
  defstruct [
    :id,
    :hypothesis_id,
    :evidence_ids,
    :conflict_type,
    :description,
    :created_at,
    :resolved_at,
    resolved: false,
    resolution: nil,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          hypothesis_id: Types.hypothesis_id(),
          evidence_ids: [Types.evidence_id()],
          conflict_type: conflict_type(),
          description: String.t() | nil,
          created_at: DateTime.t() | nil,
          resolved_at: DateTime.t() | nil,
          resolved: boolean(),
          resolution: String.t() | nil,
          metadata: map()
        }

  @doc """
  Create a new conflict between evidence items.

  ## Parameters

  - `hypothesis_id` - The hypothesis with conflicting evidence
  - `evidence_ids` - List of conflicting evidence IDs (minimum 2)
  - `conflict_type` - Type of conflict

  ## Options

  - `:description` - Human-readable conflict description
  - `:metadata` - Additional context
  """
  @spec new(Types.hypothesis_id(), [Types.evidence_id()], conflict_type(), keyword()) :: t()
  def new(hypothesis_id, evidence_ids, conflict_type, opts \\ [])
      when length(evidence_ids) >= 2 and conflict_type in [:direct, :temporal, :source, :logical] do
    %__MODULE__{
      id: generate_id(hypothesis_id, evidence_ids),
      hypothesis_id: hypothesis_id,
      evidence_ids: evidence_ids,
      conflict_type: conflict_type,
      description: Keyword.get(opts, :description),
      created_at: DateTime.utc_now(),
      resolved_at: nil,
      resolved: false,
      resolution: nil,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Mark conflict as resolved with explanation.
  """
  @spec resolve(t(), String.t()) :: t()
  def resolve(%__MODULE__{} = c, resolution) when is_binary(resolution) do
    %{c | resolved: true, resolved_at: DateTime.utc_now(), resolution: resolution}
  end

  @doc """
  Check if conflict is still active (unresolved).
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{resolved: resolved}), do: not resolved

  @doc """
  Encode conflict to DSL format.
  """
  @spec to_dsl(t()) :: String.t()
  def to_dsl(%__MODULE__{} = c) do
    evidence_refs = Enum.join(c.evidence_ids, ",")
    "C{for=#{c.hypothesis_id}}: contradicts(#{evidence_refs})"
  end

  # Private

  defp generate_id(hypothesis_id, evidence_ids) do
    hash =
      :crypto.hash(
        :sha256,
        "#{hypothesis_id}:#{Enum.join(evidence_ids, ":")}:#{System.system_time(:nanosecond)}"
      )
      |> Base.encode16(case: :lower)
      |> String.slice(0, 12)

    "C-#{hash}"
  end
end
