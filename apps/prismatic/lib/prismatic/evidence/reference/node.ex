defmodule Prismatic.Evidence.Reference.Node do
  @moduledoc """
  Public API for referenceable platform nodes (documents, modules, routes,
  commands, agents, workflows, policies, tests, issues, decisions, ...).

  A node's `canonical_id` is its stable identity — it must survive file
  moves, renames and route changes. When identity needs to change, add an
  alias for the old id via `add_alias/3` rather than mutating
  `canonical_id` in place, so existing incoming references keep resolving.

  # PERF:UNBOUNDED_OK — `orphans/1` and `list/1` are admin/CLI listing
  # queries (`mix refs.orphans`); silently truncating results with a
  # `limit()` would hide real orphan/listing rows from the operator, which
  # is worse than an unbounded query on what is, in this pass's scope, a
  # deliberately unpopulated graph (see ADR-035 — no platform-wide
  # populate step exists yet).
  """

  import Ecto.Query

  alias Prismatic.Evidence.Reference.Schemas.{AliasSchema, EdgeSchema, NodeSchema}
  alias Prismatic.Evidence.Reference.Telemetry
  alias Prismatic.Repo

  @type kind :: atom()

  @doc """
  Registers a new referenceable node, or returns the existing row if
  `canonical_id` is already registered (idempotent by design — repeated
  `mix refs.scan` runs over unchanged content must not create duplicates).
  """
  @spec upsert(map()) :: {:ok, NodeSchema.t()} | {:error, Ecto.Changeset.t()}
  def upsert(attrs) do
    canonical_id = Map.get(attrs, :canonical_id) || Map.get(attrs, "canonical_id")

    # A nil canonical_id means required-field validation should fail via the
    # changeset, not crash here — Ecto forbids `nil` in a get_by comparison
    # (Ecto.Query.Builder.Filter.kw!/7 raises ArgumentError), so the lookup
    # is skipped entirely and attrs fall straight through to the changeset.
    existing = if canonical_id, do: Repo.get_by(NodeSchema, canonical_id: canonical_id)

    case existing do
      nil ->
        %NodeSchema{} |> NodeSchema.changeset(attrs) |> Repo.insert()

      existing ->
        existing |> NodeSchema.changeset(attrs) |> Repo.update()
    end
  end

  @spec get_by_canonical_id(String.t()) :: NodeSchema.t() | nil
  def get_by_canonical_id(canonical_id) do
    Repo.get_by(NodeSchema, canonical_id: canonical_id)
  end

  @spec get_by_id(Ecto.UUID.t()) :: NodeSchema.t() | nil
  def get_by_id(id), do: Repo.get(NodeSchema, id)

  @doc "Finds a node by canonical id first, falling back to alias resolution."
  @spec resolve(String.t(), keyword()) :: NodeSchema.t() | nil
  def resolve(identifier, opts \\ []) do
    started_at = System.monotonic_time()
    scope = Keyword.get(opts, :scope, "global")

    result =
      get_by_canonical_id(identifier) ||
        case Repo.get_by(AliasSchema, alias: identifier, scope: scope) do
          nil -> nil
          %AliasSchema{node_id: node_id} -> get_by_id(node_id)
        end

    Telemetry.emit_resolve(identifier, result != nil, System.monotonic_time() - started_at)
    result
  end

  @spec add_alias(NodeSchema.t(), String.t(), keyword()) ::
          {:ok, AliasSchema.t()} | {:error, Ecto.Changeset.t()}
  def add_alias(%NodeSchema{id: node_id}, alias_value, opts \\ []) do
    scope = Keyword.get(opts, :scope, "global")

    %AliasSchema{}
    |> AliasSchema.changeset(%{alias: alias_value, node_id: node_id, scope: scope})
    |> Repo.insert()
  end

  @spec aliases_of(NodeSchema.t()) :: [AliasSchema.t()]
  def aliases_of(%NodeSchema{id: node_id}) do
    Repo.all(from(a in AliasSchema, where: a.node_id == ^node_id))
  end

  @doc "Nodes with no incoming and no outgoing edges — candidates for pruning or review."
  @spec orphans(keyword()) :: [NodeSchema.t()]
  def orphans(opts \\ []) do
    kind = Keyword.get(opts, :kind)

    base =
      from(n in NodeSchema,
        left_join: out in EdgeSchema,
        on: out.source_id == n.id,
        left_join: inn in EdgeSchema,
        on: inn.target_id == n.id,
        where: is_nil(out.id) and is_nil(inn.id)
      )

    base = if kind, do: from(n in base, where: n.kind == ^kind), else: base
    Repo.all(base)
  end

  @spec list(keyword()) :: [NodeSchema.t()]
  def list(opts \\ []) do
    query = from(n in NodeSchema, order_by: [asc: n.canonical_id])

    query =
      if kind = Keyword.get(opts, :kind),
        do: from(n in query, where: n.kind == ^kind),
        else: query

    Repo.all(query)
  end
end
