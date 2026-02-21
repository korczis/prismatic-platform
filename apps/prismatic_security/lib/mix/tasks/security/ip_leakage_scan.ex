defmodule Mix.Tasks.Security.IpLeakageScan do
  @moduledoc """
  Mix task for running IP leakage prevention scans on repositories.

  This task scans for potentially sensitive information that should not
  be included in open source releases, including credentials, internal
  infrastructure references, and proprietary content.

  ## Examples

      # Scan entire repository
      mix security.ip_leakage_scan

      # Scan only staged files (for pre-commit hooks)
      mix security.ip_leakage_scan --staged-only

      # Output in JSON format for CI/CD integration
      mix security.ip_leakage_scan --json

      # Include low-severity findings
      mix security.ip_leakage_scan --include-low

      # Set custom confidence threshold
      mix security.ip_leakage_scan --confidence-threshold 0.8

  ## Exit Codes

  - 0: Scan passed, no critical issues
  - 1: Critical issues found, must be fixed before release
  - 2: Scan failed due to technical error
  """

  use Mix.Task

  alias PrismaticSecurity.IPLeakageScanner

  @shortdoc "Scan for IP leakage risks in repository content"

  @switches [
    staged_only: :boolean,
    json: :boolean,
    include_low: :boolean,
    confidence_threshold: :float,
    help: :boolean
  ]

  @aliases [
    s: :staged_only,
    j: :json,
    l: :include_low,
    c: :confidence_threshold,
    h: :help
  ]

  def run(args) do
    {opts, _remaining_args} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      print_help()
      System.halt(0)
    end

    # Start the application to ensure all dependencies are loaded
    Mix.Task.run("app.start")

    repo_path = File.cwd!()

    scan_opts = [
      staged_only: opts[:staged_only] || false,
      include_low_severity: opts[:include_low] || false,
      confidence_threshold: opts[:confidence_threshold] || 0.7
    ]

    case IPLeakageScanner.scan_repository(repo_path, scan_opts) do
      {:ok, result} ->
        if opts[:json] do
          output_json(result)
        else
          output_human_readable(result)
        end

        # Set exit code based on scan status
        case result.status do
          :unsafe -> System.halt(1)
          :warnings -> System.halt(0)  # Warnings don't fail the build
          :safe -> System.halt(0)
        end

      {:error, reason} ->
        Mix.shell().error("Scan failed: #{reason}")
        System.halt(2)
    end
  end

  defp print_help do
    Mix.shell().info("""
    mix security.ip_leakage_scan - Scan for IP leakage risks

    USAGE:
        mix security.ip_leakage_scan [OPTIONS]

    OPTIONS:
        --staged-only, -s           Only scan git staged files
        --json, -j                  Output results in JSON format
        --include-low, -l          Include low-severity findings
        --confidence-threshold, -c  Set minimum confidence threshold (0.0-1.0)
        --help, -h                 Show this help

    EXAMPLES:
        mix security.ip_leakage_scan
        mix security.ip_leakage_scan --staged-only --json
        mix security.ip_leakage_scan --confidence-threshold 0.8

    EXIT CODES:
        0  Scan passed, no critical issues
        1  Critical issues found, must be fixed
        2  Scan failed due to technical error
    """)
  end

  defp output_json(result) do
    json_output = %{
      status: result.status,
      scan_id: result.scan_id,
      duration_ms: result.duration_ms,
      summary: result.summary,
      findings: Enum.map(result.findings, &format_finding_for_json/1)
    }

    IO.puts(Jason.encode!(json_output, pretty: true))
  end

  defp output_human_readable(result) do
    IO.puts("\n🔒 IP LEAKAGE PREVENTION SCAN RESULTS")
    IO.puts("═══════════════════════════════════════════════════")
    IO.puts("Scan ID: #{result.scan_id}")
    IO.puts("Duration: #{result.duration_ms}ms")
    IO.puts("Files Scanned: #{result.summary.files_scanned}")

    status_icon = case result.status do
      :blocked -> "❌"
      :warning -> "⚠️ "
      :pass -> "✅"
    end

    status_text = case result.status do
      :blocked -> "BLOCKED - Critical issues must be resolved"
      :warning -> "WARNING - Review recommended"
      :pass -> "PASSED - No critical issues detected"
    end

    IO.puts("Status: #{status_icon} #{status_text}")

    # Summary by severity
    IO.puts("\nFINDINGS SUMMARY:")
    IO.puts("─────────────────")
    IO.puts("Critical: #{result.summary.critical_count}")
    IO.puts("High:     #{result.summary.high_count}")
    IO.puts("Medium:   #{result.summary.medium_count}")
    IO.puts("Low:      #{result.summary.low_count}")

    # Detailed findings
    if length(result.findings) > 0 do
      IO.puts("\nDETAILED FINDINGS:")
      IO.puts("─────────────────")

      result.findings
      |> Enum.group_by(& &1.severity)
      |> Enum.sort_by(&severity_order/1)
      |> Enum.each(&print_findings_by_severity/1)
    end

    # Recommendations
    if result.status == :blocked do
      IO.puts("\n⚠️  IMMEDIATE ACTION REQUIRED:")
      IO.puts("Critical security issues detected. These MUST be resolved before")
      IO.puts("any open source release. Review each finding above and either:")
      IO.puts("1. Remove the sensitive content")
      IO.puts("2. Replace with environment variables or generic examples")
      IO.puts("3. Move content to whitelisted documentation if appropriate")
    end

    IO.puts("")
  end

  defp format_finding_for_json(finding) do
    %{
      category: finding.category,
      severity: finding.severity,
      file_path: finding.file_path,
      line_number: finding.line_number,
      context: finding.context,
      confidence: finding.confidence,
      recommendation: finding.recommendation
    }
  end

  defp severity_order({severity, _findings}) do
    case severity do
      :critical -> 0
      :high -> 1
      :medium -> 2
      :low -> 3
    end
  end

  defp print_findings_by_severity({severity, findings}) do
    severity_icon = case severity do
      :critical -> "🚨"
      :high -> "⚠️ "
      :medium -> "⚡"
      :low -> "ℹ️ "
    end

    IO.puts("\n#{severity_icon} #{String.upcase(to_string(severity))} (#{length(findings)})")

    Enum.each(findings, fn finding ->
      category_icon = case finding.category do
        :credentials -> "🔑"
        :infrastructure -> "🏗️ "
        :confidential -> "🔒"
        :config -> "⚙️ "
      end

      file_location = "#{Path.relative_to_cwd(finding.file_path)}:#{finding.line_number}"
      confidence_pct = round(finding.confidence * 100)

      IO.puts("  #{category_icon} #{file_location} (#{confidence_pct}% confidence)")
      IO.puts("     Context: #{finding.context}")
      IO.puts("     Action:  #{finding.recommendation}")
      IO.puts("")
    end)
  end
end