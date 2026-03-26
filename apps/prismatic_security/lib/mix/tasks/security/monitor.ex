defmodule Mix.Tasks.Security.Monitor do
  @moduledoc """
  Mix task for managing continuous security monitoring of repositories.

  This task provides a command-line interface to the ContinuousValidator
  system, allowing you to add repositories, trigger scans, and manage
  monitoring configuration.

  ## Examples

      # Start the monitoring system
      mix security.monitor start

      # Add a repository to monitoring
      mix security.monitor add-repo \
        --name prismatic-sdk-public \
        --path /path/to/repo \
        --remote git@github.com:company/prismatic-sdk-public.git \
        --frequency daily

      # List monitored repositories
      mix security.monitor list

      # Trigger immediate scan
      mix security.monitor scan prismatic-sdk-public

      # Get monitoring status
      mix security.monitor status

      # Generate compliance report
      mix security.monitor report --days 30

      # Remove repository from monitoring
      mix security.monitor remove prismatic-sdk-public

  ## Commands

  - `start` - Start the continuous monitoring system
  - `stop` - Stop the monitoring system
  - `status` - Show current monitoring status
  - `list` - List all monitored repositories
  - `add-repo` - Add a repository to monitoring
  - `remove` - Remove repository from monitoring
  - `scan` - Trigger immediate repository scan
  - `report` - Generate compliance report
  """

  use Mix.Task

  alias PrismaticSecurity.ContinuousValidator
  alias PrismaticSecurity.ComplianceReporter

  @shortdoc "Manage continuous security monitoring"

  @switches [
    name: :string,
    path: :string,
    remote: :string,
    branch: :string,
    frequency: :string,
    threshold: :string,
    days: :integer,
    format: :string,
    output: :string,
    help: :boolean
  ]

  @aliases [
    n: :name,
    p: :path,
    r: :remote,
    b: :branch,
    f: :frequency,
    t: :threshold,
    d: :days,
    o: :output,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    {opts, remaining_args} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
      exit(:normal)
    end

    # Start the application to ensure all dependencies are loaded
    Mix.Task.run("app.start")

    case remaining_args do
      ["start"] -> handle_start(opts)
      ["stop"] -> handle_stop(opts)
      ["status"] -> handle_status(opts)
      ["list"] -> handle_list(opts)
      ["add-repo"] -> handle_add_repo(opts)
      ["remove", repo_name] -> handle_remove_repo(repo_name, opts)
      ["scan", repo_name] -> handle_scan_repo(repo_name, opts)
      ["report"] -> handle_generate_report(opts)
      ["export"] -> handle_export_audit_trail(opts)
      [] -> print_help()
      [command | _] -> Mix.shell().error("Unknown command: #{command}")
    end
  end

  defp print_help do
    Mix.shell().info("""
    mix security.monitor - Manage continuous security monitoring

    USAGE:
        mix security.monitor COMMAND [OPTIONS]

    COMMANDS:
        start                       Start the monitoring system
        stop                        Stop the monitoring system
        status                      Show monitoring status
        list                        List monitored repositories
        add-repo                    Add repository to monitoring
        remove REPO_NAME            Remove repository from monitoring
        scan REPO_NAME              Trigger immediate repository scan
        report                      Generate compliance report
        export                      Export audit trail

    OPTIONS:
        --name, -n NAME             Repository name
        --path, -p PATH             Repository local path
        --remote, -r URL            Repository remote URL
        --branch, -b BRANCH         Repository branch (default: main)
        --frequency, -f FREQ        Scan frequency (hourly|daily|weekly)
        --threshold, -t LEVEL       Alert threshold (critical|high|medium|low)
        --days, -d DAYS             Report period in days (default: 30)
        --format FORMAT             Export format (json|csv|xml)
        --output, -o FILE           Output file path
        --help, -h                  Show this help

    EXAMPLES:
        mix security.monitor start
        mix security.monitor add-repo -n my-repo -p /path/to/repo -r git@github.com:user/repo.git
        mix security.monitor scan my-repo
        mix security.monitor report --days 7
        mix security.monitor export --format csv --output audit.csv
    """)
  end

  defp handle_start(_opts) do
    Mix.shell().info("Starting Prismatic Security Continuous Monitoring...")

    case ContinuousValidator.start_link() do
      {:ok, _pid} ->
        Mix.shell().info("✅ Continuous monitoring started successfully")
        Mix.shell().info("Use 'mix security.monitor status' to check the system status")

      {:error, {:already_started, _pid}} ->
        Mix.shell().info("ℹ️  Monitoring system is already running")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to start monitoring system: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp handle_stop(_opts) do
    Mix.shell().info("Stopping Prismatic Security Continuous Monitoring...")

    case GenServer.stop(ContinuousValidator) do
      :ok ->
        Mix.shell().info("✅ Continuous monitoring stopped")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to stop monitoring system: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp handle_status(_opts) do
    Mix.shell().info("Prismatic Security Monitoring Status")
    Mix.shell().info("═══════════════════════════════════════")

    try do
      status = ContinuousValidator.get_status()

      Mix.shell().info("System Status: ✅ Running")
      Mix.shell().info("Total Repositories: #{status.total_repositories}")
      Mix.shell().info("Enabled Repositories: #{status.enabled_repositories}")

      if status.alert_manager_status do
        alert_status = status.alert_manager_status
        Mix.shell().info("Active Alerts: #{alert_status.open_alerts}")
        Mix.shell().info("Critical Alerts: #{alert_status.critical_open}")
      end

      Mix.shell().info("Uptime: #{format_uptime(status.uptime)}")
    catch
      :exit, {:noproc, _} ->
        Mix.shell().info("System Status: ❌ Not running")
        Mix.shell().info("Use 'mix security.monitor start' to start monitoring")
    end
  end

  defp handle_list(_opts) do
    Mix.shell().info("Monitored Repositories")
    Mix.shell().info("═════════════════════")

    try do
      repositories = ContinuousValidator.list_repositories()

      if Enum.empty?(repositories) do
        Mix.shell().info("No repositories are currently being monitored.")
        Mix.shell().info("Use 'mix security.monitor add-repo' to add repositories.")
      else
        Enum.each(repositories, fn repo ->
          status_icon = if repo.enabled, do: "✅", else: "❌"
          last_scan = if repo.last_scan do
            repo.last_scan |> DateTime.to_string()
          else
            "Never"
          end

          Mix.shell().info("#{status_icon} #{repo.name}")
          Mix.shell().info("   Path: #{repo.path}")
          Mix.shell().info("   Remote: #{repo.remote_url}")
          Mix.shell().info("   Branch: #{repo.branch}")
          Mix.shell().info("   Frequency: #{repo.scan_frequency}")
          Mix.shell().info("   Last Scan: #{last_scan}")
          Mix.shell().info("")
        end)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
    end
  end

  defp handle_add_repo(opts) do
    required_opts = [:name, :path, :remote]
    missing_opts = Enum.filter(required_opts, &(is_nil(opts[&1])))

    if not Enum.empty?(missing_opts) do
      Mix.shell().error("Missing required options: #{Enum.join(missing_opts, ", ")}")
      Mix.shell().error("Use --help for usage information")
      System.halt(1)
    end

    repo_config = %{
      name: Map.get(opts, :name),
      path: Map.get(opts, :path),
      remote_url: Map.get(opts, :remote),
      branch: opts[:branch] || "main",
      scan_frequency: parse_frequency(opts[:frequency] || "daily"),
      alert_threshold: parse_threshold(opts[:threshold] || "high"),
      enabled: true
    }

    Mix.shell().info("Adding repository to monitoring: #{repo_config.name}")

    try do
      case ContinuousValidator.add_repository(repo_config) do
        :ok ->
          Mix.shell().info("✅ Repository added successfully")
          Mix.shell().info("Monitoring will begin according to the configured frequency")

        {:error, reason} ->
          Mix.shell().error("❌ Failed to add repository: #{reason}")
          System.halt(1)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
    end
  end

  defp handle_remove_repo(repo_name, _opts) do
    Mix.shell().info("Removing repository from monitoring: #{repo_name}")

    try do
      case ContinuousValidator.remove_repository(repo_name) do
        :ok ->
          Mix.shell().info("✅ Repository removed successfully")

        {:error, reason} ->
          Mix.shell().error("❌ Failed to remove repository: #{reason}")
          System.halt(1)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
    end
  end

  defp handle_scan_repo(repo_name, _opts) do
    Mix.shell().info("Triggering scan for repository: #{repo_name}")

    try do
      case ContinuousValidator.scan_repository(repo_name) do
        {:ok, result} ->
          Mix.shell().info("✅ Scan completed successfully")
          print_scan_result(result)

        {:error, reason} ->
          Mix.shell().error("❌ Scan failed: #{reason}")
          System.halt(1)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
      :exit, {:timeout, _} ->
        Mix.shell().error("❌ Scan timed out. Repository may be very large or have issues.")
        System.halt(1)
    end
  end

  defp handle_generate_report(opts) do
    days = Map.get(opts, :days, 30)
    period_end = DateTime.utc_now()
    period_start = DateTime.add(period_end, -days * 24 * 60 * 60, :second)

    Mix.shell().info("Generating compliance report for the last #{days} days...")

    try do
      case ComplianceReporter.generate_report(period_start, period_end) do
        {:ok, report} ->
          Mix.shell().info("✅ Report generated successfully")
          print_compliance_report(report, opts)

        {:error, reason} ->
          Mix.shell().error("❌ Failed to generate report: #{reason}")
          System.halt(1)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
    end
  end

  defp handle_export_audit_trail(opts) do
    format =
      case opts[:format] || "json" do
        "json" -> :json
        "csv" -> :csv
        "xml" -> :xml
        other -> String.to_existing_atom(other)
      end
    output_file = Map.get(opts, :output)

    Mix.shell().info("Exporting audit trail in #{format} format...")

    try do
      case ComplianceReporter.export_audit_trail(format) do
        {:ok, data} ->
          if output_file do
            File.write!(output_file, data)
            Mix.shell().info("✅ Audit trail exported to: #{output_file}")
          else
            IO.puts(data)
          end

        {:error, reason} ->
          Mix.shell().error("❌ Failed to export audit trail: #{reason}")
          System.halt(1)
      end
    catch
      :exit, {:noproc, _} ->
        Mix.shell().error("Monitoring system is not running. Start it with 'mix security.monitor start'")
        System.halt(1)
    end
  end

  # Helper Functions

  defp parse_frequency("hourly"), do: :hourly
  defp parse_frequency("daily"), do: :daily
  defp parse_frequency("weekly"), do: :weekly
  defp parse_frequency(freq) do
    Mix.shell().error("Invalid frequency: #{freq}. Use: hourly, daily, weekly")
    System.halt(1)
  end

  defp parse_threshold("critical"), do: :critical
  defp parse_threshold("high"), do: :high
  defp parse_threshold("medium"), do: :medium
  defp parse_threshold("low"), do: :low
  defp parse_threshold(threshold) do
    Mix.shell().error("Invalid threshold: #{threshold}. Use: critical, high, medium, low")
    System.halt(1)
  end

  defp format_uptime(seconds) when is_integer(seconds) do
    days = div(seconds, 86400)
    hours = div(rem(seconds, 86400), 3600)
    minutes = div(rem(seconds, 3600), 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m"
      hours > 0 -> "#{hours}h #{minutes}m"
      true -> "#{minutes}m"
    end
  end

  defp format_uptime(_), do: "Unknown"

  defp print_scan_result(result) do
    Mix.shell().info("")
    Mix.shell().info("Scan Results:")
    Mix.shell().info("─────────────")
    Mix.shell().info("Repository: #{result.repository}")
    Mix.shell().info("Scan ID: #{result.scan_id}")
    Mix.shell().info("Status: #{format_status(result.status)}")
    Mix.shell().info("Duration: #{result.scan_duration_ms}ms")
    Mix.shell().info("Files Scanned: #{result.summary.files_scanned}")

    Mix.shell().info("\nFindings Summary:")
    Mix.shell().info("Critical: #{result.summary.critical_count}")
    Mix.shell().info("High:     #{result.summary.high_count}")
    Mix.shell().info("Medium:   #{result.summary.medium_count}")
    Mix.shell().info("Low:      #{result.summary.low_count}")

    if result.summary.critical_count > 0 or result.summary.high_count > 0 do
      Mix.shell().info("")
      Mix.shell().info("⚠️  Action Required:")
      Mix.shell().info("Run 'mix security.ip_leakage_scan' for detailed findings")
    end
  end

  defp print_compliance_report(report, opts) do
    Mix.shell().info("")
    Mix.shell().info("Compliance Report Summary")
    Mix.shell().info("═════════════════════════")
    Mix.shell().info("Report ID: #{report.report_id}")
    Mix.shell().info("Period: #{Date.to_string(DateTime.to_date(report.period_start))} to #{Date.to_string(DateTime.to_date(report.period_end))}")
    Mix.shell().info("Repositories: #{length(report.repositories)}")
    Mix.shell().info("Total Scans: #{report.summary.total_scans}")
    Mix.shell().info("Compliance Rate: #{Float.round(report.summary.compliance_rate, 1)}%")

    Mix.shell().info("\nScan Results:")
    Mix.shell().info("Passed:  #{report.summary.passed_scans}")
    Mix.shell().info("Warnings: #{report.summary.warning_scans}")
    Mix.shell().info("Blocked: #{report.summary.blocked_scans}")

    if report.summary.trend_analysis do
      trend = report.summary.trend_analysis
      Mix.shell().info("\nTrend Analysis: #{format_trend(trend.trend)}")
    end

    # Save detailed report to file if requested
    if Map.get(opts, :output) do
      report_json = Jason.encode!(report, pretty: true)
      File.write!(Map.get(opts, :output), report_json)
      Mix.shell().info("\n✅ Detailed report saved to: #{opts[:output]}")
    end
  end

  defp format_status(:pass), do: "✅ PASS"
  defp format_status(:warning), do: "⚠️  WARNING"
  defp format_status(:blocked), do: "❌ BLOCKED"

  defp format_trend(:improving), do: "📈 Improving"
  defp format_trend(:declining), do: "📉 Declining"
  defp format_trend(:stable), do: "➡️  Stable"
  defp format_trend(_), do: "❓ Unknown"
end