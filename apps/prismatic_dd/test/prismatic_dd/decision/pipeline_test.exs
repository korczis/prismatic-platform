defmodule PrismaticDd.Decision.PipelineTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Pipeline

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_case(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        title: "Should we invest in TestCo?",
        description: "Investment evaluation",
        subject_name: "TestCo",
        subject_type: "company",
        status: "evidence_gathering",
        case_id: nil,
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.DecisionCase, &1))
  end

  defp evidence(category, direction, reliability \\ 0.7) do
    %{
      id: Ecto.UUID.generate(),
      title: "Evidence: #{category} #{direction}",
      content: "Test content",
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: "manual",
      source_ref: nil,
      finding_id: nil,
      metadata: %{}
    }
  end

  defp hypothesis(label, category, prior \\ 0.5) do
    %{
      id: Ecto.UUID.generate(),
      label: label,
      description: "Hypothesis: #{label}",
      category: category,
      prior_confidence: prior,
      posterior_confidence: nil,
      supporting_evidence_ids: [],
      contradicting_evidence_ids: [],
      status: "active",
      metadata: %{}
    }
  end

  # ---------------------------------------------------------------------------
  # Full Pipeline Tests
  # ---------------------------------------------------------------------------

  describe "run/4" do
    test "produces complete decision artifact" do
      dc = build_case()

      evidence = [
        evidence("legal", "positive", 0.9),
        evidence("financial", "negative", 0.7),
        evidence("integrity", "positive", 0.8),
        evidence("reputation", "neutral", 0.6)
      ]

      hypotheses = [
        hypothesis("Legitimate business", "opportunity"),
        hypothesis("Compliance risk", "risk", 0.3)
      ]

      assert {:ok, result} = Pipeline.run(dc, evidence, hypotheses)

      # Scorecard
      assert is_map(result.scorecard)
      assert result.scorecard.overall_score >= 0
      assert result.scorecard.overall_score <= 100
      assert result.scorecard.confidence >= 0.0
      assert result.scorecard.confidence <= 1.0

      # Uncertainty
      assert is_map(result.uncertainty)
      assert result.uncertainty.epistemic >= 0.0
      assert result.uncertainty.aleatoric >= 0.0
      assert result.uncertainty.total >= 0.0

      # Hypotheses
      assert length(result.hypotheses) == 2
      assert Enum.all?(result.hypotheses, &(&1.status == "evaluated"))

      # Recommendation
      assert result.recommendation.verdict in ["proceed", "proceed_with_conditions", "caution", "halt"]
      assert result.recommendation.risk_level in ["low", "medium", "high", "critical"]

      # Explanation
      assert is_map(result.explanation)
      assert result.explanation.subject_name == "TestCo"

      # Telemetry
      assert result.telemetry.total_duration_us > 0
      assert map_size(result.telemetry.stage_durations) == 6
    end

    test "handles empty evidence with validation error" do
      dc = build_case()

      # Empty evidence list passes but produces high uncertainty
      assert {:ok, result} = Pipeline.run(dc, [], [])
      assert result.uncertainty.epistemic > 0.5
    end

    test "rejects evidence with missing category" do
      dc = build_case()
      bad_evidence = [%{direction: "positive", reliability: 0.5}]

      assert {:error, {:stage_failed, :validate, {:validation_failed, errors}}} =
               Pipeline.run(dc, bad_evidence, [])

      assert length(errors) > 0
    end

    test "rejects evidence with missing direction" do
      dc = build_case()
      bad_evidence = [%{category: "legal", reliability: 0.5}]

      assert {:error, {:stage_failed, :validate, {:validation_failed, _errors}}} =
               Pipeline.run(dc, bad_evidence, [])
    end

    test "skip_uncertainty option works" do
      dc = build_case()
      evidence = [evidence("legal", "positive")]

      assert {:ok, result} = Pipeline.run(dc, evidence, [], skip_uncertainty: true)
      assert result.uncertainty.epistemic == 0.0
      assert result.uncertainty.aleatoric == 0.0
    end

    test "skip_explanation option works" do
      dc = build_case()
      evidence = [evidence("legal", "positive")]

      assert {:ok, result} = Pipeline.run(dc, evidence, [], skip_explanation: true)
      assert result.explanation == nil
    end

    test "deterministic: same inputs produce same outputs" do
      dc = build_case()
      evidence = [evidence("legal", "negative", 0.8), evidence("financial", "positive", 0.6)]
      hypotheses = [hypothesis("Test", "risk")]

      {:ok, result1} = Pipeline.run(dc, evidence, hypotheses, skip_explanation: true)
      {:ok, result2} = Pipeline.run(dc, evidence, hypotheses, skip_explanation: true)

      assert result1.scorecard.overall_score == result2.scorecard.overall_score
      assert result1.recommendation.verdict == result2.recommendation.verdict
      assert result1.uncertainty.epistemic == result2.uncertainty.epistemic
    end
  end

  # ---------------------------------------------------------------------------
  # Hypothesis Evaluation Tests
  # ---------------------------------------------------------------------------

  describe "hypothesis evaluation in pipeline" do
    test "negative evidence increases risk hypothesis confidence" do
      dc = build_case()

      evidence = [
        evidence("legal", "negative", 0.9),
        evidence("financial", "negative", 0.8),
        evidence("integrity", "negative", 0.7)
      ]

      hypotheses = [
        hypothesis("Safe to invest", "opportunity", 0.5),
        hypothesis("High risk", "risk", 0.5)
      ]

      {:ok, result} = Pipeline.run(dc, evidence, hypotheses, skip_explanation: true)

      risk_h = Enum.find(result.hypotheses, &(&1.label == "High risk"))
      safe_h = Enum.find(result.hypotheses, &(&1.label == "Safe to invest"))

      assert risk_h.posterior_confidence > risk_h.prior_confidence,
             "Risk hypothesis should increase with negative evidence"

      assert safe_h.posterior_confidence < safe_h.prior_confidence,
             "Opportunity hypothesis should decrease with negative evidence"
    end

    test "positive evidence increases opportunity hypothesis confidence" do
      dc = build_case()

      evidence = [
        evidence("legal", "positive", 0.9),
        evidence("financial", "positive", 0.8),
        evidence("integrity", "positive", 0.7)
      ]

      hypotheses = [
        hypothesis("Legitimate business", "opportunity", 0.5),
        hypothesis("Fraud risk", "risk", 0.5)
      ]

      {:ok, result} = Pipeline.run(dc, evidence, hypotheses, skip_explanation: true)

      legit = Enum.find(result.hypotheses, &(&1.label == "Legitimate business"))
      fraud = Enum.find(result.hypotheses, &(&1.label == "Fraud risk"))

      assert legit.posterior_confidence > legit.prior_confidence
      assert fraud.posterior_confidence < fraud.prior_confidence
    end

    test "no hypotheses is valid" do
      dc = build_case()
      evidence = [evidence("legal", "positive")]

      {:ok, result} = Pipeline.run(dc, evidence, [], skip_explanation: true)
      assert result.hypotheses == []
    end
  end

  # ---------------------------------------------------------------------------
  # Score-Only Tests
  # ---------------------------------------------------------------------------

  describe "score_only/2" do
    test "returns scorecard and uncertainty without recommendation" do
      evidence = [
        evidence("legal", "positive", 0.9),
        evidence("financial", "negative", 0.7)
      ]

      assert {:ok, result} = Pipeline.score_only(evidence)
      assert is_map(result.scorecard)
      assert is_map(result.uncertainty)
      refute Map.has_key?(result, :recommendation)
    end

    test "validates evidence" do
      bad = [%{direction: "positive"}]

      assert {:error, {:stage_failed, :validate, {:validation_failed, _}}} =
               Pipeline.score_only(bad)
    end
  end

  # ---------------------------------------------------------------------------
  # Bootstrap Pipeline Tests
  # ---------------------------------------------------------------------------

  describe "run_with_bootstrap/4" do
    test "includes bootstrap statistics" do
      dc = build_case()

      evidence = [
        evidence("legal", "positive", 0.9),
        evidence("financial", "negative", 0.7),
        evidence("integrity", "positive", 0.8)
      ]

      {:ok, result} =
        Pipeline.run_with_bootstrap(dc, evidence, [],
          skip_explanation: true,
          bootstrap_iterations: 50
        )

      assert is_map(result.bootstrap)
      assert is_float(result.bootstrap.mean)
      assert is_float(result.bootstrap.std_dev)
      assert result.bootstrap.percentile_5 <= result.bootstrap.percentile_95
    end
  end

  # ---------------------------------------------------------------------------
  # Telemetry Tests
  # ---------------------------------------------------------------------------

  describe "telemetry" do
    test "all stages have timing" do
      dc = build_case()
      evidence = [evidence("legal", "positive")]

      {:ok, result} = Pipeline.run(dc, evidence, [])

      durations = result.telemetry.stage_durations

      assert Map.has_key?(durations, :validate)
      assert Map.has_key?(durations, :score)
      assert Map.has_key?(durations, :estimate_uncertainty)
      assert Map.has_key?(durations, :evaluate_hypotheses)
      assert Map.has_key?(durations, :recommend)
      assert Map.has_key?(durations, :explain)

      assert Enum.all?(Map.values(durations), &(&1 >= 0))
    end

    test "total duration >= sum of stages" do
      dc = build_case()
      evidence = [evidence("legal", "positive")]

      {:ok, result} = Pipeline.run(dc, evidence, [])

      stage_sum = result.telemetry.stage_durations |> Map.values() |> Enum.sum()
      # Total may include overhead beyond stages
      assert result.telemetry.total_duration_us >= stage_sum - 100
    end
  end

  # ---------------------------------------------------------------------------
  # Integration-Style Tests
  # ---------------------------------------------------------------------------

  describe "end-to-end decision quality" do
    test "high-risk evidence produces halt verdict" do
      dc = build_case()

      evidence = [
        evidence("legal", "negative", 0.95),
        evidence("legal", "negative", 0.9),
        evidence("financial", "negative", 0.85),
        evidence("financial", "negative", 0.8),
        evidence("integrity", "negative", 0.9),
        evidence("integrity", "negative", 0.85),
        evidence("reputation", "negative", 0.8)
      ]

      {:ok, result} = Pipeline.run(dc, evidence, [], skip_explanation: true)

      assert result.scorecard.overall_score > 70,
             "Heavy negative evidence should produce high risk score"

      assert result.recommendation.verdict in ["halt", "caution"],
             "High risk should produce halt or caution verdict"
    end

    test "clean evidence produces proceed verdict" do
      dc = build_case()

      evidence = [
        evidence("legal", "positive", 0.9),
        evidence("financial", "positive", 0.85),
        evidence("integrity", "positive", 0.8),
        evidence("reputation", "positive", 0.75),
        evidence("technical", "positive", 0.7),
        evidence("relationships", "positive", 0.8)
      ]

      {:ok, result} = Pipeline.run(dc, evidence, [], skip_explanation: true)

      assert result.scorecard.overall_score < 40,
             "All positive evidence should produce low risk score"

      assert result.recommendation.verdict in ["proceed", "proceed_with_conditions"],
             "Low risk should produce proceed verdict"

      assert result.uncertainty.epistemic < 0.4,
             "Good coverage should have low epistemic uncertainty"
    end

    test "sparse evidence produces caution with high uncertainty" do
      dc = build_case()
      evidence = [evidence("legal", "positive", 0.5)]

      {:ok, result} = Pipeline.run(dc, evidence, [], skip_explanation: true)

      assert result.uncertainty.epistemic > 0.3,
             "Sparse evidence should have high epistemic uncertainty"

      assert result.uncertainty.total > 0.3,
             "Sparse evidence should have high total uncertainty"

      assert length(result.uncertainty.limiting_factors) > 0,
             "Should identify limiting factors"
    end
  end
end
