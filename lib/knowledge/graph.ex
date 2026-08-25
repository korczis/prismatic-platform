defmodule Knowledge.Graph do
  @moduledoc """
  Orchestrates extraction across all registered extractors and assembles the
  raw (pre-resolution) node/edge collection.

  This module owns exactly one responsibility: run every extractor's
  `discover/2` + `extract/3`, collect the results, and report per-file
  failures without aborting the whole sync (spec §18: "Nikdy nepřepisuj
  informace" — losing an entire sync run to one malformed file would be
  worse than skipping that file and reporting it).

  Phase 1 registers only `Knowledge.Extractor.Markdown`. Phase 2 adds
  `Knowledge.Extractor.Elixir` / `Knowledge.Extractor.ExDoc` here — this
  module does not need to change, since it iterates the extractor list
  generically via the `Knowledge.Extractor` behaviour contract.
  """

  alias Knowledge.{Node, Edge}

  @extractors [Knowledge.Extractor.Markdown]

  defmodule Result do
    @moduledoc "Raw extraction output before resolution."
    defstruct nodes: [], edges: [], errors: [], sources_scanned: 0
  end

  @doc "Run all registered extractors against `root` and return a `Result`."
  @spec build(String.t(), keyword()) :: Result.t()
  def build(root, opts \\ []) do
    extractors = Keyword.get(opts, :extractors, @extractors)

    Enum.reduce(extractors, %Result{}, fn extractor, acc ->
      paths = extractor.discover(root, opts)

      {nodes, edges, errors} =
        Enum.reduce(paths, {[], [], []}, fn path, {n, e, err} ->
          case extractor.extract(root, path, opts) do
            {:ok, new_nodes, new_edges} -> {new_nodes ++ n, new_edges ++ e, err}
            {:error, reason} -> {n, e, [{extractor.name(), reason} | err]}
          end
        end)

      %Result{
        nodes: acc.nodes ++ nodes,
        edges: acc.edges ++ edges,
        errors: acc.errors ++ errors,
        sources_scanned: acc.sources_scanned + length(paths)
      }
    end)
  end

  @doc "Index nodes by id for O(1) lookup during resolution/rendering."
  @spec index_by_id([Node.t()]) :: %{String.t() => Node.t()}
  def index_by_id(nodes), do: Map.new(nodes, &{&1.id, &1})

  @doc "Group edges by their `from` node id."
  @spec index_edges_by_from([Edge.t()]) :: %{String.t() => [Edge.t()]}
  def index_edges_by_from(edges), do: Enum.group_by(edges, & &1.from)

  @doc "Group edges by their `to` node id (for backlinks)."
  @spec index_edges_by_to([Edge.t()]) :: %{String.t() => [Edge.t()]}
  def index_edges_by_to(edges), do: Enum.group_by(edges, & &1.to)
end
