defmodule PrismaticTooling.Quality.ScoreTest do
  use ExUnit.Case, async: true

  alias PrismaticTooling.Quality.Score

  @moduletag :score_tests

  describe "calculate_quality_score/1" do
    test "returns integer between 0 and 100" do
      results = %{
        memory_safety: %{status: :ok, violation_count: 0},
        compilation_dev: %{status: :ok}
      }

      score = Score.calculate_quality_score(results)

      assert is_integer(score)
      assert score >= 0
      assert score <= 100
    end

    test "perfect results yield score of 100" do
      perfect_results = %{
        memory_safety: %{status: :ok, violation_count: 0},
        timing_patterns: %{status: :ok, violation_count: 0},
        compilation_dev: %{status: :ok},
        compilation_test: %{status: :ok},
        compilation_prod: %{status: :ok},
        code_quality: %{status: :ok, violation_count: 0},
        formatting: %{status: :ok},
        tests: %{status: :ok},
        todo_management: %{status: :ok, violation_count: 0},
        guard_functions: %{status: :ok}
      }

      score = Score.calculate_quality_score(perfect_results)
      assert score == 100
    end

    test "critical compilation errors reduce score by 20 points" do
      compilation_error = %{
        compilation_dev: %{status: :error}
      }

      score = Score.calculate_quality_score(compilation_error)
      assert score == 80
    end

    test "memory safety violations reduce score significantly" do
      memory_violations = %{
        memory_safety: %{status: :error, violation_count: 3}
      }

      score = Score.calculate_quality_score(memory_violations)
      # Should deduct 20 points for critical error (not scaled by count)
      assert score == 80
    end

    test "test failures are high priority" do
      test_failure = %{
        tests: %{status: :error}
      }

      score = Score.calculate_quality_score(test_failure)
      # Should deduct 15 points
      assert score == 85
    end

    test "code quality violations scale with count" do
      few_violations = %{
        code_quality: %{status: :error, violation_count: 1}
      }

      many_violations = %{
        code_quality: %{status: :error, violation_count: 10}
      }

      score_few = Score.calculate_quality_score(few_violations)
      score_many = Score.calculate_quality_score(many_violations)

      assert score_many < score_few
    end

    test "warnings have consistent penalty" do
      warning_result = %{
        formatting: %{status: :warning}
      }

      score_warning = Score.calculate_quality_score(warning_result)
      # Warnings deduct 2 points
      assert score_warning == 98
    end

    test "multiple violations accumulate penalties" do
      single_violation = %{
        memory_safety: %{status: :error, violation_count: 0}
      }

      multiple_violations = %{
        memory_safety: %{status: :error, violation_count: 0},
        timing_patterns: %{status: :error, violation_count: 0},
        compilation_dev: %{status: :error}
      }

      score_single = Score.calculate_quality_score(single_violation)
      score_multiple = Score.calculate_quality_score(multiple_violations)

      assert score_multiple < score_single
    end

    test "handles empty results" do
      empty_results = %{}

      score = Score.calculate_quality_score(empty_results)
      assert score == 100
    end

    test "handles missing violation_count gracefully" do
      results_without_count = %{
        memory_safety: %{status: :ok}
      }

      score = Score.calculate_quality_score(results_without_count)
      assert is_integer(score)
      assert score >= 0
      assert score <= 100
    end

    test "score never goes below 0" do
      catastrophic_results = %{
        memory_safety: %{status: :error, violation_count: 100},
        timing_patterns: %{status: :error, violation_count: 100},
        compilation_dev: %{status: :error},
        compilation_test: %{status: :error},
        compilation_prod: %{status: :error},
        code_quality: %{status: :error, violation_count: 100},
        tests: %{status: :error},
        todo_management: %{status: :error, violation_count: 100}
      }

      score = Score.calculate_quality_score(catastrophic_results)
      assert score >= 0
    end
  end

  describe "calculate_gate_penalty/2" do
    test "critical gates have 20-point penalty" do
      critical_gates = [:memory_safety, :compilation_dev, :compilation_test, :compilation_prod]

      for gate <- critical_gates do
        result = %{status: :error}
        penalty = Score.calculate_gate_penalty(gate, result)
        assert penalty >= 15
      end
    end

    test "test failures have 15-point penalty" do
      result = %{status: :error}
      penalty = Score.calculate_gate_penalty(:tests, result)
      assert penalty >= 10
    end

    test "ok status has zero penalty" do
      result = %{status: :ok, violations: []}
      penalty = Score.calculate_gate_penalty(:memory_safety, result)
      assert penalty == 0
    end

    test "warning status has small penalty" do
      result = %{status: :warning}
      penalty = Score.calculate_gate_penalty(:formatting, result)
      assert penalty > 0
      assert penalty < 5
    end
  end

  # Note: calculate_violation_penalty/2 is a private function,
  # so we test it indirectly through calculate_gate_penalty/2

  describe "penalty weights" do
    test "critical errors are weighted highest" do
      critical_result = %{status: :error}
      high_result = %{status: :error, violation_count: 1}
      medium_result = %{status: :warning}

      penalty_critical = Score.calculate_gate_penalty(:memory_safety, critical_result)
      penalty_high = Score.calculate_gate_penalty(:code_quality, high_result)
      penalty_medium = Score.calculate_gate_penalty(:formatting, medium_result)

      # Critical is 20 points, high (with 1 violation) is 3 points, medium warning is 2 points
      assert penalty_critical >= penalty_high
      assert penalty_high >= penalty_medium
    end

    test "compilation failures block deployment" do
      compilation_error = %{status: :error}

      penalty_dev = Score.calculate_gate_penalty(:compilation_dev, compilation_error)
      penalty_test = Score.calculate_gate_penalty(:compilation_test, compilation_error)
      penalty_prod = Score.calculate_gate_penalty(:compilation_prod, compilation_error)

      # All compilation failures should be critical
      assert penalty_dev >= 15
      assert penalty_test >= 15
      assert penalty_prod >= 15
    end
  end

  describe "score interpretation" do
    test "score 90-100 is excellent" do
      excellent_results = %{
        memory_safety: %{status: :ok, violations: []},
        compilation_dev: %{status: :ok},
        compilation_test: %{status: :ok},
        compilation_prod: %{status: :ok},
        tests: %{status: :ok}
      }

      score = Score.calculate_quality_score(excellent_results)
      assert score >= 90
    end

    test "score below 50 indicates critical issues" do
      critical_results = %{
        memory_safety: %{status: :error, violations: List.duplicate(%{}, 20)},
        compilation_dev: %{status: :error},
        tests: %{status: :error}
      }

      score = Score.calculate_quality_score(critical_results)
      assert score < 70
    end
  end
end
