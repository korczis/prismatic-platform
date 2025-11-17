defmodule PrismaticClaude.SessionContext.IRGenerator.EdgeTypes do
  @moduledoc """
  Session-specific IR edge types for representing relationships between session events.

  Defines semantic edge types that capture causal, temporal, and logical
  relationships between session context events. These edges enable graph
  analysis, dependency tracking, and impact assessment.

  ## Session Edge Types

  - `:sequence` - Temporal ordering (A happened before B)
  - `:dependency` - Logical dependency (B requires A to complete)
  - `:impact` - Causal impact (A caused or influenced B)
  - `:related` - Related events (A and B are contextually related)
  - `:triggers` - Event triggering (A triggered B to occur)
  - `:validates` - Validation relationship (B validates A)
  - `:implements` - Implementation relationship (B implements A)
  - `:blocks` - Blocking relationship (A blocks B until resolved)

  ## IR.Edge Kind Mapping

  Session edge types map to standard IR.Edge kinds:

  - `sequence`, `dependency`, `triggers`, `blocks` → `:control` (control flow)
  - `impact`, `related`, `validates`, `implements` → `:data` (data flow)

  ## Examples

      # Sequence: action1 → action2 (temporal ordering)
      %IR.Edge{
        from: "action1",
        to: "action2",
        artifacts: ["session_state"],
        kind: :control
      }

      # Dependency: file_change → quality_check (logical dependency)
      %IR.Edge{
        from: "file_change",
        to: "quality_check",
        artifacts: ["modified_files"],
        kind: :data
      }

      # Impact: decision → file_change (causal impact)
      %IR.Edge{
        from: "decision",
        to: "file_change",
        artifacts: ["implementation_plan"],
        kind: :data
      }
  """

  @type session_edge_type ::
          :sequence
          | :dependency
          | :impact
          | :related
          | :triggers
          | :validates
          | :implements
          | :blocks

  @type ir_edge_kind :: :data | :control

  @doc """
  Map session edge type to IR.Edge kind.

  ## Examples

      iex> EdgeTypes.to_ir_kind(:sequence)
      :control

      iex> EdgeTypes.to_ir_kind(:impact)
      :data

      iex> EdgeTypes.to_ir_kind(:validates)
      :data
  """
  @spec to_ir_kind(session_edge_type()) :: ir_edge_kind()
  def to_ir_kind(:sequence), do: :control
  def to_ir_kind(:dependency), do: :control
  def to_ir_kind(:impact), do: :data
  def to_ir_kind(:related), do: :data
  def to_ir_kind(:triggers), do: :control
  def to_ir_kind(:validates), do: :data
  def to_ir_kind(:implements), do: :data
  def to_ir_kind(:blocks), do: :control

  @doc """
  Get edge weight for graph analysis.

  Higher weights indicate stronger relationships.

  ## Examples

      iex> EdgeTypes.weight(:dependency)
      10

      iex> EdgeTypes.weight(:related)
      1

      iex> EdgeTypes.weight(:blocks)
      20
  """
  @spec weight(session_edge_type()) :: pos_integer()
  def weight(:sequence), do: 5
  def weight(:dependency), do: 10
  def weight(:impact), do: 8
  def weight(:related), do: 1
  def weight(:triggers), do: 9
  def weight(:validates), do: 7
  def weight(:implements), do: 6
  def weight(:blocks), do: 20

  @doc """
  Check if edge type is critical (must not be violated).

  ## Examples

      iex> EdgeTypes.critical?(:dependency)
      true

      iex> EdgeTypes.critical?(:related)
      false

      iex> EdgeTypes.critical?(:blocks)
      true
  """
  @spec critical?(session_edge_type()) :: boolean()
  def critical?(:sequence), do: false
  def critical?(:dependency), do: true
  def critical?(:impact), do: false
  def critical?(:related), do: false
  def critical?(:triggers), do: true
  def critical?(:validates), do: true
  def critical?(:implements), do: true
  def critical?(:blocks), do: true

  @doc """
  Get edge directionality.

  Returns `:forward`, `:backward`, or `:bidirectional`.

  ## Examples

      iex> EdgeTypes.directionality(:sequence)
      :forward

      iex> EdgeTypes.directionality(:related)
      :bidirectional
  """
  @spec directionality(session_edge_type()) :: :forward | :backward | :bidirectional
  def directionality(:sequence), do: :forward
  def directionality(:dependency), do: :forward
  def directionality(:impact), do: :forward
  def directionality(:related), do: :bidirectional
  def directionality(:triggers), do: :forward
  def directionality(:validates), do: :forward
  def directionality(:implements), do: :forward
  def directionality(:blocks), do: :forward

  @doc """
  Get default artifact for edge type.

  ## Examples

      iex> EdgeTypes.default_artifact(:sequence)
      "session_state"

      iex> EdgeTypes.default_artifact(:dependency)
      "prerequisite_data"

      iex> EdgeTypes.default_artifact(:impact)
      "impact_data"
  """
  @spec default_artifact(session_edge_type()) :: String.t()
  def default_artifact(:sequence), do: "session_state"
  def default_artifact(:dependency), do: "prerequisite_data"
  def default_artifact(:impact), do: "impact_data"
  def default_artifact(:related), do: "context_link"
  def default_artifact(:triggers), do: "trigger_event"
  def default_artifact(:validates), do: "validation_result"
  def default_artifact(:implements), do: "implementation_artifact"
  def default_artifact(:blocks), do: "blocker_status"

  @doc """
  List all session edge types.

  ## Examples

      iex> EdgeTypes.all()
      [:sequence, :dependency, :impact, ...]
  """
  @spec all() :: [session_edge_type()]
  def all do
    [
      :sequence,
      :dependency,
      :impact,
      :related,
      :triggers,
      :validates,
      :implements,
      :blocks
    ]
  end

  @doc """
  Get edge type description.

  ## Examples

      iex> EdgeTypes.description(:sequence)
      "Temporal ordering (A happened before B)"

      iex> EdgeTypes.description(:dependency)
      "Logical dependency (B requires A to complete)"
  """
  @spec description(session_edge_type()) :: String.t()
  def description(:sequence), do: "Temporal ordering (A happened before B)"
  def description(:dependency), do: "Logical dependency (B requires A to complete)"
  def description(:impact), do: "Causal impact (A caused or influenced B)"
  def description(:related), do: "Related events (A and B are contextually related)"
  def description(:triggers), do: "Event triggering (A triggered B to occur)"
  def description(:validates), do: "Validation relationship (B validates A)"
  def description(:implements), do: "Implementation relationship (B implements A)"
  def description(:blocks), do: "Blocking relationship (A blocks B until resolved)"
end
