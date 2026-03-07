defmodule Mix.Tasks.Aiad.Health do
  @moduledoc """
  AIAD ecosystem health monitoring.

  Performs comprehensive health checks across all AIAD components:
  agents, commands, policies, bootstrap service, and cross-tool integration.

  ## Usage

      # Quick health check
      mix aiad.health

      # Detailed report with recommendations
      mix aiad.health --detailed

      # Output as JSON (for CI/automation)
      mix aiad.health --json

      # Check specific component
      mix aiad.health --component bootstrap
      mix aiad.health --component agents
      mix aiad.health --component commands
  """

  use Mix.Task

  @shortdoc "AIAD ecosystem health monitoring"

  @requirements ["app.start"]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          detailed: :boolean,
          json: :boolean,
          component: :string
        ],
        aliases: [d: :detailed, j: :json, c: :component]
      )

    component = Keyword.get(opts, :component)

    checks = %{
      bootstrap: if(component in [nil, "bootstrap"], do: check_bootstrap(), else: nil),
      agents: if(component in [nil, "agents"], do: check_agents(), else: nil),
      commands: if(component in [nil, "commands"], do: check_commands(), else: nil),
      policies: if(component in [nil, "policies"], do: check_policies(), else: nil),
      filesystem: if(component in [nil, "filesystem"], do: check_filesystem(), else: nil)
    }

    overall = determine_overall_status(checks)

    result = %{
      status: overall,
      checks: checks,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(result))
    else
      output_text(result, opts)
    end

    case overall do
      :healthy -> :ok
      :degraded -> exit({:shutdown, 1})
      _ -> exit({:shutdown, 2})
    end
  end

  defp check_bootstrap do
    try do
      health = Prismatic.AIAD.BootstrapService.health()

      %{
        status: health.status,
        ready: health.ready,
        agents_loaded: health.agents,
        commands_loaded: health.commands,
        policies_loaded: health.policies,
        load_time_ms: health.load_duration_ms
      }
    rescue
      _ -> %{status: :down, ready: false, error: "Service not running"}
    end
  end

  defp check_agents do
    dir = ".aiad/agents"

    if File.dir?(dir) do
      files = Path.join(dir, "*.agent.md") |> Path.wildcard()
      %{status: :healthy, count: length(files), directory: dir}
    else
      %{status: :missing, count: 0, directory: dir, error: "Directory not found"}
    end
  end

  defp check_commands do
    dir = ".aiad/commands"

    if File.dir?(dir) do
      files = Path.join(dir, "*.cmd.md") |> Path.wildcard()
      %{status: :healthy, count: length(files), directory: dir}
    else
      %{status: :missing, count: 0, directory: dir, error: "Directory not found"}
    end
  end

  defp check_policies do
    dir = ".aiad/policies"

    if File.dir?(dir) do
      files = Path.join(dir, "*.policy.md") |> Path.wildcard()
      %{status: :healthy, count: length(files), directory: dir}
    else
      %{status: :missing, count: 0, directory: dir, error: "Directory not found"}
    end
  end

  defp check_filesystem do
    checks = %{
      aiad_dir: File.dir?(".aiad"),
      agents_dir: File.dir?(".aiad/agents"),
      commands_dir: File.dir?(".aiad/commands"),
      policies_dir: File.dir?(".aiad/policies"),
      lib_dir: File.dir?(".aiad/lib"),
      index_file: File.exists?(".claude/aiad-index.json")
    }

    all_present = Enum.all?(Map.values(checks), & &1)
    %{status: if(all_present, do: :healthy, else: :degraded), checks: checks}
  end

  defp determine_overall_status(checks) do
    statuses =
      checks
      |> Map.values()
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&Map.get(&1, :status, :unknown))

    cond do
      :down in statuses -> :unhealthy
      :missing in statuses -> :degraded
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      true -> :degraded
    end
  end

  defp output_text(result, opts) do
    Mix.shell().info("\n=== AIAD Health Report ===\n")

    status_str =
      case result.status do
        :healthy -> "HEALTHY"
        :degraded -> "DEGRADED"
        :unhealthy -> "UNHEALTHY"
        _ -> "UNKNOWN"
      end

    Mix.shell().info("  Overall: #{status_str}")
    Mix.shell().info("")

    for {name, check} <- result.checks, check != nil do
      label = name |> Atom.to_string() |> String.capitalize()
      status = Map.get(check, :status, :unknown)
      Mix.shell().info("  #{label}: #{status}")

      if Keyword.get(opts, :detailed, false) do
        check
        |> Map.drop([:status])
        |> Enum.each(fn {k, v} ->
          Mix.shell().info("    #{k}: #{inspect(v)}")
        end)
      end
    end

    Mix.shell().info("")
  end
end
