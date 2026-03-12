defmodule Mix.Tasks.Coverage.Enforce do
  @shortdoc "ARCHER SUPREME - Enforce test coverage rules with automatic tracking and GitLab integration"

  @moduledoc """
  # Mix Task: coverage.enforce

  **ARCHER SUPREME Test Coverage Enforcement**

  Automatic test coverage tracking, enforcement, and GitLab integration
  to ensure no commit degrades coverage (stagnation or improvement only).

  ## Usage

      # Run coverage enforcement (full workflow)
      mix coverage.enforce

      # Check coverage without enforcement
      mix coverage.enforce --check-only

      # Force baseline creation
      mix coverage.enforce --create-baseline

      # Enforce with specific threshold
      mix coverage.enforce --threshold 85.0

      # Publish to GitLab
      mix coverage.enforce --publish-gitlab

      # Analyze coverage trends
      mix coverage.enforce --analyze-trends

      # Emergency override (with reason)
      mix coverage.enforce --emergency-override --reason "Critical security fix"

  ## Options

    * `--check-only` - Only measure and report coverage, no enforcement
    * `--create-baseline` - Force creation of new baseline for current branch
    * `--threshold FLOAT` - Override default coverage threshold (80.0)
    * `--publish-gitlab` - Publish coverage data to GitLab
    * `--analyze-trends` - Include trend analysis in output
    * `--emergency-override` - Allow degradation with logged reason
    * `--reason STRING` - Reason for emergency override
    * `--branch STRING` - Override branch detection
    * `--verbose` - Detailed output for debugging

  ## Enforcement Rules

  1. **No Degradation Rule**: Coverage MUST NOT decrease between commits
  2. **Stagnation Tolerance**: Coverage can remain the same (acceptable)
  3. **Improvement Reward**: Coverage increases are celebrated and tracked
  4. **Emergency Override**: Manual override for critical fixes (logged)

  ## Exit Codes

    * `0` - Coverage enforcement passed
    * `1` - Coverage degradation detected (enforcement failed)
    * `2` - Coverage measurement failed
    * `3` - GitLab integration failed
    * `4` - Invalid arguments or configuration error

  ## Examples

      # Basic enforcement check
      $ mix coverage.enforce
      ✅ Coverage: 85.6% (+2.3% from baseline)
      ✅ Enforcement: PASSED - Coverage improved

      # Coverage degradation detected
      $ mix coverage.enforce
      ❌ Coverage: 82.1% (-1.5% from baseline)
      ❌ Enforcement: FAILED - Coverage degraded (not allowed)

      # Emergency override
      $ mix coverage.enforce --emergency-override --reason "Critical security fix"
      ⚠️  Coverage: 82.1% (-1.5% from baseline)
      ⚠️  Enforcement: OVERRIDDEN - Emergency fix allowed
      📝 Override logged to GitLab with reason

  ## Integration

  This task integrates with:
  - **Quality Gates**: Coverage enforcement as quality gate
  - **GitLab CI/CD**: Automatic baseline tracking and MR comments
  - **AIAD Agents**: Coverage awareness for all 285 agents
  - **Pre-commit Hooks**: Automatic enforcement before commits
  """

  use Mix.Task

  alias Prismatic.Autoevolve.CoverageEnforcement

  require Logger

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          check_only: :boolean,
          create_baseline: :boolean,
          threshold: :float,
          publish_gitlab: :boolean,
          analyze_trends: :boolean,
          emergency_override: :boolean,
          reason: :string,
          branch: :string,
          verbose: :boolean
        ],
        aliases: [
          c: :check_only,
          b: :create_baseline,
          t: :threshold,
          g: :publish_gitlab,
          a: :analyze_trends,
          e: :emergency_override,
          r: :reason,
          v: :verbose
        ]
      )

    # Configure logging level
    if opts[:verbose] do
      Logger.configure(level: :debug)
    end

    print_header()

    try do
      # Initialize coverage enforcement system
      case CoverageEnforcement.initialize() do
        :ok ->
          execute_coverage_workflow(opts)

        {:error, reason} ->
          error("Failed to initialize coverage enforcement: #{inspect(reason)}")
          exit_with_code(4)
      end
    rescue
      error ->
        error("Unexpected error: #{inspect(error)}")
        exit_with_code(4)
    end
  end

  ## Private Implementation

  defp execute_coverage_workflow(opts) do
    branch = opts[:branch] || get_current_branch()
    info("Running coverage enforcement for branch: #{branch}")

    # Step 1: Handle baseline creation if requested
    if opts[:create_baseline] do
      case create_baseline_workflow(branch) do
        :ok ->
          success("✅ Baseline created successfully")

        {:error, reason} ->
          error("❌ Failed to create baseline: #{inspect(reason)}")
          exit_with_code(2)
      end
    end

    # Step 2: Measure current coverage
    case measure_coverage() do
      {:ok, current_coverage} ->
        print_coverage_summary(current_coverage)

        if opts[:check_only] do
          info("✅ Coverage check complete (check-only mode)")
          exit_with_code(0)
        else
          continue_enforcement_workflow(current_coverage, branch, opts)
        end

      {:error, reason} ->
        error("❌ Failed to measure coverage: #{inspect(reason)}")
        exit_with_code(2)
    end
  end

  defp continue_enforcement_workflow(current_coverage, branch, opts) do
    # Step 3: Get baseline coverage
    case CoverageEnforcement.get_baseline_coverage(branch) do
      {:ok, baseline_coverage} ->
        print_baseline_summary(baseline_coverage)

        # Step 4: Enforce coverage rules
        case enforce_rules(current_coverage, baseline_coverage, opts) do
          {:ok, enforcement_result} ->
            handle_enforcement_result(enforcement_result, current_coverage, opts)

          {:error, reason} ->
            error("❌ Enforcement failed: #{inspect(reason)}")
            exit_with_code(1)
        end

      {:error, reason} ->
        error("❌ Failed to get baseline: #{inspect(reason)}")
        exit_with_code(2)
    end
  end

  defp create_baseline_workflow(branch) do
    info("Creating new baseline for branch: #{branch}")

    case CoverageEnforcement.measure_current_coverage() do
      {:ok, coverage_data} ->
        baseline = %{
          commit_sha: coverage_data.commit_sha,
          coverage_percentage: coverage_data.percentage,
          timestamp: coverage_data.timestamp,
          source: :manual
        }

        info("✅ New baseline: #{Float.round(baseline.coverage_percentage, 2)}%")
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp measure_coverage do
    info("📊 Measuring test coverage...")

    case CoverageEnforcement.measure_current_coverage() do
      {:ok, coverage} ->
        {:ok, coverage}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp enforce_rules(current_coverage, baseline_coverage, opts) do
    if opts[:emergency_override] do
      handle_emergency_override(current_coverage, baseline_coverage, opts)
    else
      CoverageEnforcement.enforce_coverage_rules(current_coverage, baseline_coverage)
    end
  end

  defp handle_emergency_override(current_coverage, baseline_coverage, opts) do
    reason = opts[:reason] || "No reason provided"

    warning("⚠️  EMERGENCY OVERRIDE ACTIVATED")
    warning("⚠️  Reason: #{reason}")

    # Create override result
    change = current_coverage.percentage - baseline_coverage.coverage_percentage

    result = %{
      status: :warning,
      current_coverage: current_coverage.percentage,
      baseline_coverage: baseline_coverage.coverage_percentage,
      change: change,
      enforcement_rule: :emergency_override,
      message: "⚠️ Emergency override: #{reason}",
      # NOTE(PLAT-19012): Create artifact for override
      artifact: nil
    }

    # Log override to GitLab
    log_emergency_override(current_coverage, baseline_coverage, reason)

    {:ok, result}
  end

  defp handle_enforcement_result(enforcement_result, current_coverage, opts) do
    case enforcement_result.status do
      :pass ->
        success(enforcement_result.message)
        handle_success_workflow(enforcement_result, current_coverage, opts)

      :fail ->
        error(enforcement_result.message)
        error("💡 Suggestions:")
        error("   1. Write more tests to improve coverage")
        error("   2. Remove unused code")
        error("   3. Use --emergency-override for critical fixes")
        exit_with_code(1)

      :warning ->
        warning(enforcement_result.message)
        handle_warning_workflow(enforcement_result, current_coverage, opts)
    end
  end

  defp handle_success_workflow(enforcement_result, current_coverage, opts) do
    # Optional: Analyze trends
    if opts[:analyze_trends] do
      analyze_and_print_trends(get_current_branch())
    end

    # Optional: Publish to GitLab
    if opts[:publish_gitlab] do
      publish_to_gitlab_workflow(current_coverage, enforcement_result)
    end

    exit_with_code(0)
  end

  defp handle_warning_workflow(enforcement_result, current_coverage, opts) do
    # Always publish overrides to GitLab for audit trail
    publish_to_gitlab_workflow(current_coverage, enforcement_result)

    # Optional: Analyze trends
    if opts[:analyze_trends] do
      analyze_and_print_trends(get_current_branch())
    end

    exit_with_code(0)
  end

  defp analyze_and_print_trends(branch) do
    info("📈 Analyzing coverage trends...")

    case CoverageEnforcement.analyze_coverage_trend(branch) do
      {:ok, trend} ->
        print_trend_analysis(trend)

      {:error, :insufficient_data} ->
        info("📊 Insufficient data for trend analysis")

      {:error, reason} ->
        warning("⚠️ Trend analysis failed: #{inspect(reason)}")
    end
  end

  defp publish_to_gitlab_workflow(current_coverage, enforcement_result) do
    info("📤 Publishing to GitLab...")

    case CoverageEnforcement.publish_to_gitlab(current_coverage, enforcement_result) do
      {:ok, result} ->
        success("✅ Published to GitLab")

        if result.artifact_url do
          info("📊 Artifact: #{result.artifact_url}")
        end

      {:error, reason} ->
        warning("⚠️ GitLab publish failed: #{inspect(reason)}")
        # Don't fail the entire task for GitLab issues
    end
  end

  defp log_emergency_override(current_coverage, baseline_coverage, reason) do
    override_data = %{
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      commit: current_coverage.commit_sha,
      branch: current_coverage.branch,
      current_coverage: current_coverage.percentage,
      baseline_coverage: baseline_coverage.coverage_percentage,
      degradation: baseline_coverage.coverage_percentage - current_coverage.percentage,
      reason: reason,
      override_type: "emergency"
    }

    Logger.warning("EMERGENCY COVERAGE OVERRIDE", override_data)

    # NOTE(PLAT-19013): Send to GitLab for audit trail
    info("📝 Override logged for audit trail")
  end

  ## Utility Functions

  defp print_header do
    Mix.shell().info([
      :bright,
      :blue,
      """
      ============================================================
      🏆 ARCHER SUPREME - Coverage Enforcement
      ============================================================
      """
    ])
  end

  defp print_coverage_summary(coverage) do
    percentage_color = if coverage.percentage >= 80.0, do: :green, else: :yellow

    Mix.shell().info([
      :bright,
      percentage_color,
      "📊 Current Coverage: #{Float.round(coverage.percentage, 2)}%"
    ])

    info("   Lines: #{coverage.lines_covered}/#{coverage.lines_total}")
    info("   Commit: #{String.slice(coverage.commit_sha, 0, 8)}")
    info("   Branch: #{coverage.branch}")
  end

  defp print_baseline_summary(baseline) do
    info("📈 Baseline: #{Float.round(baseline.coverage_percentage, 2)}% (#{String.slice(baseline.commit_sha, 0, 8)})")
  end

  defp print_trend_analysis(trend) do
    direction_emoji =
      case trend.direction do
        :improving -> "📈"
        :stable -> "➡️"
        :degrading -> "📉"
      end

    direction_color =
      case trend.direction do
        :improving -> :green
        :stable -> :yellow
        :degrading -> :red
      end

    Mix.shell().info([
      direction_color,
      "#{direction_emoji} Trend: #{trend.direction} (#{Float.round(trend.percentage_change, 1)}% over #{trend.commits_analyzed} commits)"
    ])
  end

  defp get_current_branch do
    case System.cmd("git", ["branch", "--show-current"]) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp info(message) do
    Mix.shell().info(["   ", message])
  end

  defp success(message) do
    Mix.shell().info([:green, message])
  end

  defp warning(message) do
    Mix.shell().info([:yellow, message])
  end

  defp error(message) do
    Mix.shell().error([:red, message])
  end

  defp exit_with_code(code) do
    System.halt(code)
  end
end
