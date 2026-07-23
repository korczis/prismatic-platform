defmodule Mix.Tasks.Refs.Broken do
  @moduledoc """
  Lists broken references in the graph: nodes whose `source_path` no
  longer exists on disk, and edges whose `inverse_edge_type` no longer
  matches the `EdgeType` registry.

  This is a thin CLI wrapper over
  `Mix.Tasks.Check.Doctrines.Nllb.check_reference_graph/0` — the same
  check the NLLB doctrine's opt-in `--with-graph` mode runs — so
  "broken" means the same thing whether you're checking interactively
  (`mix refs.broken`) or in the doctrine gate (`mix check.doctrines
  --pillar nllb --with-graph`). One check, two entry points.

  ## Usage

      mix refs.broken
      mix refs.broken --json
  """
  use Mix.Task

  alias Mix.Tasks.Check.Doctrines.Nllb

  @shortdoc "List broken references (dangling source_path, inverse mismatches)"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(args, strict: [json: :boolean])

    violations = Nllb.check_reference_graph()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(violations))
    else
      report(violations)
    end

    if violations != [], do: exit({:shutdown, 1})
  end

  defp report([]), do: Mix.shell().info("no broken references found.")

  defp report(violations) do
    Mix.shell().info("#{length(violations)} broken reference(s):")
    Enum.each(violations, fn v -> Mix.shell().info("  [#{v.check}] #{v.file}: #{v.message}") end)
  end
end
