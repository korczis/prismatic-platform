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

  alias Prismatic.Evidence.Reference.{EdgeType, Node, Resolver}

  @shortdoc "List incoming references to a node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args, strict: [json: :boolean, edge_type: :string])

    with [identifier] <- positional,
         %{} = node <- Node.resolve(identifier),
         {:ok, resolver_opts} <- build_resolver_opts(opts) do
      edges = Resolver.incoming(node.id, resolver_opts)
      report(node, edges, opts[:json])
    else
      nil ->
        Mix.shell().error("not found: #{Enum.at(positional, 0)}")
        exit({:shutdown, 1})

      {:error, :unknown_edge_type} ->
        Mix.shell().error("unrecognized --edge-type=#{opts[:edge_type]}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("usage: mix refs.backlinks <identifier> [--edge-type=TYPE] [--json]")
        exit({:shutdown, 1})
    end
  end

  defp build_resolver_opts(opts) do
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
