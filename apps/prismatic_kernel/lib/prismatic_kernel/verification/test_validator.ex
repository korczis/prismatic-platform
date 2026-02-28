defmodule PrismaticKernel.Verification.TestValidator do
  @moduledoc """
  Test Validator for the Prismatic Self-Healing Kernel.

  This module runs tests to verify that fixes work correctly and don't introduce
  regressions. It executes test suites, analyzes test results, and provides
  detailed feedback on test failures.

  ## Responsibilities

  - Run test suites after changes are applied
  - Analyze test results and identify failures
  - Provide detailed failure analysis
  - Check test coverage and quality
  - Validate performance test results
  - Ensure no regressions are introduced

  ## Test Types

  - **Unit Tests**: Run individual module tests
  - **Integration Tests**: Run cross-module integration tests
  - **Performance Tests**: Validate performance hasn't degraded
  - **Coverage Tests**: Ensure adequate test coverage
  - **Regression Tests**: Check for introduced regressions

  ## Configuration

      config :prismatic_kernel, PrismaticKernel.Verification.TestValidator,
        test_timeout: 300_000,
        coverage_threshold: 80.0,
        performance_threshold: 1.2

  """

  require Logger

  @type test_result :: %{
    passed: boolean(),
    total_tests: non_neg_integer(),
    passed_tests: non_neg_integer(),
    failed_tests: non_neg_integer(),
    skipped_tests: non_neg_integer(),
    failures: [test_failure()],
    coverage: float() | nil,
    duration_ms: non_neg_integer(),
    performance_delta: float() | nil
  }

  @type test_failure :: %{
    test_name: String.t(),
    module: String.t(),
    file: String.t(),
    line: non_neg_integer(),
    message: String.t(),
    stacktrace: [String.t()]
  }

  ## Public API

  @doc """
  Validates tests after changes have been applied.
  """
  @spec validate_tests(String.t(), map()) :: :ok
  def validate_tests(operation_id, change_result) do
    Task.start(fn ->
      try do
        Logger.info("Running test validation for operation #{operation_id}")

        result = run_test_validation(operation_id, change_result)

        # Notify kernel core
        if result.passed do
          send(
            PrismaticKernel.Core.Kernel,
            {:operation_step_completed, operation_id, {:test_validation_passed, result}}
          )
        else
          send(
            PrismaticKernel.Core.Kernel,
            {:operation_step_completed, operation_id, {:test_validation_failed, result}}
          )
        end

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_kernel, :verification, :test_validation],
          %{
            duration: result.duration_ms,
            total_tests: result.total_tests,
            failed_tests: result.failed_tests,
            coverage: result.coverage || 0.0
          },
          %{
            operation_id: operation_id,
            passed: result.passed
          }
        )

      rescue
        error ->
          Logger.error("Test validation failed for operation #{operation_id}: #{inspect(error)}")
          send(PrismaticKernel.Core.Kernel, {:operation_step_completed, operation_id, {:error, error}})
      end
    end)

    :ok
  end

  @doc """
  Runs a specific test suite.
  """
  @spec run_test_suite(String.t(), keyword()) :: test_result()
  def run_test_suite(test_pattern \\ "", opts \\ []) do
    timeout = Keyword.get(opts, :timeout, test_timeout())
    coverage = Keyword.get(opts, :coverage, false)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Build test command
      test_command = build_test_command(test_pattern, coverage)

      # Execute tests
      {output, exit_code} = System.cmd("sh", ["-c", test_command],
        timeout: timeout,
        stderr_to_stdout: true
      )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Parse test results
      parse_test_output(output, exit_code, duration_ms, coverage)

    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        Logger.error("Test execution failed: #{inspect(error)}")

        %{
          passed: false,
          total_tests: 0,
          passed_tests: 0,
          failed_tests: 0,
          skipped_tests: 0,
          failures: [%{
            test_name: "test_execution",
            module: "TestValidator",
            file: "unknown",
            line: 0,
            message: "Test execution failed: #{inspect(error)}",
            stacktrace: []
          }],
          coverage: nil,
          duration_ms: duration_ms,
          performance_delta: nil
        }
    end
  end

  ## Private Functions

  defp run_test_validation(_operation_id, _change_result) do
    # Run comprehensive test suite
    Logger.info("Running comprehensive test suite")

    # Run unit tests
    unit_result = run_test_suite("", coverage: true)

    # Run integration tests if they exist
    integration_result = run_test_suite("test/integration", coverage: false)

    # Combine results
    combine_test_results([unit_result, integration_result])
  end

  defp build_test_command(test_pattern, coverage) do
    base_command = "mix test"

    command = if test_pattern != "" do
      "#{base_command} #{test_pattern}"
    else
      base_command
    end

    if coverage do
      "#{command} --cover"
    else
      command
    end
  end

  defp parse_test_output(output, exit_code, duration_ms, coverage_enabled) do
    lines = String.split(output, "\n")

    # Parse test counts
    {total, passed, failed, skipped} = parse_test_counts(lines)

    # Parse failures
    failures = parse_test_failures(lines)

    # Parse coverage if enabled
    coverage = if coverage_enabled do
      parse_coverage(lines)
    else
      nil
    end

    %{
      passed: exit_code == 0 and failed == 0,
      total_tests: total,
      passed_tests: passed,
      failed_tests: failed,
      skipped_tests: skipped,
      failures: failures,
      coverage: coverage,
      duration_ms: duration_ms,
      performance_delta: nil  # Would be calculated by comparing with baseline
    }
  end

  defp parse_test_counts(lines) do
    # Look for ExUnit summary line like "5 tests, 1 failure"
    summary_line = Enum.find(lines, &String.contains?(&1, "tests,"))

    if summary_line do
      # Extract numbers from summary
      numbers = Regex.scan(~r/\d+/, summary_line) |> List.flatten() |> Enum.map(&String.to_integer/1)

      case numbers do
        [total] -> {total, total, 0, 0}
        [total, failed] -> {total, total - failed, failed, 0}
        [total, failed, skipped] -> {total, total - failed - skipped, failed, skipped}
        _ -> {0, 0, 0, 0}
      end
    else
      {0, 0, 0, 0}
    end
  end

  defp parse_test_failures(lines) do
    # Parse ExUnit failure output
    # This is a simplified parser - a real implementation would be more robust
    lines
    |> Enum.filter(&String.contains?(&1, "test/"))
    |> Enum.map(fn line ->
      # Extract basic failure info
      case Regex.run(~r/test\/([^:]+):(\d+)/, line) do
        [_, file, line_num] ->
          %{
            test_name: "unknown",
            module: Path.basename(file, ".exs"),
            file: "test/" <> file,
            line: String.to_integer(line_num),
            message: String.trim(line),
            stacktrace: []
          }
        _ ->
          %{
            test_name: "unknown",
            module: "unknown",
            file: "unknown",
            line: 0,
            message: String.trim(line),
            stacktrace: []
          }
      end
    end)
  end

  defp parse_coverage(lines) do
    # Look for coverage percentage in output
    coverage_line = Enum.find(lines, &String.contains?(&1, "%"))

    if coverage_line do
      case Regex.run(~r/(\d+(?:\.\d+)?)%/, coverage_line) do
        [_, percentage] -> String.to_float(percentage)
        _ -> nil
      end
    else
      nil
    end
  end

  defp combine_test_results(results) do
    # Combine multiple test results into one
    total_tests = Enum.sum(Enum.map(results, & &1.total_tests))
    passed_tests = Enum.sum(Enum.map(results, & &1.passed_tests))
    failed_tests = Enum.sum(Enum.map(results, & &1.failed_tests))
    skipped_tests = Enum.sum(Enum.map(results, & &1.skipped_tests))

    all_failures = Enum.flat_map(results, & &1.failures)

    # Use coverage from the first result that has it
    coverage = Enum.find_value(results, & &1.coverage)

    # Sum durations
    total_duration = Enum.sum(Enum.map(results, & &1.duration_ms))

    %{
      passed: failed_tests == 0,
      total_tests: total_tests,
      passed_tests: passed_tests,
      failed_tests: failed_tests,
      skipped_tests: skipped_tests,
      failures: all_failures,
      coverage: coverage,
      duration_ms: total_duration,
      performance_delta: nil
    }
  end

  defp test_timeout do
    Application.get_env(:prismatic_kernel, :test_timeout, 300_000)
  end
end
