# TACH:EXEMPT - Mix task infrastructure
# DOCS:NO_DOCTEST_OK - Mix task with side effects
defmodule Mix.Tasks.Incident.Loop do
  @moduledoc """
  Run the reality gap detection loop with persistence.

  Detects claim drift, doctrine gaps, and compilation issues,
  then persists results to docs/reports/reality_gaps.jsonl.

  ## Usage

      mix incident.loop              # Run detection loop and persist
      mix incident.loop --history    # Show past detection runs
      mix incident.loop --diff       # Show remediated vs persisting gaps
      mix incident.loop --json       # JSON output for current run
  """

  use Mix.Task

  @shortdoc "Reality gap detection loop with JSONL persistence"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [history: :boolean, diff: :boolean, json: :boolean]
      )

    alias Prismatic.NCLB.IncidentLoop

    cond do
      opts[:history] ->
        show_history(IncidentLoop)

      opts[:diff] ->
        show_diff(IncidentLoop)

      opts[:json] ->
        result = IncidentLoop.run_detection_loop()
        IO.puts(Jason.encode!(result, pretty: true))

      true ->
        _result = IncidentLoop.run_detection_loop()
        IO.puts(IncidentLoop.report())
        IO.puts("\nResults persisted to docs/reports/reality_gaps.jsonl")
    end
  end

  defp show_history(incident_loop) do
    case incident_loop.load_history() do
      {:ok, runs} ->
        IO.puts("REALITY GAP HISTORY (#{length(runs)} runs)")
        IO.puts(String.duplicate("=", 50))

        Enum.each(Enum.take(runs, 10), fn run ->
          IO.puts(
            "\n#{run["run_at"]} | Score: #{run["health_score"]} (#{run["health_grade"]}) | Incidents: #{run["incident_count"]}"
          )
        end)

      {:error, reason} ->
        IO.puts("Error loading history: #{reason}")
    end
  end

  defp show_diff(incident_loop) do
    diff = incident_loop.check_remediated()

    IO.puts("REALITY GAP DIFF")
    IO.puts(String.duplicate("=", 50))
    IO.puts("Previous Score: #{diff.previous_score || "N/A"}")
    IO.puts("Current Score:  #{diff.current_score}")
    IO.puts("")
    IO.puts("REMEDIATED (#{length(diff.remediated)}):")
    Enum.each(diff.remediated, &IO.puts("  + #{&1}"))
    IO.puts("PERSISTING (#{length(diff.persisting)}):")
    Enum.each(diff.persisting, &IO.puts("  = #{&1}"))
    IO.puts("NEW (#{length(diff.new)}):")
    Enum.each(diff.new, &IO.puts("  - #{&1}"))
  end
end
