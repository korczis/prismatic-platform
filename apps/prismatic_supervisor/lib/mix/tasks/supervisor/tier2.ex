defmodule Mix.Tasks.Supervisor.Tier2 do
  @moduledoc """
  Manage Tier 2 health monitoring for critical platform services.

  ## Commands

      # Show Tier 2 health status
      mix supervisor.tier2 status

      # Register all Tier 2 health checks
      mix supervisor.tier2 register

      # Test Tier 2 health checks
      mix supervisor.tier2 test

      # Show detailed breakdown by category
      mix supervisor.tier2 breakdown

      # Get platform health score
      mix supervisor.tier2 score

  ## Examples

      # Check current Tier 2 health
      mix supervisor.tier2 status

      # Register and test all Tier 2 health checks
      mix supervisor.tier2 register
      mix supervisor.tier2 test
  """

  use Mix.Task

  alias PrismaticSupervisor.{PlatformCoordinator, HealthMonitor, Tier2HealthChecks}

  @shortdoc "Manage Tier 2 health monitoring"

  @switches [
    help: :boolean,
    format: :string
  ]

  @aliases [
    h: :help,
    f: :format
  ]

  @tier2_intelligence_osint [
    :prismatic_osint_core,
    :prismatic_osint_sources,
    :prismatic_osint_monitoring,
    :prismatic_osint_czech_legal,
    :prismatic_osint_business_financial,
    :prismatic_osint_network,
    :prismatic_osint_social_media,
    :prismatic_osint_eu_institutions
  ]

  @tier2_feature_apps [
    :prismatic_perimeter,
    :prismatic_perimeter_web,
    :prismatic_hawkeye,
    :prismatic_hawkeye_web,
    :prismatic_competitive_intelligence,
    :prismatic_visitor_intelligence
  ]

  @tier2_platform_services [
    :prismatic_agents,
    :prismatic_claude,
    :prismatic_telemetry,
    :prismatic_mcp,
    :prismatic_ollama,
    :prismatic_tracking,
    :prismatic_audit
  ]

  @doc """
  Run the Tier 2 health monitoring task.

  Accepts subcommands: status, register, test, breakdown, score.

  ## Examples

      iex> :ok = :ok
      :ok
  """
  @spec run(list()) :: :ok
  @impl Mix.Task
  def run(args) do
    {opts, parsed_args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
    else
      # Start the application to ensure GenServers are available
      Application.ensure_all_started(:prismatic_supervisor)

      case parsed_args do
        [] -> run_status(opts)
        ["status"] -> run_status(opts)
        ["register"] -> run_register(opts)
        ["test"] -> run_test(opts)
        ["breakdown"] -> run_breakdown(opts)
        ["score"] -> run_score(opts)
        [unknown] -> print_unknown_command(unknown)
      end
    end
  end

  defp run_status(opts) do
    format = opts[:format] || "table"

    Mix.shell().info("🔍 Tier 2 Health Status")
    Mix.shell().info("══════════════════════")

    health_data = get_health_data()

    case format do
      "json" -> print_json_status(health_data)
      _ -> print_table_status(health_data)
    end
  end

  defp run_register(_opts) do
    Mix.shell().info("📝 Registering Tier 2 Health Checks...")

    try do
      :ok = Tier2HealthChecks.register_all()
      Mix.shell().info("✅ All Tier 2 health checks registered successfully")

      # Show summary
      Mix.shell().info("")
      Mix.shell().info("Registered health checks for:")
      Mix.shell().info("  Intelligence & OSINT: #{length(@tier2_intelligence_osint)} apps")
      Mix.shell().info("  Feature Applications: #{length(@tier2_feature_apps)} apps")
      Mix.shell().info("  Platform Services: #{length(@tier2_platform_services)} apps")
      Mix.shell().info("  Total: #{length(@tier2_intelligence_osint) + length(@tier2_feature_apps) + length(@tier2_platform_services)} apps")
    rescue
      e in [RuntimeError, ArgumentError] ->
        Mix.shell().error("Failed to register health checks: #{Exception.message(e)}")
    end
  end

  defp run_test(_opts) do
    Mix.shell().info("🧪 Testing Tier 2 Health Checks...")

    # Ensure health checks are registered
    Tier2HealthChecks.register_all()

    # Run health checks
    health_results = HealthMonitor.health_check()

    all_tier2_apps = @tier2_intelligence_osint ++ @tier2_feature_apps ++ @tier2_platform_services

    results_summary = %{
      healthy: 0,
      unhealthy: 0,
      degraded: 0,
      unknown: 0,
      not_started: 0
    }

    final_summary =
      Enum.reduce(all_tier2_apps, results_summary, fn app, acc ->
        case Map.get(health_results, app) do
          nil ->
            Mix.shell().info("  #{app}: not started")
            %{acc | not_started: acc.not_started + 1}

          health ->
            status_icon =
              case health.status do
                :healthy -> "✅"
                :degraded -> "⚠️ "
                :unhealthy -> "❌"
                :unknown -> "❓"
              end

            Mix.shell().info("  #{app}: #{status_icon} #{health.status}")
            Map.update!(acc, health.status, &(&1 + 1))
        end
      end)

    Mix.shell().info("")
    Mix.shell().info("Test Summary:")
    Mix.shell().info("  ✅ Healthy: #{final_summary.healthy}")
    Mix.shell().info("  ⚠️  Degraded: #{final_summary.degraded}")
    Mix.shell().info("  ❌ Unhealthy: #{final_summary.unhealthy}")
    Mix.shell().info("  ❓ Unknown: #{final_summary.unknown}")
    Mix.shell().info("  🚫 Not Started: #{final_summary.not_started}")
  end

  defp run_breakdown(_opts) do
    Mix.shell().info("📊 Tier 2 Breakdown by Category")
    Mix.shell().info("═══════════════════════════════")

    health_data = get_health_data()

    categories = [
      {"Intelligence & OSINT (8 apps)", @tier2_intelligence_osint},
      {"Feature Applications (6 apps)", @tier2_feature_apps},
      {"Platform Services (8 apps)", @tier2_platform_services}
    ]

    for {category_name, apps} <- categories do
      Mix.shell().info("")
      Mix.shell().info("#{category_name}:")

      for app <- apps do
        case Map.get(health_data, app) do
          nil ->
            Mix.shell().info("  #{format_app_name(app)}: 🚫 not started")

          health ->
            status_icon =
              case health.status do
                :healthy -> "✅"
                :degraded -> "⚠️ "
                :unhealthy -> "❌"
                :unknown -> "❓"
              end

            uptime = Float.round(health.uptime_ratio * 100, 1)
            Mix.shell().info("  #{format_app_name(app)}: #{status_icon} #{health.status} (#{uptime}% uptime)")
        end
      end
    end
  end

  defp run_score(_opts) do
    Mix.shell().info("🎯 Platform Health Score")
    Mix.shell().info("═══════════════════════")

    try do
      score = PlatformCoordinator.platform_health_score()

      Mix.shell().info("")
      Mix.shell().info("Overall Score: #{format_score(score.overall_score)} / 1.0")
      Mix.shell().info("")
      Mix.shell().info("Tier Breakdown:")

      for {tier, tier_score} <- score.tier_scores do
        counts = Map.get(score.tier_counts, tier, %{healthy: 0, total: 0})
        percentage = Float.round(tier_score * 100, 1)

        tier_icon =
          case tier do
            :tier1 -> "🏗️ "
            :tier2 -> "⚙️ "
            :tier3 -> "🔧"
          end

        Mix.shell().info("  #{tier_icon} #{tier}: #{format_score(tier_score)} (#{percentage}%) - #{counts.healthy}/#{counts.total} healthy")
      end

      Mix.shell().info("")
      Mix.shell().info("Last Updated: #{DateTime.to_string(score.last_updated)}")
    rescue
      e in [RuntimeError, ArgumentError] ->
        Mix.shell().error("Failed to get platform score: #{Exception.message(e)}")
    end
  end

  defp get_health_data do
    try do
      HealthMonitor.health_check()
    rescue
      _e in [RuntimeError, ArgumentError] ->
        %{}
    end
  end

  defp print_table_status(health_data) do
    all_tier2_apps = @tier2_intelligence_osint ++ @tier2_feature_apps ++ @tier2_platform_services

    # Table header
    Mix.shell().info("")
    Mix.shell().info(String.pad_trailing("Application", 35) <> " | " <> String.pad_trailing("Status", 10) <> " | Uptime")
    Mix.shell().info(String.duplicate("─", 35) <> " | " <> String.duplicate("─", 10) <> " | " <> String.duplicate("─", 6))

    for app <- Enum.sort(all_tier2_apps) do
      case Map.get(health_data, app) do
        nil ->
          Mix.shell().info(String.pad_trailing("#{app}", 35) <> " | " <> String.pad_trailing("not started", 10) <> " | N/A")

        health ->
          status_str = "#{health.status}"
          uptime_str = "#{Float.round(health.uptime_ratio * 100, 1)}%"

          Mix.shell().info(String.pad_trailing("#{app}", 35) <> " | " <> String.pad_trailing(status_str, 10) <> " | #{uptime_str}")
      end
    end

    Mix.shell().info("")
  end

  defp print_json_status(health_data) do
    all_tier2_apps = @tier2_intelligence_osint ++ @tier2_feature_apps ++ @tier2_platform_services

    json_data =
      Map.new(all_tier2_apps, fn app ->
        case Map.get(health_data, app) do
          nil -> {app, %{status: "not_started", uptime_ratio: 0.0}}
          health -> {app, Map.take(health, [:status, :uptime_ratio, :checks_passed, :checks_failed])}
        end
      end)

    Mix.shell().info(Jason.encode!(json_data, pretty: true))
  end

  defp format_app_name(app) do
    app
    |> Atom.to_string()
    |> String.replace("prismatic_", "")
    |> String.pad_trailing(25)
  end

  defp format_score(score) when is_float(score) do
    "#{Float.round(score, 3)}"
  end

  defp print_unknown_command(command) do
    Mix.shell().error("Unknown command: #{command}")
    Mix.shell().error("Run `mix supervisor.tier2 --help` for available commands")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
