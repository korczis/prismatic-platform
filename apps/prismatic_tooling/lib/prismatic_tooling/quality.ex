defmodule PrismaticTooling.Quality do
  @moduledoc """
  Platform-wide quality gate enforcement and assessment.

  This module provides a single source of truth for all quality-related checks
  across the Prismatic Platform. It consolidates quality gate logic from various
  Mix tasks into pure functions that can be called by:

  - Mix tasks (CLI interface)
  - CI/CD pipelines (automated quality gates)
  - AI agents (quality enforcement during development)
  - UI dashboards (real-time quality monitoring)

  ## Architecture

  The module follows a stateless design with pure functions. All logic is
  self-contained with no external dependencies on GenServer processes or
  application state. This ensures:

  - Predictable behavior in any environment
  - Easy testing and mocking
  - Fast execution (<100ms for most checks)
  - Minimal memory footprint

  ## Quality Gates

  ### Critical Gates (Block CI/CD)
  - **Memory Safety**: No `String.to_atom/1` in production code
  - **Compilation**: Zero warnings in dev/test/prod environments
  - **Tests**: All tests must pass

  ### High Priority Gates
  - **Code Quality**: Credo strict mode compliance
  - **Formatting**: Consistent code formatting
  - **Timing Patterns**: No `Process.sleep/1` in lib/ directories

  ### Medium Priority Gates
  - **TODO Management**: All TODOs must have ticket references
  - **Documentation**: Required documentation coverage

  ## Usage

      # Check all quality gates
      {:ok, results} = PrismaticTooling.Quality.check_all()

      # Check specific gate
      {:ok, result} = PrismaticTooling.Quality.check_memory_safety()

      # Get quality score (0-100)
      score = PrismaticTooling.Quality.calculate_score(results)

      # Binary decision for CI/CD
      :ok | :error = PrismaticTooling.Quality.verdict(results)

  ## Return Format

  All check functions return `{:ok, result}` where result is a map:

      %{
        status: :ok | :error | :warning,
        violations: [%{file: "...", line: 123, content: "..."}],
        violation_count: 0,
        duration_ms: 45,
        metadata: %{...}
      }
  """

  alias PrismaticTooling.Docs
  alias PrismaticTooling.Quality.{Check, Score}

  # Critical violation patterns
  @memory_safety_pattern ~r/String\.to_atom\(/
  @timing_pattern ~r/Process\.sleep\(|:timer\.sleep\(/
  @todo_pattern ~r/# TODO(?!\([A-Z]+-\d+\))/

  # File patterns
  @lib_files "apps/*/lib/**/*.ex"
  @exclude_dirs ["config/", "test/", "priv/repo/migrations/"]

  @type check_result :: %{
          status: :ok | :error | :warning,
          violations: [violation()],
          violation_count: non_neg_integer(),
          duration_ms: non_neg_integer(),
          metadata: map()
        }

  @type violation :: %{
          file: String.t(),
          line: non_neg_integer(),
          content: String.t()
        }

  @type gate_results :: %{atom() => check_result()}

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Performs all quality checks and returns comprehensive results.

  This is the main entry point for quality assessment. It runs all configured
  quality gates in parallel for maximum performance.

  ## Options

  - `:skip_tests` - Skip test execution (default: false)
  - `:timeout` - Overall timeout in milliseconds (default: 300_000)
  - `:parallel` - Run checks in parallel (default: true)

  ## Examples

      iex> {:ok, results} = PrismaticTooling.Quality.check_all()
      iex> results.memory_safety.status
      :ok

      iex> {:ok, results} = PrismaticTooling.Quality.check_all(skip_tests: true)
      iex> Map.has_key?(results, :tests)
      false

  ## Returns

  - `{:ok, gate_results}` - All check results
  - `{:error, reason}` - If system checks fail
  """
  @spec check_all(keyword()) :: {:ok, gate_results()} | {:error, term()}
  def check_all(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    skip_tests = Keyword.get(opts, :skip_tests, false)
    parallel = Keyword.get(opts, :parallel, true)

    # Define all checks to run
    skip_docs = Keyword.get(opts, :skip_docs, false)

    checks = [
      {:memory_safety, &check_memory_safety/0},
      {:timing_patterns, &check_timing_patterns/0},
      {:todo_management, &check_todo_management/0},
      {:compilation_dev, fn -> check_compilation(:dev) end},
      {:compilation_test, fn -> check_compilation(:test) end},
      {:compilation_prod, fn -> check_compilation(:prod) end},
      {:code_quality, &check_code_quality/0},
      {:formatting, &check_formatting/0}
    ]

    # Add documentation check if not skipped
    checks =
      if skip_docs,
        do: checks,
        else: checks ++ [{:documentation, &check_documentation/0}]

    # Add tests check if not skipped
    checks =
      if skip_tests,
        do: checks,
        else: checks ++ [{:tests, &check_tests/0}]

    # Execute checks (parallel or sequential)
    results =
      if parallel do
        execute_parallel_checks(checks)
      else
        execute_sequential_checks(checks)
      end

    total_duration = System.monotonic_time(:millisecond) - start_time

    # Add metadata
    results_with_meta =
      Map.put(results, :_metadata, %{
        total_duration_ms: total_duration,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        parallel_execution: parallel,
        checks_run: length(checks)
      })

    {:ok, results_with_meta}
  end

  @doc """
  Checks memory safety violations (String.to_atom usage in production).

  Scans production code for unbounded atom creation which can lead to
  memory leaks in long-running applications.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_memory_safety()
      iex> result.status
      :ok

  ## Returns

  - `{:ok, check_result}` - Memory safety check results
  """
  @spec check_memory_safety() :: {:ok, check_result()}
  def check_memory_safety do
    Check.scan_pattern(@memory_safety_pattern, @lib_files, @exclude_dirs, %{
      check_type: "memory_safety",
      message: "String.to_atom found in production code (memory leak risk)"
    })
  end

  @doc """
  Checks timing pattern violations (Process.sleep in lib directories).

  Identifies blocking calls that can degrade system performance and
  responsiveness in production environments.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_timing_patterns()
      iex> result.violation_count
      0

  ## Returns

  - `{:ok, check_result}` - Timing pattern check results
  """
  @spec check_timing_patterns() :: {:ok, check_result()}
  def check_timing_patterns do
    Check.scan_pattern(@timing_pattern, @lib_files, [], %{
      check_type: "timing_patterns",
      message: "Process.sleep found in lib/ (blocks processes)"
    })
  end

  @doc """
  Checks TODO management compliance.

  Ensures all TODO comments follow the required format with ticket references.
  Also validates that total TODO count doesn't exceed configured limits.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_todo_management()
      iex> result.status
      :ok

  ## Returns

  - `{:ok, check_result}` - TODO management check results
  """
  @spec check_todo_management() :: {:ok, check_result()}
  def check_todo_management do
    Check.scan_pattern(@todo_pattern, @lib_files, [], %{
      check_type: "todo_management",
      message: "TODOs without ticket references",
      todo_limit: 50
    })
  end

  @doc """
  Checks compilation in specified environment.

  Verifies that code compiles without warnings in the given environment.
  This is critical for production deployments.

  ## Parameters

  - `env` - Environment to check (`:dev`, `:test`, `:prod`)

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_compilation(:prod)
      iex> result.status
      :ok

  ## Returns

  - `{:ok, check_result}` - Compilation check results
  """
  @spec check_compilation(:dev | :test | :prod) :: {:ok, check_result()}
  def check_compilation(env) when env in [:dev, :test, :prod] do
    Check.run_compilation(env)
  end

  @doc """
  Checks code quality using Credo strict mode.

  Analyzes code for readability issues, refactoring opportunities,
  and potential bugs using static analysis.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_code_quality()
      iex> result.violation_count
      0

  ## Returns

  - `{:ok, check_result}` - Code quality check results
  """
  @spec check_code_quality() :: {:ok, check_result()}
  def check_code_quality do
    Check.run_credo()
  end

  @doc """
  Checks code formatting compliance.

  Verifies that all code follows the configured formatting standards
  using `mix format --check-formatted`.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_formatting()
      iex> result.unformatted_files
      []

  ## Returns

  - `{:ok, check_result}` - Formatting check results
  """
  @spec check_formatting() :: {:ok, check_result()}
  def check_formatting do
    Check.run_format_check()
  end

  @doc """
  Runs the complete test suite.

  Executes all tests and captures results, failures, and statistics.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_tests()
      iex> result.tests_passed > 0

  ## Returns

  - `{:ok, check_result}` - Test execution results
  """
  @spec check_tests() :: {:ok, check_result()}
  def check_tests do
    Check.run_tests()
  end

  @doc """
  Checks documentation coverage across all umbrella applications.

  Validates that all applications have required documentation files
  (README.md, CLAUDE.md) and that documentation meets quality standards.

  ## Examples

      iex> {:ok, result} = PrismaticTooling.Quality.check_documentation()
      iex> result.status
      :ok

  ## Returns

  - `{:ok, check_result}` - Documentation check results
  """
  @spec check_documentation() :: {:ok, check_result()}
  def check_documentation do
    start_time = System.monotonic_time(:millisecond)

    {:ok, stats} = Docs.coverage_stats()

    # Calculate status based on coverage threshold
    status =
      cond do
        stats.coverage_percentage >= 95.0 -> :ok
        stats.coverage_percentage >= 80.0 -> :warning
        true -> :error
      end

    # Build violations list from missing files
    violations =
      stats.missing_files
      |> Enum.flat_map(fn missing ->
        Enum.map(missing.files, fn file ->
          %{
            file: "apps/#{missing.app}/#{file}",
            line: 0,
            content: "Missing required documentation file: #{file}"
          }
        end)
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    result = %{
      status: status,
      violations: violations,
      violation_count: length(violations),
      duration_ms: duration,
      coverage_percentage: stats.coverage_percentage,
      total_apps: stats.total_apps,
      compliant_apps: stats.apps_compliant,
      metadata: %{
        check_type: "documentation",
        readme_coverage: stats.readme_coverage,
        claude_coverage: stats.claude_coverage,
        quality_score: stats.quality_metrics.avg_quality_score
      }
    }

    {:ok, result}
  end

  @doc """
  Calculates overall quality score from check results.

  Uses a weighted scoring system where critical violations have higher
  impact on the overall score.

  ## Scoring Weights

  - Memory safety violations: -20 points each
  - Compilation failures: -20 points each
  - Code quality issues: -10 points per violation
  - Formatting issues: -5 points per file
  - Other violations: -2 points each

  ## Examples

      iex> {:ok, results} = PrismaticTooling.Quality.check_all()
      iex> score = PrismaticTooling.Quality.calculate_score(results)
      iex> score
      85

  ## Returns

  - Integer score from 0 to 100
  """
  @spec calculate_score(gate_results()) :: non_neg_integer()
  def calculate_score(results) when is_map(results) do
    Score.calculate_quality_score(results)
  end

  @doc """
  Provides binary verdict for CI/CD systems.

  Returns `:ok` if all critical gates pass, `:error` if any critical
  gate fails. This is the primary decision point for blocking deployments.

  ## Critical Gates

  - Memory safety
  - Compilation (all environments)
  - Tests

  ## Examples

      iex> {:ok, results} = PrismaticTooling.Quality.check_all()
      iex> PrismaticTooling.Quality.verdict(results)
      :ok

      iex> results_with_failures = %{memory_safety: %{status: :error}}
      iex> PrismaticTooling.Quality.verdict(results_with_failures)
      :error

  ## Returns

  - `:ok` - All critical gates pass
  - `:error` - One or more critical gates fail
  """
  @spec verdict(gate_results()) :: :ok | :error
  def verdict(results) when is_map(results) do
    critical_gates = [:memory_safety, :compilation_dev, :compilation_test, :compilation_prod, :tests]

    critical_failure =
      Enum.any?(critical_gates, fn gate ->
        case Map.get(results, gate) do
          %{status: :error} -> true
          _ -> false
        end
      end)

    if critical_failure, do: :error, else: :ok
  end

  @doc """
  Returns health status for monitoring systems.

  Provides a high-level health assessment suitable for dashboards
  and monitoring alerts.

  ## Health Levels

  - `:healthy` - All gates pass, score > 90
  - `:degraded` - Minor issues, score 70-90
  - `:unhealthy` - Major issues, score 50-69
  - `:critical` - Critical failures, score < 50

  ## Examples

      iex> {:ok, results} = PrismaticTooling.Quality.check_all()
      iex> PrismaticTooling.Quality.health_status(results)
      :healthy

  ## Returns

  - Health status atom
  """
  @spec health_status(gate_results()) :: :healthy | :degraded | :unhealthy | :critical
  def health_status(results) when is_map(results) do
    score = calculate_score(results)
    verdict = verdict(results)

    cond do
      verdict == :error or score < 50 -> :critical
      score < 70 -> :unhealthy
      score < 90 -> :degraded
      true -> :healthy
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp execute_parallel_checks(checks) do
    checks
    |> Task.async_stream(
      fn {name, check_fn} ->
        {name, execute_check_with_timing(check_fn)}
      end,
      max_concurrency: System.schedulers_online(),
      timeout: 60_000
    )
    |> Enum.reduce(%{}, fn
      {:ok, {name, result}}, acc -> Map.put(acc, name, result)
      {:error, _}, acc -> acc
    end)
  end

  defp execute_sequential_checks(checks) do
    Enum.reduce(checks, %{}, fn {name, check_fn}, acc ->
      result = execute_check_with_timing(check_fn)
      Map.put(acc, name, result)
    end)
  end

  defp execute_check_with_timing(check_fn) do
    start_time = System.monotonic_time(:millisecond)

    {:ok, result} = check_fn.()

    duration = System.monotonic_time(:millisecond) - start_time
    Map.put(result, :duration_ms, duration)
  end
end
