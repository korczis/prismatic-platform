defmodule PrismaticDd.Decision.AnomalyIntegrationTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.AnomalyIntegration

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_evidence(id, overrides \\ %{}) do
    Map.merge(
      %{
        id: id,
        category: "general",
        direction: "neutral",
        reliability: 0.5,
        source_id: "src_#{id}",
        title: "Evidence #{id}",
        scores: %{},
        timestamp: ~U[2026-01-15 12:00:00Z],
        topic: nil
      },
      overrides
    )
  end

  # ---------------------------------------------------------------------------
  # detect/2
  # ---------------------------------------------------------------------------

  describe "detect/2" do
    test "returns valid result for evidence list" do
      evidence = [
        build_evidence("e1", %{category: "legal", direction: "negative", scores: %{"risk" => 0.9}}),
        build_evidence("e2", %{category: "financial", direction: "positive", scores: %{"risk" => 0.2}})
      ]

      assert {:ok, result} = AnomalyIntegration.detect(evidence)

      assert is_float(result.anomaly_score)
      assert is_list(result.anomalies)
      assert is_list(result.investigation_amplifiers)
      assert is_list(result.adjusted_evidence)
      assert is_float(result.uncertainty_increase)
      assert is_binary(result.summary)
    end

    test "returns empty anomalies for consistent evidence" do
      evidence = [
        build_evidence("e1", %{scores: %{"risk" => 0.5}}),
        build_evidence("e2", %{scores: %{"risk" => 0.5}}),
        build_evidence("e3", %{scores: %{"risk" => 0.5}})
      ]

      assert {:ok, result} = AnomalyIntegration.detect(evidence)
      # Pattern deviations should be empty since all values are identical
      pattern_anomalies = Enum.filter(result.anomalies, &(&1.type == :pattern_deviation))
      assert pattern_anomalies == []
    end

    test "handles empty evidence list" do
      assert {:ok, result} = AnomalyIntegration.detect([])
      assert result.anomalies == []
      assert result.anomaly_score == 0.0
      assert result.summary =~ "No anomalies"
    end

    test "anomaly_score is bounded [0, 1]" do
      evidence = [
        build_evidence("e1", %{scores: %{"risk" => 0.1}, source_id: "s1"}),
        build_evidence("e2", %{scores: %{"risk" => 0.15}, source_id: "s1"}),
        build_evidence("e3", %{scores: %{"risk" => 0.12}, source_id: "s1"}),
        build_evidence("e4", %{scores: %{"risk" => 0.95}, source_id: "s1"})
      ]

      assert {:ok, result} = AnomalyIntegration.detect(evidence)
      assert result.anomaly_score >= 0.0 and result.anomaly_score <= 1.0
    end

    test "uncertainty_increase is bounded [0, 0.5]" do
      evidence = [
        build_evidence("e1", %{scores: %{"risk" => 0.1}, source_id: "s1"}),
        build_evidence("e2", %{scores: %{"risk" => 0.1}, source_id: "s1"}),
        build_evidence("e3", %{scores: %{"risk" => 0.1}, source_id: "s1"}),
        build_evidence("e4", %{scores: %{"risk" => 0.99}, source_id: "s1"})
      ]

      assert {:ok, result} = AnomalyIntegration.detect(evidence)
      assert result.uncertainty_increase >= 0.0 and result.uncertainty_increase <= 0.5
    end
  end

  # ---------------------------------------------------------------------------
  # pattern_deviations/2
  # ---------------------------------------------------------------------------

  describe "pattern_deviations/2" do
    test "detects outlier in numeric scores" do
      evidence = [
        build_evidence("a", %{scores: %{"risk" => 0.10}, source_id: "s1"}),
        build_evidence("b", %{scores: %{"risk" => 0.11}, source_id: "s1"}),
        build_evidence("c", %{scores: %{"risk" => 0.12}, source_id: "s1"}),
        build_evidence("d", %{scores: %{"risk" => 0.10}, source_id: "s1"}),
        build_evidence("e", %{scores: %{"risk" => 0.11}, source_id: "s1"}),
        build_evidence("outlier", %{scores: %{"risk" => 5.0}, source_id: "s1"})
      ]

      anomalies = AnomalyIntegration.pattern_deviations(evidence)
      assert length(anomalies) >= 1

      outlier = Enum.find(anomalies, fn a -> String.contains?(a.id, "outlier") end)
      assert outlier != nil
      assert outlier.type == :pattern_deviation
      assert outlier.deviation_magnitude > 2.0
    end

    test "returns empty list for insufficient sample size" do
      evidence = [
        build_evidence("a", %{scores: %{"risk" => 0.1}}),
        build_evidence("b", %{scores: %{"risk" => 0.9}})
      ]

      anomalies = AnomalyIntegration.pattern_deviations(evidence)
      assert anomalies == []
    end

    test "returns empty list for uniform values" do
      evidence = [
        build_evidence("a", %{scores: %{"risk" => 0.5}}),
        build_evidence("b", %{scores: %{"risk" => 0.5}}),
        build_evidence("c", %{scores: %{"risk" => 0.5}})
      ]

      anomalies = AnomalyIntegration.pattern_deviations(evidence)
      assert anomalies == []
    end

    test "deviation score is in [0, 1]" do
      evidence = [
        build_evidence("a", %{scores: %{"x" => 0.1}, source_id: "s1"}),
        build_evidence("b", %{scores: %{"x" => 0.1}, source_id: "s1"}),
        build_evidence("c", %{scores: %{"x" => 0.1}, source_id: "s1"}),
        build_evidence("d", %{scores: %{"x" => 10.0}, source_id: "s1"})
      ]

      anomalies = AnomalyIntegration.pattern_deviations(evidence)

      for a <- anomalies do
        assert a.score >= 0.0 and a.score <= 1.0
      end
    end
  end

  # ---------------------------------------------------------------------------
  # missing_expected/2
  # ---------------------------------------------------------------------------

  describe "missing_expected/2" do
    test "detects missing categories" do
      evidence = [build_evidence("e1", %{category: "legal"})]

      anomalies = AnomalyIntegration.missing_expected(evidence, ["legal", "financial", "integrity"])
      assert length(anomalies) == 2

      missing_cats = Enum.map(anomalies, & &1.expected)
      assert "financial" in missing_cats
      assert "integrity" in missing_cats
    end

    test "returns empty when all categories present" do
      evidence = [
        build_evidence("e1", %{category: "legal"}),
        build_evidence("e2", %{category: "financial"})
      ]

      anomalies = AnomalyIntegration.missing_expected(evidence, ["legal", "financial"])
      assert anomalies == []
    end

    test "returns empty for empty expected list" do
      evidence = [build_evidence("e1")]
      assert AnomalyIntegration.missing_expected(evidence, []) == []
    end

    test "missing expected anomalies have score 1.0" do
      evidence = []
      anomalies = AnomalyIntegration.missing_expected(evidence, ["legal"])

      assert length(anomalies) == 1
      assert hd(anomalies).score == 1.0
      assert hd(anomalies).type == :missing_expected
    end
  end

  # ---------------------------------------------------------------------------
  # temporal_anomalies/1
  # ---------------------------------------------------------------------------

  describe "temporal_anomalies/1" do
    test "returns empty for fewer than 3 timestamped items" do
      evidence = [
        build_evidence("e1", %{timestamp: ~U[2026-01-01 00:00:00Z]}),
        build_evidence("e2", %{timestamp: ~U[2026-02-01 00:00:00Z]})
      ]

      assert AnomalyIntegration.temporal_anomalies(evidence) == []
    end

    test "detects temporal clustering" do
      base = ~U[2026-01-01 00:00:00Z]

      evidence = [
        build_evidence("e1", %{timestamp: base, source_id: "s1"}),
        build_evidence("e2", %{timestamp: DateTime.add(base, 86_400 * 30, :second), source_id: "s1"}),
        build_evidence("e3", %{timestamp: DateTime.add(base, 86_400 * 60, :second), source_id: "s1"}),
        # Two events within 30 minutes (clustering when median gap is ~30 days)
        build_evidence("e4", %{timestamp: DateTime.add(base, 86_400 * 61, :second), source_id: "s1"}),
        build_evidence("e5", %{timestamp: DateTime.add(base, 86_400 * 61 + 1800, :second), source_id: "s1"})
      ]

      anomalies = AnomalyIntegration.temporal_anomalies(evidence)
      cluster_anomalies = Enum.filter(anomalies, &String.contains?(&1.id, "cluster"))
      assert length(cluster_anomalies) >= 1
    end

    test "detects large gaps" do
      base = ~U[2026-01-01 00:00:00Z]

      evidence = [
        build_evidence("e1", %{timestamp: base, source_id: "s1"}),
        build_evidence("e2", %{timestamp: DateTime.add(base, 86_400, :second), source_id: "s1"}),
        build_evidence("e3", %{timestamp: DateTime.add(base, 2 * 86_400, :second), source_id: "s1"}),
        # Large gap: 365 days when median is ~1 day
        build_evidence("e4", %{timestamp: DateTime.add(base, 367 * 86_400, :second), source_id: "s1"})
      ]

      anomalies = AnomalyIntegration.temporal_anomalies(evidence)
      gap_anomalies = Enum.filter(anomalies, &String.contains?(&1.id, "gap"))
      assert length(gap_anomalies) >= 1
    end

    test "ignores items without timestamps" do
      evidence = [
        build_evidence("e1", %{timestamp: ~U[2026-01-01 00:00:00Z]}),
        build_evidence("e2", %{timestamp: nil}),
        build_evidence("e3", %{timestamp: ~U[2026-02-01 00:00:00Z]})
      ]

      # Only 2 timestamped items -> should return empty
      assert AnomalyIntegration.temporal_anomalies(evidence) == []
    end
  end

  # ---------------------------------------------------------------------------
  # cross_source_conflicts/1
  # ---------------------------------------------------------------------------

  describe "cross_source_conflicts/1" do
    test "detects conflicting directions from different sources" do
      evidence = [
        build_evidence("e1", %{
          category: "financial",
          direction: "positive",
          source_id: "auditor",
          topic: "financial_health"
        }),
        build_evidence("e2", %{
          category: "financial",
          direction: "negative",
          source_id: "analyst",
          topic: "financial_health"
        })
      ]

      conflicts = AnomalyIntegration.cross_source_conflicts(evidence)
      assert length(conflicts) >= 1
      assert hd(conflicts).type == :cross_source_conflict
    end

    test "no conflict when same direction" do
      evidence = [
        build_evidence("e1", %{
          direction: "positive",
          source_id: "a",
          topic: "topic_x"
        }),
        build_evidence("e2", %{
          direction: "positive",
          source_id: "b",
          topic: "topic_x"
        })
      ]

      conflicts = AnomalyIntegration.cross_source_conflicts(evidence)
      assert conflicts == []
    end

    test "no conflict from single source" do
      evidence = [
        build_evidence("e1", %{
          direction: "positive",
          source_id: "same_src",
          topic: "t"
        }),
        build_evidence("e2", %{
          direction: "negative",
          source_id: "same_src",
          topic: "t"
        })
      ]

      conflicts = AnomalyIntegration.cross_source_conflicts(evidence)
      assert conflicts == []
    end

    test "conflict score is bounded [0, 1]" do
      evidence = [
        build_evidence("e1", %{direction: "positive", source_id: "a", topic: "t"}),
        build_evidence("e2", %{direction: "negative", source_id: "b", topic: "t"}),
        build_evidence("e3", %{direction: "positive", source_id: "c", topic: "t"})
      ]

      conflicts = AnomalyIntegration.cross_source_conflicts(evidence)

      for c <- conflicts do
        assert c.score >= 0.0 and c.score <= 1.0
      end
    end
  end

  # ---------------------------------------------------------------------------
  # amplify_evidence/3
  # ---------------------------------------------------------------------------

  describe "amplify_evidence/3" do
    test "amplifies evidence referenced by high-score anomalies" do
      evidence = [build_evidence("e1", %{reliability: 0.5})]

      anomalies = [
        %{
          id: "a1",
          type: :pattern_deviation,
          score: 0.8,
          evidence_refs: ["e1"],
          source_id: "s1",
          description: "deviation",
          expected: 0.1,
          observed: 0.9,
          deviation_magnitude: 3.0
        }
      ]

      {adjusted, amplifiers} = AnomalyIntegration.amplify_evidence(evidence, anomalies)

      assert length(adjusted) == 1
      assert hd(adjusted).reliability > 0.5
      assert length(amplifiers) == 1
      assert hd(amplifiers).evidence_id == "e1"
      assert hd(amplifiers).amplified_weight > hd(amplifiers).original_weight
    end

    test "does not amplify below threshold" do
      evidence = [build_evidence("e1", %{reliability: 0.5})]

      anomalies = [
        %{
          id: "a1",
          type: :pattern_deviation,
          score: 0.3,
          evidence_refs: ["e1"],
          source_id: "s1",
          description: "minor",
          expected: 0.4,
          observed: 0.5,
          deviation_magnitude: 1.5
        }
      ]

      {adjusted, amplifiers} = AnomalyIntegration.amplify_evidence(evidence, anomalies)

      assert length(adjusted) == 1
      assert hd(adjusted).reliability == 0.5
      assert amplifiers == []
    end

    test "amplified weight is clamped to [0, 1]" do
      evidence = [build_evidence("e1", %{reliability: 0.95})]

      anomalies = [
        %{
          id: "a1",
          type: :pattern_deviation,
          score: 0.99,
          evidence_refs: ["e1"],
          source_id: "s1",
          description: "extreme",
          expected: 0.1,
          observed: 0.99,
          deviation_magnitude: 5.0
        }
      ]

      {adjusted, _amplifiers} = AnomalyIntegration.amplify_evidence(evidence, anomalies)
      assert hd(adjusted).reliability <= 1.0
    end

    test "preserves unreferenced evidence unchanged" do
      evidence = [
        build_evidence("e1", %{reliability: 0.5}),
        build_evidence("e2", %{reliability: 0.7})
      ]

      anomalies = [
        %{
          id: "a1",
          type: :pattern_deviation,
          score: 0.8,
          evidence_refs: ["e1"],
          source_id: "s1",
          description: "deviation",
          expected: 0.1,
          observed: 0.9,
          deviation_magnitude: 3.0
        }
      ]

      {adjusted, amplifiers} = AnomalyIntegration.amplify_evidence(evidence, anomalies)

      e2 = Enum.find(adjusted, &(&1.id == "e2"))
      assert e2.reliability == 0.7
      assert length(amplifiers) == 1
    end
  end
end
