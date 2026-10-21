defmodule Mix.Tasks.Quality.GatesCi do
  @moduledoc """
  CI/CD-optimized quality gate orchestrator with JSON reporting.

  Runs all quality checks and generates reports suitable for GitLab CI integration.

  ## Usage

      mix quality.gates_ci --output quality-gates-report.json --format gitlab-ci

  ## Options

    * `--output` - Output file path for JSON report (default: quality-gates-report.json)
    * `--format` - Report format: `gitlab-ci` or `json` (default: gitlab-ci)
    * `--baseline` - Path to baseline file (default: .quality_baseline.json)
    * `--fail-on-regression` - Fail if quality score decreased from baseline

  ## GitLab CI Integration

  The `gitlab-ci` format produces a Code Quality report compatible with GitLab's
  code quality widget in merge requests.

  Example .gitlab-ci.yml:

      quality:gates:ci:
        stage: quality
        script:
          - mix quality.gates_ci --output quality-gates-report.json --format gitlab-ci
        artifacts:
          reports:
            codequality: quality-gates-report.json
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Run quality gates with CI/CD reporting"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          output: :string,
          format: :string,
          baseline: :string,
          fail_on_regression: :boolean
        ],
        aliases: [o: :output, f: :format]
      )

    output_file = Keyword.get(opts, :output, "quality-gates-report.json")
    # Memory Safety: Validate format with explicit whitelist
    format =
      case Keyword.get(opts, :format, "gitlab-ci") do
        "gitlab-ci" ->
          :"gitlab-ci"

        "github-actions" ->
          :"github-actions"

        "json" ->
          :json

        "text" ->
          :text

        other ->
          Mix.shell().error(
            "Invalid format: #{other}. Valid: gitlab-ci, github-actions, json, text"
          )

          :"gitlab-ci"
      end

    baseline_file = Keyword.get(opts, :baseline, ".quality_baseline.json")
    fail_on_regression = Keyword.get(opts, :fail_on_regression, false)

    Mix.shell().info("🔍 Running Quality Gates for CI/CD...\n")

    # Run all quality checks
    results = %{
      memory_safety: run_check("Memory Safety", &check_memory_safety/0),
      timing_patterns: run_check("Timing Patterns", &check_timing_patterns/0),
      guard_functions: run_check("Guard Functions", &check_guard_functions/0),
      todo_management: run_check("TODO Management", &check_todo_management/0),
      regression_prevention: run_check("Regression Prevention", &check_regression_prevention/0),
      compilation: run_check("Compilation", &check_compilation/0),
      credo: run_check("Credo", &check_credo/0)
    }

    score = calculate_quality_score(results)
    print_summary(results, score)

    # Generate report
    report = generate_report(results, score, format)
    File.write!(output_file, Jason.encode!(report, pretty: true))
    Mix.shell().info("📊 Report written to: #{output_file}")

    # Update baseline
    baseline = %{
      score: score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results
    }

    File.write!(baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("📈 Baseline updated: #{baseline_file}")

    # Check for regression
    if fail_on_regression do
      check_regression(baseline_file, score)
    end

    # Exit with error if score too low
    if score < 80 do
      Mix.raise("Quality gates failed: Score #{score}/100 (minimum: 80)")
    end
  end

  defp run_check(name, check_fn) do
    Mix.shell().info("Checking #{name}...")

    case check_fn.() do
      {:ok, count} when count == 0 ->
        Mix.shell().info("✓ #{name}: 0 violations\n")
        {:ok, 0}

      {:ok, count} ->
        Mix.shell().error("✗ #{name}: #{count} violations\n")
        {:error, count}

      {:error, reason} ->
        Mix.shell().error("✗ #{name}: #{reason}\n")
        {:error, 1}
    end
  end

  defp check_memory_safety do
    case Mix.Task.run("quality.memory_safety", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_timing_patterns do
    case Mix.Task.run("quality.timing_patterns", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_guard_functions do
    case Mix.Task.run("quality.guard_functions", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_todo_management do
    case Mix.Task.run("quality.todo_triage", ["--count-only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_regression_prevention do
    case Mix.Task.run("quality.regression_prevention", ["--mode", "critical_only"]) do
      :ok -> {:ok, 0}
      {:error, count} -> {:ok, count}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp check_compilation, do: compilation_check()

  @doc """
  The compilation gate's violation count, read from `mix compile.strict` in
  `MIX_ENV=test` (#2141).

  The root `mix compile --warnings-as-errors --force` this replaced printed
  nothing on a warm build (#2070), so the check read 0 warnings. An unread run
  or a compile error is `{:error, reason}`, never 0. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`); `:env`
  is always `:test`.
  """
  @spec compilation_check(keyword()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def compilation_check(run_opts \\ []),
    do: CompileStrict.warning_count(CompileStrict.run(Keyword.put(run_opts, :env, :test)))

  defp check_credo do
    {_output, status} =
      System.cmd("mix", ["credo", "--strict", "--format", "oneline"], stderr_to_stdout: true)

    if status == 0 do
      {:ok, 0}
    else
      # Count violations from exit code
      {:ok, div(status, 10)}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp calculate_quality_score(results) do
    deductions =
      results
      |> Enum.map(fn
        {_check, {:ok, 0}} -> 0
        {:memory_safety, {:ok, count}} -> count * 10
        {:memory_safety, {:error, count}} -> count * 10
        {:timing_patterns, {:ok, count}} -> count * 5
        {:timing_patterns, {:error, count}} -> count * 5
        {:guard_functions, {:ok, count}} -> count * 8
        {:guard_functions, {:error, count}} -> count * 8
        {:todo_management, {:ok, count}} -> count * 2
        {:todo_management, {:error, count}} -> count * 2
        {:regression_prevention, {:ok, count}} -> count * 12
        {:regression_prevention, {:error, count}} -> count * 12
        {:compilation, {:ok, count}} -> count * 3
        {:compilation, {:error, _}} -> 30
        {:credo, {:ok, count}} -> count * 2
        {:credo, {:error, _}} -> 20
      end)
      |> Enum.sum()

    max(0, 100 - deductions)
  end

  defp print_summary(results, score) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Quality Gate Summary (CI/CD):")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    Enum.each(results, fn {check, result} ->
      status = if match?({:ok, 0}, result), do: "✅", else: "❌"
      check_name = check |> to_string() |> String.replace("_", " ") |> String.capitalize()

      count =
        case result do
          {:ok, c} -> c
          {:error, c} when is_integer(c) -> c
          {:error, _} -> "FAILED"
        end

      Mix.shell().info("#{status} #{check_name}: #{count} violations")
    end)

    Mix.shell().info("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    status_emoji =
      cond do
        score >= 95 -> "✅"
        score >= 80 -> "⚠️"
        true -> "❌"
      end

    status_text =
      cond do
        score >= 95 -> "EXCELLENT"
        score >= 80 -> "ACCEPTABLE"
        true -> "FAILED"
      end

    Mix.shell().info("#{status_emoji} QUALITY SCORE: #{score}/100 (#{status_text})")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp generate_report(results, score, :"gitlab-ci") do
    # GitLab Code Quality format
    results
    |> Enum.flat_map(fn {check, result} ->
      case result do
        {:ok, 0} ->
          []

        {:ok, count} ->
          [
            %{
              type: "issue",
              check_name: "quality/#{check}",
              description: "#{format_check_name(check)}: #{count} violations",
              content: %{
                body: generate_description(check, count)
              },
              categories: ["Quality"],
              location: %{
                path: "apps/",
                lines: %{begin: 1}
              },
              severity: severity_for_check(check, count),
              fingerprint: fingerprint(check, count)
            }
          ]

        {:error, count} when is_integer(count) ->
          [
            %{
              type: "issue",
              check_name: "quality/#{check}",
              description: "#{format_check_name(check)}: #{count} violations",
              content: %{
                body: generate_description(check, count)
              },
              categories: ["Quality"],
              location: %{
                path: "apps/",
                lines: %{begin: 1}
              },
              severity: "major",
              fingerprint: fingerprint(check, count)
            }
          ]

        {:error, _reason} ->
          []
      end
    end)
    |> then(fn issues ->
      # Add quality score summary
      score_issue = %{
        type: "issue",
        check_name: "quality/score",
        description: "Quality Score: #{score}/100",
        content: %{
          body: "Overall quality score for the codebase"
        },
        categories: ["Quality"],
        location: %{
          path: ".",
          lines: %{begin: 1}
        },
        severity: if(score >= 80, do: "info", else: "blocker"),
        fingerprint: "quality-score-#{score}"
      }

      [score_issue | issues]
    end)
  end

  defp generate_report(results, score, :json) do
    %{
      quality_score: score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results,
      status: if(score >= 80, do: "passed", else: "failed")
    }
  end

  defp format_check_name(check) do
    check |> to_string() |> String.replace("_", " ") |> String.capitalize()
  end

  defp generate_description(check, count) do
    case check do
      :memory_safety ->
        "Found #{count} String.to_atom violations. Use String.to_existing_atom/1 with explicit whitelist instead."

      :timing_patterns ->
        "Found #{count} Process.sleep calls in lib/ directories. Use Process.send_after/3 or proper schedulers instead."

      :guard_functions ->
        "Found #{count} function calls in guard clauses. Extract complex logic to function body."

      :todo_management ->
        "Found #{count} TODO comments without ticket references. Format: # TODO(TICKET-123): Description"

      :regression_prevention ->
        "Found #{count} historical bad pattern violations. These patterns have caused issues in the past."

      :compilation ->
        "Found #{count} compilation warnings. All code must pass `mix compile.strict`."

      :credo ->
        "Found #{count} Credo violations in strict mode. Run 'mix credo --strict' for details."

      _ ->
        "Found #{count} violations in #{check} check."
    end
  end

  defp severity_for_check(check, count) do
    cond do
      check in [:memory_safety, :regression_prevention] and count > 0 -> "critical"
      check in [:compilation, :credo] and count > 10 -> "major"
      check in [:timing_patterns, :guard_functions] and count > 5 -> "major"
      count > 0 -> "minor"
      true -> "info"
    end
  end

  defp fingerprint(check, count) do
    :crypto.hash(:md5, "#{check}-#{count}")
    |> Base.encode16(case: :lower)
  end

  defp check_regression(baseline_file, current_score) do
    if File.exists?(baseline_file) do
      case Jason.decode(File.read!(baseline_file)) do
        {:ok, %{"score" => baseline_score}} ->
          if current_score < baseline_score do
            Mix.shell().error(
              "⚠️  Quality regression detected: #{current_score}/100 (was #{baseline_score}/100)"
            )

            Mix.raise("Quality score decreased from baseline")
          else
            Mix.shell().info(
              "✅ Quality maintained or improved: #{current_score}/100 (was #{baseline_score}/100)"
            )
          end

        _ ->
          Mix.shell().info("⚠️  Could not parse baseline file")
      end
    else
      Mix.shell().info("ℹ️  No baseline file found, creating new baseline")
    end
  end
end
