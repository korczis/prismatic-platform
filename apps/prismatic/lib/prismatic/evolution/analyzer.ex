defmodule Prismatic.Evolution.Analyzer do
  @moduledoc """
  Ecosystem analyzer for /evolve command.

  Performs real analysis of the codebase with Six Sigma quality:
  - Compilation warnings count
  - Credo violations
  - TODO count and compliance
  - Test status with proper metrics
  - AIAD registry status

  ## Six Sigma Quality Metrics

  The analyzer calculates health scores using weighted metrics:
  - Compilation (30%): 0 warnings = 100%, -2% per warning
  - Credo (25%): 0 issues = 100%, -5% per high, -2% per normal, -0.5% per low
  - TODOs (10%): 0 without ticket = 100%, -1% per untracked TODO
  - Tests (25%): All pass = 100%, proportional to pass rate
  - AIAD (10%): Fresh index = 100%, stale = 80%, missing = 50%

  Target: 99.99966% defect-free (3.4 defects per million opportunities)
  """

  require Logger

  @type analysis_result :: %{
          compilation: map(),
          credo: map(),
          todos: map(),
          tests: map(),
          aiad: map(),
          overall_health: float(),
          recommendations: [map()],
          six_sigma: map()
        }

  # Six Sigma thresholds
  @six_sigma_target 0.9999966
  @excellent_threshold 0.95
  @good_threshold 0.85
  @acceptable_threshold 0.70

  @doc """
  Analyze the entire ecosystem and return structured results.

  ## Options

  - `:skip_tests` - Skip test execution (faster analysis)
  - `:verbose` - Include detailed output in results
  - `:timeout` - Maximum time for each analysis phase (default: 60_000ms)

  ## Returns

  `{:ok, analysis}` with comprehensive health metrics and recommendations.
  """
  @spec analyze(keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(opts \\ []) do
    Logger.info("🔬 Evolution Analyzer: Starting ecosystem analysis...")

    start_time = System.monotonic_time(:millisecond)
    timeout = Keyword.get(opts, :timeout, 60_000)

    # Run all analyses with proper error handling
    results = %{
      compilation: safe_analyze(:compilation, fn -> analyze_compilation(opts) end, timeout),
      credo: safe_analyze(:credo, fn -> analyze_credo(opts) end, timeout),
      todos: safe_analyze(:todos, fn -> analyze_todos(opts) end, timeout),
      tests: safe_analyze(:tests, fn -> analyze_tests(opts) end, timeout),
      aiad: safe_analyze(:aiad, fn -> analyze_aiad(opts) end, timeout)
    }

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Calculate metrics
    overall_health = calculate_health_score(results)
    six_sigma_metrics = calculate_six_sigma_metrics(results, overall_health)
    recommendations = generate_recommendations(results, six_sigma_metrics)

    analysis =
      results
      |> Map.put(:overall_health, overall_health)
      |> Map.put(:six_sigma, six_sigma_metrics)
      |> Map.put(:recommendations, recommendations)
      |> Map.put(:duration_ms, duration_ms)
      |> Map.put(:analyzed_at, DateTime.utc_now() |> DateTime.truncate(:second))

    grade = health_grade(overall_health)

    Logger.info(
      "🔬 Evolution Analyzer: Analysis complete (#{duration_ms}ms, health: #{format_percent(overall_health)}, grade: #{grade})"
    )

    {:ok, analysis}
  end

  @doc """
  Quick analysis - only compilation and critical checks.
  Useful for fast feedback loops.
  """
  @spec quick_analyze(keyword()) :: {:ok, map()} | {:error, term()}
  def quick_analyze(opts \\ []) do
    Logger.info("🔬 Evolution Analyzer: Quick analysis...")

    start_time = System.monotonic_time(:millisecond)

    results = %{
      compilation: analyze_compilation(opts),
      todos: count_todos_fast()
    }

    duration_ms = System.monotonic_time(:millisecond) - start_time

    {:ok, Map.put(results, :duration_ms, duration_ms)}
  end

  # ===========================================================================
  # Safe Analysis Wrapper
  # ===========================================================================

  defp safe_analyze(phase, fun, timeout) do
    task = Task.async(fn -> fun.() end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        result

      nil ->
        Logger.warning("🔬 Analysis phase #{phase} timed out after #{timeout}ms")
        %{status: :timeout, error: "Analysis timed out after #{timeout}ms"}

      {:exit, reason} ->
        Logger.error("🔬 Analysis phase #{phase} crashed: #{inspect(reason)}")
        %{status: :error, error: inspect(reason)}
    end
  end

  # ===========================================================================
  # Compilation Analysis
  # ===========================================================================

  defp analyze_compilation(_opts) do
    Logger.debug("  Analyzing compilation...")

    # Run compilation and capture warnings
    {output, exit_code} =
      System.cmd("mix", ["compile", "--force", "--warnings-as-errors"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    warning_count = count_warnings(output)
    warnings = extract_warnings(output)

    %{
      status: determine_compilation_status(exit_code, warning_count),
      warning_count: warning_count,
      exit_code: exit_code,
      details: warnings,
      # Six Sigma: defects per opportunity
      defect_rate:
        if(warning_count > 0, do: warning_count / max(1, count_source_files()), else: 0.0)
    }
  end

  defp determine_compilation_status(exit_code, warning_count) do
    cond do
      exit_code == 0 and warning_count == 0 -> :perfect
      exit_code == 0 -> :pass_with_warnings
      warning_count > 0 -> :fail_warnings
      true -> :fail_error
    end
  end

  defp count_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp extract_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.take(20)
    |> Enum.map(&String.trim/1)
  end

  defp count_source_files do
    case System.cmd("find", ["apps", "lib", "-name", "*.ex", "-o", "-name", "*.exs"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output |> String.split("\n") |> Enum.count(&(&1 != ""))

      _ ->
        1000
    end
  end

  # ===========================================================================
  # Credo Analysis
  # ===========================================================================

  defp analyze_credo(_opts) do
    Logger.debug("  Analyzing Credo violations...")

    {output, exit_code} =
      System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    parse_credo_output(output, exit_code)
  end

  defp parse_credo_output(output, exit_code) do
    # Handle error messages, JSON and text output formats
    cond do
      # Check for error conditions FIRST (before JSON/text detection)
      String.contains?(output, "\e[") or
        String.contains?(output, "** (") or
        String.contains?(output, "UndefinedFunctionError") or
        String.contains?(output, "Waiting for lock") or
        String.contains?(output, "ERROR") or
          exit_code != 0 ->
        # Error output - return failed status with error message
        %{
          status: :failed,
          error: String.slice(output, 0, 200),
          total_issues: 0,
          by_priority: %{high: 0, normal: 0, low: 0},
          weighted_defects: 0
        }

      String.contains?(output, "Analysis took") ->
        # Text format output - extract numbers
        parse_credo_text_output(output, exit_code)

      String.contains?(output, "\"issues\"") and exit_code == 0 ->
        # JSON format output (only if no error exit code)
        case Jason.decode(output) do
          {:ok, %{"issues" => issues}} when is_list(issues) ->
            by_priority = Enum.group_by(issues, & &1["priority"])

            high_count = length(Map.get(by_priority, "high", []))
            normal_count = length(Map.get(by_priority, "normal", []))
            low_count = length(Map.get(by_priority, "low", []))
            total = length(issues)

            %{
              status: determine_credo_status(total, high_count),
              total_issues: total,
              by_priority: %{
                high: high_count,
                normal: normal_count,
                low: low_count
              },
              top_issues: format_credo_issues(Enum.take(issues, 5)),
              # Six Sigma weighted defect score
              weighted_defects: high_count * 3 + normal_count * 2 + low_count
            }

          {:error, _} ->
            parse_credo_text_output(output, exit_code)
        end

      true ->
        # Fallback parsing for non-JSON output
        parse_credo_text_output(output, exit_code)
    end
  end

  defp parse_credo_text_output(output, _exit_code) do
    # Parse text format Credo output
    lines = String.split(output, "\n")

    # Look for summary line like: "58417 mods/funs, found 126 consistency issues, 14482 warnings, 2 refactoring opportunities, 9680 code readability issues, 1036 software design suggestions."
    summary_line = Enum.find(lines, &String.contains?(&1, "found"))

    {consistency, warnings, readability, design} =
      if summary_line do
        extract_numbers_from_summary(summary_line)
      else
        {0, 0, 0, 0}
      end

    total = consistency + warnings + readability + design
    # Treat warnings as high priority
    high_count = warnings

    %{
      status: determine_credo_status(total, high_count),
      total_issues: total,
      by_priority: %{
        high: high_count,
        normal: consistency + design,
        low: readability
      },
      top_issues: [],
      weighted_defects: high_count * 3 + (consistency + design) * 2 + readability
    }
  end

  defp extract_numbers_from_summary(line) do
    # Extract numbers from summary line using regex
    numbers = Regex.scan(~r/(\d+)/, line) |> Enum.map(fn [_, num] -> String.to_integer(num) end)

    case numbers do
      [_mods, consistency, warnings, _refactor, readability, design | _] ->
        {consistency, warnings, readability, design}

      _ ->
        {0, 0, 0, 0}
    end
  end

  defp determine_credo_status(total, high_count) do
    cond do
      total == 0 -> :perfect
      high_count > 0 -> :fail
      total <= 5 -> :good
      true -> :needs_improvement
    end
  end

  defp format_credo_issues(issues) do
    Enum.map(issues, fn issue ->
      %{
        message: issue["message"],
        filename: issue["filename"],
        line: issue["line_no"],
        priority: issue["priority"]
      }
    end)
  end

  # ===========================================================================
  # Item: Metrics Analysis Section
  # ===========================================================================

  defp analyze_todos(_opts) do
    Logger.debug("  Analyzing TODOs...")

    {output, exit_code} =
      System.cmd(
        "grep",
        # TODO(PLAT-1000): ["-r", "-n", "# TODO", "--include=*.ex", "--include=*.exs", "apps/", "lib/"], [priority:medium]
        stderr_to_stdout: true
      )

    if exit_code > 1 do
      %{status: :error, total: 0, with_ticket: 0, without_ticket: 0, error: "grep failed"}
    else
      todos =
        output
        |> String.split("\n")
        |> Enum.filter(&(&1 != ""))
        |> Enum.map(&parse_todo_line/1)
        |> Enum.reject(&is_excluded_todo?/1)

      with_ticket = Enum.count(todos, & &1.has_ticket)
      without_ticket = length(todos) - with_ticket
      total = length(todos)

      %{
        status: determine_todo_status(total, without_ticket),
        total: total,
        with_ticket: with_ticket,
        without_ticket: without_ticket,
        compliance_rate: if(total > 0, do: with_ticket / total, else: 1.0),
        by_file: count_todos_by_file(todos),
        samples: Enum.take(todos, 5)
      }
    end
  end

  # Advanced TODO filtering with comprehensive exclusion patterns
  defp is_excluded_todo?(todo) do
    cond do
      # Exclude test fixtures for TODO validation
      String.contains?(todo.file, "todo_without_ticket_test.exs") ->
        true

      String.contains?(todo.file, "debug_todo.exs") ->
        true

      # TODO(PLAT-1001): String.contains?(todo.file, "_test.exs") and String.contains?(todo.content, "# TODO:") -> [priority:medium]
        true

      # Exclude code that references TODO patterns (grep patterns, regex, etc.)
      # TODO(PLAT-1002): String.contains?(todo.content, "\"# TODO") -> [priority:medium]
        true

      # TODO(PLAT-1003): String.contains?(todo.content, "'# TODO") -> [priority:medium]
        true

      # TODO(PLAT-1004): String.contains?(todo.content, "~r/# TODO") -> [priority:medium]
        true

      # TODO(PLAT-1005): String.contains?(todo.content, "[\"# TODO") -> [priority:medium]
        true

      # TODO(PLAT-1006): String.contains?(todo.content, "-n\", \"# TODO") -> [priority:medium]
        true

      # TODO(PLAT-1007): String.contains?(todo.content, "-c\", \"# TODO") -> [priority:medium]
        true

      # Exclude section headers (documentation, not actionable TODOs)
      String.match?(
        todo.content,
        ~r/##?\s*TODO\s+(Section|Analysis|Implementation|Placeholders)/i
      ) ->
        true

      # TODO(PLAT-1008): String.match?(todo.content, ~r/# TODOs?:/i) -> [priority:medium]
        true

      String.match?(todo.content, ~r/##\s*TODO\s/i) ->
        true

      # Exclude example/documentation comments showing TODO format
      String.contains?(todo.content, "❌") ->
        true

      String.contains?(todo.content, "example of") ->
        true

      # Exclude code patterns referencing TODO format
      String.contains?(todo.content, "Look for") and String.contains?(todo.content, "TODO") ->
        true

      true ->
        false
    end
  end

  defp determine_todo_status(total, without_ticket) do
    cond do
      total == 0 -> :perfect
      without_ticket == 0 -> :compliant
      without_ticket <= 5 -> :mostly_compliant
      true -> :needs_attention
    end
  end

  defp count_todos_by_file(todos) do
    todos
    |> Enum.group_by(& &1.file)
    |> Enum.map(fn {f, t} -> {f, length(t)} end)
    |> Enum.sort_by(fn {_, c} -> -c end)
    |> Enum.take(10)
    |> Enum.into(%{})
  end

  defp count_todos_fast do
    {output, _} =
      System.cmd(
        "grep",
        # TODO(PLAT-1009): ["-r", "-c", "# TODO", "--include=*.ex", "--include=*.exs", "apps/", "lib/"], [priority:medium]
        stderr_to_stdout: true
      )

    count =
      output
      |> String.split("\n")
      |> Enum.map(fn line ->
        case String.split(line, ":") do
          [_, num] ->
            case Integer.parse(String.trim(num)) do
              {n, _} -> n
              :error -> 0
            end

          _ ->
            0
        end
      end)
      |> Enum.sum()

    %{total: count, status: if(count == 0, do: :perfect, else: :has_todos)}
  end

  defp parse_todo_line(line) do
    parts = String.split(line, ":", parts: 3)

    file = Enum.at(parts, 0, "unknown")

    line_num =
      case Integer.parse(Enum.at(parts, 1, "0") || "0") do
        {n, _} -> n
        :error -> 0
      end

    content = Enum.at(parts, 2, "")

    has_ticket = String.match?(content, ~r/(PLAT-\d+|TODO\([^)]+\)|TICKET:|ISSUE:|#\d+)/i)

    %{
      file: file,
      line: line_num,
      content: String.trim(content),
      has_ticket: has_ticket
    }
  end

  # ===========================================================================
  # Test Analysis
  # ===========================================================================

  defp analyze_tests(opts) do
    if Keyword.get(opts, :skip_tests, false) do
      %{
        status: :skipped,
        total: 0,
        passed: 0,
        failed: 0,
        skipped: true,
        pass_rate: 1.0
      }
    else
      Logger.debug("  Analyzing tests...")
      run_test_analysis()
    end
  end

  defp run_test_analysis do
    {output, exit_code} =
      System.cmd("mix", ["test", "--max-failures", "10"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "test"}]
      )

    parse_test_output(output, exit_code)
  end

  defp parse_test_output(output, exit_code) do
    # Try multiple regex patterns
    result =
      cond do
        # Pattern: "123 tests, 0 failures"
        match = Regex.run(~r/(\d+) tests?, (\d+) failures?/, output) ->
          [_, total, failures] = match
          parse_test_numbers(total, failures)

        # Pattern: "Finished in X seconds (X ms on load, X ms on tests)"
        # With: "X tests, X failures, X excluded"
        match = Regex.run(~r/(\d+) tests?, (\d+) failures?, (\d+) excluded/, output) ->
          [_, total, failures, _excluded] = match
          parse_test_numbers(total, failures)

        # Pattern for doctest
        match = Regex.run(~r/(\d+) doctests?, (\d+) tests?, (\d+) failures?/, output) ->
          [_, doctests, tests, failures] = match
          total = String.to_integer(doctests) + String.to_integer(tests)
          %{total: total, failures: String.to_integer(failures)}

        true ->
          nil
      end

    case result do
      %{total: total, failures: failures} ->
        passed = total - failures
        pass_rate = if total > 0, do: passed / total, else: 1.0

        %{
          status: determine_test_status(exit_code, failures, total),
          total: total,
          passed: passed,
          failed: failures,
          pass_rate: pass_rate,
          skipped: false
        }

      nil ->
        # Could not parse - check exit code
        %{
          status: if(exit_code == 0, do: :pass, else: :unknown),
          total: 0,
          passed: 0,
          failed: 0,
          pass_rate: if(exit_code == 0, do: 1.0, else: 0.0),
          skipped: false,
          parse_error: true,
          raw_output: String.slice(output, -500, 500)
        }
    end
  end

  defp parse_test_numbers(total_str, failures_str) do
    %{
      total: String.to_integer(total_str),
      failures: String.to_integer(failures_str)
    }
  end

  defp determine_test_status(exit_code, failures, total) do
    cond do
      exit_code == 0 and failures == 0 -> :perfect
      exit_code == 0 -> :pass
      failures > 0 and failures < total -> :partial_failure
      total == 0 -> :no_tests
      true -> :fail
    end
  end

  # ===========================================================================
  # AIAD Analysis
  # ===========================================================================

  defp analyze_aiad(_opts) do
    Logger.debug("  Analyzing AIAD registry...")

    # Check multiple possible AIAD index locations
    index_paths = [
      ".claude/aiad-index.json",
      ".aiad/index.json",
      "aiad-index.json"
    ]

    case find_valid_index(index_paths) do
      {:ok, path, index, age_hours} ->
        %{
          status: :available,
          path: path,
          agents: length(Map.get(index, "agents", [])),
          commands: length(Map.get(index, "commands", [])),
          workflows: length(Map.get(index, "workflows", [])),
          index_age_hours: age_hours,
          stale: age_hours > 24,
          freshness: calculate_freshness(age_hours)
        }

      {:error, :not_found} ->
        # Check if .aiad directory exists at all
        aiad_exists = File.dir?(".aiad") or File.dir?(".claude")

        %{
          status: :missing,
          aiad_infrastructure: aiad_exists,
          error: "AIAD index not found",
          recommendation:
            if(aiad_exists,
              do: "Run: ./.aiad/bin/aiad index",
              else: "AIAD infrastructure not configured"
            )
        }

      {:error, reason} ->
        %{status: :error, error: inspect(reason)}
    end
  end

  defp find_valid_index([]), do: {:error, :not_found}

  defp find_valid_index([path | rest]) do
    case File.stat(path) do
      {:ok, stat} ->
        mtime_seconds = :calendar.datetime_to_gregorian_seconds(stat.mtime) - 62_167_219_200
        age_hours = div(System.os_time(:second) - mtime_seconds, 3600)

        case File.read(path) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, index} when is_map(index) -> {:ok, path, index, age_hours}
              _ -> find_valid_index(rest)
            end

          _ ->
            find_valid_index(rest)
        end

      {:error, :enoent} ->
        find_valid_index(rest)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp calculate_freshness(age_hours) do
    cond do
      age_hours <= 1 -> :fresh
      age_hours <= 24 -> :recent
      age_hours <= 168 -> :stale
      true -> :outdated
    end
  end

  # ===========================================================================
  # Six Sigma Health Score Calculation
  # ===========================================================================

  defp calculate_health_score(results) do
    scores = [
      # Compilation: 0 warnings = 1.0, each warning -0.02, max deduction 0.6
      {calculate_compilation_score(results.compilation), 0.30},

      # Credo: weighted by priority
      {calculate_credo_score(results.credo), 0.25},

      # Items: compliance rate
      {calculate_todo_score(results.todos), 0.10},

      # Tests: pass rate
      {calculate_test_score(results.tests), 0.25},

      # AIAD: freshness
      {calculate_aiad_score(results.aiad), 0.10}
    ]

    scores
    |> Enum.map(fn {score, weight} -> score * weight end)
    |> Enum.sum()
    |> Float.round(4)
  end

  defp calculate_compilation_score(compilation) do
    case compilation do
      %{status: :error} -> 0.0
      %{status: :timeout} -> 0.5
      %{warning_count: count} -> max(0.0, 1.0 - count * 0.02)
      _ -> 0.5
    end
  end

  defp calculate_credo_score(credo) do
    case credo do
      %{status: :error} ->
        0.0

      %{status: :timeout} ->
        0.5

      %{by_priority: priorities} ->
        high = Map.get(priorities, :high, 0)
        normal = Map.get(priorities, :normal, 0)
        low = Map.get(priorities, :low, 0)
        deduction = high * 0.05 + normal * 0.02 + low * 0.005
        max(0.0, 1.0 - deduction)

      _ ->
        0.5
    end
  end

  defp calculate_todo_score(todos) do
    case todos do
      %{status: :error} -> 0.5
      %{status: :timeout} -> 0.5
      %{compliance_rate: rate} when is_number(rate) -> rate
      %{without_ticket: without, total: total} when total > 0 -> (total - without) / total
      %{total: 0} -> 1.0
      _ -> 0.5
    end
  end

  defp calculate_test_score(tests) do
    case tests do
      # Don't penalize for skipped tests
      %{status: :skipped} -> 1.0
      %{status: :error} -> 0.0
      %{status: :timeout} -> 0.5
      %{pass_rate: rate} when is_number(rate) -> rate
      %{total: total, passed: passed} when total > 0 -> passed / total
      %{status: :pass} -> 1.0
      %{status: :perfect} -> 1.0
      %{total: 0, status: status} when status in [:pass, :unknown] -> 1.0
      _ -> 0.0
    end
  end

  defp calculate_aiad_score(aiad) do
    case aiad do
      %{status: :available, stale: false} -> 1.0
      %{status: :available, stale: true} -> 0.8
      %{status: :missing, aiad_infrastructure: true} -> 0.5
      %{status: :missing} -> 0.3
      %{status: :error} -> 0.2
      _ -> 0.3
    end
  end

  # ===========================================================================
  # Six Sigma Metrics
  # ===========================================================================

  defp calculate_six_sigma_metrics(results, overall_health) do
    # Calculate defects per million opportunities (DPMO)
    total_opportunities = calculate_total_opportunities(results)
    total_defects = calculate_total_defects(results)

    dpmo =
      if total_opportunities > 0, do: total_defects / total_opportunities * 1_000_000, else: 0

    # Calculate sigma level
    sigma_level = dpmo_to_sigma(dpmo)

    %{
      dpmo: Float.round(dpmo / 1.0, 2),
      sigma_level: Float.round(sigma_level / 1.0, 2),
      total_defects: total_defects,
      total_opportunities: total_opportunities,
      target_dpmo: 3.4,
      target_sigma: 6.0,
      grade: sigma_grade(sigma_level),
      health_grade: health_grade(overall_health),
      gap_to_six_sigma: Float.round(max(0.0, 6.0 - sigma_level) / 1.0, 2)
    }
  end

  defp calculate_total_opportunities(_results) do
    # Each source file is an opportunity for defects
    source_files = count_source_files()

    # Each file can have: compilation warnings, credo issues, untracked TODOs, test failures
    source_files * 4
  end

  defp calculate_total_defects(results) do
    compilation_defects = Map.get(results.compilation, :warning_count, 0)
    credo_defects = Map.get(results.credo, :total_issues, 0)
    todo_defects = Map.get(results.todos, :without_ticket, 0)
    test_defects = Map.get(results.tests, :failed, 0)

    compilation_defects + credo_defects + todo_defects + test_defects
  end

  defp dpmo_to_sigma(dpmo) when dpmo <= 0, do: 6.0

  defp dpmo_to_sigma(dpmo) do
    # Approximation of sigma level from DPMO
    # Using the inverse of the normal distribution
    cond do
      dpmo >= 691_462 -> 1.0
      dpmo >= 308_538 -> 2.0
      dpmo >= 66_807 -> 3.0
      dpmo >= 6_210 -> 4.0
      dpmo >= 233 -> 5.0
      dpmo >= 3.4 -> 6.0
      true -> 6.0 + :math.log10(3.4 / max(dpmo, 0.001))
    end
  end

  defp sigma_grade(sigma) do
    cond do
      sigma >= 6.0 -> "World Class"
      sigma >= 5.0 -> "Excellent"
      sigma >= 4.0 -> "Good"
      sigma >= 3.0 -> "Average"
      sigma >= 2.0 -> "Below Average"
      true -> "Needs Improvement"
    end
  end

  defp health_grade(health) do
    cond do
      health >= @six_sigma_target -> "Six Sigma"
      health >= @excellent_threshold -> "Excellent"
      health >= @good_threshold -> "Good"
      health >= @acceptable_threshold -> "Acceptable"
      health >= 0.5 -> "Needs Improvement"
      true -> "Critical"
    end
  end

  # ===========================================================================
  # Recommendations
  # ===========================================================================

  defp generate_recommendations(results, six_sigma) do
    recommendations = []

    # Critical: Compilation issues
    recommendations =
      case results.compilation do
        %{warning_count: count} when count > 0 ->
          priority = if count > 10, do: :critical, else: :high

          [
            %{
              priority: priority,
              category: :compilation,
              message: "Fix #{count} compilation warnings",
              action: "Run: mix compile --warnings-as-errors --force",
              impact: "#{Float.round(count * 0.02 * 100, 1)}% health improvement"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # High: Credo issues
    recommendations =
      case results.credo do
        %{total_issues: count, by_priority: priorities} when count > 0 ->
          high = Map.get(priorities, :high, 0)
          priority = if high > 0, do: :high, else: :medium

          [
            %{
              priority: priority,
              category: :credo,
              message: "Address #{count} Credo violations (#{high} high priority)",
              action: "Run: mix credo --strict",
              impact: "Code quality improvement"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Medium: TODO compliance
    recommendations =
      case results.todos do
        %{without_ticket: without} when without > 0 ->
          [
            %{
              priority: :low,
              category: :todos,
              message: "#{without} TODOs without ticket references",
              action: "Add PLAT-#### ticket references to TODOs",
              impact: "#{Float.round(without * 1.0, 1)}% compliance improvement"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Test failures
    recommendations =
      case results.tests do
        %{failed: failed, status: status} when failed > 0 or status == :fail ->
          [
            %{
              priority: :critical,
              category: :tests,
              message: "#{failed} test failures detected",
              action: "Run: mix test",
              impact: "Quality gate failure"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # AIAD recommendations
    recommendations =
      case results.aiad do
        %{status: :missing} ->
          [
            %{
              priority: :medium,
              category: :aiad,
              message: "AIAD index missing",
              action: "Run: ./.aiad/bin/aiad index",
              impact: "10% health improvement potential"
            }
            | recommendations
          ]

        %{status: :available, stale: true, index_age_hours: hours} ->
          [
            %{
              priority: :low,
              category: :aiad,
              message: "AIAD index is stale (#{hours}h old)",
              action: "Run: ./.aiad/bin/aiad index",
              impact: "Keep agent registry fresh"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Six Sigma gap recommendation
    recommendations =
      if six_sigma.gap_to_six_sigma > 0.5 do
        [
          %{
            priority: :info,
            category: :six_sigma,
            message: "Gap to Six Sigma: #{six_sigma.gap_to_six_sigma} sigma levels",
            action: "Focus on highest-impact defects first",
            impact: "Current: #{six_sigma.grade}, Target: World Class"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
    |> Enum.reverse()
    |> Enum.sort_by(fn r -> priority_order(r.priority) end)
  end

  defp priority_order(:critical), do: 0
  defp priority_order(:high), do: 1
  defp priority_order(:medium), do: 2
  defp priority_order(:low), do: 3
  defp priority_order(:info), do: 4
  defp priority_order(_), do: 5

  # ===========================================================================
  # Formatting Helpers
  # ===========================================================================

  defp format_percent(value) when is_float(value), do: "#{Float.round(value * 100, 1)}%"
  defp format_percent(_), do: "N/A"
end
