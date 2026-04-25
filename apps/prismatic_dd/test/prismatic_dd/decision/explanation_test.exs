defmodule PrismaticDd.Decision.ExplanationTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Explanation

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_case(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        title: "Should we invest in Acme Corp?",
        description: "Investment evaluation",
        subject_name: "Acme Corp",
        subject_type: "company",
        status: "decided",
        case_id: nil,
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.DecisionCase, &1))
  end

  defp build_scorecard(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        version: 1,
        engine_version: "1.0.0",
        scoring_hash: "abc123",
        legal_compliance_score: 20,
        financial_operational_score: 35,
        integrity_transparency_score: 15,
        evidence_completeness_score: 45,
        legal_weight: 0.30,
        financial_weight: 0.25,
        integrity_weight: 0.25,
        evidence_weight: 0.20,
        overall_score: 27,
        confidence: 0.72,
        contradiction_index: 0.08,
        evidence_coverage: 0.65,
        dimension_details: %{
          "legal_compliance" => %{"count" => 4},
          "financial_operational" => %{"count" => 3},
          "integrity_transparency" => %{"count" => 2},
          "evidence_completeness" => %{"count" => 0}
        },
        top_drivers: [%{"title" => "Company registration valid"}],
        missing_evidence: ["technical", "relationships"],
        contradictions: []
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.ScoreCard, &1))
  end

  defp build_recommendation(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        score_card_id: nil,
        verdict: "proceed",
        confidence: 0.72,
        risk_level: "low",
        summary: "Entity appears suitable for transaction.",
        top_drivers: [],
        counter_evidence: [],
        what_would_change: [],
        missing_critical: [],
        selected_hypothesis_id: nil,
        hypothesis_ranking: [],
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.Recommendation, &1))
  end

  defp build_evidence(title, category, direction, reliability \\ 0.7) do
    struct!(PrismaticDd.Schemas.EvidenceItem, %{
      id: Ecto.UUID.generate(),
      decision_case_id: Ecto.UUID.generate(),
      title: title,
      content: "Evidence content for #{title}",
      category: category,
      source_type: "manual",
      source_ref: nil,
      reliability: reliability,
      direction: direction,
      finding_id: nil,
      metadata: %{}
    })
  end

  defp build_hypothesis(label, category, prior, posterior, overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        label: label,
        description: "Hypothesis: #{label}",
        category: category,
        prior_confidence: prior,
        posterior_confidence: posterior,
        supporting_evidence_ids: [],
        contradicting_evidence_ids: [],
        status: "evaluated",
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.HypothesisRecord, &1))
  end

  # ---------------------------------------------------------------------------
  # Core Explanation Tests
  # ---------------------------------------------------------------------------

  describe "explain/5" do
    test "produces complete explanation with all sections" do
      dc = build_case()
      scorecard = build_scorecard()
      recommendation = build_recommendation()

      evidence = [
        build_evidence("Valid registration", "legal", "positive", 0.9),
        build_evidence("Tax arrears", "financial", "negative", 0.8),
        build_evidence("Good reputation", "reputation", "positive", 0.6)
      ]

      hypotheses = [
        build_hypothesis("Legitimate business", "opportunity", 0.5, 0.7),
        build_hypothesis("Compliance risk", "risk", 0.3, 0.2)
      ]

      explanation = Explanation.explain(dc, scorecard, recommendation, evidence, hypotheses)

      assert explanation.decision_case_id == dc.id
      assert explanation.subject_name == "Acme Corp"
      assert explanation.verdict == "proceed"
      assert explanation.risk_level == "low"
      assert explanation.overall_score == 27
      assert explanation.confidence == 0.72

      assert is_binary(explanation.summary)
      assert length(explanation.evidence_chain) == 3
      assert length(explanation.scoring_trace) == 4
      assert length(explanation.hypothesis_trace) == 2
      assert is_map(explanation.confidence_derivation)
      assert is_list(explanation.counterfactuals)
      assert %DateTime{} = explanation.generated_at
    end

    test "handles nil scorecard gracefully" do
      dc = build_case()
      explanation = Explanation.explain(dc, nil, nil, [], [])

      assert explanation.verdict == "pending"
      assert explanation.overall_score == 0
      assert explanation.confidence == 0.0
      assert length(explanation.scoring_trace) == 4
      assert Enum.all?(explanation.scoring_trace, &(&1.score == 0))
    end

    test "handles empty evidence and hypotheses" do
      dc = build_case()
      scorecard = build_scorecard()
      recommendation = build_recommendation()

      explanation = Explanation.explain(dc, scorecard, recommendation, [], [])

      assert explanation.evidence_chain == []
      assert explanation.hypothesis_trace == []
      assert is_binary(explanation.summary)
    end
  end

  # ---------------------------------------------------------------------------
  # Evidence Chain Tests
  # ---------------------------------------------------------------------------

  describe "evidence chain" do
    test "classifies evidence impact correctly" do
      dc = build_case()
      scorecard = build_scorecard(%{top_drivers: [%{"title" => "Tax arrears"}]})
      recommendation = build_recommendation()

      evidence = [
        build_evidence("Tax arrears", "financial", "negative", 0.9),
        build_evidence("Clean record", "legal", "positive", 0.6),
        build_evidence("Minor note", "general", "neutral", 0.3)
      ]

      explanation = Explanation.explain(dc, scorecard, recommendation, evidence, [])

      # Tax arrears is in top_drivers -> :high
      tax = Enum.find(explanation.evidence_chain, &(&1.title == "Tax arrears"))
      assert tax.impact == :high

      # Minor note has low reliability -> :low
      minor = Enum.find(explanation.evidence_chain, &(&1.title == "Minor note"))
      assert minor.impact == :low
    end

    test "sorts evidence by impact (high first)" do
      dc = build_case()
      scorecard = build_scorecard(%{top_drivers: [%{"title" => "Critical finding"}]})
      recommendation = build_recommendation()

      evidence = [
        build_evidence("Low impact", "general", "neutral", 0.3),
        build_evidence("Critical finding", "legal", "negative", 0.9),
        build_evidence("Medium impact", "financial", "positive", 0.6)
      ]

      explanation = Explanation.explain(dc, scorecard, recommendation, evidence, [])

      impacts = Enum.map(explanation.evidence_chain, & &1.impact)
      assert hd(impacts) == :high
      assert List.last(impacts) == :low
    end

    test "maps categories to correct dimensions" do
      dc = build_case()
      scorecard = build_scorecard()

      evidence = [
        build_evidence("Legal item", "legal", "positive"),
        build_evidence("Financial item", "financial", "negative"),
        build_evidence("Reputation item", "reputation", "positive")
      ]

      explanation = Explanation.explain(dc, scorecard, nil, evidence, [])

      legal = Enum.find(explanation.evidence_chain, &(&1.category == "legal"))
      assert "legal_compliance" in legal.affected_dimensions

      financial = Enum.find(explanation.evidence_chain, &(&1.category == "financial"))
      assert "financial_operational" in financial.affected_dimensions

      reputation = Enum.find(explanation.evidence_chain, &(&1.category == "reputation"))
      assert "integrity_transparency" in reputation.affected_dimensions
    end
  end

  # ---------------------------------------------------------------------------
  # Scoring Trace Tests
  # ---------------------------------------------------------------------------

  describe "scoring trace" do
    test "includes all four dimensions" do
      dc = build_case()
      scorecard = build_scorecard()

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      dimensions = Enum.map(explanation.scoring_trace, & &1.dimension)
      assert "legal_compliance" in dimensions
      assert "financial_operational" in dimensions
      assert "integrity_transparency" in dimensions
      assert "evidence_completeness" in dimensions
    end

    test "computes weighted contributions correctly" do
      dc = build_case()

      scorecard =
        build_scorecard(%{
          legal_compliance_score: 40,
          legal_weight: 0.30
        })

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      legal = Enum.find(explanation.scoring_trace, &(&1.dimension == "legal_compliance"))
      assert legal.weighted_contribution == 12.0
    end

    test "classifies drivers correctly" do
      dc = build_case()

      scorecard =
        build_scorecard(%{
          legal_compliance_score: 70,
          financial_operational_score: 20,
          integrity_transparency_score: 50,
          evidence_completeness_score: 50,
          dimension_details: %{
            "legal_compliance" => %{"count" => 3},
            "financial_operational" => %{"count" => 2},
            "integrity_transparency" => %{"count" => 1},
            "evidence_completeness" => %{"count" => 0}
          }
        })

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      legal = Enum.find(explanation.scoring_trace, &(&1.dimension == "legal_compliance"))
      assert legal.driver == :negative_evidence

      financial = Enum.find(explanation.scoring_trace, &(&1.dimension == "financial_operational"))
      assert financial.driver == :positive_evidence

      evidence = Enum.find(explanation.scoring_trace, &(&1.dimension == "evidence_completeness"))
      assert evidence.driver == :no_evidence
    end
  end

  # ---------------------------------------------------------------------------
  # Hypothesis Trace Tests
  # ---------------------------------------------------------------------------

  describe "hypothesis trace" do
    test "sorts by posterior confidence descending" do
      dc = build_case()

      hypotheses = [
        build_hypothesis("Low confidence", "risk", 0.5, 0.2),
        build_hypothesis("High confidence", "opportunity", 0.5, 0.8),
        build_hypothesis("Mid confidence", "neutral", 0.5, 0.5)
      ]

      explanation = Explanation.explain(dc, nil, nil, [], hypotheses)

      labels = Enum.map(explanation.hypothesis_trace, & &1.label)
      assert labels == ["High confidence", "Mid confidence", "Low confidence"]
    end

    test "includes supporting and contradicting counts" do
      dc = build_case()

      hypotheses = [
        build_hypothesis("Test", "risk", 0.5, 0.7, %{
          supporting_evidence_ids: [Ecto.UUID.generate(), Ecto.UUID.generate()],
          contradicting_evidence_ids: [Ecto.UUID.generate()]
        })
      ]

      explanation = Explanation.explain(dc, nil, nil, [], hypotheses)

      h = hd(explanation.hypothesis_trace)
      assert h.supporting_count == 2
      assert h.contradicting_count == 1
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence Derivation Tests
  # ---------------------------------------------------------------------------

  describe "confidence derivation" do
    test "identifies limiting factor as low coverage" do
      dc = build_case()
      scorecard = build_scorecard(%{evidence_coverage: 0.2, confidence: 0.3})

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      assert explanation.confidence_derivation.limiting_factor =~ "Low evidence coverage"
    end

    test "identifies limiting factor as high contradiction" do
      dc = build_case()
      scorecard = build_scorecard(%{evidence_coverage: 0.8, contradiction_index: 0.5, confidence: 0.5})

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      assert explanation.confidence_derivation.limiting_factor =~ "High contradiction"
    end

    test "reports no limiting factor when well-supported" do
      dc = build_case()
      scorecard = build_scorecard(%{evidence_coverage: 0.8, contradiction_index: 0.05, confidence: 0.75})

      explanation = Explanation.explain(dc, scorecard, nil, [], [])

      assert explanation.confidence_derivation.limiting_factor =~ "None"
    end
  end

  # ---------------------------------------------------------------------------
  # Counterfactual Tests
  # ---------------------------------------------------------------------------

  describe "counterfactuals" do
    test "generates counterfactuals for proceed verdict" do
      dc = build_case()
      scorecard = build_scorecard(%{overall_score: 25, evidence_coverage: 0.7})
      recommendation = build_recommendation(%{verdict: "proceed"})

      explanation = Explanation.explain(dc, scorecard, recommendation, [], [])

      assert explanation.counterfactuals != []
      scenarios = Enum.map(explanation.counterfactuals, & &1.scenario)
      assert Enum.any?(scenarios, &(&1 =~ "negative legal"))
    end

    test "generates counterfactuals for halt verdict" do
      dc = build_case()
      scorecard = build_scorecard(%{overall_score: 80, top_drivers: [%{"title" => "Major risk"}]})
      recommendation = build_recommendation(%{verdict: "halt"})

      explanation = Explanation.explain(dc, scorecard, recommendation, [], [])

      scenarios = Enum.map(explanation.counterfactuals, & &1.scenario)
      assert Enum.any?(scenarios, &(&1 =~ "Resolution"))
    end

    test "adds coverage counterfactual when evidence is sparse" do
      dc = build_case()
      scorecard = build_scorecard(%{evidence_coverage: 0.3, missing_evidence: ["legal", "financial"]})
      recommendation = build_recommendation(%{verdict: "caution"})

      explanation = Explanation.explain(dc, scorecard, recommendation, [], [])

      scenarios = Enum.map(explanation.counterfactuals, & &1.scenario)
      assert Enum.any?(scenarios, &(&1 =~ "Complete evidence"))
    end

    test "empty when no scorecard or recommendation" do
      dc = build_case()
      explanation = Explanation.explain(dc, nil, nil, [], [])

      assert explanation.counterfactuals == []
    end
  end

  # ---------------------------------------------------------------------------
  # Text Output Tests
  # ---------------------------------------------------------------------------

  describe "to_text/1" do
    test "produces readable text with all sections" do
      dc = build_case()
      scorecard = build_scorecard()
      recommendation = build_recommendation()

      evidence = [
        build_evidence("Valid registration", "legal", "positive", 0.9),
        build_evidence("Tax issue", "financial", "negative", 0.8)
      ]

      hypotheses = [
        build_hypothesis("Legitimate", "opportunity", 0.5, 0.7),
        build_hypothesis("Risk case", "risk", 0.3, 0.2)
      ]

      explanation = Explanation.explain(dc, scorecard, recommendation, evidence, hypotheses)
      text = Explanation.to_text(explanation)

      assert is_binary(text)
      assert text =~ "Decision Explanation: Acme Corp"
      assert text =~ "PROCEED"
      assert text =~ "Evidence Chain"
      assert text =~ "Scoring Breakdown"
      assert text =~ "Hypothesis Analysis"
      assert text =~ "Confidence Derivation"
      assert text =~ "What Would Change"
    end

    test "handles empty explanation gracefully" do
      dc = build_case()
      explanation = Explanation.explain(dc, nil, nil, [], [])
      text = Explanation.to_text(explanation)

      assert is_binary(text)
      assert text =~ "PENDING"
      assert text =~ "No evidence items"
      assert text =~ "No hypotheses evaluated"
    end
  end

  # ---------------------------------------------------------------------------
  # Narrative Summary Tests
  # ---------------------------------------------------------------------------

  describe "narrative summary" do
    test "includes evidence counts and subject info" do
      dc = build_case(%{subject_name: "TestCo", subject_type: "company"})
      scorecard = build_scorecard(%{overall_score: 40, confidence: 0.6})
      recommendation = build_recommendation(%{verdict: "caution"})

      evidence = [
        build_evidence("A", "legal", "positive"),
        build_evidence("B", "financial", "negative"),
        build_evidence("C", "integrity", "negative")
      ]

      explanation = Explanation.explain(dc, scorecard, recommendation, evidence, [])

      assert explanation.summary =~ "3 evidence items"
      assert explanation.summary =~ "TestCo"
      assert explanation.summary =~ "company"
      assert explanation.summary =~ "caution"
    end
  end
end
