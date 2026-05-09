# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Health.Score do
  @moduledoc """
  Report platform health score from measurable signals.

  ## Usage

      mix health.score              # Human-readable report
      mix health.score --json       # JSON output for dashboards
      mix health.score --min 50     # Exit non-zero if score < 50 (for CI gating)
      mix health.score --json --min 60  # JSON + threshold gating
  """

  use Mix.Task

  @shortdoc "Report measurable platform health score"

  @doc "Report platform health score from measurable signals; --json for dashboards, --min N for CI threshold gating."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [json: :boolean, min: :integer],
        aliases: [j: :json, m: :min]
      )

    health = Prismatic.NCLB.HealthScore.compute()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(health, pretty: true))
    else
      Mix.shell().info(Prismatic.NCLB.HealthScore.report())
    end

    if opts[:min] do
      threshold = opts[:min]

      if health.score < threshold do
        Mix.raise(
          "Health score #{health.score}/100 is below minimum threshold #{threshold}. " <>
            "Grade: #{health.grade}. Run `mix health.score` for details."
        )
      else
        Mix.shell().info(
          "Health gate passed: #{health.score}/100 >= #{threshold} (#{health.grade})"
        )
      end
    end
  end
end
