defmodule Mix.Tasks.Refs.Validate do
  @moduledoc """
  Validates referential integrity of the reference graph.

  Checks:
  - every edge's `edge_type` is a registered `Prismatic.Evidence.Reference.EdgeType`
  - every edge's `inverse_edge_type` matches the registry (never hand-authored,
    so a mismatch means the row was written outside `Reference.Edge.create/1`)
  - no orphan nodes exist unless `--allow-orphans`
  - no duplicate `canonical_id` across nodes (enforced by DB unique index,
    re-checked here so a broken migration/constraint doesn't go unnoticed)
  - no alias resolves to more than one active node in the same scope

  ## Usage

      mix refs.validate
      mix refs.validate --json
      mix refs.validate --allow-orphans

  Exits non-zero on any violation.

  # PERF:UNBOUNDED_OK — this is an exhaustive integrity sweep, not a
  # request-path query: every node/edge/alias row must be checked, so a
  # `limit()` would silently make the validator miss real violations past
  # the cutoff, which is worse than the query being unbounded.
  """
  use Mix.Task

  import Ecto.Query

  alias Prismatic.Evidence.Reference.EdgeType
  alias Prismatic.Evidence.Reference.Schemas.{AliasSchema, EdgeSchema, NodeSchema}
  alias Prismatic.Repo

  @shortdoc "Validate reference-graph integrity"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args, strict: [json: :boolean, allow_orphans: :boolean])

    errors =
      []
      |> check_edge_types()
      |> check_inverse_consistency()
      |> check_duplicate_canonical_ids()
      |> check_alias_uniqueness()
      |> maybe_check_orphans(opts[:allow_orphans])

    if opts[:json] do
      Mix.shell().info(Jason.encode!(%{errors: errors, error_count: length(errors)}))
    else
      report(errors)
    end

    if errors != [], do: exit({:shutdown, 1})
  end

  defp check_edge_types(errors) do
    # edge_type/inverse_edge_type come back from Ecto already cast to atoms
    # (Ecto.Enum), not strings — no String.to_existing_atom/1 needed or
    # correct here.
    bad =
      Repo.all(from(e in EdgeSchema, select: {e.id, e.edge_type}))
      |> Enum.reject(fn {_id, type} -> EdgeType.valid_type?(type) end)
      |> Enum.map(fn {id, type} -> "edge #{id}: unregistered edge_type #{inspect(type)}" end)

    errors ++ bad
  end

  defp check_inverse_consistency(errors) do
    bad =
      Repo.all(from(e in EdgeSchema, select: {e.id, e.edge_type, e.inverse_edge_type}))
      |> Enum.reject(fn {_id, type, inverse} -> EdgeType.inverse(type) == inverse end)
      |> Enum.map(fn {id, type, inverse} ->
        "edge #{id}: stored inverse_edge_type=#{inverse} does not match registry inverse of #{type}"
      end)

    errors ++ bad
  end

  defp check_duplicate_canonical_ids(errors) do
    dupes =
      Repo.all(
        from(n in NodeSchema,
          group_by: n.canonical_id,
          having: count(n.id) > 1,
          select: {n.canonical_id, count(n.id)}
        )
      )
      |> Enum.map(fn {id, count} -> "canonical_id #{inspect(id)} is used by #{count} nodes" end)

    errors ++ dupes
  end

  defp check_alias_uniqueness(errors) do
    dupes =
      Repo.all(
        from(a in AliasSchema,
          group_by: [a.alias, a.scope],
          having: count(a.id) > 1,
          select: {a.alias, a.scope, count(a.id)}
        )
      )
      |> Enum.map(fn {a, scope, count} ->
        "alias #{inspect(a)} in scope #{inspect(scope)} resolves to #{count} nodes"
      end)

    errors ++ dupes
  end

  defp maybe_check_orphans(errors, true), do: errors

  defp maybe_check_orphans(errors, _) do
    orphan_count = length(Prismatic.Evidence.Reference.Node.orphans())

    if orphan_count > 0 do
      errors ++
        [
          "#{orphan_count} orphan node(s) found — run `mix refs.orphans` for the list, or pass --allow-orphans"
        ]
    else
      errors
    end
  end

  defp report([]), do: Mix.shell().info("OK — reference graph is internally consistent.")

  defp report(errors) do
    Mix.shell().error("#{length(errors)} error(s):")
    Enum.each(errors, fn e -> Mix.shell().error("  - #{e}") end)
  end
end
