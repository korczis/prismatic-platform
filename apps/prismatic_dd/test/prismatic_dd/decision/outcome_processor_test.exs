defmodule PrismaticDd.Decision.OutcomeProcessorTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.OutcomeProcessor

  describe "calibration_stats/1" do
    test "computes per-bucket calibration statistics" do
      outcomes = [
        build_outcome(confidence: 0.8, correctness: "correct"),
        build_outcome(confidence: 0.8, correctness: "correct"),
        build_outcome(confidence: 0.8, correctness: "incorrect"),
        build_outcome(confidence: 0.3, correctness: "incorrect"),
        build_outcome(confidence: 0.3, correctness: "incorrect")
      ]

      stats = OutcomeProcessor.calibration_stats(outcomes)

      assert stats.total_outcomes == 5
      assert stats.overall_accuracy == 0.4
      assert stats.sample_size_sufficient == false

      # 0.8 bucket: 2/3 correct = 0.667 observed vs 0.8 predicted
      high_bucket = stats.buckets["0.8-0.9"]
      assert high_bucket.count == 3
      assert high_bucket.observed == 0.667
      assert high_bucket.delta < 0  # overconfident

      # 0.3 bucket: 0/2 correct = 0.0 observed vs 0.3 predicted
      low_bucket = stats.buckets["0.3-0.4"]
      assert low_bucket.count == 2
      assert low_bucket.observed == 0.0
    end

    test "handles empty outcomes" do
      stats = OutcomeProcessor.calibration_stats([])

      assert stats.total_outcomes == 0
      assert stats.overall_accuracy == 0.0
      assert stats.sample_size_sufficient == false
      assert stats.buckets == %{}
    end

    test "filters outcomes without correctness" do
      outcomes = [
        build_outcome(confidence: 0.7, correctness: "correct"),
        build_outcome(confidence: 0.7, correctness: nil)
      ]

      stats = OutcomeProcessor.calibration_stats(outcomes)

      # Only 1 outcome has correctness, but total_outcomes counts all
      assert stats.total_outcomes == 2
    end

    test "marks sufficient sample size at 30+" do
      outcomes = for _ <- 1..30, do: build_outcome(confidence: 0.5, correctness: "correct")

      stats = OutcomeProcessor.calibration_stats(outcomes)

      assert stats.sample_size_sufficient == true
      assert stats.overall_accuracy == 1.0
    end
  end

  describe "verdict_metrics/1" do
    test "computes per-verdict precision and recall" do
      outcomes = [
        build_outcome(verdict: "proceed", correctness: "correct"),
        build_outcome(verdict: "proceed", correctness: "correct"),
        build_outcome(verdict: "proceed", correctness: "incorrect"),
        build_outcome(verdict: "caution", correctness: "correct"),
        build_outcome(verdict: "caution", correctness: "incorrect"),
        build_outcome(verdict: "halt", correctness: "correct")
      ]

      metrics = OutcomeProcessor.verdict_metrics(outcomes)

      assert metrics["proceed"].support == 3
      assert metrics["proceed"].precision == 0.667
      assert metrics["caution"].support == 2
      assert metrics["halt"].support == 1
      assert metrics["halt"].precision == 1.0
    end

    test "handles empty outcomes" do
      assert OutcomeProcessor.verdict_metrics([]) == %{}
    end
  end

  describe "confusion_matrix/1" do
    test "builds verdict confusion matrix" do
      outcomes = [
        build_outcome(verdict: "proceed", correctness: "correct"),
        build_outcome(verdict: "proceed", correctness: "incorrect"),
        build_outcome(verdict: "halt", correctness: "correct")
      ]

      matrix = OutcomeProcessor.confusion_matrix(outcomes)

      assert matrix["proceed"].correct == 1
      assert matrix["proceed"].incorrect == 1
      assert matrix["proceed"].accuracy == 0.5
      assert matrix["halt"].correct == 1
      assert matrix["halt"].accuracy == 1.0
    end
  end

  describe "brier_score/1" do
    test "computes Brier score" do
      outcomes = [
        build_outcome(confidence: 0.9, correctness: "correct"),
        build_outcome(confidence: 0.2, correctness: "incorrect")
      ]

      score = OutcomeProcessor.brier_score(outcomes)
      # (0.9 - 1)^2 = 0.01, (0.2 - 0)^2 = 0.04, mean = 0.025
      assert score == 0.025
    end

    test "perfect calibration returns 0.0 for correct predictions" do
      outcomes = [
        build_outcome(confidence: 1.0, correctness: "correct"),
        build_outcome(confidence: 0.0, correctness: "incorrect")
      ]

      assert OutcomeProcessor.brier_score(outcomes) == 0.0
    end

    test "handles empty list" do
      assert OutcomeProcessor.brier_score([]) == 0.0
    end
  end

  # --- Helpers ---

  defp build_outcome(opts) do
    %{
      decision_case_id: Ecto.UUID.generate(),
      recommended_confidence: Keyword.get(opts, :confidence, 0.5),
      recommended_verdict: Keyword.get(opts, :verdict, "proceed"),
      correctness: Keyword.get(opts, :correctness, "correct"),
      actual_outcome: "test",
      human_decision: "accepted"
    }
  end
end
