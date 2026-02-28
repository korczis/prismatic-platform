defmodule Mix.Tasks.Upgrade.Status do
  @moduledoc """
  Display current system upgrade status and health.

  ## Usage

      # Show overall status
      mix upgrade.status

      # Show detailed status with module versions
      mix upgrade.status --verbose

      # Show health metrics
      mix upgrade.status --health

      # Continuous monitoring
      mix upgrade.status --watch

  ## Options

    * `--verbose` - Show detailed module information
    * `--health` - Include health metrics
    * `--watch` - Continuous monitoring (refresh every 2 seconds)
    * `--modules` - Filter by specific modules (comma-separated)

  """

  @shortdoc "Display upgrade status and system health"

  use Mix.Task

  alias Prismatic.Upgrades.{Executor, Safety}

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _argv, _} =
      OptionParser.parse(args,
        strict: [
          verbose: :boolean,
          health: :boolean,
          watch: :boolean,
          modules: :string
        ]
      )

    # Start application
    Mix.Task.run("app.start")

    if Map.get(opts, :watch) do
      watch_mode(opts)
    else
      display_status(opts)
    end
  end

  defp display_status(opts) do
    clear_screen_if_watch(opts)

    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("SYSTEM UPGRADE STATUS")
    Mix.shell().info("=" |> String.duplicate(60))

    Mix.shell().info(
      "Timestamp: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}"
    )

    # Get upgrade status
    status = Executor.status()

    Mix.shell().info("\n📊 Upgrade Status:")
    Mix.shell().info("  Active upgrades: #{status.active_upgrades}")
    Mix.shell().info("  Pending rollbacks: #{status.pending_rollbacks}")
    Mix.shell().info("  System health: #{format_health_status(status.health_status)}")

    # Module versions
    if Map.get(opts, :verbose) do
      display_module_versions(opts)
    end

    # Health metrics
    if Map.get(opts, :health) do
      display_health_metrics()
    end

    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
  end

  defp display_module_versions(opts) do
    Mix.shell().info("\n📦 Module Versions:")

    modules =
      if Map.get(opts, :modules) do
        Map.get(opts, :modules)
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&Module.concat([&1]))
      else
        # Get all loaded modules
        get_priority_modules()
      end

    modules
    |> Enum.each(fn module ->
      case get_module_version(module) do
        {:ok, version} ->
          Mix.shell().info("  #{format_module_name(module)}: v#{version}")

        {:error, :not_loaded} ->
          Mix.shell().info("  #{format_module_name(module)}: not loaded")

        {:error, :no_version} ->
          Mix.shell().info("  #{format_module_name(module)}: no version info")
      end
    end)
  end

  defp display_health_metrics do
    Mix.shell().info("\n💊 Health Metrics:")

    health_status = Safety.assess_health()
    Mix.shell().info("  Overall: #{format_health_status(health_status)}")

    # Try to get detailed metrics
    try do
      memory = :erlang.memory()
      total_mb = div(Keyword.get(memory, :total), 1024 * 1024)
      process_count = length(Process.list())

      Mix.shell().info("\n  System:")
      Mix.shell().info("    Memory: #{total_mb} MB")
      Mix.shell().info("    Processes: #{process_count}")

      # CPU usage if available
      case get_cpu_usage() do
        {:ok, cpu} ->
          cpu_icon = if cpu > 80, do: "🔴", else: if(cpu > 60, do: "🟡", else: "🟢")
          Mix.shell().info("    CPU: #{cpu_icon} #{Float.round(cpu, 1)}%")

        :error ->
          :ok
      end
    rescue
      _ -> Mix.shell().info("  (metrics unavailable)")
    end
  end

  defp watch_mode(opts) do
    Mix.shell().info("👀 Watching system status (press Ctrl+C to exit)...\n")

    Stream.interval(2000)
    |> Enum.each(fn _ ->
      display_status(opts)
    end)
  end

  defp get_priority_modules do
    [
      Prismatic.MCP.Exec.Server,
      Prismatic.Agents.Memory,
      PrismaticWeb.LLM.ChatSession,
      PrismaticWeb.LLM.Orchestrator,
      PrismaticWeb.LLM.MemoryManager
    ]
    |> Enum.filter(&Code.ensure_loaded?/1)
  end

  defp get_module_version(module) do
    if Code.ensure_loaded?(module) do
      case module.module_info(:attributes) |> Keyword.get(:vsn, []) |> List.first() do
        nil ->
          {:error, :no_version}

        vsn when is_binary(vsn) ->
          {:ok, vsn}

        vsn when is_list(vsn) ->
          {:ok,
           :crypto.hash(:sha256, :erlang.term_to_binary(vsn))
           |> Base.encode16(case: :lower)
           |> String.slice(0..7)}

        vsn ->
          {:ok, inspect(vsn)}
      end
    else
      {:error, :not_loaded}
    end
  rescue
    _ -> {:error, :not_loaded}
  end

  defp format_module_name(module) do
    module
    |> inspect()
    |> String.replace("Elixir.", "")
  end

  defp format_health_status(:healthy), do: "🟢 HEALTHY"
  defp format_health_status(:degraded), do: "🟡 DEGRADED"
  defp format_health_status(:unhealthy), do: "🟠 UNHEALTHY"
  defp format_health_status(:critical), do: "🔴 CRITICAL"

  defp get_cpu_usage do
    case :cpu_sup.avg1() do
      cpu when is_integer(cpu) -> {:ok, cpu / 256 * 100}
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp clear_screen_if_watch(opts) do
    if Map.get(opts, :watch) do
      IO.write(IO.ANSI.clear() <> IO.ANSI.home())
    end
  end
end
