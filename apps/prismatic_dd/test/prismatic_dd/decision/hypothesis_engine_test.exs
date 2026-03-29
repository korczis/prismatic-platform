defmodule PrismaticDd.Decision.HypothesisEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.HypothesisEngine

  describe "generate_standard/2" do
    test "generates company hypotheses" do
      result = HypothesisEngine.generate_standard("company", "test-uuid")

      assert length(result) == 5
      assert Enum.all?(result, &(&1.decision_case_id == "test-uuid"))
      assert Enum.any?(result, &(&1.category == "opportunity"))
      assert Enum.any?(result, &(&1.category == "risk"))
    end

    test "generates person hypotheses" do
      result = HypothesisEngine.generate_standard("person", "test-uuid")

      assert length(result) == 4
      labels = Enum.map(result, & &1.label)
      assert Enum.any?(labels, &String.contains?(&1, "trustworthy"))
    end

    test "generates deal hypotheses" do
      result = HypothesisEngine.generate_standard("deal", "test-uuid")

      assert length(result) == 4
    end

    test "generates fallback hypotheses for unknown type" do
      result = HypothesisEngine.generate_standard("unknown", "test-uuid")

      assert length(result) >= 2
    end

    test "all hypotheses have valid priors between 0 and 1" do
      for type <- ["company", "person", "deal", "asset"] do
        hypotheses = HypothesisEngine.generate_standard(type, "test-uuid")

        Enum.each(hypotheses, fn h ->
          assert h.prior_confidence >= 0.0 and h.prior_confidence <= 1.0,
                 "Invalid prior for #{type}: #{h.prior_confidence}"
        end)
      end
    end
  end

  describe "evaluate/2" do
    test "links supporting evidence to risk hypotheses" do
      hypotheses = [
        %{
          id: "h1",
          label: "Target has legal risk",
          category: "risk",
          prior_confidence: 0.3,
          supporting_evidence_ids: [],
          contradicting_evidence_ids: []
        }
      ]

      evidence = [
        %{id: "e1", category: "legal", direction: "negative", reliability: 0.8},
        %{id: "e2", category: "legal", direction: "positive", reliability: 0.7}
      ]

      [{_id, updates}] = HypothesisEngine.evaluate(hypotheses, evidence)

      assert "e1" in updates.supporting_evidence_ids
      assert "e2" in updates.contradicting_evidence_ids
      assert updates.status == "evaluated"
    end

    test "posterior diverges from prior based on evidence" do
      hypotheses = [
        %{
          id: "h1",
          label: "Target is investable",
          category: "opportunity",
          prior_confidence: 0.5,
          supporting_evidence_ids: [],
          contradicting_evidence_ids: []
        }
      ]

      positive_evidence = [
        %{id: "e1", category: "financial", direction: "positive", reliability: 0.9},
        %{id: "e2", category: "general", direction: "positive", reliability: 0.8}
      ]

      [{_, updates}] = HypothesisEngine.evaluate(hypotheses, positive_evidence)

      assert updates.posterior_confidence > 0.5

      negative_evidence = [
        %{id: "e3", category: "financial", direction: "negative", reliability: 0.9},
        %{id: "e4", category: "reputation", direction: "negative", reliability: 0.8}
      ]

      [{_, neg_updates}] = HypothesisEngine.evaluate(hypotheses, negative_evidence)

      assert neg_updates.posterior_confidence < 0.5
    end

    test "posterior is bounded between 0.01 and 0.99" do
      hypotheses = [
        %{
          id: "h1",
          label: "Test",
          category: "risk",
          prior_confidence: 0.99,
          supporting_evidence_ids: [],
          contradicting_evidence_ids: []
        }
      ]

      evidence = Enum.map(1..20, fn i ->
        %{id: "e#{i}", category: "legal", direction: "negative", reliability: 1.0}
      end)

      [{_, updates}] = HypothesisEngine.evaluate(hypotheses, evidence)

      assert updates.posterior_confidence >= 0.01
      assert updates.posterior_confidence <= 0.99
    end
  end

  describe "rank/1" do
    test "ranks hypotheses by posterior confidence descending" do
      hypotheses = [
        %{id: "h1", label: "Low conf", category: "risk", posterior_confidence: 0.3, prior_confidence: 0.5, supporting_evidence_ids: [], contradicting_evidence_ids: []},
        %{id: "h2", label: "High conf", category: "opportunity", posterior_confidence: 0.9, prior_confidence: 0.5, supporting_evidence_ids: ["e1"], contradicting_evidence_ids: []},
        %{id: "h3", label: "Mid conf", category: "integrity", posterior_confidence: 0.6, prior_confidence: 0.5, supporting_evidence_ids: [], contradicting_evidence_ids: ["e2"]}
      ]

      ranked = HypothesisEngine.rank(hypotheses)

      assert length(ranked) == 3
      assert hd(ranked)["hypothesis_id"] == "h2"
      assert hd(ranked)["rank"] == 1
      assert List.last(ranked)["hypothesis_id"] == "h1"
    end

    test "uses prior_confidence when posterior is nil" do
      hypotheses = [
        %{id: "h1", label: "No posterior", category: "risk", posterior_confidence: nil, prior_confidence: 0.8, supporting_evidence_ids: [], contradicting_evidence_ids: []},
        %{id: "h2", label: "Has posterior", category: "opportunity", posterior_confidence: 0.3, prior_confidence: 0.5, supporting_evidence_ids: [], contradicting_evidence_ids: []}
      ]

      ranked = HypothesisEngine.rank(hypotheses)

      assert hd(ranked)["hypothesis_id"] == "h1"
    end
  end
end
