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

  alias Prismatic.CLI.UI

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
      UI.header("QUICK CHECK", :evolve)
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
          compilation_state = if warning_count == 0, do: :healthy, else: :degraded
          todo_state = if todo_count == 0, do: :healthy, else: :warning

          UI.section_header("QUICK CHECK RESULTS")

          UI.panel("Compilation", [
            {"Status", UI.format_state(compilation_state)},
            {"Warnings", to_string(warning_count)}
          ])

          UI.panel("TODOs", [
            {"Status", UI.format_state(todo_state)},
            {"Count", to_string(todo_count)}
          ])

          print_evolve_status_bar("QUICK CHECK", 0)
        end

        # Return health approximation
        health = if warning_count == 0, do: 0.85, else: 0.5
        {:ok, health}

      {:error, reason} ->
        if Map.get(opts, :json) do
          Mix.shell().info(Jason.encode!(%{type: "error", error: inspect(reason)}))
        else
          UI.error("Quick check failed: #{inspect(reason)}")
        end

        {:error, reason}
    end
  end

  defp run_analyze(opts) do
    unless Map.get(opts, :json) do
      UI.header("ANALYSIS", :evolve)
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
          UI.error("Analysis failed: #{inspect(reason)}")
        end

        {:error, reason}
    end
  end

  defp run_full(opts) do
    unless Map.get(opts, :json) do
      UI.header("EVOLUTION CYCLE", :evolve)
    end

    case Prismatic.Evolution.evolve(
           Map.put(opts, :skip_tests, Map.get(opts, :skip_tests, false))
           |> Enum.to_list()
         ) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          print_json_result(result)
        else
          print_evolution_result(result)
        end

        {:ok, result.analysis.overall_health}

      {:error, reason} ->
        if Map.get(opts, :json) do
          Mix.shell().info(Jason.encode!(%{type: "error", error: inspect(reason)}))
        else
          UI.error("Evolution failed: #{inspect(reason)}")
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

    # Health state for UI
    health_state =
      cond do
        analysis.overall_health >= @excellent_threshold -> :healthy
        analysis.overall_health >= @good_threshold -> :healthy
        analysis.overall_health >= @acceptable_threshold -> :degraded
        analysis.overall_health >= 0.5 -> :warning
        true -> :error
      end

    health_grade =
      cond do
        analysis.overall_health >= @excellent_threshold -> "EXCELLENT"
        analysis.overall_health >= @good_threshold -> "GOOD"
        analysis.overall_health >= @acceptable_threshold -> "ACCEPTABLE"
        analysis.overall_health >= 0.5 -> "NEEDS IMPROVEMENT"
        true -> "CRITICAL"
      end

    UI.section_header("ANALYSIS RESULTS")

    UI.panel("Health Score", [
      {"Score", "#{health_pct}%"},
      {"Grade", health_grade},
      {"Status", UI.format_state(health_state)}
    ])

    # Six Sigma Metrics (always show in verbose, summary otherwise)
    if Map.get(opts, :verbose) == true or analysis.six_sigma.sigma_level >= 5.0 do
      print_six_sigma_metrics(analysis.six_sigma, Map.get(opts, :verbose) == true)
    end

    # Compilation (handle timeout case)
    warning_count = Map.get(analysis.compilation, :warning_count, 0)
    comp_status = Map.get(analysis.compilation, :status, :unknown)

    comp_state =
      cond do
        comp_status == :timeout -> :warning
        warning_count == 0 -> :healthy
        true -> :degraded
      end

    details = Map.get(analysis.compilation, :details, [])

    comp_rows =
      [
        {"Status", format_status(comp_status)},
        {"Warnings", to_string(warning_count)}
      ] ++
        if Map.get(opts, :verbose) == true && is_list(details) && details != [] do
          Enum.take(details, 3)
          |> Enum.with_index(1)
          |> Enum.map(fn {warning, idx} -> {"Warning #{idx}", String.slice(warning, 0, 60)} end)
        else
          []
        end

    UI.panel("Compilation #{UI.format_state(comp_state)}", comp_rows)

    # Credo (handle timeout case)
    credo_total_issues = Map.get(analysis.credo, :total_issues, 0)
    credo_status = Map.get(analysis.credo, :status, :unknown)

    credo_state =
      cond do
        credo_status == :timeout -> :warning
        credo_total_issues == 0 -> :healthy
        true -> :degraded
      end

    credo_rows =
      [{"Status", format_status(credo_status)}] ++
        if credo_status == :timeout do
          error_msg = Map.get(analysis.credo, :error, "Analysis timed out")
          [{"Error", error_msg}]
        else
          [{"Total Issues", to_string(credo_total_issues)}] ++
            if credo_total_issues > 0 and Map.has_key?(analysis.credo, :by_priority) do
              by_priority = analysis.credo.by_priority

              [
                {"Breakdown",
                 "#{by_priority.high} high, #{by_priority.normal} normal, #{by_priority.low} low"}
              ]
            else
              []
            end
        end

    UI.panel("Credo #{UI.format_state(credo_state)}", credo_rows)

    # Display TODO Metrics
    todo_state = if analysis.todos.without_ticket == 0, do: :healthy, else: :degraded

    todo_rows =
      [
        {"Total", to_string(analysis.todos.total)},
        {"Compliant", "#{analysis.todos.with_ticket} (with ticket)"},
        {"Non-compliant", "#{analysis.todos.without_ticket} (without ticket)"}
      ] ++
        if Map.has_key?(analysis.todos, :compliance_rate) do
          compliance_pct = Float.round(analysis.todos.compliance_rate * 100, 1)
          [{"Compliance Rate", "#{compliance_pct}%"}]
        else
          []
        end

    UI.panel("TODOs #{UI.format_state(todo_state)}", todo_rows)

    # Tests
    test_state =
      case analysis.tests.status do
        :perfect -> :healthy
        :pass -> :healthy
        :skipped -> :not_started
        _ -> :error
      end

    test_rows =
      [{"Status", format_status(analysis.tests.status)}] ++
        if analysis.tests.status not in [:skipped] do
          total = Map.get(analysis.tests, :total, 0)
          passed = Map.get(analysis.tests, :passed, 0)
          failed = Map.get(analysis.tests, :failed, 0)

          [{"Results", "#{passed}/#{total} passed, #{failed} failed"}] ++
            if Map.has_key?(analysis.tests, :pass_rate) and total > 0 do
              pass_pct = Float.round(analysis.tests.pass_rate * 100, 1)
              [{"Pass Rate", "#{pass_pct}%"}]
            else
              []
            end
        else
          []
        end

    UI.panel("Tests #{UI.format_state(test_state)}", test_rows)

    # AIAD
    aiad_state =
      case analysis.aiad.status do
        :available -> :healthy
        :missing -> :degraded
        _ -> :error
      end

    aiad_rows =
      [{"Status", format_status(analysis.aiad.status)}] ++
        if analysis.aiad.status == :available do
          agents = Map.get(analysis.aiad, :agents, 0)
          commands = Map.get(analysis.aiad, :commands, 0)
          workflows = Map.get(analysis.aiad, :workflows, 0)
          age = Map.get(analysis.aiad, :index_age_hours, 0)
          freshness = Map.get(analysis.aiad, :freshness, :unknown)
          stale_indicator = if analysis.aiad.stale, do: " (STALE)", else: ""

          [
            {"Contents", "#{agents} agents, #{commands} commands, #{workflows} workflows"},
            {"Age", "#{age}h (#{freshness})#{stale_indicator}"}
          ]
        else
          []
        end

    UI.panel("AIAD Registry #{UI.format_state(aiad_state)}", aiad_rows)

    # Recommendations
    if analysis.recommendations != [] do
      UI.section_header("RECOMMENDATIONS (#{length(analysis.recommendations)})")

      headers = ["Priority", "Message", "Action"]

      rows =
        Enum.map(analysis.recommendations, fn rec ->
          priority_label =
            case rec.priority do
              :critical -> "CRITICAL"
              :high -> "HIGH"
              :medium -> "MEDIUM"
              :low -> "LOW"
              :info -> "INFO"
              _ -> "OTHER"
            end

          [priority_label, String.slice(rec.message, 0, 40), String.slice(rec.action, 0, 30)]
        end)

      UI.table(headers, rows)
    else
      UI.success("No recommendations - platform is in excellent shape!")
    end

    print_evolve_status_bar("ANALYSIS", analysis.duration_ms)
    UI.dim("Analyzed: #{DateTime.to_string(analysis.analyzed_at)}")

    :ok
  end

  defp print_six_sigma_metrics(six_sigma, verbose) do
    sigma_state =
      cond do
        six_sigma.sigma_level >= 6.0 -> :healthy
        six_sigma.sigma_level >= 5.0 -> :healthy
        six_sigma.sigma_level >= 4.0 -> :degraded
        six_sigma.sigma_level >= 3.0 -> :warning
        true -> :error
      end

    base_rows = [
      {"Sigma Level", "#{six_sigma.sigma_level}σ (#{six_sigma.grade})"},
      {"DPMO", "#{six_sigma.dpmo} (Target: #{six_sigma.target_dpmo})"}
    ]

    verbose_rows =
      if verbose do
        [
          {"Total Defects", to_string(six_sigma.total_defects)},
          {"Total Opportunities", to_string(six_sigma.total_opportunities)},
          {"Gap to 6σ", "#{six_sigma.gap_to_six_sigma} levels"}
        ]
      else
        []
      end

    UI.panel("Six Sigma Quality #{UI.format_state(sigma_state)}", base_rows ++ verbose_rows)
  end

  defp print_evolution_result(result) do
    UI.section_header("EVOLUTION COMPLETE")

    # Analysis summary
    health_pct = Float.round(result.analysis.overall_health * 100, 1)

    health_state =
      cond do
        result.analysis.overall_health >= @excellent_threshold -> :healthy
        result.analysis.overall_health >= @good_threshold -> :healthy
        result.analysis.overall_health >= @acceptable_threshold -> :degraded
        true -> :warning
      end

    UI.panel("Analysis Summary", [
      {"Health Score", "#{health_pct}%"},
      {"Status", UI.format_state(health_state)},
      {"Sigma Level", "#{result.analysis.six_sigma.sigma_level}σ"}
    ])

    # Execution phases
    if Map.has_key?(result, :execution) and is_list(result.execution) and result.execution != [] do
      UI.section_header("EXECUTION PHASES")

      headers = ["Phase", "Status", "Duration"]

      rows =
        Enum.map(result.execution, fn phase ->
          phase_state = if phase.status == :success, do: :healthy, else: :error

          duration =
            if Map.has_key?(phase, :duration_ms),
              do: UI.format_duration(phase.duration_ms),
              else: "-"

          [to_string(phase.phase), UI.format_state(phase_state), duration]
        end)

      UI.table(headers, rows)
    end

    print_evolve_status_bar("EVOLUTION", Map.get(result.summary, :duration_ms, 0))
    :ok
  end

  defp print_evolve_status_bar(mode, duration_ms) do
    UI.status_bar(%{
      platform: "Prismatic",
      version: "2.0",
      mode: mode,
      timestamp: DateTime.utc_now()
    })

    if duration_ms > 0 do
      UI.dim("Duration: #{UI.format_duration(duration_ms)}")
    end

    :ok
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
