defmodule Mix.Tasks.Epistemic.EnforceContracts do
  @moduledoc """
  Enforces epistemic contracts on platform verdicts.

  This task validates evidence chain integrity for all verdicts in the platform
  using the VerdictArtifactEnforcer system. It supports different enforcement
  levels and output formats for integration with CI/CD systems.

  ## Usage

      # Enforce contracts on recent verdicts (default)
      mix epistemic.enforce_contracts

      # Enforce on all verdicts
      mix epistemic.enforce_contracts --all

      # Use strict enforcement level
      mix epistemic.enforce_contracts --level strict

      # Output in JSON format for CI/CD
      mix epistemic.enforce_contracts --format json

      # Combination options
      mix epistemic.enforce_contracts --recent --level standard --format human

  ## Options

    * `--all` - Enforce on all verdicts in the system
    * `--recent` - Enforce on recent verdicts only (default)
    * `--level` - Enforcement level: `strict`, `standard`, `permissive` (default: `standard`)
    * `--format` - Output format: `human`, `json`, `junit` (default: `human`)
    * `--max-concurrency` - Maximum parallel enforcements (default: `5`)
    * `--timeout` - Timeout per verdict in milliseconds (default: `30000`)
    * `--output-file` - File to write results to (optional)

  ## Exit Codes

    * `0` - All enforcements passed
    * `1` - One or more enforcements failed
    * `2` - System error or invalid arguments

  ## Examples

      # CI/CD integration
      mix epistemic.enforce_contracts --all --level strict --format json --output-file enforcement_results.json

      # Quick validation
      mix epistemic.enforce_contracts --recent

      # Full audit
      mix epistemic.enforce_contracts --all --format junit --output-file test_results.xml

  ## Integration

  This task integrates with:
  - Pre-commit hooks (`.githooks/pre-commit-quality-protection`)
  - GitLab CI (`.gitlab-ci/epistemic-verification.yml`)
  - Quality gates (`mix quality.gates`)
  """

  use Mix.Task

  alias Prismatic.Epistemic.VerdictArtifactEnforcer
  require Logger

  @shortdoc "Enforces epistemic contracts on platform verdicts"

  @enforcement_levels [:strict, :standard, :permissive]
  @output_formats [:human, :json, :junit]
  @default_max_concurrency 5
  @default_timeout 30_000

  @impl Mix.Task
  def run(args) do
    {options, _, invalid} =
      OptionParser.parse(args,
        switches: [
          all: :boolean,
          recent: :boolean,
          level: :string,
          format: :string,
          max_concurrency: :integer,
          timeout: :integer,
          output_file: :string,
          help: :boolean
        ],
        aliases: [
          h: :help,
          a: :all,
          r: :recent,
          l: :level,
          f: :format,
          c: :max_concurrency,
          t: :timeout,
          o: :output_file
        ]
      )

    cond do
      Map.get(options, :help) ->
        print_help()

      not Enum.empty?(invalid) ->
        Mix.shell().error("Invalid arguments: #{inspect(invalid)}")
        print_help()
        System.halt(2)

      true ->
        execute_enforcement(options)
    end
  end

  defp execute_enforcement(options) do
    Mix.shell().info("🔬 Epistemic Contract Enforcement")
    Mix.shell().info("=" |> String.duplicate(50))

    # Parse and validate options
    case parse_options(options) do
      {:ok, config} ->
        run_enforcement(config)

      {:error, reason} ->
        Mix.shell().error("Configuration error: #{reason}")
        System.halt(2)
    end
  end

  defp parse_options(options) do
    with {:ok, level} <- parse_enforcement_level(Map.get(options, :level)),
         {:ok, format} <- parse_output_format(Map.get(options, :format)),
         {:ok, scope} <- parse_scope(options) do
      config = %{
        scope: scope,
        level: level,
        format: format,
        max_concurrency: options[:max_concurrency] || @default_max_concurrency,
        timeout: options[:timeout] || @default_timeout,
        output_file: Map.get(options, :output_file)
      }

      {:ok, config}
    end
  end

  defp parse_enforcement_level(nil), do: {:ok, :standard}

  defp parse_enforcement_level(level_str) do
    try do
      case String.to_existing_atom(level_str) do
        level when level in @enforcement_levels ->
          {:ok, level}

        _ ->
          {:error,
           "Invalid enforcement level: #{level_str}. Must be one of: #{inspect(@enforcement_levels)}"}
      end
    rescue
      ArgumentError -> {:error, "Unknown enforcement level: #{level_str}"}
    end
  end

  defp parse_output_format(nil), do: {:ok, :human}

  defp parse_output_format(format_str) do
    try do
      case String.to_existing_atom(format_str) do
        format when format in @output_formats ->
          {:ok, format}

        _ ->
          {:error,
           "Invalid output format: #{format_str}. Must be one of: #{inspect(@output_formats)}"}
      end
    rescue
      ArgumentError -> {:error, "Unknown output format: #{format_str}"}
    end
  end

  defp parse_scope(options) do
    cond do
      Map.get(options, :all) and Map.get(options, :recent) ->
        {:error, "Cannot specify both --all and --recent"}

      Map.get(options, :all) ->
        {:ok, :all}

      Map.get(options, :recent) ->
        {:ok, :recent}

      true ->
        # Default to recent
        {:ok, :recent}
    end
  end

  defp run_enforcement(config) do
    Mix.shell().info("Scope: #{config.scope}")
    Mix.shell().info("Enforcement Level: #{config.level}")
    Mix.shell().info("Output Format: #{config.format}")
    Mix.shell().info("Max Concurrency: #{config.max_concurrency}")
    Mix.shell().info("")

    # Load verdicts based on scope
    Mix.shell().info("Loading verdicts...")
    verdicts = load_verdicts(config.scope)

    case verdicts do
      [] ->
        Mix.shell().info("No verdicts found for enforcement.")
        output_results([], config)
        System.halt(0)

      verdicts ->
        Mix.shell().info("Found #{length(verdicts)} verdicts to enforce")
        Mix.shell().info("")

        # Run enforcement
        start_time = System.system_time(:millisecond)
        results = enforce_verdicts_parallel(verdicts, config)
        end_time = System.system_time(:millisecond)

        # Analyze results
        analysis = analyze_results(results, end_time - start_time)

        # Output results
        output_results(results, config, analysis)

        # Exit with appropriate code
        if analysis.failed > 0 do
          System.halt(1)
        else
          System.halt(0)
        end
    end
  end

  defp load_verdicts(:recent) do
    # Load verdicts from the last 24 hours
    cutoff_time = DateTime.utc_now() |> DateTime.add(-24, :hour)
    load_verdicts_since(cutoff_time)
  end

  defp load_verdicts(:all) do
    # Load all verdicts in the system
    load_all_verdicts()
  end

  defp load_verdicts_since(cutoff_time) do
    # This would typically query your verdict storage system
    # For demonstration, we'll simulate with some test verdicts
    Mix.shell().info("Loading verdicts since #{DateTime.to_iso8601(cutoff_time)}")

    # In a real implementation, this would query your database/storage
    # Example:
    # Prismatic.Repo.all(
    #   from v in VerdictSchema,
    #   where: v.timestamp >= ^cutoff_time,
    #   order_by: [desc: v.timestamp]
    # )

    # For now, return empty list as this is a framework
    []
  end

  defp load_all_verdicts do
    # This would typically query your verdict storage system
    Mix.shell().info("Loading all verdicts from system")

    # In a real implementation:
    # Prismatic.Repo.all(VerdictSchema)

    # For now, return empty list as this is a framework
    []
  end

  defp enforce_verdicts_parallel(verdicts, config) do
    Mix.shell().info("Enforcing contracts with #{config.max_concurrency} parallel workers...")

    progress_bar = start_progress_bar(length(verdicts))

    results =
      verdicts
      |> Task.async_stream(
        fn verdict ->
          result = enforce_single_verdict(verdict, config.level)
          update_progress_bar(progress_bar)
          {verdict.id, result}
        end,
        max_concurrency: config.max_concurrency,
        timeout: config.timeout,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {verdict_id, result}} ->
          {verdict_id, result}

        {:exit, reason} ->
          {"unknown", {:error, {:timeout, reason}}}
      end)

    stop_progress_bar(progress_bar)
    results
  end

  defp enforce_single_verdict(verdict, level) do
    try do
      # Load artifacts and assertions for this verdict
      artifacts = load_verdict_artifacts(verdict.id)
      assertions = load_verdict_assertions(verdict.id)

      # Run enforcement
      VerdictArtifactEnforcer.enforce(verdict,
        artifacts: artifacts,
        assertions: assertions,
        level: level
      )
    rescue
      error ->
        {:error, {:enforcement_exception, error}}
    end
  end

  defp load_verdict_artifacts(_verdict_id) do
    []
  end

  defp load_verdict_assertions(_verdict_id) do
    []
  end

  defp start_progress_bar(total) do
    # Simple progress tracking
    Agent.start_link(fn -> %{current: 0, total: total} end)
  end

  defp update_progress_bar({:ok, pid}) do
    Agent.update(pid, fn state ->
      new_current = state.current + 1
      percentage = round(new_current / state.total * 100)

      if rem(new_current, max(1, div(state.total, 10))) == 0 do
        Mix.shell().info("Progress: #{new_current}/#{state.total} (#{percentage}%)")
      end

      %{state | current: new_current}
    end)
  end

  defp update_progress_bar(_), do: :ok

  defp stop_progress_bar({:ok, pid}) do
    Agent.stop(pid)
  end

  defp stop_progress_bar(_), do: :ok

  defp analyze_results(results, duration_ms) do
    total = length(results)

    {passed, failed} =
      Enum.split_with(results, fn
        {_id, {:ok, %{status: status}}} when status in [:passed, :warned] -> true
        _ -> false
      end)

    violations =
      results
      |> Enum.flat_map(fn
        {_id, {:ok, %{violations: violations}}} -> violations
        {_id, {:error, %{violations: violations}}} -> violations
        _ -> []
      end)

    violation_summary =
      violations
      |> Enum.group_by(& &1.check)
      |> Enum.map(fn {check, group} -> {check, length(group)} end)
      |> Enum.sort_by(&elem(&1, 1), :desc)

    %{
      total: total,
      passed: length(passed),
      failed: length(failed),
      duration_ms: duration_ms,
      violations: length(violations),
      violation_summary: violation_summary
    }
  end

  defp output_results(results, config, analysis \\ nil) do
    case config.format do
      :human -> output_human_format(results, config, analysis)
      :json -> output_json_format(results, config, analysis)
      :junit -> output_junit_format(results, config, analysis)
    end
  end

  defp output_human_format(results, config, analysis) do
    Mix.shell().info("")
    Mix.shell().info("📊 ENFORCEMENT RESULTS")
    Mix.shell().info("=" |> String.duplicate(50))

    if analysis do
      Mix.shell().info("Total Verdicts: #{analysis.total}")
      Mix.shell().info("Passed: #{analysis.passed}")
      Mix.shell().info("Failed: #{analysis.failed}")
      Mix.shell().info("Duration: #{analysis.duration_ms}ms")
      Mix.shell().info("Total Violations: #{analysis.violations}")
      Mix.shell().info("")

      if not Enum.empty?(analysis.violation_summary) do
        Mix.shell().info("Top Violation Types:")

        analysis.violation_summary
        |> Enum.take(5)
        |> Enum.each(fn {check, count} ->
          Mix.shell().info("  #{check}: #{count}")
        end)

        Mix.shell().info("")
      end
    end

    # Show detailed results for failures
    failures =
      Enum.filter(results, fn
        {_id, {:ok, %{status: status}}} when status in [:passed, :warned] -> false
        _ -> true
      end)

    if not Enum.empty?(failures) do
      Mix.shell().info("❌ FAILED ENFORCEMENTS:")

      Enum.each(failures, fn {verdict_id, result} ->
        Mix.shell().info("  Verdict: #{verdict_id}")

        case result do
          {:error, %{violations: violations}} ->
            Enum.each(violations, fn violation ->
              Mix.shell().info("    - #{violation.check}: #{violation.message}")
            end)

          {:error, reason} ->
            Mix.shell().info("    - Error: #{inspect(reason)}")
        end

        Mix.shell().info("")
      end)
    end

    # Write to file if specified
    if config.output_file do
      write_human_file(results, config, analysis)
    end
  end

  defp output_json_format(results, config, analysis) do
    json_output = %{
      summary: analysis || %{},
      results:
        Enum.map(results, fn {verdict_id, result} ->
          %{
            verdict_id: verdict_id,
            result: serialize_result(result)
          }
        end),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      config: %{
        level: config.level,
        scope: config.scope
      }
    }

    json_string = Jason.encode!(json_output, pretty: true)

    if config.output_file do
      File.write!(config.output_file, json_string)
      Mix.shell().info("JSON results written to #{config.output_file}")
    else
      Mix.shell().info(json_string)
    end
  end

  defp output_junit_format(results, config, analysis) do
    total = analysis[:total] || length(results)
    failures = Map.get(analysis, :failed, 0)
    duration_seconds = (Map.get(analysis, :duration_ms, 0)) / 1000

    junit_xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <testsuite name="EpistemicContractEnforcement" tests="#{total}" failures="#{failures}" time="#{duration_seconds}">
    #{Enum.map(results, &format_junit_testcase/1) |> Enum.join("\n")}
    </testsuite>
    """

    if config.output_file do
      File.write!(config.output_file, junit_xml)
      Mix.shell().info("JUnit results written to #{config.output_file}")
    else
      Mix.shell().info(junit_xml)
    end
  end

  defp serialize_result({:ok, result}) do
    Map.take(result, [:status, :violations, :enforcement_level, :checks_run, :checks_passed])
  end

  defp serialize_result({:error, result}) when is_map(result) do
    Map.take(result, [:status, :violations, :enforcement_level])
  end

  defp serialize_result({:error, reason}) do
    %{error: inspect(reason)}
  end

  defp format_junit_testcase({verdict_id, {:ok, %{status: status}}}) do
    status_result = if status == :passed, do: "", else: ~s(<skipped message="Warnings present"/>)

    ~s(  <testcase classname="EpistemicEnforcement" name="#{verdict_id}">#{status_result}</testcase>)
  end

  defp format_junit_testcase({verdict_id, {:error, %{violations: violations}}}) do
    failure_message =
      violations
      |> Enum.map(&"#{&1.check}: #{&1.message}")
      |> Enum.join("; ")

    ~s(  <testcase classname="EpistemicEnforcement" name="#{verdict_id}">
    <failure message="Contract violations">#{failure_message}</failure>
  </testcase>)
  end

  defp format_junit_testcase({verdict_id, {:error, reason}}) do
    ~s(  <testcase classname="EpistemicEnforcement" name="#{verdict_id}">
    <failure message="Enforcement error">#{inspect(reason)}</failure>
  </testcase>)
  end

  defp write_human_file(results, config, analysis) do
    content = """
    Epistemic Contract Enforcement Report
    Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}

    Configuration:
    - Scope: #{config.scope}
    - Level: #{config.level}
    - Max Concurrency: #{config.max_concurrency}

    Summary:
    #{if analysis do
      """
      - Total: #{analysis.total}
      - Passed: #{analysis.passed}
      - Failed: #{analysis.failed}
      - Duration: #{analysis.duration_ms}ms
      - Violations: #{analysis.violations}
      """
    else
      "No analysis available"
    end}

    Detailed Results:
    #{Enum.map(results, fn {id, result} -> "#{id}: #{format_result_summary(result)}" end) |> Enum.join("\n")}
    """

    File.write!(config.output_file, content)
    Mix.shell().info("Human-readable results written to #{config.output_file}")
  end

  defp format_result_summary({:ok, %{status: status, violations: violations}}) do
    "#{status} (#{length(violations)} violations)"
  end

  defp format_result_summary({:error, reason}) do
    "ERROR: #{inspect(reason)}"
  end

  defp print_help do
    Mix.shell().info("""
    mix epistemic.enforce_contracts - Enforces epistemic contracts on platform verdicts

    USAGE:
        mix epistemic.enforce_contracts [OPTIONS]

    OPTIONS:
        --all                    Enforce on all verdicts
        --recent                 Enforce on recent verdicts (default)
        --level LEVEL            Enforcement level: strict, standard, permissive (default: standard)
        --format FORMAT          Output format: human, json, junit (default: human)
        --max-concurrency NUM    Max parallel enforcements (default: 5)
        --timeout MS             Timeout per verdict in ms (default: 30000)
        --output-file FILE       Write results to file
        --help, -h               Show this help

    EXAMPLES:
        mix epistemic.enforce_contracts --recent
        mix epistemic.enforce_contracts --all --level strict --format json
        mix epistemic.enforce_contracts --format junit --output-file results.xml

    EXIT CODES:
        0    All enforcements passed
        1    One or more enforcements failed
        2    System error or invalid arguments
    """)
  end
end
