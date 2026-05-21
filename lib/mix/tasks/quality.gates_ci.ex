defmodule Mix.Tasks.Quality.GatesCi do
  @shortdoc "CI/CD-optimized quality gates with JSON reporting"

  @moduledoc """
  CI/CD-optimized quality gates execution with JSON reporting.

  ## Usage

      # Run all quality gates with JSON output
      mix quality.gates_ci

      # Run with JSON file output
      mix quality.gates_ci --output quality-report.json

      # Run with GitLab CI format
      mix quality.gates_ci --format gitlab-ci

  ## Output Formats

  - **json** (default): JSON output for parsing
  - **gitlab-ci**: GitLab CI-specific JSON format with artifacts
  - **junit**: JUnit XML format for test reporting

  ## Exit Codes

  - 0: All quality gates passed
  - 1: One or more gates failed
  - 2: Critical violation (memory safety, typing)
  """

  use Mix.Task

  @requirements ["app.config"]

  # Memory Safety: Valid output format atoms (CASCADE FOUNDATION)
  @valid_formats ~w(json gitlab-ci junit)a

  @impl Mix.Task
  def run(args) do
    import PrismaticCore.SafeAtoms

    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          output: :string,
          format: :string,
          skip_tests: :boolean
        ]
      )

    output_file = opts[:output] || "quality-gates-report.json"
    # CASCADE: Use safe_config_atom with explicit whitelist
    format = safe_config_atom(opts[:format] || "json", @valid_formats, :json)

    # Run quality gates (reuse existing logic from Quality.Gates)
    start_time = System.monotonic_time(:millisecond)

    results = %{
      memory_safety: run_gate_ci("Memory Safety", &check_memory_safety/0),
      timing_patterns: run_gate_ci("Timing Patterns", &check_timing_patterns/0),
      todo_triage: run_gate_ci("TODO Triage", &check_todo_triage/0),
      compilation_dev: run_gate_ci("Compilation (dev)", fn -> check_compilation(:dev) end),
      compilation_test: run_gate_ci("Compilation (test)", fn -> check_compilation(:test) end),
      compilation_prod: run_gate_ci("Compilation (prod)", fn -> check_compilation(:prod) end),
      credo: run_gate_ci("Credo Strict", &check_credo/0),
      formatting: run_gate_ci("Code Formatting", &check_formatting/0),
      tests:
        if(opts[:skip_tests],
          do: %{status: :skipped, name: "Test Suite"},
          else: run_gate_ci("Test Suite", &check_tests/0)
        )
    }

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    quality_score = calculate_quality_score(results)

    # Generate report in requested format
    report = generate_report(results, quality_score, total_time, format)

    # Write to file
    File.write!(output_file, report)

    # Output summary to stdout for CI logs
    output_ci_summary(results, quality_score, total_time, output_file)

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # CI-Optimized Gate Execution
  # ===========================================================================

  defp run_gate_ci(name, check_fn) do
    start_time = System.monotonic_time(:millisecond)
    {status, data} = check_fn.()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    Map.merge(data, %{
      status: status,
      name: name,
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    })
  end

  # ===========================================================================
  # Quality Checks (Reuse from Quality.Gates)
  # ===========================================================================

  defp check_memory_safety do
    violations =
      find_violations(
        ~r/String\.to_atom\(/,
        "apps/*/lib/**/*.ex",
        ["config/", "test/", "priv/repo/migrations/"]
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: [], check_type: "regex", violation_count: 0}}
    else
      {:fail,
       %{
         violations: Enum.map(violations, &format_violation/1),
         check_type: "regex",
         violation_count: length(violations),
         message: "String.to_atom found in production code (memory leak vulnerability)"
       }}
    end
  end

  defp check_timing_patterns do
    violations =
      find_violations(
        ~r/Process\.sleep\(|:timer\.sleep\(/,
        "apps/*/lib/**/*.ex",
        []
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: [], check_type: "regex", violation_count: 0}}
    else
      {:fail,
       %{
         violations: Enum.map(violations, &format_violation/1),
         check_type: "regex",
         violation_count: length(violations),
         message: "Process.sleep found in lib/ (blocks processes)"
       }}
    end
  end

  defp check_todo_triage do
    # Find TODOs without ticket references
    violations =
      find_violations(
        ~r/#\s*TODO(?!\(PLAT-\d+\))/,
        "apps/*/lib/**/*.ex",
        []
      )

    # Count total TODOs
    total_todos =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.flat_map(fn file ->
        File.read!(file)
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, "# TODO"))
      end)
      |> Enum.count()

    todo_limit = 50

    cond do
      !Enum.empty?(violations) ->
        {:fail,
         %{
           violations: Enum.map(violations, &format_violation/1),
           violation_count: length(violations),
           total_todos: total_todos,
           message: "TODOs without ticket references"
         }}

      total_todos > todo_limit ->
        {:warning,
         %{
           violations: [],
           violation_count: 0,
           total_todos: total_todos,
           todo_limit: todo_limit,
           message: "TODO count exceeds limit (#{total_todos}/#{todo_limit})"
         }}

      true ->
        {:pass, %{violations: [], violation_count: 0, total_todos: total_todos}}
    end
  end

  defp check_compilation(env) do
    result =
      Mix.Shell.cmd("MIX_ENV=#{env} mix compile --warnings-as-errors --force 2>&1",
        stderr_to_stdout: true
      )

    case result do
      {output, 0} ->
        {:pass, %{environment: env, output: String.slice(output, 0, 500), warning_count: 0}}

      {output, _exit_code} ->
        warnings = parse_compilation_warnings(output)

        {:fail,
         %{
           environment: env,
           output: String.slice(output, 0, 1000),
           warnings: warnings,
           warning_count: length(warnings),
           message: "Compilation failed with warnings in #{env} environment"
         }}
    end
  end

  defp check_credo do
    result = Mix.Shell.cmd("mix credo --strict --format json 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{violation_count: 0}}

      {output, _exit_code} ->
        # Try to parse JSON output
        issues = parse_credo_json(output)

        {:fail,
         %{
           output: String.slice(output, 0, 1000),
           violation_count: length(issues),
           issues: issues,
           message: "Credo strict mode failed"
         }}
    end
  end

  defp check_formatting do
    result = Mix.Shell.cmd("mix format --check-formatted 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{unformatted_count: 0}}

      {output, _exit_code} ->
        unformatted_files = parse_unformatted_files(output)

        {:fail,
         %{
           output: String.slice(output, 0, 500),
           unformatted_files: unformatted_files,
           unformatted_count: length(unformatted_files),
           message: "Code formatting check failed"
         }}
    end
  end

  defp check_tests do
    result = Mix.Shell.cmd("mix test --color 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        test_stats = parse_test_output(output)
        {:pass, Map.merge(%{output: String.slice(output, 0, 500)}, test_stats)}

      {output, _exit_code} ->
        test_stats = parse_test_output(output)
        {:fail, Map.merge(%{output: String.slice(output, 0, 1000), message: "Test suite failed"}, test_stats)}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp find_violations(pattern, glob_pattern, exclude_patterns) do
    Path.wildcard(glob_pattern)
    |> Enum.reject(fn file ->
      Enum.any?(exclude_patterns, &String.contains?(file, &1))
    end)
    |> Enum.flat_map(fn file ->
      File.read!(file)
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        Regex.match?(pattern, line)
      end)
      |> Enum.map(fn {line, line_num} ->
        %{file: file, line: line_num, content: String.trim(line)}
      end)
    end)
  end

  defp format_violation(violation) do
    %{
      file: violation.file,
      line: violation.line,
      content: violation.content
    }
  end

  defp parse_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_credo_json(output) do
    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} -> issues
      _ -> []
    end
  rescue
    _ -> []
  end

  defp parse_unformatted_files(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_test_output(output) do
    # Extract test statistics from output
    tests_run = extract_stat(output, ~r/(\d+) tests?/)
    tests_failed = extract_stat(output, ~r/(\d+) failures?/)

    %{
      tests_run: tests_run || 0,
      tests_failed: tests_failed || 0,
      tests_passed: (tests_run || 0) - (tests_failed || 0)
    }
  end

  defp extract_stat(output, regex) do
    case Regex.run(regex, output) do
      [_full, number] -> String.to_integer(number)
      _ -> nil
    end
  end

  # ===========================================================================
  # Report Generation
  # ===========================================================================

  defp generate_report(results, quality_score, total_time, format) do
    case format do
      :json -> generate_json_report(results, quality_score, total_time)
      :"gitlab-ci" -> generate_gitlab_ci_report(results, quality_score, total_time)
      :junit -> generate_junit_report(results, quality_score, total_time)
      _ -> generate_json_report(results, quality_score, total_time)
    end
  end

  defp generate_json_report(results, quality_score, total_time) do
    report = %{
      quality_score: quality_score,
      total_time_ms: total_time,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      gates: results,
      summary: %{
        total_gates: map_size(results),
        passed: Enum.count(results, fn {_k, v} -> v.status == :pass end),
        failed: Enum.count(results, fn {_k, v} -> v.status == :fail end),
        warnings: Enum.count(results, fn {_k, v} -> v.status == :warning end),
        skipped: Enum.count(results, fn {_k, v} -> v.status == :skipped end)
      }
    }

    Jason.encode!(report, pretty: true)
  end

  defp generate_gitlab_ci_report(results, quality_score, total_time) do
    # GitLab CI Code Quality report format
    violations =
      results
      |> Enum.flat_map(fn {gate, result} ->
        case result do
          %{status: :fail, violations: violations} when is_list(violations) ->
            Enum.map(violations, fn v ->
              %{
                description: "#{result.name}: #{Map.get(result, :message, "Quality gate failed")}",
                severity: gate_severity(gate),
                location: %{
                  path: Map.get(v, :file, "unknown"),
                  lines: %{
                    begin: Map.get(v, :line, 1)
                  }
                },
                fingerprint: generate_fingerprint(gate, v)
              }
            end)

          %{status: :fail} ->
            [
              %{
                description: "#{result.name}: #{Map.get(result, :message, "Quality gate failed")}",
                severity: gate_severity(gate),
                location: %{
                  path: "project-wide",
                  lines: %{begin: 1}
                },
                fingerprint: generate_fingerprint(gate, %{})
              }
            ]

          _ ->
            []
        end
      end)

    Jason.encode!(violations, pretty: true)
  end

  defp generate_junit_report(results, _quality_score, total_time) do
    # JUnit XML format for test reporting
    test_cases =
      results
      |> Enum.map(fn {gate, result} ->
        case_attrs = [
          name: result.name,
          classname: "QualityGates.#{Atom.to_string(gate)}",
          time: Map.get(result, :duration_ms, 0) / 1000.0
        ]

        case result.status do
          :pass ->
            {"testcase", case_attrs, []}

          :fail ->
            failure_message = Map.get(result, :message, "Quality gate failed")

            {"testcase", case_attrs, [{"failure", [message: failure_message], [CDATA: format_failure_details(result)]}]}

          :warning ->
            {"testcase", case_attrs, [{"skipped", [message: Map.get(result, :message, "Warning")], []}]}

          :skipped ->
            {"testcase", case_attrs, [{"skipped", [], []}]}
        end
      end)

    testsuite_attrs = [
      name: "Prismatic Quality Gates",
      tests: map_size(results),
      failures: Enum.count(results, fn {_k, v} -> v.status == :fail end),
      skipped: Enum.count(results, fn {_k, v} -> v.status == :skipped or v.status == :warning end),
      time: total_time / 1000.0,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    ]

    xml_doc = {"testsuite", testsuite_attrs, test_cases}

    ~s(<?xml version="1.0" encoding="UTF-8"?>\n) <> XmlBuilder.generate(xml_doc)
  end

  defp gate_severity(:memory_safety), do: "critical"
  defp gate_severity(:timing_patterns), do: "major"
  defp gate_severity(:compilation_dev), do: "critical"
  defp gate_severity(:compilation_test), do: "critical"
  defp gate_severity(:compilation_prod), do: "critical"
  defp gate_severity(:credo), do: "major"
  defp gate_severity(:tests), do: "major"
  defp gate_severity(_), do: "minor"

  defp generate_fingerprint(gate, violation) do
    content = "#{gate}-#{Map.get(violation, :file, "global")}-#{Map.get(violation, :line, 0)}"
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  defp format_failure_details(result) do
    details = []

    details =
      if Map.get(result, :message), do: ["Message: #{Map.get(result, :message)}" | details], else: details

    details =
      if Map.get(result, :violation_count),
        do: ["Violations: #{Map.get(result, :violation_count)}" | details],
        else: details

    violations = Map.get(result, :violations)

    details =
      if violations && is_list(violations) do
        violation_list =
          violations
          |> Enum.take(5)
          |> Enum.map_join("\n", fn v -> "  #{Map.get(v, :file)}:#{Map.get(v, :line)}: #{Map.get(v, :content)}" end)

        ["Top Violations:\n#{violation_list}" | details]
      else
        details
      end

    Enum.join(details, "\n")
  end

  # ===========================================================================
  # CI Summary Output
  # ===========================================================================

  defp output_ci_summary(results, quality_score, total_time, output_file) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 QUALITY GATES CI REPORT")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Quality Score: #{quality_score}/100")
    Mix.shell().info("Total Time:    #{total_time}ms")
    Mix.shell().info("Report File:   #{output_file}")
    Mix.shell().info("")

    # Gate summary
    results
    |> Enum.each(fn {_gate, result} ->
      status_icon =
        case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :warning -> "⚠️"
          :skipped -> "⏭️"
        end

      Mix.shell().info("#{status_icon}  #{result.name}")
    end)

    Mix.shell().info("")

    failed_count = Enum.count(results, fn {_k, v} -> v.status == :fail end)

    if failed_count == 0 do
      Mix.shell().info("✅ ALL QUALITY GATES PASSED")
    else
      Mix.shell().info("❌ #{failed_count} QUALITY GATE(S) FAILED")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
  end

  # ===========================================================================
  # Quality Score & Exit Code
  # ===========================================================================

  defp calculate_quality_score(results) do
    deductions =
      Enum.reduce(results, 0, fn {gate, result}, acc ->
        case {gate, result.status} do
          # Critical violations
          {:memory_safety, :fail} -> acc + 20
          {:compilation_dev, :fail} -> acc + 20
          {:compilation_test, :fail} -> acc + 20
          {:compilation_prod, :fail} -> acc + 20
          # High violations
          {:timing_patterns, :fail} -> acc + 10
          {:credo, :fail} -> acc + 10
          # Medium violations
          {:todo_triage, :fail} -> acc + 5
          {:formatting, :fail} -> acc + 5
          # Low violations
          {:tests, :fail} -> acc + 3
          # Warnings
          {_, :warning} -> acc + 2
          _ -> acc
        end
      end)

    max(0, 100 - deductions)
  end

  defp calculate_exit_code(results) do
    critical_gates = [
      :memory_safety,
      :compilation_dev,
      :compilation_test,
      :compilation_prod
    ]

    critical_failures =
      Enum.any?(critical_gates, fn gate ->
        case Map.get(results, gate) do
          %{status: :fail} -> true
          _ -> false
        end
      end)

    cond do
      critical_failures -> 2
      Enum.any?(results, fn {_gate, result} -> result.status == :fail end) -> 1
      true -> 0
    end
  end
end
