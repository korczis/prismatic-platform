defmodule PrismaticEvil.Property.PatternDetectorPropertyTest do
  @moduledoc """
  Property-based tests for PatternDetector using StreamData.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticEvil.Algorithms.PatternDetector

  # Generators

  defp text_generator do
    gen all words <- list_of(string(:alphanumeric, min_length: 1, max_length: 20), min_length: 1, max_length: 100) do
      Enum.join(words, " ")
    end
  end

  defp manipulation_text_generator do
    manipulation_phrases = [
      "experts agree",
      "studies show",
      "according to sources",
      "everyone knows",
      "it is well known",
      "clearly",
      "obviously",
      "simply put",
      "act now",
      "limited time",
      "only X left",
      "don't miss out"
    ]

    gen all base_text <- text_generator(),
            num_phrases <- integer(1..3),
            phrases <- list_of(member_of(manipulation_phrases), length: num_phrases) do
      phrases_text = Enum.join(phrases, " ")
      "#{base_text} #{phrases_text} #{base_text}"
    end
  end

  defp message_generator do
    gen all content <- text_generator(),
            minutes_offset <- integer(0..1000) do
      %{
        content: content,
        timestamp: DateTime.add(DateTime.utc_now(), minutes_offset * 60, :second),
        sender: "user_#{rem(minutes_offset, 5)}"
      }
    end
  end

  defp message_stream_generator do
    list_of(message_generator(), min_length: 3, max_length: 20)
  end

  defp confidence_threshold_generator do
    gen all threshold <- float(min: 0.0, max: 1.0) do
      Float.round(threshold, 2)
    end
  end

  # Property Tests

  describe "detect_linguistic_patterns/2 properties" do
    property "always returns {:ok, list}" do
      check all text <- text_generator() do
        {:ok, result} = PatternDetector.detect_linguistic_patterns(text)
        assert is_list(result)
      end
    end

    property "all detections have required fields" do
      check all text <- manipulation_text_generator() do
        {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

        for detection <- detections do
          assert Map.has_key?(detection, :pattern_id)
          assert Map.has_key?(detection, :confidence)
          assert Map.has_key?(detection, :severity)
        end
      end
    end

    property "confidence is always between 0 and 1" do
      check all text <- manipulation_text_generator() do
        {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

        for detection <- detections do
          assert detection.confidence >= 0.0
          assert detection.confidence <= 1.0
        end
      end
    end

    property "severity is always valid" do
      check all text <- manipulation_text_generator() do
        {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

        valid_severities = [:low, :medium, :high, :critical]
        for detection <- detections do
          assert detection.severity in valid_severities
        end
      end
    end

    property "higher threshold yields fewer or equal detections" do
      check all text <- manipulation_text_generator(),
                low_threshold <- float(min: 0.1, max: 0.4),
                high_threshold <- float(min: 0.6, max: 0.95) do
        {:ok, low_result} = PatternDetector.detect_linguistic_patterns(text, threshold: low_threshold)
        {:ok, high_result} = PatternDetector.detect_linguistic_patterns(text, threshold: high_threshold)

        assert length(high_result) <= length(low_result)
      end
    end

    property "all returned detections meet threshold" do
      check all text <- manipulation_text_generator(),
                threshold <- confidence_threshold_generator() do
        {:ok, detections} = PatternDetector.detect_linguistic_patterns(text, threshold: threshold)

        for detection <- detections do
          assert detection.confidence >= threshold
        end
      end
    end

    property "results are sorted by confidence descending" do
      check all text <- manipulation_text_generator() do
        {:ok, detections} = PatternDetector.detect_linguistic_patterns(text)

        if length(detections) >= 2 do
          confidences = Enum.map(detections, & &1.confidence)
          assert confidences == Enum.sort(confidences, :desc)
        end
      end
    end
  end

  describe "detect_temporal_patterns/2 properties" do
    property "always returns {:ok, map}" do
      check all messages <- message_stream_generator() do
        {:ok, result} = PatternDetector.detect_temporal_patterns(messages)
        assert is_map(result)
      end
    end

    property "result has required keys" do
      check all messages <- message_stream_generator() do
        {:ok, result} = PatternDetector.detect_temporal_patterns(messages)

        assert Map.has_key?(result, :burst_patterns)
        assert Map.has_key?(result, :escalation_patterns)
        assert Map.has_key?(result, :coordination_patterns)
        assert Map.has_key?(result, :temporal_summary)
      end
    end

    property "temporal summary has total_messages equal to input length" do
      check all messages <- message_stream_generator() do
        {:ok, result} = PatternDetector.detect_temporal_patterns(messages)

        assert result.temporal_summary.total_messages == length(messages)
      end
    end

    property "burst patterns are lists" do
      check all messages <- message_stream_generator() do
        {:ok, result} = PatternDetector.detect_temporal_patterns(messages)

        assert is_list(result.burst_patterns)
      end
    end

    property "escalation patterns are lists" do
      check all messages <- message_stream_generator() do
        {:ok, result} = PatternDetector.detect_temporal_patterns(messages)

        assert is_list(result.escalation_patterns)
      end
    end
  end

  describe "calculate_severity/2 properties" do
    property "empty detections return benign level" do
      check all _ <- constant(nil) do
        {:ok, result} = PatternDetector.calculate_severity([])

        assert result.score == 0.0
        assert result.level == :benign
      end
    end

    property "severity score is between 0 and 1" do
      check all detections <- list_of(detection_generator(), min_length: 1, max_length: 10) do
        {:ok, result} = PatternDetector.calculate_severity(detections)

        assert result.score >= 0.0
        assert result.score <= 1.0
      end
    end

    property "severity level is valid" do
      check all detections <- list_of(detection_generator(), min_length: 0, max_length: 10) do
        {:ok, result} = PatternDetector.calculate_severity(detections)

        valid_levels = [:benign, :low, :medium, :high, :critical]
        assert result.level in valid_levels
      end
    end

    property "more unique patterns increase co_occurrence_factor" do
      check all d1 <- detection_generator(),
                d2 <- detection_generator(),
                d1.pattern_id != d2.pattern_id do
        {:ok, single} = PatternDetector.calculate_severity([d1])
        {:ok, multiple} = PatternDetector.calculate_severity([d1, d2])

        assert multiple.factors.co_occurrence_factor >= single.factors.co_occurrence_factor
      end
    end

    property "factors map includes required keys" do
      check all detections <- list_of(detection_generator(), min_length: 1, max_length: 5) do
        {:ok, result} = PatternDetector.calculate_severity(detections)

        assert Map.has_key?(result.factors, :base_severity)
        assert Map.has_key?(result.factors, :co_occurrence_factor)
        assert Map.has_key?(result.factors, :pattern_count)
        assert Map.has_key?(result.factors, :unique_patterns)
      end
    end
  end

  describe "analyze_decision_impact/2 properties" do
    property "always returns {:ok, map}" do
      check all detections <- list_of(detection_generator(), min_length: 0, max_length: 10) do
        {:ok, result} = PatternDetector.analyze_decision_impact(detections)
        assert is_map(result)
      end
    end

    property "result has required keys" do
      check all detections <- list_of(detection_generator(), min_length: 0, max_length: 10) do
        {:ok, result} = PatternDetector.analyze_decision_impact(detections)

        assert Map.has_key?(result, :affected_decision_types)
        assert Map.has_key?(result, :corruption_vectors)
        assert Map.has_key?(result, :bifurcation_points)
        assert Map.has_key?(result, :recommended_safeguards)
      end
    end

    property "safeguards are unique" do
      check all detections <- list_of(detection_generator(), min_length: 1, max_length: 10) do
        {:ok, result} = PatternDetector.analyze_decision_impact(detections)

        assert result.recommended_safeguards == Enum.uniq(result.recommended_safeguards)
      end
    end
  end

  describe "analyze_epistemic_network/2 properties" do
    property "always returns {:ok, map}" do
      check all kb <- knowledge_base_generator() do
        {:ok, result} = PatternDetector.analyze_epistemic_network(kb)
        assert is_map(result)
      end
    end

    property "result has required keys" do
      check all kb <- knowledge_base_generator() do
        {:ok, result} = PatternDetector.analyze_epistemic_network(kb)

        assert Map.has_key?(result, :source_diversity)
        assert Map.has_key?(result, :circular_structures)
        assert Map.has_key?(result, :single_point_failures)
        assert Map.has_key?(result, :contamination_risk)
        assert Map.has_key?(result, :network_health)
      end
    end

    property "source_diversity is between 0 and 1" do
      check all kb <- knowledge_base_generator() do
        {:ok, result} = PatternDetector.analyze_epistemic_network(kb)

        assert result.source_diversity >= 0.0
        assert result.source_diversity <= 1.0
      end
    end

    property "network_health is between 0 and 1" do
      check all kb <- knowledge_base_generator() do
        {:ok, result} = PatternDetector.analyze_epistemic_network(kb)

        assert result.network_health >= 0.0
        assert result.network_health <= 1.0
      end
    end
  end

  # Helper generators

  defp detection_generator do
    pattern_ids = [:confirmation_bias, :authority_bias, :anchoring_bias, :framing_effect,
                   :scarcity_fabrication, :social_proof_manufacturing, :foot_in_door]
    severities = [:low, :medium, :high, :critical]

    gen all pattern_id <- member_of(pattern_ids),
            confidence <- float(min: 0.0, max: 1.0),
            severity <- member_of(severities) do
      %{
        pattern_id: pattern_id,
        confidence: Float.round(confidence, 2),
        severity: severity
      }
    end
  end

  defp knowledge_base_generator do
    gen all num_claims <- integer(1..10),
            num_sources <- integer(1..5) do
      %{
        claims: Enum.map(1..num_claims, &%{id: "claim_#{&1}", content: "Claim #{&1}"}),
        sources: Enum.map(1..num_sources, &%{id: "source_#{&1}", type: :primary})
      }
    end
  end
end
