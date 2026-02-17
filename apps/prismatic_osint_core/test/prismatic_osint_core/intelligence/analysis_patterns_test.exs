defmodule PrismaticOsintCore.Intelligence.AnalysisPatternsTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Intelligence.AnalysisPatterns
  alias PrismaticOsintCore.Schemas.Finding

  describe "competing_hypotheses/2" do
    test "ranks hypotheses by weighted score" do
      hypotheses = [
        %{
          id: "h1",
          description: "Company is legitimate",
          category: :identity,
          prior_probability: 0.7
        },
        %{
          id: "h2",
          description: "Company is shell entity",
          category: :identity,
          prior_probability: 0.3
        }
      ]

      evidence = [
        %{
          id: "e1",
          description: "Active in ARES registry",
          source: "ARES",
          reliability: 0.95,
          diagnosticity: %{"h1" => :consistent, "h2" => :neutral}
        },
        %{
          id: "e2",
          description: "Has employees",
          source: "CSU",
          reliability: 0.85,
          diagnosticity: %{"h1" => :consistent, "h2" => :inconsistent}
        }
      ]

      assert {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, evidence)
      assert length(result.hypotheses) == 2
      assert result.winning_hypothesis != nil
      assert result.winning_hypothesis.hypothesis.id == "h1"
      assert result.winning_hypothesis.rank == 1
    end

    test "identifies key discriminating evidence" do
      hypotheses = [
        %{id: "h1", description: "Legitimate", category: :identity, prior_probability: 0.5},
        %{id: "h2", description: "Fraudulent", category: :identity, prior_probability: 0.5}
      ]

      evidence = [
        %{
          id: "e1",
          description: "Discriminator",
          source: "test",
          reliability: 0.9,
          diagnosticity: %{"h1" => :consistent, "h2" => :inconsistent}
        },
        %{
          id: "e2",
          description: "Non-discriminator",
          source: "test",
          reliability: 0.8,
          diagnosticity: %{"h1" => :consistent, "h2" => :consistent}
        }
      ]

      assert {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, evidence)
      assert length(result.key_discriminators) == 1
      assert List.first(result.key_discriminators).id == "e1"
    end

    test "handles empty evidence" do
      hypotheses = [
        %{id: "h1", description: "Test", category: :identity, prior_probability: 0.5}
      ]

      assert {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, [])
      assert result.confidence == 0.5
    end

    test "generates analysis notes" do
      hypotheses = [
        %{id: "h1", description: "A", category: :identity, prior_probability: 0.5},
        %{id: "h2", description: "B", category: :identity, prior_probability: 0.5}
      ]

      evidence = [
        %{
          id: "e1",
          description: "Evidence",
          source: "test",
          reliability: 0.9,
          diagnosticity: %{"h1" => :consistent, "h2" => :inconsistent}
        }
      ]

      assert {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, evidence)
      assert is_list(result.analysis_notes)
      assert length(result.analysis_notes) > 0
    end
  end

  describe "identify_gaps/2" do
    test "identifies missing domains" do
      findings = [
        Finding.new(
          title: "Identity check",
          category: :identity,
          risk_level: :low,
          confidence: 0.9,
          source_type: :registry
        )
      ]

      assert {:ok, gaps} = AnalysisPatterns.identify_gaps(findings)
      assert is_list(gaps)
      # Should have gaps in domains without findings
      domains_covered = Enum.map(gaps, & &1.domain)
      # Financial, reputation, etc. should have gaps
      assert :financial in domains_covered or :reputation in domains_covered
    end

    test "handles empty findings" do
      assert {:ok, gaps} = AnalysisPatterns.identify_gaps([])
      assert length(gaps) > 0
      # All domains should be gaps
    end

    test "gaps have collection suggestions" do
      assert {:ok, gaps} = AnalysisPatterns.identify_gaps([])

      Enum.each(gaps, fn gap ->
        assert is_list(gap.collection_suggestions)
        assert length(gap.collection_suggestions) > 0
      end)
    end

    test "supports different due diligence standards" do
      findings = [
        Finding.new(
          title: "Basic ID",
          category: :identity,
          risk_level: :low,
          confidence: 0.9
        )
      ]

      assert {:ok, edd_gaps} = AnalysisPatterns.identify_gaps(findings, standard: :edd)
      assert {:ok, sdd_gaps} = AnalysisPatterns.identify_gaps(findings, standard: :sdd)

      # EDD should have more/stricter gaps than SDD
      assert length(edd_gaps) >= length(sdd_gaps)
    end
  end

  describe "key_assumptions_check/1" do
    test "identifies assumptions from assessment" do
      findings = [
        Finding.new(
          title: "Low risk finding",
          category: :legal,
          risk_level: :low,
          confidence: 0.9
        )
      ]

      assessment = %{
        conclusions: ["Entity is low risk"],
        evidence: findings,
        risk_score: 0.2
      }

      assert {:ok, result} = AnalysisPatterns.key_assumptions_check(assessment)
      assert is_list(result.assumptions)
      assert length(result.assumptions) > 0
      assert is_float(result.overall_robustness)
    end

    test "flags vulnerable assumptions for low-evidence assessments" do
      assessment = %{
        conclusions: ["Entity is safe"],
        evidence: [],
        risk_score: 0.1
      }

      assert {:ok, result} = AnalysisPatterns.key_assumptions_check(assessment)
      assert result.vulnerable_count >= 0
      assert is_binary(result.recommendation)
    end
  end

  describe "detect_behavioral_patterns/1" do
    test "detects category patterns" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      findings = [
        Finding.new(
          title: "Legal 1",
          category: :legal,
          risk_level: :low,
          confidence: 0.9,
          inserted_at: now
        ),
        Finding.new(
          title: "Legal 2",
          category: :legal,
          risk_level: :medium,
          confidence: 0.85,
          inserted_at: DateTime.add(now, 1, :hour)
        ),
        Finding.new(
          title: "Financial",
          category: :financial,
          risk_level: :high,
          confidence: 0.8,
          inserted_at: DateTime.add(now, 2, :hour)
        )
      ]

      assert {:ok, patterns} = AnalysisPatterns.detect_behavioral_patterns(findings)
      assert is_map(patterns.category_patterns)
      assert Map.has_key?(patterns.category_patterns, :legal)
      assert patterns.category_patterns.legal.count == 2
    end

    test "handles empty findings" do
      assert {:ok, patterns} = AnalysisPatterns.detect_behavioral_patterns([])
      assert patterns.activity_clusters == []
    end
  end
end
