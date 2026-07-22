defmodule Mix.Tasks.Refs.Backlinks do
  @moduledoc """
  Lists incoming references (backlinks) to a node — derived at query time
  from the target side of other nodes' outgoing edges, never a stored,
  hand-synced second row.

  ## Usage

      mix refs.backlinks some.canonical.id
      mix refs.backlinks some.canonical.id --edge-type=cites
      mix refs.backlinks some.canonical.id --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.{Node, Resolver}

  @shortdoc "List incoming references to a node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args, strict: [json: :boolean, edge_type: :string])

    with [identifier] <- positional,
         %{} = node <- Node.resolve(identifier) do
      resolver_opts =
        if opts[:edge_type], do: [edge_type: String.to_existing_atom(opts[:edge_type])], else: []

      edges = Resolver.incoming(node.id, resolver_opts)
      report(node, edges, opts[:json])
    else
      nil ->
        Mix.shell().error("not found: #{Enum.at(positional, 0)}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("usage: mix refs.backlinks <identifier> [--edge-type=TYPE] [--json]")
        exit({:shutdown, 1})
    end
  end

  defp report(_node, edges, true) do
    payload =
      Enum.map(edges, fn e ->
        %{
          edge_type: e.edge_type,
          from: e.source.canonical_id,
          from_title: e.source.title
        }
      end)

    Mix.shell().info(Jason.encode!(payload))
  end

  defp report(node, [], _) do
    Mix.shell().info("no backlinks to #{node.canonical_id}")
  end

  defp report(node, edges, _) do
    Mix.shell().info("backlinks to #{node.canonical_id} (#{length(edges)}):")

    Enum.each(edges, fn e ->
      Mix.shell().info(
        "  #{e.source.canonical_id} --[#{e.edge_type}]--> (this)  (#{e.source.title})"
      )
    end)
  end
end
