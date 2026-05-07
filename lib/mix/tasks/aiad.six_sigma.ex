defmodule Mix.Tasks.Aiad.SixSigma do
  @moduledoc """
  AIAD SIX SIGMA: NO MERCY, NO DOUBTS - Quality Gate Enforcement

  The canonical quality enforcement command for all AIAD tooling.
  Implements hard enforcement of Six Sigma quality gates with mandatory compliance.

  ## Usage

      # Run in CI mode (full gates)
      mix aiad.six_sigma

      # Run for pre-commit (fast gates)
      mix aiad.six_sigma --mode precommit

      # Run for pre-push (standard gates)
      mix aiad.six_sigma --mode prepush

      # Full mode with all extended checks
      mix aiad.six_sigma --mode full

  ## Quality Gates (8 Mandatory)

  1. **Compile Warnings** - Zero compilation warnings (--warnings-as-errors)
  2. **Format** - Code formatting compliance (mix format --check-formatted)
  3. **Credo** - Static analysis with Credo (--strict mode)
  4. **Tests** - Test suite execution and pass rate
  5. **Coverage** - Code coverage thresholds
  6. **Deps** - Dependency security and audit
  7. **Security** - Security vulnerability scanning
  8. **Deterministic** - Deterministic build verification

  ## Exit Codes

  - 0: All gates passed
  - 1: Non-critical gate failures (warnings)
  - 2: Critical gate failures (compilation, tests)
  - 3: Security gate failures
  - 4: Deterministic build failures

  ## Bypass Policy

  Gates can be bypassed with `--bypass gate1,gate2` but will be audit logged.
  Use `AIAD_SIX_SIGMA_BYPASS=1` environment variable for emergency bypass.

  ## Artifacts

  - JSON report: `.aiad/six_sigma_report.json`
  - Markdown summary: `.aiad/six_sigma_summary.md`
  - Audit log: `.aiad/six_sigma_bypass_audit.jsonl`

  ## NO MERCY, NO DOUBTS

  This command enforces quality without compromise. Failed gates BLOCK commits,
  pushes, and CI/CD pipeline progression. There are no exceptions to quality.
  """

  use Mix.Task
  require Logger

  alias Prismatic.AIAD.QualityGuards

  @shortdoc "AIAD SIX SIGMA quality gate enforcement (NO MERCY, NO DOUBTS)"

  @switches [
    mode: :string,
    bypass: :string,
    parallel: :boolean,
    timeout: :integer,
    verbose: :boolean,
    output_json: :string,
    output_md: :string,
    help: :boolean
  ]

  @aliases [
    m: :mode,
    b: :bypass,
    p: :parallel,
    t: :timeout,
    v: :verbose,
    h: :help
  ]

  def run(args) do
    {opts, [], []} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      show_help()
      System.halt(0)
    end

    # Check for emergency bypass
    emergency_bypass = System.get_env("AIAD_SIX_SIGMA_BYPASS") == "1"

    if emergency_bypass do
      show_emergency_bypass_warning()
      # Still run gates but with warnings
    end

    # Parse options
    mode = parse_mode(opts[:mode] || "ci")
    bypass_gates = parse_bypass_gates(opts[:bypass] || "")
    parallel = Keyword.get(opts, :parallel, true)
    timeout = Keyword.get(opts, :timeout, 300_000)
    verbose = Keyword.get(opts, :verbose, false)

    # Show banner
    show_banner(mode, bypass_gates, emergency_bypass)

    # Run quality gates
    start_time = System.monotonic_time(:millisecond)

    result =
      QualityGuards.run_all_gates(mode,
        bypass: bypass_gates,
        parallel: parallel,
        timeout: timeout,
        verbose: verbose
      )

    case result do
      {:ok, %{results: results, summary: summary}} ->
        end_time = System.monotonic_time(:millisecond)
        total_time = end_time - start_time

        # Generate reports
        json_file = opts[:output_json] || ".aiad/six_sigma_report.json"
        md_file = opts[:output_md] || ".aiad/six_sigma_summary.md"

        generate_json_report(results, summary, json_file)
        generate_markdown_report(results, summary, md_file)

        # Show results
        show_results(results, summary, total_time, verbose)

        # Handle emergency bypass in CI
        if emergency_bypass && ci_environment?() do
          Mix.shell().error("🚨 EMERGENCY BYPASS USED IN CI - PIPELINE SHOULD FAIL")
          System.halt(3) # Force CI failure
        end

        # Exit with appropriate code
        exit_code = summary.exit_code

        if exit_code != 0 do
          Mix.shell().error("\\n🚫 QUALITY GATES FAILED - NO MERCY, NO DOUBTS")
          show_failure_explanation(results)
        else
          Mix.shell().info("\\n✅ ALL QUALITY GATES PASSED - EXCELLENCE ACHIEVED")
        end

        System.halt(exit_code)

      {:error, reason} ->
        Mix.shell().error("🚨 SIX SIGMA EXECUTION FAILED: #{inspect(reason)}")
        System.halt(5)
    end
  end

  # ===========================================================================
  # Option Parsing
  # ===========================================================================

  defp parse_mode("precommit"), do: :precommit
  defp parse_mode("pre-commit"), do: :precommit
  defp parse_mode("prepush"), do: :prepush
  defp parse_mode("pre-push"), do: :prepush
  defp parse_mode("ci"), do: :ci
  defp parse_mode("full"), do: :full

  defp parse_mode(invalid) do
    Mix.shell().error("Invalid mode: #{invalid}. Valid modes: precommit, prepush, ci, full")
    System.halt(1)
  end

  defp parse_bypass_gates(""), do: []

  defp parse_bypass_gates(bypass_str) do
    valid_gate_names =
      QualityGuards.all_gates()
      |> Enum.map(&Atom.to_string/1)
      |> MapSet.new()

    bypass_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&MapSet.member?(valid_gate_names, &1))
    |> Enum.map(&String.to_existing_atom/1)
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp show_help do
    Mix.shell().info("""
    #{@moduledoc}

    ## Examples

        # Standard CI run (default)
        mix aiad.six_sigma

        # Fast pre-commit check
        mix aiad.six_sigma --mode precommit

        # Bypass specific gates (audit logged)
        mix aiad.six_sigma --bypass format,credo

        # Verbose output
        mix aiad.six_sigma --verbose

        # Custom output files
        mix aiad.six_sigma --output-json /tmp/report.json

    ## Environment Variables

        AIAD_SIX_SIGMA_BYPASS=1    # Emergency bypass (CI will still fail)
    """)
  end

  defp show_emergency_bypass_warning do
    Mix.shell().info("""

    ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️

    🚨 EMERGENCY BYPASS ACTIVATED 🚨

    AIAD_SIX_SIGMA_BYPASS=1 detected
    Quality gates will run but failures will be warnings only

    ⚠️  THIS BYPASS IS AUDIT LOGGED
    ⚠️  CI PIPELINE WILL STILL FAIL IF BYPASS DETECTED
    ⚠️  USE ONLY FOR EMERGENCY SITUATIONS

    ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️ ⚠️
    """)
  end

  defp show_banner(mode, bypass_gates, emergency_bypass) do
    bypass_text = if Enum.empty?(bypass_gates), do: "", else: " (bypassing: #{Enum.join(bypass_gates, ", ")})"
    emergency_text = if emergency_bypass, do: " [EMERGENCY BYPASS]", else: ""

    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                         AIAD SIX SIGMA                                        ║
    ║                    NO MERCY, NO DOUBTS                                        ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                               ║
    ║   Mode: #{String.upcase(to_string(mode))}#{bypass_text}#{emergency_text}
    ║   Quality Gates: 8 Mandatory                                                  ║
    ║   Enforcement: ABSOLUTE                                                       ║
    ║                                                                               ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝

    🔍 Running Quality Gates...
    """)
  end

  defp show_results(results, summary, total_time, verbose) do
    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                            EXECUTION RESULTS                                   ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                               ║
    ║   Total Gates: #{summary.total_gates}                                                               ║
    ║   Passed:      #{summary.passed} ✅                                                          ║
    ║   Failed:      #{summary.failed} ❌                                                          ║
    ║   Warnings:    #{summary.warnings} ⚠️                                                           ║
    ║   Skipped:     #{summary.skipped} ⏭️                                                           ║
    ║                                                                               ║
    ║   Duration:    #{format_duration(total_time)} ms                                              ║
    ║   Exit Code:   #{summary.exit_code}                                                               ║
    ║                                                                               ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    if verbose do
      show_detailed_results(results)
    else
      show_summary_results(results)
    end
  end

  defp show_detailed_results(results) do
    Mix.shell().info("\\n📊 DETAILED GATE RESULTS\\n")

    results
    |> Enum.sort_by(fn {gate, _} -> gate end)
    |> Enum.each(fn {gate, result} ->
      status_icon =
        case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :warning -> "⚠️"
          :skip -> "⏭️"
          :error -> "💥"
        end

      Mix.shell().info(
        "#{status_icon} #{format_gate_name(gate)}: #{result.message} (#{result.duration_ms}ms)"
      )

      if result.status == :fail && !Enum.empty?(result.violations) do
        result.violations
        |> Enum.take(3)
        |> Enum.each(fn violation ->
          Mix.shell().info("   └─ #{format_violation(violation)}")
        end)

        if length(result.violations) > 3 do
          Mix.shell().info("   └─ ... #{length(result.violations) - 3} more violations")
        end
      end
    end)
  end

  defp show_summary_results(results) do
    failed_gates =
      results
      |> Enum.filter(fn {_gate, result} -> result.status == :fail end)
      |> Enum.map(fn {gate, result} -> "❌ #{format_gate_name(gate)}: #{result.message}" end)

    if !Enum.empty?(failed_gates) do
      Mix.shell().info("\\n🚫 FAILED GATES\\n")
      Enum.each(failed_gates, &Mix.shell().error/1)
      Mix.shell().info("\\nRun with --verbose for detailed violation information")
    end
  end

  defp show_failure_explanation(results) do
    Mix.shell().error("\\n📋 HOW TO FIX FAILURES\\n")

    failed_gates =
      results
      |> Enum.filter(fn {_gate, result} -> result.status == :fail end)

    Enum.each(failed_gates, fn {gate, result} ->
      Mix.shell().error("## #{format_gate_name(gate)}")
      Mix.shell().error("#{get_remediation_for_gate(gate)}")
      Mix.shell().error("")
    end)

    Mix.shell().error("For detailed explanations, run: mix aiad.gates.explain")
  end

  # ===========================================================================
  # Report Generation
  # ===========================================================================

  defp generate_json_report(results, summary, file_path) do
    File.mkdir_p!(Path.dirname(file_path))

    report = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      summary: summary,
      results: results,
      environment: %{
        elixir_version: System.version(),
        otp_version: System.otp_release(),
        mix_env: Mix.env(),
        git_sha: get_git_sha(),
        git_branch: get_git_branch(),
        ci_job: System.get_env("CI_JOB_ID"),
        user: System.get_env("USER", "unknown")
      }
    }

    case Jason.encode(report, pretty: true) do
      {:ok, json} ->
        File.write!(file_path, json)
        Mix.shell().info("📊 JSON report written to: #{file_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to generate JSON report: #{inspect(reason)}")
    end
  end

  defp generate_markdown_report(results, summary, file_path) do
    File.mkdir_p!(Path.dirname(file_path))

    content = """
    # AIAD SIX SIGMA Quality Report

    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second)}
    **Mode**: #{summary.mode}
    **Exit Code**: #{summary.exit_code}

    ## Summary

    | Metric | Count |
    |--------|-------|
    | Total Gates | #{summary.total_gates} |
    | Passed | #{summary.passed} ✅ |
    | Failed | #{summary.failed} ❌ |
    | Warnings | #{summary.warnings} ⚠️ |
    | Skipped | #{summary.skipped} ⏭️ |
    | Duration | #{summary.total_duration_ms}ms |

    ## Gate Results

    #{format_gates_table(results)}

    ## Failed Gates

    #{format_failures_section(results)}

    ## Environment

    - **Elixir**: #{System.version()}
    - **OTP**: #{System.otp_release()}
    - **MIX_ENV**: #{Mix.env()}
    - **Git SHA**: #{get_git_sha()}
    - **Git Branch**: #{get_git_branch()}

    ---

    *Generated by AIAD SIX SIGMA - NO MERCY, NO DOUBTS*
    """

    File.write!(file_path, content)
    Mix.shell().info("📄 Markdown report written to: #{file_path}")
  end

  defp format_gates_table(results) do
    results
    |> Enum.sort_by(fn {gate, _} -> gate end)
    |> Enum.map(fn {gate, result} ->
      status_icon = case result.status do
        :pass -> "✅"
        :fail -> "❌"
        :warning -> "⚠️"
        :skip -> "⏭️"
        :error -> "💥"
      end

      "| #{format_gate_name(gate)} | #{status_icon} #{String.upcase(to_string(result.status))} | #{result.duration_ms}ms | #{result.message} |"
    end)
    |> List.insert_at(0, "| Gate | Status | Duration | Message |")
    |> List.insert_at(1, "|------|--------|----------|---------|")
    |> Enum.join("\\n")
  end

  defp format_failures_section(results) do
    failed_results = Enum.filter(results, fn {_gate, result} -> result.status == :fail end)

    if Enum.empty?(failed_results) do
      "_No failed gates_ ✅"
    else
      failed_results
      |> Enum.map(fn {gate, result} ->
        violations_text = if Enum.empty?(result.violations) do
          ""
        else
          "\\n\\n**Violations**:\\n\\n" <>
          (result.violations
           |> Enum.take(5)
           |> Enum.map(&"- #{format_violation(&1)}")
           |> Enum.join("\\n"))
        end

        """
        ### #{format_gate_name(gate)}

        **Status**: FAILED ❌
        **Message**: #{result.message}
        **Duration**: #{result.duration_ms}ms#{violations_text}

        **How to Fix**: #{get_remediation_for_gate(gate)}
        """
      end)
      |> Enum.join("\\n")
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp ci_environment? do
    !is_nil(System.get_env("CI")) || !is_nil(System.get_env("GITLAB_CI"))
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_violation(%{file: file, line: line, message: msg}), do: "#{file}:#{line} - #{msg}"
  defp format_violation(%{file: file, message: msg}), do: "#{file} - #{msg}"
  defp format_violation(%{file: file}), do: file
  defp format_violation(%{message: msg}), do: msg
  defp format_violation(v), do: inspect(v)

  defp get_remediation_for_gate(gate) do
    case gate do
      :compile_warnings -> "Run `mix compile --warnings-as-errors` and fix all warnings"
      :format -> "Run `mix format` to auto-fix formatting issues"
      :credo -> "Run `mix credo --strict` and address all issues"
      :tests -> "Run `mix test` and fix failing tests"
      :coverage -> "Add tests to increase code coverage"
      :deps -> "Run `mix deps.audit` and update vulnerable dependencies"
      :security -> "Review and fix security violations in flagged files"
      :deterministic -> "Clear build artifacts with `mix clean` and rebuild"
      _ -> "Check the specific gate documentation"
    end
  end

  defp get_git_sha do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {sha, 0} -> String.trim(sha) |> String.slice(0, 8)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end
end
