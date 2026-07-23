defmodule Prismatic.Evidence.Reference.Edge do
  @moduledoc """
  Public API for authoring typed edges between reference nodes.

  Edges are authored once, on the forward direction only. `EdgeType`
  supplies the inverse; `Resolver.incoming/1` derives backlinks by querying
  `target_id`, so there is never a second row to keep in sync by hand.

  For `cycle_policy: :forbidden` edge types (hierarchy, supersession,
  aliasing, redirects), `create/1` refuses an edge that would close a cycle
  — checked by traversing the *existing* graph in the edge's own direction
  before insert, not merely at query time.

  # PERF:UNBOUNDED_OK — `reachable?/6`'s query fetches only the direct
  # out-edges of the *current* node during a `max_depth`-bounded DFS
  # (`would_create_cycle?/4`, default 500), not an unbounded table scan; a
  # row `limit()` here would silently cap fan-out and let real cycles slip
  # through undetected.
  """

  import Ecto.Query

  alias Prismatic.Evidence.Reference.EdgeType
  alias Prismatic.Evidence.Reference.Error
  alias Prismatic.Evidence.Reference.Schemas.EdgeSchema
  alias Prismatic.Evidence.Reference.Telemetry
  alias Prismatic.Repo

  @type create_result :: {:ok, EdgeSchema.t()} | {:error, Error.t() | Ecto.Changeset.t()}

  @spec create(map()) :: create_result()
  def create(attrs) do
    source_id = fetch(attrs, :source_id)
    target_id = fetch(attrs, :target_id)
    edge_type = fetch(attrs, :edge_type) |> to_atom()

    result =
      cond do
        source_id == target_id ->
          Telemetry.emit_edge_rejected(:self_loop, edge_type)

          {:error,
           Error.new(:invalid_edge_type, "an edge cannot connect a node to itself",
             source: source_id,
             target: target_id,
             edge_type: edge_type
           )}

        not EdgeType.valid_type?(edge_type) ->
          Telemetry.emit_edge_rejected(:invalid_edge_type, edge_type)

          {:error,
           Error.new(:invalid_edge_type, "unregistered edge type: #{inspect(edge_type)}",
             edge_type: edge_type
           )}

        EdgeType.cycle_policy(edge_type) == :forbidden and
            would_create_cycle?(source_id, target_id, edge_type) ->
          Telemetry.emit_edge_rejected(:forbidden_cycle, edge_type)

          {:error,
           Error.new(
             :forbidden_cycle,
             "creating this #{edge_type} edge would close a cycle, which #{edge_type} forbids",
             source: source_id,
             target: target_id,
             edge_type: edge_type
           )}

        true ->
          %EdgeSchema{} |> EdgeSchema.changeset(attrs) |> Repo.insert()
      end

    case result do
      {:ok, edge} ->
        Telemetry.emit_edge_created(edge_type, source_id, target_id)
        {:ok, edge}

      other ->
        other
    end
  end

  @doc """
  Whether adding `source -> target` of `edge_type` would create a cycle,
  i.e. `target` can already reach `source` via edges of the same type.
  Bounded traversal — this is a pre-insert safety check, not a general
  graph query, so it fails closed (reports a cycle) rather than looping
  forever on a pathological existing graph.
  """
  @spec would_create_cycle?(Ecto.UUID.t(), Ecto.UUID.t(), atom(), pos_integer()) :: boolean()
  def would_create_cycle?(source_id, target_id, edge_type, max_depth \\ 500) do
    reachable?(target_id, source_id, edge_type, MapSet.new(), 0, max_depth)
  end

  defp reachable?(_current, _goal, _edge_type, _visited, depth, max_depth) when depth > max_depth,
    do: true

  defp reachable?(current, goal, edge_type, visited, depth, max_depth) do
    cond do
      current == goal ->
        true

      MapSet.member?(visited, current) ->
        false

      true ->
        visited = MapSet.put(visited, current)

        next_ids =
          from(e in EdgeSchema,
            where: e.source_id == ^current and e.edge_type == ^Atom.to_string(edge_type),
            select: e.target_id
          )
          |> Repo.all()

        Enum.any?(next_ids, fn nid ->
          reachable?(nid, goal, edge_type, visited, depth + 1, max_depth)
        end)
    end
  end

  defp fetch(attrs, key) do
    Map.get(attrs, key) || Map.get(attrs, Atom.to_string(key))
  end

  defp to_atom(nil), do: nil
  defp to_atom(a) when is_atom(a), do: a
  defp to_atom(s) when is_binary(s), do: EdgeType.from_string(s) || :__unregistered__
end
