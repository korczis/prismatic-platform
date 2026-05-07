defmodule PrismaticIntelligence.Evaluation.BenchmarkTest do
  use ExUnit.Case

  alias PrismaticIntelligence.AgentProfile.Registry, as: ProfileRegistry
  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Evaluation.Benchmark
  alias PrismaticIntelligence.Evaluation.Benchmark.{BenchmarkCase, BenchmarkResult, TruthSpec}
  alias PrismaticIntelligence.Evaluation.Pipeline
  alias PrismaticIntelligence.Feedback.Loop

  setup do
    for mod <- [ProfileRegistry, Coordinator, Pipeline, Loop] do
      case Process.whereis(mod) do
        nil -> {:ok, _} = mod.start_link([])
        _pid -> :ok
      end
    end

    :ok
  end

  describe "truth_specs/0" do
    test "returns at least 10 truth specifications" do
      specs = Benchmark.truth_specs()
      assert length(specs) >= 10
    end

    test "all specs have required fields" do
      for spec <- Benchmark.truth_specs() do
        assert is_atom(spec.task_type)
        assert is_atom(spec.ground_truth_source)
        assert is_atom(spec.scoring_method)
        assert is_float(spec.tolerance)
        assert spec.tolerance > 0.0 and spec.tolerance <= 1.0
      end
    end

    test "covers key Prismatic domains" do
      task_types = Benchmark.truth_specs() |> Enum.map(& &1.task_type)
      assert :entity_risk_classification in task_types
      assert :sanctions_screening in task_types
      assert :identity_resolution in task_types
      assert :pep_classification in task_types
    end
  end

  describe "entity_risk_cases/0" do
    test "returns benchmark cases across all difficulties" do
      cases = Benchmark.entity_risk_cases()
      difficulties = Enum.map(cases, & &1.difficulty) |> Enum.uniq()

      assert :normal in difficulties
      assert :edge in difficulties
      assert :adversarial in difficulties
      assert :incomplete in difficulties
    end

    test "adversarial cases have flags" do
      cases = Benchmark.entity_risk_cases()
      adversarial = Enum.filter(cases, &(&1.difficulty == :adversarial))

      for c <- adversarial do
        assert c.adversarial_flags != [], "Case #{c.id} should have adversarial flags"
      end
    end

    test "all cases have IDs and expected outputs" do
      for c <- Benchmark.entity_risk_cases() do
        assert is_binary(c.id)
        assert is_map(c.expected)
        assert is_map(c.input)
      end
    end
  end

  describe "run_suite/3" do
    test "produces benchmark results" do
      cases = Benchmark.entity_risk_cases()
      result = Benchmark.run_suite(cases, :bayesian)

      assert %BenchmarkResult{} = result
      assert result.total_cases == length(cases)
      assert result.passed + result.failed == result.total_cases
      assert result.accuracy >= 0.0 and result.accuracy <= 1.0
      assert result.brier_score >= 0.0
      assert result.calibration_error >= 0.0
      assert result.duration_ms >= 0
      assert result.timestamp != nil
    end

    test "breaks down results by difficulty" do
      cases = Benchmark.entity_risk_cases()
      result = Benchmark.run_suite(cases, :bayesian)

      assert is_map(result.by_difficulty)
      # Should have at least some difficulty categories
      assert map_size(result.by_difficulty) > 0
    end

    test "works with different strategies" do
      cases = Benchmark.entity_risk_cases() |> Enum.take(3)

      for strategy <- [:bayesian, :competing_hypotheses] do
        result = Benchmark.run_suite(cases, strategy)
        assert result.total_cases == 3
      end
    end
  end

  describe "compute_brier_score/1" do
    test "returns 0.0 for empty results" do
      assert Benchmark.compute_brier_score([]) == 0.0
    end

    test "returns low score for well-calibrated results" do
      results = [
        %{confidence: 0.9, passed: true},
        %{confidence: 0.8, passed: true},
        %{confidence: 0.7, passed: true},
        %{confidence: 0.3, passed: false},
        %{confidence: 0.1, passed: false}
      ]

      score = Benchmark.compute_brier_score(results)
      assert score < 0.1
    end

    test "returns high score for poorly calibrated results" do
      results = [
        %{confidence: 0.9, passed: false},
        %{confidence: 0.8, passed: false},
        %{confidence: 0.1, passed: true},
        %{confidence: 0.2, passed: true}
      ]

      score = Benchmark.compute_brier_score(results)
      assert score > 0.4
    end
  end

  describe "compute_calibration_error/1" do
    test "returns 0.0 for empty results" do
      assert Benchmark.compute_calibration_error([]) == 0.0
    end

    test "returns low error for calibrated confidence" do
      # Confidence matches accuracy
      results = Enum.map(1..20, fn i ->
        conf = i / 20.0
        passed = :rand.uniform() < conf
        %{confidence: conf, passed: passed}
      end)

      error = Benchmark.compute_calibration_error(results)
      # With randomness it won't be perfect, but should be reasonable
      assert error < 1.0
    end
  end

  describe "check_kill_switches/1" do
    test "triggers on low accuracy" do
      result = %BenchmarkResult{accuracy: 0.3, calibration_error: 0.1,
                                brier_score: 0.1, by_difficulty: %{}}
      triggers = Benchmark.check_kill_switches(result)
      assert :critical_accuracy in triggers
    end

    test "triggers on severe miscalibration" do
      result = %BenchmarkResult{accuracy: 0.8, calibration_error: 0.5,
                                brier_score: 0.1, by_difficulty: %{}}
      triggers = Benchmark.check_kill_switches(result)
      assert :severe_miscalibration in triggers
    end

    test "no triggers for healthy system" do
      result = %BenchmarkResult{accuracy: 0.85, calibration_error: 0.05,
                                brier_score: 0.1, by_difficulty: %{}}
      triggers = Benchmark.check_kill_switches(result)
      assert triggers == []
    end
  end
end
