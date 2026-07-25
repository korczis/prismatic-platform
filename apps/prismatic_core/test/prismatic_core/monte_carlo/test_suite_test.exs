defmodule PrismaticCore.MonteCarlo.TestSuiteTest do
  @moduledoc """
  Regression + behavior coverage for `PrismaticCore.MonteCarlo.TestSuite`.

  `TestSuite` is a meta-testing orchestrator: it runs property, unit,
  integration, performance, and fuzz checks *against* the real Monte Carlo
  library and reports on them. These tests exercise the orchestrator's own
  public API with small, CI-friendly iteration counts, including the
  deliberately-malformed-input path that the module's fuzz/property runners
  are built to survive (see `run_bounded_test/2`, `run_mean_convergence_test/2`,
  `run_variance_test/2`, and the `fuzz_*` helpers in the lib module, which
  rescue `FunctionClauseError` / catch-all exceptions by design).
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.MonteCarlo.TestSuite

  describe "run_property_tests/2" do
    test "returns {:ok, results} for the default module set with valid distributions" do
      assert {:ok, results} = TestSuite.run_property_tests(:all, iterations: 5)
      assert is_list(results)
      refute Enum.empty?(results)

      Enum.each(results, fn result ->
        assert Map.has_key?(result, :category)
        assert Map.has_key?(result, :tests_run)
        assert Map.has_key?(result, :tests_passed)
        assert Map.has_key?(result, :tests_failed)
        assert Map.has_key?(result, :coverage)
      end)
    end

    test "accepts an explicit module list and distribution list" do
      assert {:ok, [result]} =
               TestSuite.run_property_tests([PrismaticCore.MonteCarlo],
                 distributions: [:uniform, :normal],
                 iterations: 5
               )

      assert result.module == PrismaticCore.MonteCarlo
      # uniform + normal => 2 distributions * 3 property checks each
      assert result.tests_run == 6
    end

    test "surfaces failures instead of crashing when fed a malformed distribution atom" do
      # `:not_a_real_distribution` has no MonteCarlo.sample/2 clause, no
      # get_distribution_bounds/1 clause, etc. The property runners rescue
      # FunctionClauseError and record the test as failed rather than
      # letting the exception propagate - this is the deliberate fuzz path.
      assert {:error, [result]} =
               TestSuite.run_property_tests([PrismaticCore.MonteCarlo],
                 distributions: [:not_a_real_distribution],
                 iterations: 1
               )

      assert result.tests_failed > 0
      assert result.tests_passed == 0
      assert Enum.all?(result.failures, &(&1.passed == false))
    end
  end

  describe "run_unit_tests/1" do
    test "returns {:ok, result} when the coverage threshold is trivially met" do
      assert {:ok, result} = TestSuite.run_unit_tests(coverage_threshold: 0)
      assert result.tests_run > 0
      assert result.coverage >= 0.0
      assert is_integer(result.execution_time_ms)
    end

    test "returns {:error, result} when the coverage threshold is unreachable" do
      assert {:error, result} = TestSuite.run_unit_tests(coverage_threshold: 1000)
      assert result.category == :unit
    end
  end

  describe "run_integration_tests/1" do
    test "returns {:ok, results} covering every integration module" do
      assert {:ok, results} = TestSuite.run_integration_tests()
      assert length(results) == 6
      assert Enum.all?(results, &(&1.tests_failed == 0))
    end
  end

  describe "run_performance_tests/1" do
    test "returns {:ok, results} when thresholds are generous" do
      thresholds = %{sample_1000: 5_000}

      assert {:ok, results} =
               TestSuite.run_performance_tests(thresholds: thresholds, iterations: 1)

      assert %{avg_ms: _, min_ms: _, max_ms: _, threshold_ms: 5_000, passed: true} =
               results.sample_1000
    end

    test "returns {:error, results} when thresholds are impossible to meet" do
      thresholds = %{sample_1000: 0}

      assert {:error, results} =
               TestSuite.run_performance_tests(thresholds: thresholds, iterations: 1)

      refute results.sample_1000.passed
    end
  end

  describe "run_fuzz_tests/1" do
    test "returns a stability report across all fuzz categories" do
      result =
        case TestSuite.run_fuzz_tests(iterations: 20) do
          {:ok, results} -> results
          {:error, results} -> results
        end

      assert Map.has_key?(result, :distributions)
      assert Map.has_key?(result, :simulations)
      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :risk_metrics)

      Enum.each(result, fn {_category, report} ->
        assert report.total > 0
        assert report.success + report.exceptions + report.errors == report.total
        assert report.success_rate >= 0.0 and report.success_rate <= 1.0
      end)
    end
  end

  describe "generate_coverage_report/1" do
    test "produces a well-formed coverage report" do
      report = TestSuite.generate_coverage_report()

      assert is_float(report.line_coverage)
      assert is_float(report.branch_coverage)
      assert is_float(report.function_coverage)
      assert is_map(report.modules)
      assert is_list(report.uncovered_lines)
      assert %DateTime{} = report.generated_at
    end
  end

  describe "verify_test_quality/1" do
    test "returns {:ok, result} when the quality threshold is trivially met" do
      assert {:ok, result} = TestSuite.verify_test_quality(quality_threshold: 0)
      assert result.overall_score >= 0.0
      assert is_list(result.recommendations)
    end

    test "returns {:error, result} when the quality threshold is unreachable" do
      assert {:error, result} = TestSuite.verify_test_quality(quality_threshold: 1000)
      assert result.overall_score < 1000
    end
  end
end
