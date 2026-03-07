defmodule Mix.Tasks.Aiad.Bootstrap do
  @moduledoc """
  Control AIAD Bootstrap Service.

  ## Usage

      # Show bootstrap status
      mix aiad.bootstrap

      # Force reload all AIAD entities
      mix aiad.bootstrap --reload

      # Show detailed health information
      mix aiad.bootstrap --health

      # Output as JSON
      mix aiad.bootstrap --json
  """

  use Mix.Task

  @shortdoc "Control AIAD Bootstrap Service"

  @requirements ["app.start"]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          reload: :boolean,
          health: :boolean,
          json: :boolean
        ],
        aliases: [r: :reload, h: :health, j: :json]
      )

    if Keyword.get(opts, :reload, false) do
      Prismatic.AIAD.BootstrapService.reload()
      Process.sleep(500)
      Mix.shell().info("AIAD entities reloaded.")
    end

    health = Prismatic.AIAD.BootstrapService.health()

    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(health))
    else
      output_text(health, opts)
    end
  end

  defp output_text(health, opts) do
    Mix.shell().info("\n=== AIAD Bootstrap Service ===\n")

    status_icon =
      case health.status do
        :healthy -> "healthy"
        :loading -> "loading..."
        :down -> "DOWN"
        _ -> "unknown"
      end

    Mix.shell().info("  Status:     #{status_icon}")
    Mix.shell().info("  Ready:      #{health.ready}")
    Mix.shell().info("  Agents:     #{health.agents}")
    Mix.shell().info("  Commands:   #{health.commands}")
    Mix.shell().info("  Policies:   #{health.policies}")

    if health.load_duration_ms do
      Mix.shell().info("  Load Time:  #{health.load_duration_ms}ms")
    end

    if health.errors > 0 do
      Mix.shell().info("  Errors:     #{health.errors}")
    end

    if Keyword.get(opts, :health, false) do
      Mix.shell().info("\n--- Agent Summary ---")
      agents = Prismatic.AIAD.BootstrapService.list_agents()

      agents
      |> Enum.take(10)
      |> Enum.each(fn agent ->
        Mix.shell().info("  #{agent.id}: #{agent.name || "unnamed"}")
      end)

      if length(agents) > 10 do
        Mix.shell().info("  ... and #{length(agents) - 10} more")
      end
    end

    Mix.shell().info("")
  end
end
