defmodule Mix.Tasks.Refs.Explain do
  @moduledoc """
  Explains why two nodes are connected: shortest path between them (either
  edge direction is followed), via bounded BFS.

  ## Usage

      mix refs.explain some.canonical.id other.canonical.id
      mix refs.explain some.canonical.id other.canonical.id --depth=8 --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.{Node, Resolver}

  @shortdoc "Explain the shortest path between two nodes"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} = OptionParser.parse(args, strict: [json: :boolean, depth: :integer])

    with [source_id_str, target_id_str] <- positional,
         %{} = source <- Node.resolve(source_id_str),
         %{} = target <- Node.resolve(target_id_str) do
      max_depth = opts[:depth] || 5

      case Resolver.explain(source.id, target.id, max_depth: max_depth) do
        {:ok, path} -> report_path(source, target, path, opts[:json])
        {:error, :no_path_within_depth} -> report_no_path(source, target, opts[:json])
      end
    else
      nil ->
        Mix.shell().error("one or both identifiers did not resolve")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("usage: mix refs.explain <source> <target> [--depth=N] [--json]")
        exit({:shutdown, 1})
    end
  end

  defp report_path(_source, _target, path, true) do
    steps =
      Enum.map(path, fn e ->
        %{edge_type: e.edge_type, source_id: e.source_id, target_id: e.target_id}
      end)

    Mix.shell().info(Jason.encode!(%{connected: true, steps: steps}))
  end

  defp report_path(source, target, path, _) do
    Mix.shell().info("#{source.canonical_id} -> #{target.canonical_id}: #{length(path)} hop(s)")

    Enum.each(path, fn e -> Mix.shell().info("  --[#{e.edge_type}]-->") end)
  end

  defp report_no_path(_source, _target, true) do
    Mix.shell().info(Jason.encode!(%{connected: false}))
  end

  defp report_no_path(source, target, _) do
    Mix.shell().info(
      "no path found between #{source.canonical_id} and #{target.canonical_id} within depth limit"
    )
  end
end
