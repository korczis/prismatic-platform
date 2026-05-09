# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Incident.Detect do
  @moduledoc """
  Run incident detection loop and report findings.

  Detects claim drift, doctrine enforcement gaps, and compilation issues.
  Classifies each incident and suggests remediation.

  ## Usage

      mix incident.detect          # Human-readable report
      mix incident.detect --json   # JSON output for dashboards
      mix incident.detect --fail   # Exit non-zero if critical incidents found
  """

  use Mix.Task

  alias Prismatic.NCLB.IncidentLoop

  @shortdoc "Detect platform incidents via closed-loop analysis"

  @doc "Detect claim drift, doctrine gaps, and compilation issues; --fail exits non-zero on critical."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [json: :boolean, fail: :boolean],
        aliases: [j: :json, f: :fail]
      )

    result = IncidentLoop.run_detection_loop()

    if opts[:json] do
      json_result = %{
        run_at: result.run_at,
        health_score: result.health_before.score,
        health_grade: result.health_before.grade,
        summary: result.summary,
        incidents:
          Enum.map(result.incidents, fn incident ->
            %{
              id: incident.id,
              type: incident.type,
              classification: incident.classification,
              description: incident.description,
              remediation: incident.remediation,
              evidence: incident.evidence
            }
          end)
      }

      Mix.shell().info(Jason.encode!(json_result, pretty: true))
    else
      Mix.shell().info(IncidentLoop.report())
    end

    if opts[:fail] == true and result.summary.critical > 0 do
      Mix.raise(
        "#{result.summary.critical} critical incident(s) detected. " <>
          "Run `mix incident.detect` for details."
      )
    end
  end
end
