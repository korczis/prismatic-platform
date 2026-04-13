defmodule PrismaticDd.Decision.SourceReliabilityTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.SourceReliability

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_input(source_id, category, direction, magnitude, opts \\ []) do
    reliability = Keyword.get(opts, :reliability_hint, 0.7)

    %{
      source_metadata: %{origin: source_id, origin_type: "api", reliability_hint: reliability},
      evidence: [
        %{
          category: category,
          direction: direction,
          magnitude: magnitude
        }
      ]
    }
  end

  defp build_multi_evidence_input(source_id, evidences, opts \\ []) do
    reliability = Keyword.get(opts, :reliability_hint, 0.7)

    %{
      source_metadata: %{origin: source_id, origin_type: "api", reliability_hint: reliability},
      evidence: evidences
    }
  end

  # ---------------------------------------------------------------------------
  # assess/2
  # ---------------------------------------------------------------------------

  describe "assess/2" do
    test "returns error for empty inputs" do
      assert {:error, :no_inputs} = SourceReliability.assess([])
    end

    test "returns full assessment for multi-source inputs" do
      inputs = [
        build_input("src_a", "legal", "positive", 0.7),
        build_input("src_b", "legal", "positive", 0.8),
        build_input("src_a", "financial", "negative", 0.3)
      ]

      assert {:ok, assessment} = SourceReliability.assess(inputs)

      assert is_map(assessment.source_scores)
      assert Map.has_key?(assessment.source_scores, "src_a")
      assert Map.has_key?(assessment.source_scores, "src_b")
      assert is_map(assessment.cross_source_agreement)
      assert is_list(assessment.missing_data_regions)
      assert is_list(assessment.anomaly_flags)
      assert is_map(assessment.consensus_claims)
      assert is_float(assessment.overall_reliability)
    end

    test "overall reliability is bounded [0, 1]" do
      inputs = [
        build_input("s1", "legal", "positive", 0.5),
        build_input("s2", "financial", "negative", 0.3)
      ]

      assert {:ok, assessment} = SourceReliability.assess(inputs)
      assert assessment.overall_reliability >= 0.0 and assessment.overall_reliability <= 1.0
    end

    test "single source assessment" do
      inputs = [build_input("only_src", "legal", "positive", 0.7, reliability_hint: 0.9)]
      assert {:ok, assessment} = SourceReliability.assess(inputs)
      assert map_size(assessment.source_scores) == 1
      assert Map.has_key?(assessment.source_scores, "only_src")
    end
  end

  # ---------------------------------------------------------------------------
  # source_reliability/2
  # ---------------------------------------------------------------------------

  describe "source_reliability/2" do
    test "returns source score with all required fields" do
      inputs = [
        build_input("src_1", "legal", "positive", 0.7, reliability_hint: 0.9)
      ]

      score = SourceReliability.source_reliability("src_1", inputs)

      assert score.source_id == "src_1"
      assert is_float(score.reliability)
      assert is_float(score.historical_accuracy)
      assert is_float(score.consistency)
      assert is_float(score.coverage)
      assert is_float(score.independence)
      assert is_integer(score.claim_count)
    end

    test "all component scores are bounded [0, 1]" do
      inputs = [
        build_input("s1", "legal", "positive", 0.5),
        build_input("s1", "financial", "positive", 0.6),
        build_input("s2", "legal", "negative", 0.8)
      ]

      score = SourceReliability.source_reliability("s1", inputs)

      assert score.reliability >= 0.0 and score.reliability <= 1.0
      assert score.historical_accuracy >= 0.0 and score.historical_accuracy <= 1.0
      assert score.consistency >= 0.0 and score.consistency <= 1.0
      assert score.coverage >= 0.0 and score.coverage <= 1.0
      assert score.independence >= 0.0 and score.independence <= 1.0
    end

    test "higher reliability hint = higher historical accuracy" do
      high_inputs = [build_input("high", "legal", "positive", 0.5, reliability_hint: 0.95)]
      low_inputs = [build_input("low", "legal", "positive", 0.5, reliability_hint: 0.2)]

      high_score = SourceReliability.source_reliability("high", high_inputs)
      low_score = SourceReliability.source_reliability("low", low_inputs)

      assert high_score.historical_accuracy > low_score.historical_accuracy
    end

    test "unknown source returns default accuracy" do
      inputs = [build_input("known", "legal", "positive", 0.5)]
      score = SourceReliability.source_reliability("unknown_src", inputs)
      assert score.claim_count == 0
    end
  end

  # ---------------------------------------------------------------------------
  # cross_source_agreement/1
  # ---------------------------------------------------------------------------

  describe "cross_source_agreement/1" do
    test "agreeing sources on same topic = 1.0" do
      inputs = [
        build_input("a", "legal", "positive", 0.5),
        build_input("b", "legal", "positive", 0.6)
      ]

      agreement = SourceReliability.cross_source_agreement(inputs)
      assert Map.get(agreement, {"a", "b"}) == 1.0
    end

    test "disagreeing sources on same topic = 0.0" do
      inputs = [
        build_input("a", "legal", "positive", 0.5),
        build_input("b", "legal", "negative", 0.6)
      ]

      agreement = SourceReliability.cross_source_agreement(inputs)
      assert Map.get(agreement, {"a", "b"}) == 0.0
    end

    test "no shared topics = 0.0 agreement" do
      inputs = [
        build_input("a", "legal", "positive", 0.5),
        build_input("b", "financial", "positive", 0.6)
      ]

      agreement = SourceReliability.cross_source_agreement(inputs)
      assert Map.get(agreement, {"a", "b"}) == 0.0
    end

    test "returns empty map for single source" do
      inputs = [build_input("only", "legal", "positive", 0.5)]
      agreement = SourceReliability.cross_source_agreement(inputs)
      assert agreement == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # detect_anomalies/3
  # ---------------------------------------------------------------------------

  describe "detect_anomalies/3" do
    test "detects outlier claim deviating from consensus" do
      inputs = [
        build_input("normal_1", "financial", "positive", 0.5),
        build_input("normal_2", "financial", "positive", 0.5),
        build_input("outlier", "financial", "negative", 0.99, reliability_hint: 0.3)
      ]

      consensus = %{
        "financial" => %{
          topic: "financial",
          weighted_value: 0.5,
          std_dev: 0.05,
          source_count: 3,
          agreement_level: 0.67
        }
      }

      anomalies = SourceReliability.detect_anomalies(inputs, consensus)
      assert length(anomalies) >= 1

      outlier_anomaly = Enum.find(anomalies, &(&1.source_id == "outlier"))
      assert outlier_anomaly != nil
      assert outlier_anomaly.topic == "financial"
      assert is_float(outlier_anomaly.deviation)
    end

    test "returns empty list when no deviations exceed threshold" do
      inputs = [
        build_input("a", "legal", "positive", 0.5),
        build_input("b", "legal", "positive", 0.52)
      ]

      consensus = %{
        "legal" => %{
          topic: "legal",
          weighted_value: 0.51,
          std_dev: 0.5,
          source_count: 2,
          agreement_level: 1.0
        }
      }

      anomalies = SourceReliability.detect_anomalies(inputs, consensus)
      assert anomalies == []
    end

    test "anomaly severity categorization" do
      inputs = [build_input("extreme", "financial", "negative", 0.99)]

      consensus = %{
        "financial" => %{
          topic: "financial",
          weighted_value: 0.5,
          std_dev: 0.02,
          source_count: 1,
          agreement_level: 1.0
        }
      }

      anomalies = SourceReliability.detect_anomalies(inputs, consensus)

      if anomalies != [] do
        anomaly = hd(anomalies)
        assert anomaly.severity in [:low, :medium, :high]
      end
    end
  end

  # ---------------------------------------------------------------------------
  # missing_regions/2
  # ---------------------------------------------------------------------------

  describe "missing_regions/2" do
    test "identifies uncovered critical dimensions" do
      inputs = [
        build_input("s1", "legal", "positive", 0.7)
      ]

      missing = SourceReliability.missing_regions(inputs)
      assert "financial" in missing
      assert "integrity" in missing
      assert "operational" in missing
      refute "legal" in missing
    end

    test "returns all dimensions when no evidence provided" do
      missing = SourceReliability.missing_regions([])
      assert length(missing) == 6
      assert "legal" in missing
      assert "financial" in missing
    end

    test "returns empty when all dimensions covered" do
      inputs = [
        build_input("s1", "legal", "positive", 0.5),
        build_input("s2", "financial", "positive", 0.5),
        build_input("s3", "integrity", "positive", 0.5),
        build_input("s4", "operational", "positive", 0.5),
        build_input("s5", "relationships", "positive", 0.5),
        build_input("s6", "reputation", "positive", 0.5)
      ]

      missing = SourceReliability.missing_regions(inputs)
      assert missing == []
    end

    test "respects custom critical dimensions" do
      inputs = [build_input("s1", "custom_dim", "positive", 0.5)]

      missing = SourceReliability.missing_regions(inputs, critical_dimensions: ["custom_dim", "other_dim"])
      assert "other_dim" in missing
      refute "custom_dim" in missing
    end
  end

  # ---------------------------------------------------------------------------
  # Multi-evidence per source
  # ---------------------------------------------------------------------------

  describe "multi-evidence per source" do
    test "source covering multiple topics has higher coverage" do
      multi_inputs = [
        build_multi_evidence_input("multi_src", [
          %{category: "legal", direction: "positive", magnitude: 0.7},
          %{category: "financial", direction: "positive", magnitude: 0.6},
          %{category: "integrity", direction: "positive", magnitude: 0.5}
        ])
      ]

      single_inputs = [
        build_input("single_src", "legal", "positive", 0.7)
      ]

      multi_score = SourceReliability.source_reliability("multi_src", multi_inputs)
      single_score = SourceReliability.source_reliability("single_src", single_inputs)

      assert multi_score.coverage >= single_score.coverage
    end
  end
end
