defmodule Mix.Tasks.Production.Health do
  @moduledoc """
  Check production system health.

  ## Usage

      # One-time health check
      mix production.health

      # Continuous monitoring
      mix production.health --watch

      # Health check with details
      mix production.health --verbose

  ## Options

    * `--watch` - Continuous monitoring mode
    * `--interval` - Watch interval in seconds (default: 10)
    * `--verbose` - Show detailed component status

  ## Examples

      mix production.health
      mix production.health --watch --interval 5
      mix production.health --verbose
  """

  use Mix.Task
  require Logger

  alias Prismatic.Production.HealthChecks

  @shortdoc "Check production system health"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Parse arguments
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          watch: :boolean,
          interval: :integer,
          verbose: :boolean
        ]
      )

    watch? = Map.get(opts, :watch, false)
    interval = Map.get(opts, :interval, 10)
    verbose? = Map.get(opts, :verbose, false)

    # Start application
    Mix.Task.run("app.start")

    if watch? do
      watch_health(interval, verbose?)
    else
      check_health_once(verbose?)
    end
  end

  defp check_health_once(verbose?) do
    case HealthChecks.check() do
      {:ok, result} ->
        display_health_result(result, verbose?)

        case result.status do
          :healthy ->
            Mix.shell().info("\n✅ System is healthy")
            :ok

          :degraded ->
            Mix.shell().error("\n⚠️  System is degraded")
            exit({:shutdown, 1})

          :unhealthy ->
            Mix.shell().error("\n❌ System is unhealthy")
            exit({:shutdown, 2})
        end

      {:error, reason} ->
        Mix.shell().error("Health check failed: #{inspect(reason)}")
        exit({:shutdown, 3})
    end
  end

  defp watch_health(interval, verbose?) do
    Mix.shell().info("Starting health monitoring (interval: #{interval}s)")
    Mix.shell().info("Press Ctrl+C to stop\n")

    Stream.interval(interval * 1000)
    |> Stream.each(fn _tick ->
      case HealthChecks.check() do
        {:ok, result} ->
          display_health_result(result, verbose?)

        {:error, reason} ->
          Mix.shell().error("Health check error: #{inspect(reason)}")
      end
    end)
    |> Stream.run()
  end

  defp display_health_result(result, verbose?) do
    timestamp = Calendar.strftime(result.timestamp, "%Y-%m-%d %H:%M:%S")

    Mix.shell().info("""

    ============================================================
    SYSTEM HEALTH CHECK
    ============================================================
    Timestamp: #{timestamp}
    Version: #{result.version}
    Overall Status: #{format_status(result.status)}

    #{if verbose?, do: display_component_details(result.checks), else: display_component_summary(result.checks)}
    ============================================================
    """)
  end

  defp display_component_summary(checks) do
    """
    Component Summary:
    #{Enum.map_join(checks, "\n", fn {name, status} -> "  #{format_component_name(name)}: #{format_status(status)}" end)}
    """
  end

  defp display_component_details(checks) do
    """
    Component Details:
    #{Enum.map_join(checks, "\n\n", fn {name, status} -> """
        #{format_component_name(name)}:
          Status: #{format_status(status)}
      """ end)}
    """
  end

  defp format_status(:healthy), do: "🟢 HEALTHY"
  defp format_status(:degraded), do: "🟡 DEGRADED"
  defp format_status(:unhealthy), do: "🔴 UNHEALTHY"

  defp format_component_name(name) do
    name
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end
