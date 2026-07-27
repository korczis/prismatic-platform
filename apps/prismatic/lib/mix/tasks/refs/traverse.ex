defmodule Mix.Tasks.Refs.Traverse do
  @moduledoc """
  Recursive, bounded, cycle-safe traversal from a node.

  ## Usage

      mix refs.traverse some.canonical.id
      mix refs.traverse some.canonical.id --direction=both --depth=3
      mix refs.traverse some.canonical.id --edge-type=cites --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.{EdgeType, Node, Resolver}

  @shortdoc "Recursive, bounded traversal from a node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args,
        strict: [json: :boolean, direction: :string, depth: :integer, edge_type: :string]
      )

    with [identifier] <- positional,
         %{} = node <- Node.resolve(identifier),
         {:ok, edge_type_opts} <- build_edge_type_opts(opts) do
      direction = parse_direction(opts[:direction])
      max_depth = opts[:depth] || 5
      resolver_opts = [max_depth: max_depth] ++ edge_type_opts

      {:ok, result} = Resolver.traverse(node.id, direction, resolver_opts)
      report(node, result, opts[:json])
    else
      nil ->
        Mix.shell().error("not found: #{Enum.at(positional, 0)}")
        exit({:shutdown, 1})

      {:error, :unknown_edge_type} ->
        Mix.shell().error("unrecognized --edge-type=#{opts[:edge_type]}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error(
          "usage: mix refs.traverse <identifier> [--direction=outgoing|incoming|both] [--depth=N] [--edge-type=TYPE] [--json]"
        )

        exit({:shutdown, 1})
    end
  end

  defp build_edge_type_opts(opts) do
    case opts[:edge_type] do
      nil ->
        {:ok, []}

      s ->
        case EdgeType.from_string(s) do
          nil -> {:error, :unknown_edge_type}
          type -> {:ok, [edge_type: type]}
        end
    end
  end

  defp parse_direction("outgoing"), do: :outgoing
  defp parse_direction("incoming"), do: :incoming
  defp parse_direction("both"), do: :both
  defp parse_direction(nil), do: :outgoing

  defp parse_direction(other) do
    Mix.shell().error("invalid --direction=#{other}, expected outgoing|incoming|both")
    exit({:shutdown, 1})
  end

  defp report(_node, result, true) do
    payload = %{
      nodes:
        Enum.map(result.nodes, &%{canonical_id: &1.canonical_id, kind: &1.kind, title: &1.title}),
      edges:
        Enum.map(result.edges, fn e ->
          %{edge_type: e.edge_type, source_id: e.source_id, target_id: e.target_id}
        end),
      truncated: result.truncated
    }

    Mix.shell().info(Jason.encode!(payload))
  end

  defp report(node, result, _) do
    Mix.shell().info(
      "traversal from #{node.canonical_id}: #{length(result.nodes)} node(s), #{length(result.edges)} edge(s)#{if result.truncated, do: " (TRUNCATED — depth limit reached)", else: ""}"
    )

    Enum.each(result.nodes, fn n ->
      Mix.shell().info("  #{n.canonical_id} (#{n.kind}) — #{n.title}")
    end)
  end
end
