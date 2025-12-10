defmodule Mix.Tasks.Evolve do
  @moduledoc """
  Living AIAD Ecosystem Evolution with Six Sigma Quality Metrics.

  Run analysis and apply improvements to the platform codebase with
  industry-standard quality measurement.

  ## Usage

      # Full evolution cycle (analyze + execute + report)
      mix evolve

      # Analysis only (no changes)
      mix evolve --analyze

      # Quick health check
      mix evolve --quick

      # Skip tests during analysis
      mix evolve --skip-tests

      # Verbose output with Six Sigma metrics
      mix evolve --verbose

      # JSON output for CI/CD
      mix evolve --json

  ## Six Sigma Quality Metrics

  The Evolution Engine calculates:
  - **DPMO** (Defects Per Million Opportunities)
  - **Sigma Level** (1-6+, where 6σ = 3.4 DPMO)
  - **Health Score** (0-100% weighted composite)

  Target: 6σ = 99.99966% defect-free (3.4 DPMO)

  ## What it does

  1. **Analyze** - Scans codebase for:
     - Compilation warnings (30% weight)
     - Credo violations (25% weight)
     - TODO compliance (10% weight)
     - Test pass rate (25% weight)
     - AIAD registry freshness (10% weight)

  2. **Execute** - Applies automatable improvements:
     - Code formatting
     - AIAD index refresh
     - Report generation

  3. **Report** - Saves evolution report to `.claude/reports/evolution/`

  ## Exit Codes

  - 0: Health >= 70% (Acceptable)
  - 1: Health < 70% (Needs Improvement)
  - 2: Analysis/execution error

  ## Examples

      # See current health without making changes
      mix evolve --analyze

      # Full evolution with verbose Six Sigma output
      mix evolve --verbose

      # Quick check for CI pipeline
      mix evolve --quick

      # JSON output for automation
      mix evolve --analyze --json
  """

  use Mix.Task

  @shortdoc "Run ecosystem evolution with Six Sigma quality metrics"

  @requirements ["app.config"]

  # Quality thresholds
  @acceptable_threshold 0.70
  @good_threshold 0.85
  @excellent_threshold 0.95

  @impl Mix.Task
  def run(args) do
    {opts_kw, _rest} =
      OptionParser.parse!(args,
        strict: [
          analyze: :boolean,
          quick: :boolean,
          skip_tests: :boolean,
          verbose: :boolean,
          json: :boolean,
          help: :boolean
        ],
        aliases: [
          a: :analyze,
          q: :quick,
          v: :verbose,
          j: :json,
          h: :help
        ]
      )

    # Convert keyword list to map for consistent API
    opts = Map.new(opts_kw)

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    # Ensure app is started for Logger
    Application.ensure_all_started(:logger)

    result =
      cond do
        Map.get(opts, :quick) ->
          run_quick(opts)

        Map.get(opts, :analyze) ->
          run_analyze(opts)

        true ->
          run_full(opts)
      end

    # Exit with appropriate code
    case result do
      {:ok, health} when health >= @acceptable_threshold -> System.halt(0)
      {:ok, _health} -> System.halt(1)
      {:error, _} -> System.halt(2)
    end
  end

  defp run_quick(opts) do
    unless Map.get(opts, :json) do
      Mix.shell().info("")
      Mix.shell().info("🧬 EVOLUTION QUICK CHECK")
      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━")
      Mix.shell().info("")
    end

    case Prismatic.Evolution.quick_check(opts) do
      {:ok, results} ->
        warning_count = results.compilation.warning_count
        todo_count = results.todos.total

        if Map.get(opts, :json) do
          output = %{
            type: "quick_check",
            compilation_warnings: warning_count,
            todos: todo_count,
            status: if(warning_count == 0, do: "pass", else: "fail")
          }

          Mix.shell().info(Jason.encode!(output, pretty: true))
        else
          status_emoji = if warning_count == 0, do: "✅", else: "⚠️"

          Mix.shell().info("#{status_emoji} Compilation: #{warning_count} warnings")
          Mix.shell().info("📝 TODOs: #{todo_count}")
          Mix.shell().info("")
        end

        # Return health approximation
        health = if warning_count == 0, do: 0.85, else: 0.5
        {:ok, health}

      {:error, reason} ->
        if Map.get(opts, :json) do
          Mix.shell().info(Jason.encode!(%{type: "error", error: inspect(reason)}))
        else
          Mix.shell().error("Quick check failed: #{inspect(reason)}")
        end

        {:error, reason}
    end
  end

  defp run_analyze(opts) do
    unless Map.get(opts, :json) do
      Mix.shell().info("")
      Mix.shell().info("🔬 EVOLUTION ANALYSIS")
      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━")
      Mix.shell().info("")
    end

    case Prismatic.Evolution.analyze(
           Map.put(opts, :skip_tests, Map.get(opts, :skip_tests, false))
           |> Enum.to_list()
         ) do
      {:ok, analysis} ->
        if Map.get(opts, :json) do
          print_json_analysis(analysis)
        else
          print_analysis(analysis, opts)
        end

        {:ok, analysis.overall_health}

      {:error, reason} ->
        if Map.get(opts, :json) do
          Mix.shell().info(Jason.encode!(%{type: "error", error: inspect(reason)}))
        else
          Mix.shell().error("Analysis failed: #{inspect(reason)}")
        end

        {:error, reason}
    end
  end

  defp run_full(opts) do
    unless Map.get(opts, :json) do
      Mix.shell().info("")
      Mix.shell().info("🧬 EVOLUTION CYCLE")
      Mix.shell().info("━━━━━━━━━━━━━━━━━━")
      Mix.shell().info("")
    end

    case Prismatic.Evolution.evolve(
           Map.put(opts, :skip_tests, Map.get(opts, :skip_tests, false))
           |> Enum.to_list()
         ) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          print_json_result(result)
        end

        {:ok, result.analysis.overall_health}

      {:error, reason} ->
        if Map.get(opts, :json) do
          Mix.shell().info(Jason.encode!(%{type: "error", error: inspect(reason)}))
        else
          Mix.shell().error("Evolution failed: #{inspect(reason)}")
        end

        {:error, reason}
    end
  end

  defp print_json_analysis(analysis) do
    output = %{
      type: "analysis",
      health: analysis.overall_health,
      six_sigma: analysis.six_sigma,
      compilation: %{
        status: analysis.compilation.status,
        warnings: analysis.compilation.warning_count
      },
      credo: %{
        status: Map.get(analysis.credo, :status, :unknown),
        issues: Map.get(analysis.credo, :total_issues, 0),
        by_priority: Map.get(analysis.credo, :by_priority, %{high: 0, normal: 0, low: 0})
      },
      todos: %{
        total: analysis.todos.total,
        with_ticket: analysis.todos.with_ticket,
        without_ticket: analysis.todos.without_ticket
      },
      tests: %{
        status: analysis.tests.status,
        total: Map.get(analysis.tests, :total, 0),
        passed: Map.get(analysis.tests, :passed, 0),
        failed: Map.get(analysis.tests, :failed, 0)
      },
      aiad: %{
        status: analysis.aiad.status
      },
      recommendations: analysis.recommendations,
      duration_ms: analysis.duration_ms
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp print_json_result(result) do
    output = %{
      type: "evolution",
      health: result.analysis.overall_health,
      six_sigma: result.analysis.six_sigma,
      execution:
        Enum.map(result.execution, fn phase ->
          %{
            phase: phase.phase,
            status: phase.status,
            duration_ms: phase.duration_ms
          }
        end),
      duration_ms: result.summary.duration_ms
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp print_analysis(analysis, opts) do
    health_pct = Float.round(analysis.overall_health * 100, 1)

    # Health emoji and grade
    {health_emoji, health_grade} =
      cond do
        analysis.overall_health >= @excellent_threshold -> {"🟢", "EXCELLENT"}
        analysis.overall_health >= @good_threshold -> {"🟢", "GOOD"}
        analysis.overall_health >= @acceptable_threshold -> {"🟡", "ACCEPTABLE"}
        analysis.overall_health >= 0.5 -> {"🟠", "NEEDS IMPROVEMENT"}
        true -> {"🔴", "CRITICAL"}
      end

    Mix.shell().info("#{health_emoji} Health Score: #{health_pct}% (#{health_grade})")
    Mix.shell().info("")

    # Six Sigma Metrics (always show in verbose, summary otherwise)
    if Map.get(opts, :verbose) == true or analysis.six_sigma.sigma_level >= 5.0 do
      print_six_sigma_metrics(analysis.six_sigma, Map.get(opts, :verbose) == true)
    end

    # Compilation (handle timeout case)
    warning_count = Map.get(analysis.compilation, :warning_count, 0)
    comp_status = Map.get(analysis.compilation, :status, :unknown)

    comp_emoji =
      cond do
        comp_status == :timeout -> "⏱️"
        warning_count == 0 -> "✅"
        true -> "⚠️"
      end

    Mix.shell().info("#{comp_emoji} Compilation:")
    Mix.shell().info("   Status: #{format_status(comp_status)}")
    Mix.shell().info("   Warnings: #{warning_count}")

    details = Map.get(analysis.compilation, :details, [])

    if Map.get(opts, :verbose) == true && is_list(details) && length(details) > 0 do
      Mix.shell().info("   Sample warnings:")

      Enum.each(Enum.take(details, 3), fn warning ->
        Mix.shell().info("     └─ #{String.slice(warning, 0, 80)}")
      end)
    end

    # Credo (handle timeout case)
    credo_total_issues = Map.get(analysis.credo, :total_issues, 0)
    credo_status = Map.get(analysis.credo, :status, :unknown)

    credo_emoji =
      cond do
        credo_status == :timeout -> "⏱️"
        credo_total_issues == 0 -> "✅"
        true -> "⚠️"
      end

    Mix.shell().info("")
    Mix.shell().info("#{credo_emoji} Credo:")
    Mix.shell().info("   Status: #{format_status(credo_status)}")

    if credo_status == :timeout do
      error_msg = Map.get(analysis.credo, :error, "Analysis timed out")
      Mix.shell().info("   Error: #{error_msg}")
    else
      Mix.shell().info("   Total Issues: #{credo_total_issues}")

      if credo_total_issues > 0 and Map.has_key?(analysis.credo, :by_priority) do
        by_priority = analysis.credo.by_priority

        Mix.shell().info(
          "   Breakdown: #{by_priority.high} high, #{by_priority.normal} normal, #{by_priority.low} low"
        )
      end
    end

    # ========== TODO Metrics Section ==========
    todo_emoji = if analysis.todos.without_ticket == 0, do: "✅", else: "📝"
    Mix.shell().info("")
    Mix.shell().info("#{todo_emoji} TODOs:")
    Mix.shell().info("   Total: #{analysis.todos.total}")
    Mix.shell().info("   Compliant: #{analysis.todos.with_ticket} (with ticket)")
    Mix.shell().info("   Non-compliant: #{analysis.todos.without_ticket} (without ticket)")

    if Map.has_key?(analysis.todos, :compliance_rate) do
      compliance_pct = Float.round(analysis.todos.compliance_rate * 100, 1)
      Mix.shell().info("   Compliance Rate: #{compliance_pct}%")
    end

    # Tests
    test_emoji =
      case analysis.tests.status do
        :perfect -> "✅"
        :pass -> "✅"
        :skipped -> "⏭️"
        _ -> "❌"
      end

    Mix.shell().info("")
    Mix.shell().info("#{test_emoji} Tests:")
    Mix.shell().info("   Status: #{format_status(analysis.tests.status)}")

    if analysis.tests.status not in [:skipped] do
      total = Map.get(analysis.tests, :total, 0)
      passed = Map.get(analysis.tests, :passed, 0)
      failed = Map.get(analysis.tests, :failed, 0)
      Mix.shell().info("   Results: #{passed}/#{total} passed, #{failed} failed")

      if Map.has_key?(analysis.tests, :pass_rate) and total > 0 do
        pass_pct = Float.round(analysis.tests.pass_rate * 100, 1)
        Mix.shell().info("   Pass Rate: #{pass_pct}%")
      end
    end

    # AIAD
    aiad_emoji =
      case analysis.aiad.status do
        :available -> "✅"
        :missing -> "⚠️"
        _ -> "❌"
      end

    Mix.shell().info("")
    Mix.shell().info("#{aiad_emoji} AIAD Registry:")
    Mix.shell().info("   Status: #{format_status(analysis.aiad.status)}")

    if analysis.aiad.status == :available do
      agents = Map.get(analysis.aiad, :agents, 0)
      commands = Map.get(analysis.aiad, :commands, 0)
      workflows = Map.get(analysis.aiad, :workflows, 0)

      Mix.shell().info(
        "   Contents: #{agents} agents, #{commands} commands, #{workflows} workflows"
      )

      age = Map.get(analysis.aiad, :index_age_hours, 0)
      freshness = Map.get(analysis.aiad, :freshness, :unknown)
      stale_indicator = if analysis.aiad.stale, do: " ⚠️ STALE", else: ""
      Mix.shell().info("   Age: #{age}h (#{freshness})#{stale_indicator}")
    end

    # Recommendations
    if length(analysis.recommendations) > 0 do
      Mix.shell().info("")
      Mix.shell().info("💡 Recommendations (#{length(analysis.recommendations)}):")

      Enum.each(analysis.recommendations, fn rec ->
        priority_emoji =
          case rec.priority do
            :critical -> "🔴"
            :high -> "🟠"
            :medium -> "🟡"
            :low -> "🟢"
            :info -> "ℹ️"
            _ -> "•"
          end

        Mix.shell().info("   #{priority_emoji} #{rec.message}")
        Mix.shell().info("      → #{rec.action}")

        if Map.get(opts, :verbose) == true and Map.has_key?(rec, :impact) do
          Mix.shell().info("      Impact: #{rec.impact}")
        end
      end)
    else
      Mix.shell().info("")
      Mix.shell().info("✨ No recommendations - platform is in excellent shape!")
    end

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("⏱️  Duration: #{analysis.duration_ms}ms")
    Mix.shell().info("📅 Analyzed: #{DateTime.to_string(analysis.analyzed_at)}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  defp print_six_sigma_metrics(six_sigma, verbose) do
    Mix.shell().info("📊 Six Sigma Quality Metrics:")
    Mix.shell().info("   Sigma Level: #{six_sigma.sigma_level}σ (#{six_sigma.grade})")
    Mix.shell().info("   DPMO: #{six_sigma.dpmo} (Target: #{six_sigma.target_dpmo})")

    if verbose do
      Mix.shell().info("   Total Defects: #{six_sigma.total_defects}")
      Mix.shell().info("   Total Opportunities: #{six_sigma.total_opportunities}")
      Mix.shell().info("   Gap to 6σ: #{six_sigma.gap_to_six_sigma} levels")
    end

    Mix.shell().info("")
  end

  defp format_status(status) do
    case status do
      :perfect -> "PERFECT ✨"
      :pass -> "PASS"
      :pass_with_warnings -> "PASS (with warnings)"
      :good -> "GOOD"
      :compliant -> "COMPLIANT"
      :mostly_compliant -> "MOSTLY COMPLIANT"
      :needs_improvement -> "NEEDS IMPROVEMENT"
      :needs_attention -> "NEEDS ATTENTION"
      :needs_review -> "NEEDS REVIEW"
      :fail -> "FAIL"
      :fail_warnings -> "FAIL (warnings)"
      :fail_error -> "FAIL (error)"
      :partial_failure -> "PARTIAL FAILURE"
      :skipped -> "SKIPPED"
      :missing -> "MISSING"
      :available -> "AVAILABLE"
      :timeout -> "TIMEOUT"
      :error -> "ERROR"
      :unknown -> "UNKNOWN"
      :no_tests -> "NO TESTS"
      other -> to_string(other) |> String.upcase()
    end
  end
end
