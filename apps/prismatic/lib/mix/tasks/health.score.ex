# TACH:EXEMPT - Infrastructure mix task
# DOCS:NO_DOC_OK - Mix.Task callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Health.Score do
  @moduledoc """
  Report platform health score from measurable signals.

  ## Usage

      mix health.score              # Human-readable report
      mix health.score --json       # JSON output for dashboards
  """

  use Mix.Task

  @shortdoc "Report measurable platform health score"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [json: :boolean], aliases: [j: :json])

    if opts[:json] do
      health = Prismatic.NCLB.HealthScore.compute()
      Mix.shell().info(Jason.encode!(health, pretty: true))
    else
      Mix.shell().info(Prismatic.NCLB.HealthScore.report())
    end
  end
end
