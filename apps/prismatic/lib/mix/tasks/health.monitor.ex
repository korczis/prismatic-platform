defmodule Mix.Tasks.Health.Monitor do
  @moduledoc """
  Production-grade health monitoring system for the Prismatic Platform.
  """

  use Mix.Task

  @shortdoc "Production-grade health monitoring for Prismatic Platform"

  @impl Mix.Task
  def run(args) do
    opts = OptionParser.parse(args, switches: [status: :boolean])

    case opts do
      {[status: true], [], []} ->
        display_health_status()

      _ ->
        Mix.shell().info("🩺 Prismatic Platform Health Monitor")
        Mix.shell().info("Usage: mix health.monitor --status")
    end
  end

  defp display_health_status do
    Mix.shell().info("🩺 Prismatic Platform Health Status")
    Mix.shell().info("═══════════════════════════════════")

    # Check core applications
    apps_health = check_applications_health()

    # Display results
    for {app, health} <- apps_health do
      icon =
        case health.status do
          :healthy -> "✅"
          :degraded -> "⚠️"
          :critical -> "❌"
        end

      Mix.shell().info("#{icon} #{app}: #{String.upcase(to_string(health.status))}")

      if health.details do
        Mix.shell().info("    #{health.details}")
      end
    end

    # Overall health
    overall_status = calculate_overall_health(apps_health)

    overall_icon =
      case overall_status do
        :healthy -> "✅"
        :degraded -> "⚠️"
        :critical -> "❌"
      end

    Mix.shell().info("")

    Mix.shell().info(
      "#{overall_icon} Overall System Health: #{String.upcase(to_string(overall_status))}"
    )
  end

  defp check_applications_health do
    core_apps = [:prismatic, :prismatic_core, :prismatic_storage, :prismatic_web, :prismatic_api]

    Enum.map(core_apps, fn app ->
      started_apps = Application.started_applications() |> Enum.map(&elem(&1, 0))

      health =
        if app in started_apps do
          %{status: :healthy, details: "Application running"}
        else
          # Check if application is available but not started
          case Application.load(app) do
            :ok ->
              %{status: :degraded, details: "Application loaded but not started"}

            {:error, _} ->
              %{status: :critical, details: "Application not available"}
          end
        end

      {app, health}
    end)
  end

  defp calculate_overall_health(apps_health) do
    statuses = Enum.map(apps_health, fn {_app, health} -> health.status end)

    cond do
      Enum.any?(statuses, &(&1 == :critical)) -> :critical
      Enum.any?(statuses, &(&1 == :degraded)) -> :degraded
      true -> :healthy
    end
  end
end
