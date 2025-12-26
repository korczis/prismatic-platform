defmodule Mix.Tasks.Aiad.SixSigma do
  @moduledoc """
  AIAD SIX SIGMA Quality Enforcement - Mandatory Quality Gates.

  NO MERCY, NO DOUBTS - Fail fast, no bypass flags, complete audit trail.

  ## Usage

      # Pre-commit mode (fast, essential gates)
      mix aiad.six_sigma --mode precommit

      # Pre-push mode (comprehensive gates)
      mix aiad.six_sigma --mode prepush

      # CI mode (full verification with artifacts)
      mix aiad.six_sigma --mode ci

      # Full mode (all gates including optional)
      mix aiad.six_sigma --mode full

      # Generate JSON report
      mix aiad.six_sigma --output json --file report.json

      # Generate Markdown report
      mix aiad.six_sigma --output markdown --file report.md

      # Verbose output
      mix aiad.six_sigma --mode prepush --verbose

      # With audit logging
      mix aiad.six_sigma --mode ci --audit

  ## Modes

  - `precommit`: Gates 1, 2, 4, 5, 6 (< 30 seconds)
  - `prepush`:   Gates 1-8 (< 2 minutes)
  - `ci`:        Gates 1-12 with artifacts (< 5 minutes)
  - `full`:      All gates plus optional checks

  ## Gates

  | Gate | Name | Category |
  |------|------|----------|
  | 1 | Compilation | Critical |
  | 2 | Credo Strict | Critical |
  | 3 | Dialyzer | Critical |
  | 4 | Memory Safety | Critical |
  | 5 | Timing Patterns | High |
  | 6 | Format | High |
  | 7 | Tests | High |
  | 8 | Coverage | High |
  | 9 | IR Linting | Medium |
  | 10 | Trinity Bridge | Medium |
  | 11 | Epistemic | Medium |
  | 12 | Session Hygiene | Low |

  ## Exit Codes

  - 0: All gates passed
  - 1: One or more gates failed
  - 2: Critical gate failure

  ## Enforcement

  This task implements NO MERCY, NO DOUBTS doctrine:
  - No bypass flags
  - Audit logging for all executions
  - Structured reporting (JSON/Markdown)
  """

  use Mix.Task

  alias AIAD.SixSigma.Gate
  alias AIAD.SixSigma.Reporter
  alias AIAD.SixSigma.Audit

  @shortdoc "AIAD SIX SIGMA Quality Enforcement"

  @requirements ["app.config"]

  @modes %{
    "precommit" => [:compilation, :credo_strict, :memory_safety, :timing_patterns, :format],
    "prepush" => [
      :compilation,
      :credo_strict,
      :dialyzer,
      :memory_safety,
      :timing_patterns,
      :format,
      :tests,
      :coverage
    ],
    "ci" => [
      :compilation,
      :credo_strict,
      :dialyzer,
      :memory_safety,
      :timing_patterns,
      :format,
      :tests,
      :coverage,
      :ir_linting,
      :trinity_bridge,
      :epistemic,
      :session_hygiene
    ],
    "full" => :all
  }

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          mode: :string,
          output: :string,
          file: :string,
          verbose: :boolean,
          audit: :boolean,
          fail_fast: :boolean,
          status: :boolean
        ],
        aliases: [m: :mode, o: :output, f: :file, v: :verbose, a: :audit]
      )

    mode = opts[:mode] || "prepush"
    output_format = opts[:output]
    output_file = opts[:file]
    verbose = opts[:verbose] || false
    audit = opts[:audit] || false
    fail_fast = Keyword.get(opts, :fail_fast, true)
    status_only = opts[:status] || false

    # Handle status check
    if status_only do
      display_status()
      exit(:normal)
    end

    # Validate mode
    unless Map.has_key?(@modes, mode) do
      Mix.raise("Invalid mode: #{mode}. Valid modes: #{Map.keys(@modes) |> Enum.join(", ")}")
    end

    # Check for bypass attempts (environment variables)
    check_bypass_attempts()

    # Start execution
    start_time = System.monotonic_time(:millisecond)

    # Display header
    display_header(mode, verbose)

    # Get gates for mode
    gates = get_gates_for_mode(mode)

    # Execute gates
    results = Gate.run_all(gates, fail_fast: fail_fast, verbose: verbose)

    # Calculate totals
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Build report
    report = Reporter.build_report(results, mode, duration_ms)

    # Output report to file if requested
    if output_format && output_file do
      format_atom = String.to_atom(output_format)
      ensure_reports_dir(output_file)
      Reporter.generate(results, format_atom, output_file, mode: mode, duration_ms: duration_ms)
      Mix.shell().info("Report saved to: #{output_file}")
    end

    # Audit log
    if audit do
      Audit.log_execution(report)
      Mix.shell().info("Execution logged to audit trail")
    end

    # Display summary
    display_summary(report, verbose)

    # Exit with appropriate code
    exit_code = report.summary.exit_code

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp check_bypass_attempts do
    bypass_vars = %{
      "SKIP_SIX_SIGMA" => System.get_env("SKIP_SIX_SIGMA"),
      "NO_VERIFY" => System.get_env("NO_VERIFY"),
      "SKIP_QUALITY" => System.get_env("SKIP_QUALITY")
    }

    active_bypasses =
      Enum.filter(bypass_vars, fn {_k, v} -> v == "true" || v == "1" end)

    if not Enum.empty?(active_bypasses) do
      # Log bypass attempt
      Audit.log_bypass_attempt("mix_task", bypass_vars)

      # Display warning and exit
      Mix.shell().error("")
      Mix.shell().error("========================================")
      Mix.shell().error("BYPASS ATTEMPT DETECTED")
      Mix.shell().error("========================================")
      Mix.shell().error("")
      Mix.shell().error("Active bypass variables:")

      Enum.each(active_bypasses, fn {k, v} ->
        Mix.shell().error("  #{k}=#{v}")
      end)

      Mix.shell().error("")
      Mix.shell().error("This attempt has been logged to audit trail.")
      Mix.shell().error("NO MERCY, NO DOUBTS - bypasses are not allowed.")
      Mix.shell().error("")
      Mix.shell().error("========================================")
      Mix.shell().error("")

      exit({:shutdown, 1})
    end
  end

  defp get_gates_for_mode(mode) do
    case Map.get(@modes, mode) do
      :all -> Gate.list_gates()
      gates -> gates
    end
  end

  defp display_header(mode, verbose) do
    Mix.shell().info("")
    Mix.shell().info("=".repeated(60))
    Mix.shell().info("AIAD SIX SIGMA Quality Enforcement")
    Mix.shell().info("=".repeated(60))
    Mix.shell().info("")
    Mix.shell().info("Mode: #{mode}")

    if verbose do
      gates = get_gates_for_mode(mode)
      Mix.shell().info("Gates: #{length(gates)}")
      Mix.shell().info("Gates: #{Enum.join(gates, ", ")}")
    end

    Mix.shell().info("")
    Mix.shell().info("NO MERCY, NO DOUBTS")
    Mix.shell().info("")
    Mix.shell().info("-".repeated(60))
    Mix.shell().info("")
  end

  defp display_summary(report, verbose) do
    Mix.shell().info("")
    Mix.shell().info("-".repeated(60))
    Mix.shell().info("")
    Mix.shell().info("=".repeated(60))
    Mix.shell().info("Summary")
    Mix.shell().info("=".repeated(60))
    Mix.shell().info("")
    Mix.shell().info("  Total Gates: #{report.summary.total_gates}")
    Mix.shell().info("  Passed:      #{report.summary.passed}")
    Mix.shell().info("  Failed:      #{report.summary.failed}")
    Mix.shell().info("  Skipped:     #{Map.get(report.summary, :skipped, 0)}")
    Mix.shell().info("  Warnings:    #{Map.get(report.summary, :warnings, 0)}")
    Mix.shell().info("")
    Mix.shell().info("  Score:       #{report.summary.score}/100")
    Mix.shell().info("  Duration:    #{report.duration_ms}ms")
    Mix.shell().info("")

    # Verdict with appropriate styling
    case report.summary.verdict do
      "PERFECT" ->
        Mix.shell().info("  Verdict:     PERFECT")
        Mix.shell().info("")
        Mix.shell().info("  All gates passed - quality verified")

      "PASS" ->
        Mix.shell().info("  Verdict:     PASS")
        Mix.shell().info("")
        Mix.shell().info("  Quality gates passed")

      "FAIL" ->
        Mix.shell().error("  Verdict:     FAIL")
        Mix.shell().error("")
        Mix.shell().error("  Quality gates failed - fix required")

      "CRITICAL" ->
        Mix.shell().error("  Verdict:     CRITICAL")
        Mix.shell().error("")
        Mix.shell().error("  Critical gate failure - immediate action required")
    end

    Mix.shell().info("")

    # Show failed gates if any
    if report.summary.failed > 0 do
      Mix.shell().error("Failed Gates:")
      Mix.shell().error("")

      report.gates
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.each(fn gate ->
        Mix.shell().error("  [X] #{gate.name}")
        Mix.shell().error("      #{gate.message}")

        if verbose && not Enum.empty?(gate.violations) do
          Enum.take(gate.violations, 3)
          |> Enum.each(fn v ->
            file = Map.get(v, :file, "-")
            line = Map.get(v, :line, "-")
            msg = Map.get(v, :message, "-")
            Mix.shell().error("      - #{file}:#{line} #{msg}")
          end)

          if length(gate.violations) > 3 do
            Mix.shell().error("      ... and #{length(gate.violations) - 3} more")
          end
        end

        Mix.shell().error("")
      end)
    end

    Mix.shell().info("=".repeated(60))
    Mix.shell().info("")
  end

  defp display_status do
    Mix.shell().info("")
    Mix.shell().info("AIAD SIX SIGMA Status")
    Mix.shell().info("=====================")
    Mix.shell().info("")

    stats = Audit.stats()

    Mix.shell().info("Audit Statistics:")
    Mix.shell().info("  Executions:      #{stats.executions}")
    Mix.shell().info("  Bypass Attempts: #{stats.bypass_attempts}")
    Mix.shell().info("  Failures:        #{stats.failures}")
    Mix.shell().info("  Alerts:          #{stats.alerts}")
    Mix.shell().info("")

    if stats.last_execution do
      Mix.shell().info("Last Execution:")
      Mix.shell().info("  Time:    #{stats.last_execution["timestamp"]}")
      Mix.shell().info("  Mode:    #{stats.last_execution["mode"]}")
      Mix.shell().info("  Score:   #{stats.last_execution["score"]}/100")
      Mix.shell().info("  Verdict: #{stats.last_execution["verdict"]}")
      Mix.shell().info("")
    end

    if stats.bypass_attempts > 0 do
      Mix.shell().error("Recent Bypass Attempts:")

      Audit.recent_bypass_attempts(3)
      |> Enum.each(fn attempt ->
        Mix.shell().error("  - #{attempt["timestamp"]} by #{attempt["user"]} (#{attempt["hook"]})")
      end)

      Mix.shell().error("")
    end

    Mix.shell().info("Available Modes:")
    Mix.shell().info("  precommit - Fast check (< 30s)")
    Mix.shell().info("  prepush   - Standard check (< 2min)")
    Mix.shell().info("  ci        - Full CI check (< 5min)")
    Mix.shell().info("  full      - All gates")
    Mix.shell().info("")
  end

  defp ensure_reports_dir(file_path) do
    dir = Path.dirname(file_path)

    if dir != "." do
      File.mkdir_p!(dir)
    end
  end

  # String helper
  defp repeated(string, count) when is_binary(string) and is_integer(count) do
    String.duplicate(string, count)
  end
end
