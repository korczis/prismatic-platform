defmodule PrismaticDd.Report.TransformerTest do
  @moduledoc """
  Tests for the NBS Report data transformer.

  Validates all public transformation functions with various input shapes,
  edge cases (nil, empty, missing keys), and atomization logic.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Report.Transformer

  doctest PrismaticDd.Report.Transformer

  # ---------------------------------------------------------------------------
  # to_report_assigns/1
  # ---------------------------------------------------------------------------

  describe "to_report_assigns/1" do
    test "returns error for nil" do
      assert {:error, :not_found} = Transformer.to_report_assigns(nil)
    end

    test "returns ok with minimal case" do
      dc = %{
        id: "case-1",
        title: "Test Case",
        subject_name: "Acme Corp",
        subject_type: "company",
        evidence_items: [],
        hypotheses: [],
        score_cards: [],
        recommendations: []
      }

      assert {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.case_id == "case-1"
      assert assigns.subject == "Acme Corp"
      assert assigns.report_title == "NO BULLSHIT REPORT"
      assert assigns.verdict == :caution
      assert assigns.overall_score == 100
      assert assigns.confidence == 0
    end

    test "handles nil association fields gracefully" do
      dc = %{
        id: "case-2",
        title: nil,
        subject_name: nil,
        subject_type: nil
      }

      assert {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.subject == "Unknown Subject"
      assert assigns.subject_type == "company"
      assert assigns.report_subtitle == "DD ANALYSIS"
    end

    test "computes inverted score from scorecard" do
      dc = %{
        id: "case-3",
        title: "Test",
        subject_name: "Test Corp",
        subject_type: "company",
        evidence_items: [],
        hypotheses: [],
        score_cards: [
          %{
            overall_score: 35,
            confidence: 0.82,
            dimension_details: %{},
            top_drivers: [],
            missing_evidence: [],
            contradictions: [],
            evidence_coverage: 0.6
          }
        ],
        recommendations: []
      }

      assert {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.overall_score == 65
      assert assigns.confidence == 82
    end

    test "extracts verdict from recommendation" do
      dc = %{
        id: "case-4",
        title: "Test",
        subject_name: "Test",
        subject_type: "company",
        evidence_items: [],
        hypotheses: [],
        score_cards: [],
        recommendations: [%{verdict: "halt", summary: "Critical issues", top_drivers: [], missing_critical: nil}]
      }

      assert {:ok, assigns} = Transformer.to_report_assigns(dc)
      assert assigns.verdict == :halt
      assert assigns.verdict_tagline == "Critical issues"
    end
  end

  # ---------------------------------------------------------------------------
  # categories/1
  # ---------------------------------------------------------------------------

  describe "categories/1" do
    test "marks covered categories" do
      evidence = [
        %{category: "legal"},
        %{category: "financial"},
        %{category: "legal"}
      ]

      cats = Transformer.categories(evidence)

      legal = Enum.find(cats, &(&1.label == "Legal"))
      financial = Enum.find(cats, &(&1.label == "Financial"))
      integrity = Enum.find(cats, &(&1.label == "Integrity"))

      assert legal.covered == true
      assert financial.covered == true
      assert integrity.covered == false
    end

    test "returns all 6 categories for empty evidence" do
      cats = Transformer.categories([])
      assert Enum.count(cats) == 6
      assert Enum.all?(cats, &(&1.covered == false))
    end
  end

  # ---------------------------------------------------------------------------
  # dimensions/1
  # ---------------------------------------------------------------------------

  describe "dimensions/1" do
    test "returns defaults for nil scorecard" do
      dims = Transformer.dimensions(nil)
      assert Enum.count(dims) == 4
      assert Enum.all?(dims, &(&1.score == 0))
    end

    test "extracts scores from dimension_details with string keys" do
      sc = %{
        dimension_details: %{
          "legal" => %{"score" => 42},
          "financial" => %{"score" => 65}
        }
      }

      dims = Transformer.dimensions(sc)
      legal = Enum.find(dims, &(&1.label =~ "Legal"))
      financial = Enum.find(dims, &(&1.label =~ "Financial"))

      assert legal.score == 42
      assert financial.score == 65
    end

    test "extracts scores from dimension_details with atom keys" do
      sc = %{
        dimension_details: %{
          "legal" => %{score: 33}
        }
      }

      dims = Transformer.dimensions(sc)
      legal = Enum.find(dims, &(&1.label =~ "Legal"))
      assert legal.score == 33
    end

    test "handles nil dimension_details" do
      sc = %{dimension_details: nil}
      dims = Transformer.dimensions(sc)
      assert Enum.all?(dims, &(&1.score == 0))
    end
  end

  # ---------------------------------------------------------------------------
  # top_drivers/2
  # ---------------------------------------------------------------------------

  describe "top_drivers/2" do
    test "returns empty for nil/nil" do
      assert Transformer.top_drivers(nil, nil) == []
    end

    test "extracts from recommendation with string keys" do
      rec = %{top_drivers: [%{"label" => "Driver A", "detail" => "Details A"}]}
      drivers = Transformer.top_drivers(rec, nil)

      assert [%{title: "Driver A", description: "Details A"}] = drivers
    end

    test "extracts from recommendation with atom keys" do
      rec = %{top_drivers: [%{label: "Driver B", detail: "Details B"}]}
      drivers = Transformer.top_drivers(rec, nil)

      assert [%{title: "Driver B", description: "Details B"}] = drivers
    end

    test "falls back to scorecard when recommendation has no drivers" do
      rec = %{top_drivers: nil}
      sc = %{top_drivers: [%{"label" => "SC Driver", "detail" => "SC Detail"}]}

      drivers = Transformer.top_drivers(rec, sc)
      assert [%{title: "SC Driver"}] = drivers
    end

    test "limits to 5 drivers" do
      rec = %{top_drivers: Enum.map(1..10, &%{"label" => "D#{&1}", "detail" => ""})}
      drivers = Transformer.top_drivers(rec, nil)
      assert Enum.count(drivers) == 5
    end
  end

  # ---------------------------------------------------------------------------
  # hypotheses/1
  # ---------------------------------------------------------------------------

  describe "hypotheses/1" do
    test "transforms hypothesis records" do
      hyps = [
        %{label: "H1", posterior_confidence: 0.8, prior_confidence: 0.5, status: "selected", category: "risk"},
        %{label: "H2", posterior_confidence: nil, prior_confidence: 0.3, status: "active", category: "opportunity"}
      ]

      result = Transformer.hypotheses(hyps)

      assert [h1, h2] = result
      assert h1.label == "H1"
      assert h1.confidence == 0.8
      assert h1.status == :selected
      assert h1.category == :risk

      assert h2.confidence == 0.3
      assert h2.status == :active
      assert h2.category == :opportunity
    end

    test "limits to 6 hypotheses" do
      hyps = Enum.map(1..10, &%{label: "H#{&1}", posterior_confidence: 0.5, prior_confidence: 0.5, status: "active"})
      result = Transformer.hypotheses(hyps)
      assert Enum.count(result) == 6
    end

    test "handles nil label" do
      hyps = [%{label: nil, posterior_confidence: 0.5, prior_confidence: 0.5, status: "active"}]
      [h] = Transformer.hypotheses(hyps)
      assert h.label == "Hypothesis"
    end
  end

  # ---------------------------------------------------------------------------
  # archetypes/1
  # ---------------------------------------------------------------------------

  describe "archetypes/1" do
    test "takes top 3 by posterior_confidence" do
      hyps = [
        %{label: "Low", posterior_confidence: 0.1, category: "risk", description: ""},
        %{label: "High", posterior_confidence: 0.9, category: "opportunity", description: ""},
        %{label: "Mid", posterior_confidence: 0.5, category: "integrity", description: ""},
        %{label: "Extra", posterior_confidence: 0.3, category: "operational", description: ""}
      ]

      result = Transformer.archetypes(hyps)
      assert Enum.count(result) == 3
      assert List.first(result).title == "HIGH"
    end

    test "assigns correct icons" do
      hyps = [%{label: "Test", posterior_confidence: 0.5, category: "risk", description: ""}]
      [arch] = Transformer.archetypes(hyps)
      assert arch.icon == "exclamation-triangle"
    end
  end

  # ---------------------------------------------------------------------------
  # strengths/1
  # ---------------------------------------------------------------------------

  describe "strengths/1" do
    test "filters positive evidence" do
      evidence = [
        %{direction: "positive", title: "Clean", content: ""},
        %{direction: "negative", title: "Bad", content: ""},
        %{direction: "positive", title: nil, content: "Fallback content"}
      ]

      result = Transformer.strengths(evidence)
      assert result == ["Clean", "Fallback content"]
    end

    test "limits to 8" do
      evidence = Enum.map(1..15, &%{direction: "positive", title: "S#{&1}", content: ""})
      assert Enum.count(Transformer.strengths(evidence)) == 8
    end
  end

  # ---------------------------------------------------------------------------
  # weaknesses/2
  # ---------------------------------------------------------------------------

  describe "weaknesses/2" do
    test "combines negative evidence and contradictions" do
      evidence = [
        %{direction: "negative", title: "Bad thing", content: ""},
        %{direction: "contradictory", title: "Contradiction", content: ""},
        %{direction: "positive", title: "Good", content: ""}
      ]

      scorecard = %{
        contradictions: [%{"description" => "SC contradiction"}]
      }

      result = Transformer.weaknesses(scorecard, evidence)
      assert "Bad thing" in result
      assert "Contradiction" in result
      assert "SC contradiction" in result
      refute "Good" in result
    end

    test "deduplicates" do
      evidence = [
        %{direction: "negative", title: "Same thing", content: ""},
        %{direction: "contradictory", title: "Same thing", content: ""}
      ]

      result = Transformer.weaknesses(nil, evidence)
      assert Enum.count(result) == 1
    end

    test "handles nil scorecard" do
      evidence = [%{direction: "negative", title: "Bad", content: ""}]
      result = Transformer.weaknesses(nil, evidence)
      assert result == ["Bad"]
    end
  end

  # ---------------------------------------------------------------------------
  # patterns/1
  # ---------------------------------------------------------------------------

  describe "patterns/1" do
    test "groups by category with counts" do
      evidence = [
        %{category: "legal"},
        %{category: "legal"},
        %{category: "financial"}
      ]

      result = Transformer.patterns(evidence)
      assert "Financial: 1 finding(s)" in result
      assert "Legal: 2 finding(s)" in result
    end

    test "returns empty for no evidence" do
      assert Transformer.patterns([]) == []
    end
  end

  # ---------------------------------------------------------------------------
  # missing_evidence/2
  # ---------------------------------------------------------------------------

  describe "missing_evidence/2" do
    test "merges from scorecard and recommendation" do
      sc = %{missing_evidence: ["Financial docs"]}
      rec = %{missing_critical: "UBO declaration"}

      result = Transformer.missing_evidence(sc, rec)
      assert "Financial docs" in result
      assert "UBO declaration" in result
    end

    test "handles nils" do
      assert Transformer.missing_evidence(nil, nil) == []
    end

    test "deduplicates" do
      sc = %{missing_evidence: ["Same"]}
      rec = %{missing_critical: "Same"}

      result = Transformer.missing_evidence(sc, rec)
      assert Enum.count(result) == 1
    end
  end

  # ---------------------------------------------------------------------------
  # stats/3
  # ---------------------------------------------------------------------------

  describe "stats/3" do
    test "computes stats from evidence and hypotheses" do
      evidence = [
        %{direction: "positive"},
        %{direction: "contradictory"},
        %{direction: "negative"}
      ]

      hyps = [%{}, %{}]
      sc = %{evidence_coverage: 0.75}

      result = Transformer.stats(evidence, hyps, sc)

      assert Enum.find(result, &(&1.label == "Evidence Items")).value == "3"
      assert Enum.find(result, &(&1.label == "Hypotheses")).value == "2"
      assert Enum.find(result, &(&1.label == "Coverage")).value == "75%"
      assert Enum.find(result, &(&1.label == "Contradictions")).value == "1"
    end

    test "shows N/A for nil scorecard" do
      result = Transformer.stats([], [], nil)
      coverage = Enum.find(result, &(&1.label == "Coverage"))
      assert coverage.value == "N/A"
    end
  end

  # ---------------------------------------------------------------------------
  # Atomizers
  # ---------------------------------------------------------------------------

  describe "atomize_verdict/1" do
    test "converts known string verdicts" do
      assert Transformer.atomize_verdict("proceed") == :proceed
      assert Transformer.atomize_verdict("proceed_with_conditions") == :proceed_with_conditions
      assert Transformer.atomize_verdict("caution") == :caution
      assert Transformer.atomize_verdict("halt") == :halt
    end

    test "preserves atom verdicts" do
      assert Transformer.atomize_verdict(:proceed) == :proceed
      assert Transformer.atomize_verdict(:halt) == :halt
    end

    test "defaults to caution for unknown" do
      assert Transformer.atomize_verdict("unknown") == :caution
      assert Transformer.atomize_verdict(42) == :caution
    end
  end

  describe "atomize_status/1" do
    test "converts known statuses" do
      assert Transformer.atomize_status("selected") == :selected
      assert Transformer.atomize_status("active") == :active
      assert Transformer.atomize_status("rejected") == :rejected
      assert Transformer.atomize_status("superseded") == :superseded
    end

    test "preserves atom statuses" do
      assert Transformer.atomize_status(:selected) == :selected
    end

    test "defaults to active" do
      assert Transformer.atomize_status("unknown") == :active
    end
  end

  describe "atomize_category/1" do
    test "converts known categories" do
      assert Transformer.atomize_category("risk") == :risk
      assert Transformer.atomize_category("opportunity") == :opportunity
      assert Transformer.atomize_category("integrity") == :integrity
      assert Transformer.atomize_category("operational") == :operational
    end

    test "preserves atom categories" do
      assert Transformer.atomize_category(:risk) == :risk
    end

    test "defaults to neutral" do
      assert Transformer.atomize_category("unknown") == :neutral
    end
  end
end
