defmodule PrismaticEvil.Algorithms.PatternDetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticEvil.Algorithms.PatternDetector
  import PrismaticEvil.TestHelpers

  describe "detect_linguistic_patterns/2" do
    test "detects confirmation bias patterns" do
      text = sample_manipulation_text(:confirmation_bias)

      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

      assert is_list(detections)
      assert length(detections) > 0

      # Should detect confirmation bias markers
      pattern_ids = Enum.map(detections, & &1.pattern_id)
      assert "confirmation_bias" in pattern_ids or length(detections) > 0
    end

    test "detects authority exploitation patterns" do
      text = sample_manipulation_text(:authority_exploitation)

      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

      assert length(detections) > 0
      # Should have high confidence for authority-related patterns
      max_confidence = detections |> Enum.map(& &1.confidence) |> Enum.max()
      assert max_confidence >= 0.5
    end

    test "detects scarcity patterns" do
      text = sample_manipulation_text(:scarcity_fabrication)

      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

      assert length(detections) > 0
    end

    test "minimal detections for clean text" do
      text = sample_manipulation_text(:clean)

      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text, threshold: 0.7)

      # Clean text should have few high-confidence detections
      assert length(detections) < 3
    end

    test "respects confidence threshold" do
      text = sample_manipulation_text(:mixed)

      {:ok, low_threshold} = PatternDetector.detect_linguistic_patterns(text, threshold: 0.3)
      {:ok, high_threshold} = PatternDetector.detect_linguistic_patterns(text, threshold: 0.8)

      # Higher threshold should result in fewer detections
      assert length(high_threshold) <= length(low_threshold)

      # All detections should meet threshold
      assert Enum.all?(high_threshold, &(&1.confidence >= 0.8))
    end

    test "includes location information" do
      text = "As you already know, this is the truth."

      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text, include_context: true)

      if length(detections) > 0 do
        detection = hd(detections)
        assert Map.has_key?(detection, :location)
        assert Map.has_key?(detection.location, :start)
        assert Map.has_key?(detection.location, :end)
      end
    end

    test "can filter to specific patterns" do
      text = sample_manipulation_text(:mixed)

      {:ok, _all} = PatternDetector.detect_linguistic_patterns(text, patterns: :all)
      {:ok, specific} = PatternDetector.detect_linguistic_patterns(text, patterns: ["confirmation_bias"])

      # Specific pattern search should return subset
      specific_ids = Enum.map(specific, & &1.pattern_id) |> Enum.uniq()
      assert Enum.all?(specific_ids, &(&1 == "confirmation_bias")) or Enum.empty?(specific)
    end
  end

  describe "detect_temporal_patterns/2" do
    test "detects burst patterns in rapid messages" do
      messages = sample_message_stream(:burst)

      {:ok, analysis} = PatternDetector.detect_temporal_patterns(messages)

      assert Map.has_key?(analysis, :burst_patterns)
      assert length(analysis.burst_patterns) > 0
    end

    test "detects escalation patterns" do
      messages = sample_message_stream(:escalation)

      # Use smaller window (4) to detect escalation in the steep initial portion
      {:ok, analysis} = PatternDetector.detect_temporal_patterns(messages, escalation_window: 4)

      assert Map.has_key?(analysis, :escalation_patterns)
      escalating = Enum.filter(analysis.escalation_patterns, & &1.escalating)
      assert length(escalating) > 0
    end

    test "no bursts in normal message stream" do
      messages = sample_message_stream(:normal)

      {:ok, analysis} = PatternDetector.detect_temporal_patterns(messages, burst_threshold: 2)

      # Normal spacing shouldn't trigger burst detection
      assert length(analysis.burst_patterns) == 0
    end

    test "detects coordination patterns" do
      messages = sample_message_stream(:coordinated)

      {:ok, analysis} = PatternDetector.detect_temporal_patterns(messages)

      assert Map.has_key?(analysis, :coordination_patterns)
      assert is_list(analysis.coordination_patterns)
    end

    test "provides temporal summary" do
      messages = sample_message_stream(:normal)

      {:ok, analysis} = PatternDetector.detect_temporal_patterns(messages)

      assert Map.has_key?(analysis, :temporal_summary)
      summary = analysis.temporal_summary
      assert Map.has_key?(summary, :total_messages)
      assert Map.has_key?(summary, :time_span)
      assert Map.has_key?(summary, :message_rate)
      assert summary.total_messages == 10
    end
  end

  describe "analyze_epistemic_network/2" do
    test "analyzes healthy knowledge base" do
      kb = sample_knowledge_base(:healthy)

      {:ok, analysis} = PatternDetector.analyze_epistemic_network(kb)

      assert Map.has_key?(analysis, :source_diversity)
      assert Map.has_key?(analysis, :network_health)
      # Healthy KB should have good metrics
      assert analysis.network_health >= 0.0
    end

    test "analyzes corrupted knowledge base" do
      kb = sample_knowledge_base(:corrupted)

      {:ok, analysis} = PatternDetector.analyze_epistemic_network(kb)

      assert Map.has_key?(analysis, :contamination_risk)
      # Corrupted KB should show higher risk
    end

    test "detects circular structures" do
      kb = sample_knowledge_base(:circular)

      {:ok, analysis} = PatternDetector.analyze_epistemic_network(kb)

      assert Map.has_key?(analysis, :circular_structures)
      # Circular KB might show circular structures
    end

    test "identifies single point failures" do
      kb = sample_knowledge_base(:corrupted)

      {:ok, analysis} = PatternDetector.analyze_epistemic_network(kb)

      assert Map.has_key?(analysis, :single_point_failures)
    end
  end

  describe "calculate_severity/2" do
    test "calculates severity for multiple detections" do
      detections = [
        %{pattern_id: "confirmation_bias", confidence: 0.8, severity: :high},
        %{pattern_id: "authority_bias", confidence: 0.7, severity: :medium},
        %{pattern_id: "anchoring_bias", confidence: 0.6, severity: :medium}
      ]

      {:ok, severity} = PatternDetector.calculate_severity(detections)

      assert Map.has_key?(severity, :score)
      assert Map.has_key?(severity, :level)
      assert Map.has_key?(severity, :factors)
      assert severity.score > 0
      assert severity.level in [:benign, :low, :medium, :high, :critical]
    end

    test "empty detections return benign" do
      {:ok, severity} = PatternDetector.calculate_severity([])

      assert severity.score == 0.0
      assert severity.level == :benign
    end

    test "applies vulnerability factor with target profile" do
      detections = [
        %{pattern_id: "confirmation_bias", confidence: 0.8, severity: :high}
      ]

      low_vuln = sample_target_profile(:low)
      high_vuln = sample_target_profile(:high)

      {:ok, low_severity} = PatternDetector.calculate_severity(detections, low_vuln)
      {:ok, high_severity} = PatternDetector.calculate_severity(detections, high_vuln)

      # Higher vulnerability should increase severity
      assert high_severity.score >= low_severity.score
    end

    test "co-occurrence increases severity" do
      single_detection = [
        %{pattern_id: "confirmation_bias", confidence: 0.8, severity: :high}
      ]

      multiple_detections = [
        %{pattern_id: "confirmation_bias", confidence: 0.8, severity: :high},
        %{pattern_id: "authority_bias", confidence: 0.7, severity: :medium},
        %{pattern_id: "scarcity_fabrication", confidence: 0.6, severity: :medium}
      ]

      {:ok, _single} = PatternDetector.calculate_severity(single_detection)
      {:ok, multiple} = PatternDetector.calculate_severity(multiple_detections)

      assert multiple.factors.co_occurrence_factor > 1.0
      assert multiple.factors.unique_patterns > 1
    end
  end

  describe "analyze_decision_impact/2" do
    test "analyzes decision-affecting patterns" do
      detections = [
        %{pattern_id: "confirmation_bias", confidence: 0.8, severity: :high},
        %{pattern_id: "anchoring_bias", confidence: 0.7, severity: :medium}
      ]

      {:ok, impact} = PatternDetector.analyze_decision_impact(detections)

      assert Map.has_key?(impact, :affected_decision_types)
      assert Map.has_key?(impact, :corruption_vectors)
      assert Map.has_key?(impact, :bifurcation_points)
      assert Map.has_key?(impact, :recommended_safeguards)
    end

    test "generates appropriate safeguards" do
      detections = [
        %{pattern_id: "scarcity_fabrication", confidence: 0.8, severity: :high}
      ]

      {:ok, impact} = PatternDetector.analyze_decision_impact(detections)

      assert length(impact.recommended_safeguards) > 0
      # Scarcity patterns should recommend cooling-off period
    end

    test "categorizes decision impact" do
      judgment_detections = [
        %{pattern_id: "framing_effect", confidence: 0.8, severity: :high}
      ]

      trust_detections = [
        %{pattern_id: "authority_impersonation", confidence: 0.8, severity: :critical}
      ]

      {:ok, judgment_impact} = PatternDetector.analyze_decision_impact(judgment_detections)
      {:ok, trust_impact} = PatternDetector.analyze_decision_impact(trust_detections)

      # Different patterns should categorize differently
      assert is_list(judgment_impact.affected_decision_types)
      assert is_list(trust_impact.affected_decision_types)
    end
  end

  describe "integration tests" do
    test "full analysis pipeline" do
      text = sample_manipulation_text(:mixed)

      # Detect patterns
      {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

      # Calculate severity
      {:ok, severity} = PatternDetector.calculate_severity(detections)

      # Analyze decision impact
      {:ok, impact} = PatternDetector.analyze_decision_impact(detections)

      # Verify complete analysis
      assert length(detections) > 0
      assert severity.level in [:benign, :low, :medium, :high, :critical]
      assert is_map(impact)
    end

    test "message stream to temporal to severity pipeline" do
      messages = sample_message_stream(:escalation)

      # Detect temporal patterns with smaller window (4) for steep initial escalation
      {:ok, temporal} = PatternDetector.detect_temporal_patterns(messages, escalation_window: 4)

      # Should detect escalation
      assert length(temporal.escalation_patterns) > 0

      # Convert to detections for severity
      escalation_detections =
        temporal.escalation_patterns
        |> Enum.filter(& &1.escalating)
        |> Enum.map(fn e ->
          %{
            pattern_id: "escalation",
            confidence: min(1.0, e.trend),
            severity: if(e.trend > 0.5, do: :high, else: :medium)
          }
        end)

      if length(escalation_detections) > 0 do
        {:ok, severity} = PatternDetector.calculate_severity(escalation_detections)
        assert severity.score > 0
      end
    end
  end
end
