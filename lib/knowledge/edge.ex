defmodule Knowledge.Edge do
  @moduledoc """
  Canonical knowledge graph edge, connecting two `Knowledge.Node` ids.

  Every edge carries provenance (where the relation was observed) and a
  confidence level. `confidence: :explicit` means the source text contained
  an unambiguous reference (a Markdown/wiki link, a frontmatter field, an
  ADR "Supersedes:" line). `confidence: :inferred` means the relation was
  derived heuristically (e.g. a canonical-concept name mentioned in prose).

  Never emit an edge without provenance — an edge nobody can trace back to
  a source line is not a fact, it's a guess wearing a fact's clothes.
  """

  @enforce_keys [:from, :to, :type, :provenance]
  defstruct [:from, :to, :type, :provenance, confidence: :explicit]

  @type edge_type ::
          :related
          | :part_of
          | :depends_on
          | :implements
          | :documents
          | :supersedes
          | :superseded_by
          | :specified_by
          | :decided_by
          | :researched_by
          | :references
          | :belongs_to_application
          | :behaviour_of
          | :protocol_implementation
          | :uses
          | :supervises
          | :child_of

  @type confidence :: :explicit | :inferred

  @type provenance :: %{
          required(:path) => String.t(),
          optional(:line) => non_neg_integer() | nil,
          optional(:context) => String.t() | nil
        }

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          type: edge_type(),
          provenance: provenance(),
          confidence: confidence()
        }

  @doc "Build an edge with explicit confidence (default)."
  @spec new(String.t(), String.t(), edge_type(), provenance(), confidence()) :: t()
  def new(from, to, type, provenance, confidence \\ :explicit) do
    %__MODULE__{from: from, to: to, type: type, provenance: provenance, confidence: confidence}
  end
end
