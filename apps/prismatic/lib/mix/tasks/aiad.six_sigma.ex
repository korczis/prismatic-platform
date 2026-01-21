defmodule Mix.Tasks.Aiad.SixSigma do
  @moduledoc """
  AIAD SIX SIGMA Quality Enforcement - Enterprise-grade quality gates.

  Implements the AIAD SIX SIGMA methodology with 8 mandatory quality gates,
  structured reporting, and bypass audit logging.

  ## Usage

      # Pre-commit mode (fast checks)
      mix aiad.six_sigma --mode precommit

      # Pre-push mode (standard checks)
      mix aiad.six_sigma --mode prepush

      # CI mode (full validation)
      mix aiad.six_sigma --mode ci

      # Full validation with all extended checks
      mix aiad.six_sigma --mode full

      # With JSON output
      mix aiad.six_sigma --mode ci --format json --output report.json

      # With markdown output
      mix aiad.six_sigma --mode ci --format markdown --output report.md

      # Bypass specific gates (audit logged)
      mix aiad.six_sigma --mode ci --bypass coverage,deps

      # Verbose output
      mix aiad.six_sigma --mode ci --verbose

  ## Quality Gates

  1. **Compile Warnings** - Zero compilation warnings
  2. **Format** - Code formatting compliance
  3. **Credo** - Static analysis (strict mode)
  4. **Tests** - Test suite execution
  5. **Coverage** - Code coverage thresholds
  6. **Deps** - Dependency security audit
  7. **Security** - Security vulnerability scanning
  8. **Deterministic** - Deterministic build verification

  ## Exit Codes

  - 0: All gates passed
  - 1: Non-critical failures (formatting, coverage warnings)
  - 2: Critical failures (compilation, tests)
  - 3: Security failures (vulnerabilities, security issues)
  - 4: Deterministic build failures

  ## Modes

  - `:precommit` - Compile warnings, format, credo (fast, <30s)
  - `:prepush` - Above + tests (standard, <5min)
  - `:ci` - All 8 gates (comprehensive, <15min)
  - `:full` - All gates + extended validation (thorough, <30min)

  ## Output Formats

  - `console` - Colored console output (default)
  - `json` - Structured JSON report
  - `markdown` - Markdown report for documentation
  - `gitlab-ci` - GitLab Code Quality report format
  """

  use Mix.Task

  alias Prismatic.AIAD.QualityGuards

  @shortdoc "Run AIAD SIX SIGMA quality gates"

  @modes [:precommit, :prepush, :ci, :full]
  @formats [:console, :json, :markdown, :"gitlab-ci"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          mode: :string,
          format: :string,
          output: :string,
          bypass: :string,
          verbose: :boolean,
          parallel: :boolean,
          timeout: :integer,
          coverage_threshold: :integer,
          strict: :boolean
        ],
        aliases: [
          m: :mode,
          f: :format,
          o: :output,
          b: :bypass,
          v: :verbose
        ]
      )

    # Parse options with defaults
    mode = parse_mode(Keyword.get(opts, :mode, "ci"))
    format = parse_format(Keyword.get(opts, :format, "console"))
    output_file = Keyword.get(opts, :output)
    bypass = parse_bypass(Keyword.get(opts, :bypass, ""))
    verbose = Keyword.get(opts, :verbose, false)
    parallel = Keyword.get(opts, :parallel, true)
    timeout = Keyword.get(opts, :timeout, 300_000)
    coverage_threshold = Keyword.get(opts, :coverage_threshold, 80)

    # Display header
    display_header(mode, verbose)

    # Run quality gates
    gate_opts = [
      bypass: bypass,
      parallel: parallel,
      timeout: timeout,
      coverage_threshold: coverage_threshold,
      strict: Keyword.get(opts, :strict, true)
    ]

    case QualityGuards.run_all_gates(mode, gate_opts) do
      {:ok, %{results: results, summary: summary}} ->
        # Display results
        display_results(results, summary, format, verbose)

        # Write output file if specified
        if output_file do
          write_output(results, summary, format, output_file)
        end

        # Exit with appropriate code
        if summary.exit_code != 0 do
          display_failure_summary(results, summary)
          exit({:shutdown, summary.exit_code})
        else
          display_success_message(summary)
        end

      {:error, reason} ->
        Mix.shell().error("SIX SIGMA execution failed: #{inspect(reason)}")
        exit({:shutdown, 99})
    end
  end

  # ===========================================================================
  # Option Parsing
  # ===========================================================================

  defp parse_mode(mode_string) do
    mode = String.to_existing_atom(mode_string)

    if mode in @modes do
      mode
    else
      Mix.shell().error("Invalid mode: #{mode_string}. Valid modes: #{inspect(@modes)}")
      :ci
    end
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid mode: #{mode_string}. Valid modes: #{inspect(@modes)}")
      :ci
  end

  defp parse_format(format_string) do
    format =
      case format_string do
        "gitlab-ci" -> :"gitlab-ci"
        other -> String.to_existing_atom(other)
      end

    if format in @formats do
      format
    else
      Mix.shell().error("Invalid format: #{format_string}. Valid formats: #{inspect(@formats)}")
      :console
    end
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid format: #{format_string}. Valid formats: #{inspect(@formats)}")
      :console
  end

  defp parse_bypass(""), do: []

  defp parse_bypass(bypass_string) do
    bypass_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.to_existing_atom/1)
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid bypass gate name in: #{bypass_string}")
      []
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_header(mode, verbose) do
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("  AIAD SIX SIGMA Quality Enforcement")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("")
    Mix.shell().info("  Mode: #{mode}")
    Mix.shell().info("  Gates: #{QualityGuards.gates_for_mode(mode) |> Enum.count()}")

    if verbose do
      Mix.shell().info(
        "  Timestamp: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}"
      )

      Mix.shell().info("  Git Branch: #{get_git_branch()}")
    end

    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("")
  end

  defp display_results(results, summary, :console, verbose) do
    # Display individual gate results
    Mix.shell().info("Quality Gate Results:")
    Mix.shell().info("")

    results
    |> Enum.sort_by(fn {gate, _} -> gate end)
    |> Enum.each(fn {gate, result} ->
      display_gate_result(gate, result, verbose)
    end)

    # Display summary
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("")
    display_summary(summary)
  end

  defp display_results(_results, _summary, _format, _verbose) do
    # Non-console formats are handled by write_output
    :ok
  end

  defp display_gate_result(gate, result, verbose) do
    icon = status_icon(result.status)
    name = format_gate_name(gate)
    duration = if verbose, do: " (#{result.duration_ms}ms)", else: ""

    case result.status do
      :pass ->
        Mix.shell().info("  #{icon} #{name}#{duration}")

      :fail ->
        Mix.shell().error("  #{icon} #{name}#{duration}")

        if verbose && !Enum.empty?(result.violations) do
          display_violations(result.violations)
        end

      :warning ->
        Mix.shell().info("  #{icon} #{name}: #{result.message}#{duration}")

      :skip ->
        Mix.shell().info("  #{icon} #{name} (skipped)#{duration}")

      :error ->
        Mix.shell().error("  #{icon} #{name}: ERROR#{duration}")
    end
  end

  defp display_violations(violations) do
    violations
    |> Enum.take(5)
    |> Enum.each(fn v ->
      msg =
        case v do
          %{file: file, line: line, message: msg} -> "#{file}:#{line}: #{msg}"
          %{file: file, message: msg} -> "#{file}: #{msg}"
          %{file: file} -> "#{file}"
          %{message: msg} -> msg
          _ -> inspect(v)
        end

      Mix.shell().info("      - #{msg}")
    end)

    violation_count = Enum.count(violations)

    if violation_count > 5 do
      Mix.shell().info("      ... and #{violation_count - 5} more")
    end
  end

  defp display_summary(summary) do
    Mix.shell().info("Summary:")
    Mix.shell().info("  Total Gates:  #{summary.total_gates}")
    Mix.shell().info("  Passed:       #{summary.passed}")
    Mix.shell().info("  Failed:       #{summary.failed}")
    Mix.shell().info("  Warnings:     #{summary.warnings}")
    Mix.shell().info("  Skipped:      #{summary.skipped}")
    Mix.shell().info("  Duration:     #{summary.total_duration_ms}ms")
    Mix.shell().info("")
  end

  defp display_failure_summary(results, summary) do
    Mix.shell().info("")
    Mix.shell().error("=" |> String.duplicate(70))
    Mix.shell().error("  SIX SIGMA QUALITY GATE FAILURE")
    Mix.shell().error("=" |> String.duplicate(70))
    Mix.shell().info("")

    # Show explanation
    explanation = QualityGuards.explain_failures(results)

    if explanation != "" do
      Mix.shell().info(explanation)
    end

    Mix.shell().info("")
    Mix.shell().error("Exit Code: #{summary.exit_code}")
    Mix.shell().info("")
    Mix.shell().info("Run `mix aiad.gates.explain` for detailed remediation guidance.")
    Mix.shell().info("")
  end

  defp display_success_message(summary) do
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("  SIX SIGMA QUALITY GATES PASSED")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("")
    Mix.shell().info("  All #{summary.passed} gates passed in #{summary.total_duration_ms}ms")
    Mix.shell().info("")
  end

  defp status_icon(:pass), do: "[PASS]"
  defp status_icon(:fail), do: "[FAIL]"
  defp status_icon(:warning), do: "[WARN]"
  defp status_icon(:skip), do: "[SKIP]"
  defp status_icon(:error), do: "[ERR!]"
  defp status_icon(_), do: "[????]"

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
    |> String.pad_trailing(20)
  end

  # ===========================================================================
  # Output Writing
  # ===========================================================================

  defp write_output(results, summary, :json, output_file) do
    report = build_json_report(results, summary)
    File.write!(output_file, Jason.encode!(report, pretty: true))
    Mix.shell().info("JSON report written to: #{output_file}")
  end

  defp write_output(results, summary, :markdown, output_file) do
    report = build_markdown_report(results, summary)
    File.write!(output_file, report)
    Mix.shell().info("Markdown report written to: #{output_file}")
  end

  defp write_output(results, summary, :"gitlab-ci", output_file) do
    report = build_gitlab_ci_report(results, summary)
    File.write!(output_file, Jason.encode!(report, pretty: true))
    Mix.shell().info("GitLab CI report written to: #{output_file}")
  end

  defp write_output(_results, _summary, :console, _output_file) do
    # Console format doesn't write to file
    :ok
  end

  defp build_json_report(results, summary) do
    %{
      schema_version: "1.0.0",
      report_type: "aiad_six_sigma",
      timestamp: summary.timestamp,
      summary: %{
        mode: summary.mode,
        total_gates: summary.total_gates,
        passed: summary.passed,
        failed: summary.failed,
        warnings: summary.warnings,
        skipped: summary.skipped,
        exit_code: summary.exit_code,
        duration_ms: summary.total_duration_ms
      },
      gates:
        Enum.map(results, fn {gate, result} ->
          %{
            name: gate,
            status: result.status,
            message: result.message,
            duration_ms: result.duration_ms,
            violation_count: Enum.count(result.violations),
            violations: result.violations,
            metadata: result.metadata
          }
        end),
      metadata: %{
        git_branch: get_git_branch(),
        git_commit: get_git_commit(),
        user: System.get_env("USER", "unknown"),
        ci_job_id: System.get_env("CI_JOB_ID")
      }
    }
  end

  defp build_markdown_report(results, summary) do
    """
    # AIAD SIX SIGMA Quality Report

    **Generated**: #{summary.timestamp |> DateTime.to_iso8601()}
    **Mode**: #{summary.mode}
    **Branch**: #{get_git_branch()}

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total Gates | #{summary.total_gates} |
    | Passed | #{summary.passed} |
    | Failed | #{summary.failed} |
    | Warnings | #{summary.warnings} |
    | Skipped | #{summary.skipped} |
    | Duration | #{summary.total_duration_ms}ms |
    | Exit Code | #{summary.exit_code} |

    ## Gate Results

    #{format_gates_markdown(results)}

    ## Failed Gate Details

    #{QualityGuards.explain_failures(results)}

    ---

    _Report generated by AIAD SIX SIGMA Quality Enforcement_
    """
  end

  defp format_gates_markdown(results) do
    header = "| Gate | Status | Duration | Violations |"
    separator = "|------|--------|----------|------------|"

    rows =
      results
      |> Enum.sort_by(fn {gate, _} -> gate end)
      |> Enum.map(fn {gate, result} ->
        status_emoji =
          case result.status do
            :pass -> "PASS"
            :fail -> "FAIL"
            :warning -> "WARN"
            :skip -> "SKIP"
            :error -> "ERROR"
          end

        "| #{format_gate_name(gate) |> String.trim()} | #{status_emoji} | #{result.duration_ms}ms | #{Enum.count(result.violations)} |"
      end)
      |> Enum.join("\n")

    [header, separator, rows] |> Enum.join("\n")
  end

  defp build_gitlab_ci_report(results, _summary) do
    results
    |> Enum.flat_map(fn {gate, result} ->
      case result.status do
        :pass ->
          []

        :skip ->
          []

        _ ->
          [
            %{
              type: "issue",
              check_name: "aiad-six-sigma/#{gate}",
              description: result.message,
              content: %{
                body: format_violations_for_gitlab(result.violations)
              },
              categories: ["Quality"],
              location: %{
                path: ".",
                lines: %{begin: 1}
              },
              severity: gitlab_severity(result.status, gate),
              fingerprint:
                :crypto.hash(:md5, "#{gate}-#{result.message}") |> Base.encode16(case: :lower)
            }
          ]
      end
    end)
  end

  defp format_violations_for_gitlab(violations) do
    violations
    |> Enum.take(10)
    |> Enum.map(fn v ->
      case v do
        %{file: file, line: line, message: msg} -> "#{file}:#{line}: #{msg}"
        %{file: file, message: msg} -> "#{file}: #{msg}"
        %{message: msg} -> msg
        _ -> inspect(v)
      end
    end)
    |> Enum.join("\n")
  end

  defp gitlab_severity(:fail, gate) when gate in [:compile_warnings, :tests], do: "critical"
  defp gitlab_severity(:fail, gate) when gate in [:security, :deps], do: "major"
  defp gitlab_severity(:fail, _gate), do: "minor"
  defp gitlab_severity(:warning, _gate), do: "info"
  defp gitlab_severity(:error, _gate), do: "blocker"
  defp gitlab_severity(_, _), do: "info"

  # ===========================================================================
  # Git Helpers
  # ===========================================================================

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end
end
