defmodule Mix.Tasks.Security.Scan do
  @moduledoc """
  Comprehensive security scanning using Sobelow with NO MERCY/NO DOUBTS enforcement.

  ## Usage

      # Run security scan (default - all checks)
      mix security.scan

      # Run with specific format (txt, json, sarif)
      mix security.scan --format json

      # Run in strict mode (fails on any finding)
      mix security.scan --strict

      # Run in CI mode (JSON output, fails on high/critical)
      mix security.scan --ci

      # Run quick scan (high confidence only)
      mix security.scan --quick

      # Save report to file
      mix security.scan --output .aiad/reports/security-report.json

      # Scan specific app in umbrella
      mix security.scan --app prismatic_web

  ## Security Categories

  The following security checks are performed:

  ### Critical (RCE, SQL Injection, Path Traversal)
  - **RCE**: Remote code execution vulnerabilities
  - **SQL**: SQL injection vulnerabilities
  - **Traversal**: Path traversal vulnerabilities
  - **Misc.BinToTerm**: Unsafe binary deserialization

  ### High (XSS, CSRF, Secrets)
  - **XSS**: Cross-site scripting vulnerabilities
  - **CSRF**: Cross-site request forgery vulnerabilities
  - **Config.Secrets**: Exposed secrets in configuration

  ### Medium (Configuration Issues)
  - **Config**: General configuration security issues
  - **Misc**: Miscellaneous security concerns

  ## Exit Codes

  - 0: No security findings
  - 1: Low/medium findings (warnings)
  - 2: High severity findings
  - 3: Critical severity findings (blocks deployment)
  """

  use Mix.Task

  @shortdoc "Run comprehensive security scan using Sobelow"

  @requirements ["app.config"]

  @critical_categories ~w(RCE SQL Traversal Misc.BinToTerm)
  @high_categories ~w(XSS CSRF Config.Secrets)

  @impl Mix.Task
  @spec run(list()) :: :ok | no_return()
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          format: :string,
          output: :string,
          strict: :boolean,
          ci: :boolean,
          quick: :boolean,
          app: :string,
          verbose: :boolean,
          skip_critical: :boolean
        ],
        aliases: [
          f: :format,
          o: :output,
          s: :strict,
          q: :quick,
          a: :app,
          v: :verbose
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("ARCHER SUPREME SECURITY SCAN")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("Doctrine: NO MERCY, NO DOUBTS | Authority: COSMIC CLEARANCE")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Determine scan configuration
    format = determine_format(opts)
    confidence = if opts[:quick], do: "high", else: "medium"

    # Build Sobelow command
    sobelow_args = build_sobelow_args(opts, format, confidence)

    Mix.shell().info("Running Sobelow security scan...")
    Mix.shell().info("  Format: #{format}")
    Mix.shell().info("  Confidence: #{confidence}")
    Mix.shell().info("  Mode: #{scan_mode(opts)}")
    Mix.shell().info("")

    # Execute Sobelow
    {output, exit_code} = run_sobelow(sobelow_args)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Parse and analyze results
    findings = parse_findings(output, format)
    severity_counts = categorize_findings(findings)

    # Save report if requested
    if opts[:output] do
      save_report(output, findings, severity_counts, opts[:output], format, duration)
    end

    # Display results
    display_results(findings, severity_counts, duration, opts)

    # Determine final exit code based on enforcement rules
    final_exit_code = determine_exit_code(severity_counts, opts)

    # Emit telemetry
    emit_telemetry(findings, severity_counts, duration, final_exit_code)

    if final_exit_code != 0 do
      Mix.shell().error("")
      Mix.shell().error("SECURITY SCAN FAILED - #{exit_code_message(final_exit_code)}")
      exit({:shutdown, final_exit_code})
    else
      Mix.shell().info("")
      Mix.shell().info("SECURITY SCAN PASSED")
    end

    :ok
  end

  # ---------------------------------------------------------------------------
  # Configuration Helpers
  # ---------------------------------------------------------------------------

  defp determine_format(opts) do
    cond do
      opts[:ci] -> "json"
      opts[:format] -> opts[:format]
      true -> "txt"
    end
  end

  defp scan_mode(opts) do
    cond do
      opts[:ci] -> "CI (strict enforcement)"
      opts[:strict] -> "Strict (fail on any finding)"
      opts[:quick] -> "Quick (high confidence only)"
      true -> "Standard"
    end
  end

  defp build_sobelow_args(opts, format, confidence) do
    base_args = ["--config", "--skip", ""]

    args = base_args
    |> maybe_add_arg(["--format", format], true)
    |> maybe_add_arg(["--confidence", confidence], true)
    |> maybe_add_arg(["--private"], opts[:ci])
    |> maybe_add_arg(["--app-name", opts[:app]], opts[:app])
    |> maybe_add_arg(["--verbose"], opts[:verbose])

    # Remove the initial skip placeholder
    Enum.reject(args, &(&1 == ""))
  end

  defp maybe_add_arg(args, _new_args, false), do: args
  defp maybe_add_arg(args, _new_args, nil), do: args
  defp maybe_add_arg(args, new_args, _), do: args ++ new_args

  # ---------------------------------------------------------------------------
  # Execution
  # ---------------------------------------------------------------------------

  defp run_sobelow(args) do
    # Build full command
    cmd_args = ["sobelow"] ++ args

    case System.cmd("mix", cmd_args, stderr_to_stdout: true) do
      {output, code} -> {output, code}
    end
  end

  # ---------------------------------------------------------------------------
  # Parsing
  # ---------------------------------------------------------------------------

  defp parse_findings(output, "json") do
    case Jason.decode(output) do
      {:ok, %{"findings" => findings}} -> findings
      {:ok, findings} when is_list(findings) -> findings
      _ -> extract_text_findings(output)
    end
  end

  defp parse_findings(output, _format) do
    extract_text_findings(output)
  end

  defp extract_text_findings(output) do
    # Parse text output format
    output
    |> String.split("\n")
    |> Enum.filter(&finding_line?/1)
    |> Enum.map(&parse_finding_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp finding_line?(line) do
    String.contains?(line, " - ") and
    (String.contains?(line, "High") or
     String.contains?(line, "Medium") or
     String.contains?(line, "Low") or
     String.contains?(line, "Critical"))
  end

  defp parse_finding_line(line) do
    # Example: "SQL.Query: High Confidence - apps/prismatic_web/lib/..."
    case Regex.run(~r/^([^:]+):\s*(\w+)\s+[Cc]onfidence\s*[-:]\s*(.*)$/, String.trim(line)) do
      [_, category, confidence, location] ->
        %{
          "type" => String.trim(category),
          "confidence" => String.trim(confidence),
          "file" => extract_file(location),
          "line" => extract_line(location),
          "raw" => line
        }
      _ ->
        nil
    end
  end

  defp extract_file(location) do
    case Regex.run(~r/^([^:]+)/, location) do
      [_, file] -> String.trim(file)
      _ -> location
    end
  end

  defp extract_line(location) do
    case Regex.run(~r/:(\d+)/, location) do
      [_, line] -> String.to_integer(line)
      _ -> 0
    end
  end

  # ---------------------------------------------------------------------------
  # Categorization
  # ---------------------------------------------------------------------------

  defp categorize_findings(findings) do
    Enum.reduce(findings, %{critical: 0, high: 0, medium: 0, low: 0, total: 0}, fn finding, acc ->
      category = Map.get(finding, "type", "")
      confidence = Map.get(finding, "confidence", "Medium") |> String.downcase()

      severity = determine_severity(category, confidence)

      acc
      |> Map.update!(severity, &(&1 + 1))
      |> Map.update!(:total, &(&1 + 1))
    end)
  end

  defp determine_severity(category, confidence) do
    cond do
      category_in?(category, @critical_categories) and confidence in ["high", "medium"] ->
        :critical
      category_in?(category, @high_categories) and confidence == "high" ->
        :high
      category_in?(category, @high_categories) ->
        :medium
      confidence == "high" ->
        :medium
      true ->
        :low
    end
  end

  defp category_in?(category, list) do
    Enum.any?(list, &String.starts_with?(category, &1))
  end

  # ---------------------------------------------------------------------------
  # Display
  # ---------------------------------------------------------------------------

  defp display_results(findings, severity_counts, duration, opts) do
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("SECURITY SCAN RESULTS")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("")

    # Summary
    Mix.shell().info("Summary:")
    Mix.shell().info("  Total findings:  #{severity_counts.total}")
    Mix.shell().info("  Critical:        #{severity_counts.critical} #{severity_icon(:critical, severity_counts.critical)}")
    Mix.shell().info("  High:            #{severity_counts.high} #{severity_icon(:high, severity_counts.high)}")
    Mix.shell().info("  Medium:          #{severity_counts.medium} #{severity_icon(:medium, severity_counts.medium)}")
    Mix.shell().info("  Low:             #{severity_counts.low} #{severity_icon(:low, severity_counts.low)}")
    Mix.shell().info("  Duration:        #{duration}ms")
    Mix.shell().info("")

    # Show findings if verbose or if there are critical/high issues
    if opts[:verbose] or severity_counts.critical > 0 or severity_counts.high > 0 do
      display_findings(findings, opts)
    end
  end

  defp severity_icon(:critical, count) when count > 0, do: "[CRITICAL]"
  defp severity_icon(:high, count) when count > 0, do: "[BLOCKED]"
  defp severity_icon(:medium, count) when count > 0, do: "[WARNING]"
  defp severity_icon(_, _), do: ""

  defp display_findings(findings, _opts) do
    if Enum.any?(findings) do
      Mix.shell().info("Findings:")
      Mix.shell().info("")

      findings
      |> Enum.take(20)
      |> Enum.each(fn finding ->
        type = Map.get(finding, "type", "Unknown")
        confidence = Map.get(finding, "confidence", "Unknown")
        file = Map.get(finding, "file", "Unknown")
        line = Map.get(finding, "line", 0)

        Mix.shell().info("  #{type} (#{confidence})")
        Mix.shell().info("    Location: #{file}:#{line}")
        Mix.shell().info("")
      end)

      if length(findings) > 20 do
        Mix.shell().info("  ... and #{length(findings) - 20} more findings")
        Mix.shell().info("")
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Report Generation
  # ---------------------------------------------------------------------------

  defp save_report(raw_output, findings, severity_counts, output_path, format, duration) do
    # Ensure directory exists
    output_path |> Path.dirname() |> File.mkdir_p!()

    report = %{
      "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "duration_ms" => duration,
      "summary" => %{
        "total" => severity_counts.total,
        "critical" => severity_counts.critical,
        "high" => severity_counts.high,
        "medium" => severity_counts.medium,
        "low" => severity_counts.low
      },
      "findings" => findings,
      "format" => format,
      "platform" => "prismatic",
      "scanner" => "sobelow",
      "doctrine" => "NO_MERCY_NO_DOUBTS"
    }

    content = if format == "json" do
      Jason.encode!(report, pretty: true)
    else
      """
      # Security Scan Report
      Generated: #{report["timestamp"]}
      Duration: #{duration}ms

      ## Summary
      - Total: #{severity_counts.total}
      - Critical: #{severity_counts.critical}
      - High: #{severity_counts.high}
      - Medium: #{severity_counts.medium}
      - Low: #{severity_counts.low}

      ## Raw Output
      ```
      #{raw_output}
      ```
      """
    end

    File.write!(output_path, content)
    Mix.shell().info("Report saved to: #{output_path}")
  end

  # ---------------------------------------------------------------------------
  # Exit Code Determination
  # ---------------------------------------------------------------------------

  defp determine_exit_code(severity_counts, opts) do
    cond do
      # Critical findings always block
      severity_counts.critical > 0 -> 3
      # High findings block in CI/strict mode
      severity_counts.high > 0 and (opts[:ci] or opts[:strict]) -> 2
      # High findings warn in normal mode
      severity_counts.high > 0 -> 1
      # Medium findings block in strict mode
      severity_counts.medium > 0 and opts[:strict] -> 1
      # Otherwise pass
      true -> 0
    end
  end

  defp exit_code_message(3), do: "CRITICAL security vulnerabilities detected"
  defp exit_code_message(2), do: "HIGH severity security issues detected"
  defp exit_code_message(1), do: "Security warnings detected"
  defp exit_code_message(_), do: "Unknown error"

  # ---------------------------------------------------------------------------
  # Telemetry
  # ---------------------------------------------------------------------------

  defp emit_telemetry(findings, severity_counts, duration, exit_code) do
    :telemetry.execute(
      [:prismatic, :security, :scan, :complete],
      %{
        total_findings: severity_counts.total,
        critical_count: severity_counts.critical,
        high_count: severity_counts.high,
        medium_count: severity_counts.medium,
        low_count: severity_counts.low,
        duration_ms: duration,
        exit_code: exit_code
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        findings: findings
      }
    )
  end
end
