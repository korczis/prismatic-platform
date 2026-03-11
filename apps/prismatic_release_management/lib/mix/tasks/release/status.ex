defmodule Mix.Tasks.Release.Status do
  @moduledoc """
  Display comprehensive status of the release management system.

  Shows current version, system health, quality metrics, recent releases,
  and actionable insights for the release management infrastructure.

  ## Usage

      # Basic status
      mix release.status

      # Detailed status with metrics
      mix release.status --detailed

      # JSON output for integration
      mix release.status --format=json

      # Focus on specific areas
      mix release.status --section=quality
      mix release.status --section=git
      mix release.status --section=metrics

  ## Options

  * `--detailed` - Show detailed information including metrics history
  * `--format` - Output format (table, json, markdown)
  * `--section` - Focus on specific section (version, quality, git, metrics, insights)
  * `--period` - Metrics period for insights (day, week, month)

  """
  use Mix.Task

  @shortdoc "Display release management system status"

  alias PrismaticReleaseManagement

  @switches [
    detailed: :boolean,
    format: :string,
    section: :string,
    period: :string,
    help: :boolean
  ]

  @aliases [
    d: :detailed,
    f: :format,
    s: :section,
    p: :period,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    {options, _argv, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(options, :help) do
      show_help()
    else
      # Start the application if not already started
      Mix.Task.run("app.start")

      # Collect system status
      case collect_comprehensive_status(options) do
        {:ok, status} ->
          display_status(status, options)

        {:error, reason} ->
          Mix.shell().error("Failed to collect status: #{inspect(reason)}")
          System.halt(1)
      end
    end
  end

  defp collect_comprehensive_status(options) do
    period = parse_period(Map.get(options, :period))

    with {:ok, system_status} <- PrismaticReleaseManagement.system_status(),
         {:ok, current_version} <- PrismaticReleaseManagement.current_version(),
         {:ok, git_status} <- PrismaticReleaseManagement.git_status(),
         {:ok, metrics} <- collect_metrics_if_needed(options, period),
         {:ok, insights} <- collect_insights_if_needed(options, period) do

      comprehensive_status = %{
        timestamp: DateTime.utc_now(),
        current_version: current_version,
        system: system_status,
        git: git_status,
        metrics: metrics,
        insights: insights,
        options: options
      }

      {:ok, comprehensive_status}
    else
      error -> error
    end
  end

  defp parse_period(nil), do: :week
  defp parse_period("day"), do: :day
  defp parse_period("week"), do: :week
  defp parse_period("month"), do: :month
  defp parse_period("year"), do: :year
  defp parse_period(_), do: :week

  defp collect_metrics_if_needed(options, period) do
    if Map.get(options, :detailed) or Map.get(options, :section) == "metrics" do
      PrismaticReleaseManagement.release_metrics(period)
    else
      {:ok, nil}
    end
  end

  defp collect_insights_if_needed(options, period) do
    if Map.get(options, :detailed) or Map.get(options, :section) == "insights" do
      case PrismaticReleaseManagement.MetricsCollector.get_insights(period) do
        {:ok, insights} -> {:ok, insights}
        _ -> {:ok, nil}
      end
    else
      {:ok, nil}
    end
  end

  defp display_status(status, options) do
    format = options[:format] || "table"
    section = Map.get(options, :section)

    case format do
      "json" ->
        display_json_status(status)
      "markdown" ->
        display_markdown_status(status, section)
      _ ->
        display_table_status(status, section)
    end
  end

  defp display_table_status(status, section) do
    case section do
      "version" -> display_version_section(status)
      "quality" -> display_quality_section(status)
      "git" -> display_git_section(status)
      "metrics" -> display_metrics_section(status)
      "insights" -> display_insights_section(status)
      _ -> display_all_sections(status)
    end
  end

  defp display_all_sections(status) do
    display_header(status)
    display_version_section(status)
    display_system_section(status)
    display_git_section(status)

    if status.metrics do
      display_metrics_section(status)
    end

    if status.insights do
      display_insights_section(status)
    end
  end

  defp display_header(status) do
    Mix.shell().info([
      :bright, :blue, "\n=== PRISMATIC RELEASE MANAGEMENT STATUS ===", :reset
    ])
    Mix.shell().info("Timestamp: #{DateTime.to_string(status.timestamp)}")
    Mix.shell().info("")
  end

  defp display_version_section(status) do
    Mix.shell().info([
      :bright, :green, "📦 VERSION INFORMATION", :reset
    ])

    Mix.shell().info([
      "Current Version: ", :bright, status.current_version, :reset
    ])

    # Try to get previous version for context
    case PrismaticReleaseManagement.VersionManager.previous_version() do
      {:ok, prev_version} ->
        Mix.shell().info("Previous Version: #{prev_version}")
      _ ->
        Mix.shell().info("Previous Version: (none)")
    end

    # Get version list count
    case PrismaticReleaseManagement.VersionManager.list_versions() do
      {:ok, versions} ->
        Mix.shell().info("Total Versions: #{length(versions)}")
      _ ->
        Mix.shell().info("Total Versions: unknown")
    end

    Mix.shell().info("")
  end

  defp display_system_section(status) do
    Mix.shell().info([
      :bright, :blue, "⚙️  SYSTEM STATUS", :reset
    ])

    overall_status = status.system.overall
    status_color = case overall_status do
      :healthy -> :green
      :degraded -> :yellow
      :unhealthy -> :red
      _ -> :reset
    end

    Mix.shell().info([
      "Overall Status: ", status_color, :bright, to_string(overall_status), :reset
    ])

    # Coordinator status
    coordinator = status.system.coordinator
    Mix.shell().info("Release Coordinator: #{coordinator.status}")
    Mix.shell().info("Active Releases: #{coordinator.current_releases}")
    Mix.shell().info("Release History: #{coordinator.release_history_count}")

    # Subsystems status
    Mix.shell().info("\nSubsystem Status:")
    Enum.each(status.system.subsystems, fn {subsystem, subsystem_status} ->
      status_indicator = case subsystem_status do
        :running -> "✅"
        :stopped -> "❌"
        :unknown -> "❓"
        _ -> "⚠️ "
      end

      Mix.shell().info("  #{status_indicator} #{subsystem}: #{subsystem_status}")
    end)

    # Last release info
    if status.system.last_release do
      last_release = status.system.last_release
      Mix.shell().info("\nLast Release:")
      Mix.shell().info("  Version: #{Map.get(last_release, :version, "unknown")}")

      if Map.has_key?(last_release, :timestamp) do
        Mix.shell().info("  Time: #{last_release.timestamp}")
      end
    end

    Mix.shell().info("")
  end

  defp display_git_section(status) do
    Mix.shell().info([
      :bright, :yellow, "🔧 GIT STATUS", :reset
    ])

    git = status.git

    # Clean status indicator
    clean_indicator = if git.is_clean do
      [:green, "✅ Clean", :reset]
    else
      [:red, "⚠️  Dirty", :reset]
    end

    Mix.shell().info(["Working Tree: " | clean_indicator])
    Mix.shell().info("Current Branch: #{git.branch}")

    if git.remote_tracking do
      Mix.shell().info("Remote Tracking: #{git.remote_tracking}")
      Mix.shell().info("Commits Ahead: #{git.commits_ahead}")
      Mix.shell().info("Commits Behind: #{git.commits_behind}")
    end

    # File changes summary
    if not git.is_clean do
      Mix.shell().info("\nPending Changes:")

      if not Enum.empty?(git.staged_files) do
        Mix.shell().info("  Staged: #{length(git.staged_files)} files")
      end

      if not Enum.empty?(git.unstaged_files) do
        Mix.shell().info("  Unstaged: #{length(git.unstaged_files)} files")
      end

      if not Enum.empty?(git.untracked_files) do
        Mix.shell().info("  Untracked: #{length(git.untracked_files)} files")
      end
    end

    Mix.shell().info("")
  end

  defp display_quality_section(_status) do
    Mix.shell().info([
      :bright, :cyan, "🎯 QUALITY STATUS", :reset
    ])

    # Try to get last quality results
    case PrismaticReleaseManagement.QualityGates.last_results() do
      {:ok, quality_results} ->
        display_quality_results(quality_results)
      {:error, :no_recent_results} ->
        Mix.shell().info("No recent quality gate runs")
      {:error, reason} ->
        Mix.shell().info("Quality status unavailable: #{inspect(reason)}")
    end

    Mix.shell().info("")
  end

  defp display_quality_results(results) do
    # Overall quality score
    score_color = cond do
      results.score >= 0.95 -> :green
      results.score >= 0.85 -> :yellow
      true -> :red
    end

    Mix.shell().info([
      "Overall Score: ", score_color, :bright, "#{Float.round(results.score * 100, 1)}%", :reset
    ])

    status_indicator = if results.passed do
      [:green, "✅ PASSED", :reset]
    else
      [:red, "❌ FAILED", :reset]
    end

    Mix.shell().info(["Status: " | status_indicator])

    # Domain scores
    if not Enum.empty?(results.domain_scores) do
      Mix.shell().info("\nDomain Scores:")

      results.domain_scores
      |> Enum.sort_by(fn {_domain, score} -> score end, :desc)
      |> Enum.each(fn {domain, score} ->
        score_color = cond do
          score >= 0.95 -> :green
          score >= 0.80 -> :yellow
          true -> :red
        end

        Mix.shell().info([
          "  ", score_color, "#{String.pad_trailing(to_string(domain), 20)} #{Float.round(score * 100, 1)}%", :reset
        ])
      end)
    end

    # Failures
    if not Enum.empty?(results.failures) do
      Mix.shell().info([:red, "\nFailures:", :reset])
      Enum.each(results.failures, fn failure ->
        critical_marker = if failure.critical, do: " (CRITICAL)", else: ""
        Mix.shell().info("  • #{failure.gate}: #{failure.message}#{critical_marker}")
      end)
    end

    # Warnings
    if not Enum.empty?(results.warnings) do
      Mix.shell().info([:yellow, "\nWarnings:", :reset])
      Enum.each(results.warnings, fn warning ->
        Mix.shell().info("  • #{warning.gate}: #{warning.message}")
      end)
    end
  end

  defp display_metrics_section(status) do
    Mix.shell().info([
      :bright, :magenta, "📊 METRICS OVERVIEW", :reset
    ])

    if status.metrics do
      metrics = status.metrics
      Mix.shell().info("Period: #{metrics.period}")
      Mix.shell().info("Total Metrics: #{metrics.total_metrics}")
      Mix.shell().info("Categories: #{length(metrics.categories)}")

      if Map.has_key?(metrics, :aggregated) and not Enum.empty?(metrics.aggregated) do
        Mix.shell().info("\nCategory Summary:")

        Enum.each(metrics.aggregated, fn {category, agg} ->
          if Map.has_key?(agg, :count) and agg.count > 0 do
            Mix.shell().info("  #{String.pad_trailing(category, 15)} #{agg.count} metrics")

            if Map.has_key?(agg, :avg) do
              Mix.shell().info("    Average: #{Float.round(agg.avg, 2)}")
            end
          end
        end)
      end
    else
      Mix.shell().info("Detailed metrics not available (use --detailed flag)")
    end

    Mix.shell().info("")
  end

  defp display_insights_section(status) do
    Mix.shell().info([
      :bright, :green, "💡 INSIGHTS & RECOMMENDATIONS", :reset
    ])

    if status.insights do
      insights = status.insights

      # Performance insights
      if Map.has_key?(insights, :performance) do
        perf = insights.performance
        Mix.shell().info("Performance Trend: #{perf.trend}")

        if Map.has_key?(perf, :avg_duration) do
          Mix.shell().info("Average Release Duration: #{Float.round(perf.avg_duration, 1)}s")
        end
      end

      # Quality insights
      if Map.has_key?(insights, :quality) do
        quality = insights.quality
        Mix.shell().info("Quality Trend: #{quality.trend}")

        if Map.has_key?(quality, :avg_score) do
          Mix.shell().info("Average Quality Score: #{Float.round(quality.avg_score * 100, 1)}%")
        end
      end

      # Reliability insights
      if Map.has_key?(insights, :reliability) do
        reliability = insights.reliability
        Mix.shell().info("Success Rate: #{Float.round(reliability.success_rate * 100, 1)}%")
        Mix.shell().info("Total Attempts: #{reliability.total_attempts}")
      end

      # Recommendations
      if Map.has_key?(insights, :recommendations) and not Enum.empty?(insights.recommendations) do
        Mix.shell().info([:bright, "\nRecommendations:", :reset])
        Enum.each(insights.recommendations, fn recommendation ->
          Mix.shell().info("  • #{recommendation}")
        end)
      end
    else
      Mix.shell().info("Insights not available (use --detailed flag)")
    end

    Mix.shell().info("")
  end

  defp display_json_status(status) do
    case Jason.encode(status, pretty: true) do
      {:ok, json} ->
        Mix.shell().info(json)
      {:error, reason} ->
        Mix.shell().error("Failed to encode status as JSON: #{inspect(reason)}")
    end
  end

  defp display_markdown_status(status, section) do
    Mix.shell().info("# Prismatic Release Management Status")
    Mix.shell().info("\n**Timestamp:** #{DateTime.to_string(status.timestamp)}")

    case section do
      "version" -> display_markdown_version(status)
      "quality" -> display_markdown_quality(status)
      "git" -> display_markdown_git(status)
      "metrics" -> display_markdown_metrics(status)
      "insights" -> display_markdown_insights(status)
      _ -> display_markdown_all(status)
    end
  end

  defp display_markdown_version(status) do
    Mix.shell().info("\n## 📦 Version Information")
    Mix.shell().info("- **Current Version:** #{status.current_version}")

    case PrismaticReleaseManagement.VersionManager.previous_version() do
      {:ok, prev_version} ->
        Mix.shell().info("- **Previous Version:** #{prev_version}")
      _ ->
        Mix.shell().info("- **Previous Version:** (none)")
    end
  end

  defp display_markdown_quality(_status) do
    Mix.shell().info("\n## 🎯 Quality Status")

    case PrismaticReleaseManagement.QualityGates.last_results() do
      {:ok, quality_results} ->
        status_emoji = if quality_results.passed, do: "✅", else: "❌"
        Mix.shell().info("- **Status:** #{status_emoji} #{if quality_results.passed, do: "PASSED", else: "FAILED"}")
        Mix.shell().info("- **Overall Score:** #{Float.round(quality_results.score * 100, 1)}%")

        if not Enum.empty?(quality_results.failures) do
          Mix.shell().info("\n### Failures")
          Enum.each(quality_results.failures, fn failure ->
            Mix.shell().info("- **#{failure.gate}**: #{failure.message}")
          end)
        end

      {:error, :no_recent_results} ->
        Mix.shell().info("No recent quality gate runs")
    end
  end

  defp display_markdown_git(status) do
    Mix.shell().info("\n## 🔧 Git Status")

    clean_status = if status.git.is_clean, do: "✅ Clean", else: "⚠️ Dirty"
    Mix.shell().info("- **Working Tree:** #{clean_status}")
    Mix.shell().info("- **Current Branch:** #{status.git.branch}")

    if not status.git.is_clean do
      Mix.shell().info("- **Staged Files:** #{length(status.git.staged_files)}")
      Mix.shell().info("- **Unstaged Files:** #{length(status.git.unstaged_files)}")
      Mix.shell().info("- **Untracked Files:** #{length(status.git.untracked_files)}")
    end
  end

  defp display_markdown_metrics(status) do
    Mix.shell().info("\n## 📊 Metrics Overview")

    if status.metrics do
      metrics = status.metrics
      Mix.shell().info("- **Period:** #{metrics.period}")
      Mix.shell().info("- **Total Metrics:** #{metrics.total_metrics}")
      Mix.shell().info("- **Categories:** #{length(metrics.categories)}")
    else
      Mix.shell().info("Detailed metrics not available")
    end
  end

  defp display_markdown_insights(status) do
    Mix.shell().info("\n## 💡 Insights & Recommendations")

    if status.insights do
      insights = status.insights

      if Map.has_key?(insights, :recommendations) and not Enum.empty?(insights.recommendations) do
        Enum.each(insights.recommendations, fn recommendation ->
          Mix.shell().info("- #{recommendation}")
        end)
      else
        Mix.shell().info("No specific recommendations at this time.")
      end
    else
      Mix.shell().info("Insights not available")
    end
  end

  defp display_markdown_all(status) do
    display_markdown_version(status)
    display_markdown_git(status)
    display_markdown_quality(status)

    if status.metrics do
      display_markdown_metrics(status)
    end

    if status.insights do
      display_markdown_insights(status)
    end
  end

  defp show_help do
    Mix.shell().info("""
    Display comprehensive release management system status.

    Usage: mix release.status [options]

    Options:
      --detailed, -d      Include detailed metrics and insights
      --format, -f        Output format (table, json, markdown)
      --section, -s       Focus on section (version, quality, git, metrics, insights)
      --period, -p        Metrics period (day, week, month, year)
      --help, -h          Show this help

    Examples:
      mix release.status                    # Basic status
      mix release.status --detailed         # Full status with metrics
      mix release.status --format=json      # JSON output
      mix release.status --section=quality  # Quality focus
      mix release.status --period=month     # Monthly metrics

    Sections:
      version     Current/previous versions and version history
      quality     Quality gate results and scores
      git         Git repository status and changes
      metrics     Release metrics and performance data
      insights    Performance insights and recommendations

    The status command provides real-time visibility into the health
    and performance of your release management infrastructure.
    """)
  end
end