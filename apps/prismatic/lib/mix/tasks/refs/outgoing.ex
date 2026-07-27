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

  alias Prismatic.Evidence.Reference.{EdgeType, Node, Resolver}

  @shortdoc "List outgoing references from a node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args, strict: [json: :boolean, edge_type: :string])

    with [identifier] <- positional,
         %{} = node <- Node.resolve(identifier),
         {:ok, resolver_opts} <- build_resolver_opts(opts) do
      edges = Resolver.outgoing(node.id, resolver_opts)
      report(node, edges, opts[:json])
    else
      nil ->
        Mix.shell().error("not found: #{Enum.at(positional, 0)}")
        exit({:shutdown, 1})

      {:error, :unknown_edge_type} ->
        Mix.shell().error("unrecognized --edge-type=#{opts[:edge_type]}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("usage: mix refs.outgoing <identifier> [--edge-type=TYPE] [--json]")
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
