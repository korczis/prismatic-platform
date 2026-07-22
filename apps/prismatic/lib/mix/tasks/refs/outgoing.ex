defmodule Mix.Tasks.Refs.Outgoing do
  @moduledoc """
  Lists outgoing references from a node — what this node references, cites,
  depends on, etc.

  ## Usage

      mix refs.outgoing some.canonical.id
      mix refs.outgoing some.canonical.id --edge-type=depends_on
      mix refs.outgoing some.canonical.id --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.{Node, Resolver}

  @shortdoc "List outgoing references from a node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args, strict: [json: :boolean, edge_type: :string])

    with [identifier] <- positional,
         %{} = node <- Node.resolve(identifier) do
      resolver_opts =
        if opts[:edge_type], do: [edge_type: String.to_existing_atom(opts[:edge_type])], else: []

      edges = Resolver.outgoing(node.id, resolver_opts)
      report(node, edges, opts[:json])
    else
      nil ->
        Mix.shell().error("not found: #{Enum.at(positional, 0)}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("usage: mix refs.outgoing <identifier> [--edge-type=TYPE] [--json]")
        exit({:shutdown, 1})
    end
  end

  defp report(_node, edges, true) do
    payload =
      Enum.map(edges, fn e ->
        %{
          edge_type: e.edge_type,
          to: e.target.canonical_id,
          to_title: e.target.title
        }
      end)

    Mix.shell().info(Jason.encode!(payload))
  end

  defp report(node, [], _) do
    Mix.shell().info("no outgoing references from #{node.canonical_id}")
  end

  defp report(node, edges, _) do
    Mix.shell().info("outgoing references from #{node.canonical_id} (#{length(edges)}):")

    Enum.each(edges, fn e ->
      Mix.shell().info(
        "  (this) --[#{e.edge_type}]--> #{e.target.canonical_id}  (#{e.target.title})"
      )
    end)
  end
end
