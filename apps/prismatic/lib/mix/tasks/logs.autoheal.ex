defmodule Mix.Tasks.Logs.Autoheal do
  @shortdoc "List recent autoheal candidates from the observability event store."

  @moduledoc """
  Surface fingerprint clusters that the autoheal substrate considers
  worth investigating, with classification + remediation hints.

      mix logs.autoheal               # last 30 minutes, top 25
      mix logs.autoheal --window 60   # last 60 minutes
      mix logs.autoheal --json
  """

  use Mix.Task

  alias Prismatic.Observability.AutohealBridge

  @switches [
    window: :integer,
    limit: :integer,
    json: :boolean
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, switches: @switches)
    Mix.Task.run("app.start")

    candidates =
      AutohealBridge.candidates(
        Prismatic.Repo,
        window_minutes: Keyword.get(opts, :window, 30),
        limit: Keyword.get(opts, :limit, 25)
      )

    if opts[:json] do
      IO.puts(Jason.encode!(candidates))
    else
      Mix.shell().info(
        "\n#{length(candidates)} autoheal candidates (last #{Keyword.get(opts, :window, 30)} min):\n"
      )

      Enum.each(candidates, fn c ->
        ts = c.last_seen && DateTime.to_iso8601(c.last_seen)
        sample = c.sample
        msg = (sample && sample.message) || "-"

        IO.puts(
          "#{c.fingerprint}  count=#{c.count}  level=#{c.level}  class=#{c.classification}  last=#{ts}"
        )

        IO.puts("  msg: #{String.slice(msg, 0, 120)}")
        IO.puts("  hint: #{c.remediation_hint.summary}")
        IO.puts("")
      end)
    end
  end
end
