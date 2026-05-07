#!/usr/bin/env elixir

# Prismatic Academy - NO MERCY Test Runner
# Comprehensive test execution with coverage enforcement

defmodule TestRunner do
  @moduledoc """
  NO MERCY Test Runner for Prismatic Academy.

  Executes comprehensive test suites with quality gate enforcement,
  coverage validation, and performance benchmarking.
  """

  def run do
    IO.puts """
    🧪 PRISMATIC ACADEMY - NO MERCY TEST RUNNER
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Executing comprehensive test suite following NO MERCY doctrine:
    - Zero tolerance for failures
    - 95% minimum coverage requirement
    - Performance validation
    - Property-based verification
    - Integration testing
    - Concurrency stress testing

    """

    start_time = System.monotonic_time(:millisecond)

    try do
      # Phase 1: Environment Setup
      IO.puts "📋 Phase 1: Environment Setup"
      setup_test_environment()

      # Phase 2: Unit Tests
      IO.puts "\n🔬 Phase 2: Unit Tests (Core Logic Verification)"
      run_unit_tests()

      # Phase 3: Integration Tests
      IO.puts "\n🔗 Phase 3: Integration Tests (Cross-Module Interactions)"
      run_integration_tests()

      # Phase 4: Property-Based Tests
      IO.puts "\n🎲 Phase 4: Property-Based Tests (1000 runs per property)"
      run_property_tests()

      # Phase 5: Performance Tests
      IO.puts "\n⚡ Phase 5: Performance Tests (Speed & Memory)"
      run_performance_tests()

      # Phase 6: Concurrency Tests
      IO.puts "\n🚀 Phase 6: Concurrency Tests (Race Conditions & Stress)"
      run_concurrency_tests()

      # Phase 7: Coverage Validation
      IO.puts "\n📊 Phase 7: Coverage Validation (NO MERCY: 95% Minimum)"
      validate_coverage()

      # Phase 8: Quality Gates
      IO.puts "\n🚦 Phase 8: Quality Gates (Dialyzer, Credo, Format)"
      run_quality_gates()

      end_time = System.monotonic_time(:millisecond)
      total_time = (end_time - start_time) / 1000

      IO.puts """

      ✅ NO MERCY TEST SUITE COMPLETED SUCCESSFULLY
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      Total execution time: #{Float.round(total_time, 2)} seconds
      All quality gates: PASSED
      Coverage requirement: MET (≥95%)
      NO MERCY compliance: VERIFIED

      🎯 Academy test architecture is PERFECT - ready for production!

      """

      System.halt(0)

    rescue
      error ->
        IO.puts """

        ❌ NO MERCY TEST SUITE FAILED
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

        Error: #{inspect(error)}

        NO MERCY VIOLATION: Test suite must achieve 100% pass rate.
        Fix all issues before proceeding.

        """

        System.halt(1)
    end
  end

  defp setup_test_environment do
    IO.puts "  🔧 Starting test dependencies..."

    # Ensure all applications are started
    case Application.ensure_all_started(:prismatic_academy) do
      {:ok, _} -> IO.puts "  ✅ Academy application started"
      {:error, reason} -> raise "Failed to start Academy: #{inspect(reason)}"
    end

    # Verify test infrastructure
    case Code.ensure_loaded?(PrismaticAcademy.TestHarnesses) do
      true -> IO.puts "  ✅ Test harnesses loaded"
      false -> raise "Test harnesses not available"
    end

    IO.puts "  ✅ Environment setup complete"
  end

  defp run_unit_tests do
    IO.puts "  🧪 Running unit tests with comprehensive coverage..."

    result = System.cmd("mix", ["test", "--cover", "--warnings-as-errors", "--include", "unit"],
      cd: ".",
      stderr_to_stdout: true
    )

    case result do
      {output, 0} ->
        IO.puts "  ✅ Unit tests passed"
        parse_test_output(output)
      {output, exit_code} ->
        IO.puts "  ❌ Unit tests failed (exit code: #{exit_code})"
        IO.puts output
        raise "Unit test failure - NO MERCY violation"
    end
  end

  defp run_integration_tests do
    IO.puts "  🔗 Running integration tests..."

    result = System.cmd("mix", ["test", "--include", "integration", "--warnings-as-errors"],
      cd: ".",
      stderr_to_stdout: true
    )

    case result do
      {output, 0} ->
        IO.puts "  ✅ Integration tests passed"
        parse_test_output(output)
      {output, exit_code} ->
        IO.puts "  ❌ Integration tests failed (exit code: #{exit_code})"
        IO.puts output
        raise "Integration test failure - NO MERCY violation"
    end
  end

  defp run_property_tests do
    IO.puts "  🎲 Running property-based tests (1000 runs each)..."

    result = System.cmd("mix", ["test", "--include", "property", "--warnings-as-errors"],
      cd: ".",
      stderr_to_stdout: true,
      env: [{"STREAM_DATA_MAX_RUNS", "1000"}]
    )

    case result do
      {output, 0} ->
        IO.puts "  ✅ Property-based tests passed"
        parse_test_output(output)
      {output, exit_code} ->
        IO.puts "  ❌ Property-based tests failed (exit code: #{exit_code})"
        IO.puts output
        raise "Property test failure - NO MERCY violation"
    end
  end

  defp run_performance_tests do
    IO.puts "  ⚡ Running performance tests..."

    result = System.cmd("mix", ["test", "--include", "performance", "--warnings-as-errors"],
      cd: ".",
      stderr_to_stdout: true
    )

    case result do
      {output, 0} ->
        IO.puts "  ✅ Performance tests passed"
        parse_performance_results(output)
      {output, exit_code} ->
        IO.puts "  ❌ Performance tests failed (exit code: #{exit_code})"
        IO.puts output
        raise "Performance test failure - NO MERCY violation"
    end
  end

  defp run_concurrency_tests do
    IO.puts "  🚀 Running concurrency and stress tests..."

    result = System.cmd("mix", ["test", "--include", "stress", "--warnings-as-errors"],
      cd: ".",
      stderr_to_stdout: true
    )

    case result do
      {output, 0} ->
        IO.puts "  ✅ Concurrency tests passed"
        parse_test_output(output)
      {output, exit_code} ->
        IO.puts "  ❌ Concurrency tests failed (exit code: #{exit_code})"
        IO.puts output
        raise "Concurrency test failure - NO MERCY violation"
    end
  end

  defp validate_coverage do
    IO.puts "  📊 Validating test coverage (NO MERCY: 95% minimum)..."

    result = System.cmd("mix", ["coveralls", "--minimum-coverage", "95"],
      cd: ".",
      stderr_to_stdout: true
    )

    case result do
      {output, 0} ->
        coverage = extract_coverage_percentage(output)
        if coverage >= 95 do
          IO.puts "  ✅ Coverage requirement met: #{coverage}%"
        else
          raise "Coverage #{coverage}% below 95% minimum - NO MERCY violation"
        end
      {output, exit_code} ->
        IO.puts "  ❌ Coverage validation failed (exit code: #{exit_code})"
        IO.puts output
        raise "Coverage validation failure - NO MERCY violation"
    end
  end

  defp run_quality_gates do
    IO.puts "  🚦 Running quality gates..."

    # Compile with warnings as errors
    IO.puts "    📝 Checking compilation warnings..."
    case System.cmd("mix", ["compile", "--warnings-as-errors", "--force"]) do
      {_, 0} -> IO.puts "    ✅ No compilation warnings"
      {output, _} ->
        IO.puts output
        raise "Compilation warnings found - NO MERCY violation"
    end

    # Format check
    IO.puts "    🎨 Checking code formatting..."
    case System.cmd("mix", ["format", "--check-formatted"]) do
      {_, 0} -> IO.puts "    ✅ Code formatting correct"
      {output, _} ->
        IO.puts output
        raise "Code formatting issues - NO MERCY violation"
    end

    # Credo strict
    IO.puts "    🔍 Running Credo analysis..."
    case System.cmd("mix", ["credo", "--strict"]) do
      {_, 0} -> IO.puts "    ✅ Credo analysis passed"
      {output, _} ->
        IO.puts output
        raise "Credo issues found - NO MERCY violation"
    end

    # Dialyzer
    IO.puts "    🔬 Running Dialyzer analysis..."
    case System.cmd("mix", ["dialyzer", "--halt-exit-status"]) do
      {_, 0} -> IO.puts "    ✅ Dialyzer analysis passed"
      {output, _} ->
        IO.puts output
        raise "Dialyzer issues found - NO MERCY violation"
    end

    IO.puts "  ✅ All quality gates passed"
  end

  # Helper functions

  defp parse_test_output(output) do
    lines = String.split(output, "\n")

    # Extract test statistics
    test_line = Enum.find(lines, &String.contains?(&1, " tests, "))

    if test_line do
      # Parse test counts
      cond do
        String.contains?(test_line, "0 failures") ->
          IO.puts "    ✅ All tests passed"
        String.contains?(test_line, "failure") ->
          IO.puts "    ❌ Test failures detected"
          IO.puts output
          raise "Test failures - NO MERCY violation"
        true ->
          IO.puts "    📊 Test results: #{String.trim(test_line)}"
      end
    end
  end

  defp parse_performance_results(output) do
    lines = String.split(output, "\n")

    # Look for performance metrics
    perf_lines = Enum.filter(lines, &(String.contains?(&1, "ms") or String.contains?(&1, "microsecond")))

    if not Enum.empty?(perf_lines) do
      IO.puts "    📈 Performance metrics captured:"
      Enum.each(perf_lines, fn line ->
        if String.length(line) > 0 and not String.starts_with?(line, "    ") do
          IO.puts "      #{String.trim(line)}"
        end
      end)
    end
  end

  defp extract_coverage_percentage(output) do
    lines = String.split(output, "\n")

    coverage_line = Enum.find(lines, fn line ->
      String.contains?(line, "%") and (String.contains?(line, "coverage") or String.contains?(line, "TOTAL"))
    end)

    if coverage_line do
      # Extract percentage using regex
      case Regex.run(~r/(\d+(?:\.\d+)?)%/, coverage_line) do
        [_, percentage_str] ->
          case Float.parse(percentage_str) do
            {percentage, _} -> percentage
            :error -> 0.0
          end
        nil -> 0.0
      end
    else
      0.0
    end
  end
end

# Run the test suite
TestRunner.run()
