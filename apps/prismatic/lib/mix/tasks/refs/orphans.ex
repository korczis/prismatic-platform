defmodule Mix.Tasks.Refs.Orphans do
  @moduledoc """
  Lists reference nodes with neither incoming nor outgoing edges —
  candidates for pruning, or evidence that a node was registered but never
  actually linked up.

  ## Usage

      mix refs.orphans
      mix refs.orphans --kind=document
      mix refs.orphans --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.Node

  @shortdoc "List orphaned reference nodes"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(args, strict: [json: :boolean, kind: :string])

    node_opts = if opts[:kind], do: [kind: String.to_existing_atom(opts[:kind])], else: []
    orphans = Node.orphans(node_opts)

    if opts[:json] do
      payload =
        Enum.map(orphans, &%{canonical_id: &1.canonical_id, kind: &1.kind, title: &1.title})

      Mix.shell().info(Jason.encode!(payload))
    else
      report(orphans)
    end
  end

  defp report([]), do: Mix.shell().info("no orphan nodes.")

  defp report(orphans) do
    Mix.shell().info("#{length(orphans)} orphan node(s):")

    Enum.each(orphans, fn n ->
      Mix.shell().info("  #{n.canonical_id} (#{n.kind}) — #{n.title}")
    end)
  end
end
