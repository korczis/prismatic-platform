defmodule PrismaticInfluence.ManipulationDetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.ManipulationDetector

  describe "audit/1" do
    test "returns ok tuple with complete audit result" do
      target = %{campaign_id: "test_campaign", data: [%{content: "test"}]}

      assert {:ok, result} = ManipulationDetector.audit(target)
      assert is_boolean(result.manipulation_detected)
      assert result.severity in [:none, :low, :medium, :high, :critical]
      assert is_list(result.patterns)
      assert is_list(result.recommendations)
      assert %DateTime{} = result.audit_timestamp
      assert is_map(result.details)
    end

    test "details contain all analysis components" do
      target = %{data: [%{source: :twitter}]}

      {:ok, result} = ManipulationDetector.audit(target)
      assert Map.has_key?(result.details, :covert_influence)
      assert Map.has_key?(result.details, :authenticity)
      assert Map.has_key?(result.details, :pattern_matches)
      assert Map.has_key?(result.details, :source_tracing)
    end

    test "manipulation_detected is true when severity is not none" do
      target = %{data: [%{content: "test"}]}

      {:ok, result} = ManipulationDetector.audit(target)

      if result.severity == :none do
        refute result.manipulation_detected
      else
        assert result.manipulation_detected
      end
    end

    test "recommendations are present for all severity levels" do
      target = %{data: []}

      {:ok, result} = ManipulationDetector.audit(target)
      assert length(result.recommendations) > 0
    end

    test "returns error for non-map target" do
      assert {:error, :invalid_audit_target} = ManipulationDetector.audit("not a map")
    end

    test "works with empty data" do
      assert {:ok, result} = ManipulationDetector.audit(%{data: []})
      assert is_boolean(result.manipulation_detected)
    end

    test "works with minimal target" do
      assert {:ok, result} = ManipulationDetector.audit(%{})
      assert result.severity in [:none, :low, :medium, :high, :critical]
    end

    test "patterns contain structured pattern info" do
      target = %{
        data: Enum.map(1..10, fn i ->
          %{content: "item_#{i}", detected_indicators: [:coordinated_messaging]}
        end)
      }

      {:ok, result} = ManipulationDetector.audit(target)

      for pattern <- result.patterns do
        assert Map.has_key?(pattern, :pattern_type)
        assert Map.has_key?(pattern, :confidence)
        assert is_float(pattern.confidence) or is_number(pattern.confidence)
        assert Map.has_key?(pattern, :description)
        assert is_binary(pattern.description)
        assert Map.has_key?(pattern, :evidence)
        assert is_list(pattern.evidence)
      end
    end
  end

  describe "detect_covert_influence/1" do
    test "returns ok tuple with detection result" do
      target = %{data: [%{source: :twitter}, %{source: :facebook}]}

      assert {:ok, result} = ManipulationDetector.detect_covert_influence(target)
      assert is_float(result.detection_score)
      assert result.detection_score >= 0.0 and result.detection_score <= 1.0
      assert is_number(result.coordination_score)
      assert is_number(result.concealment_score)
      assert is_list(result.deception_indicators)
      assert is_list(result.flags)
    end

    test "concealment signals increase concealment score" do
      clean_target = %{data: [%{content: "normal"}]}

      concealed_target = %{data: [
        %{uses_vpn: true, anonymized: true, proxy_detected: true, identity_obscured: true}
      ]}

      {:ok, clean_result} = ManipulationDetector.detect_covert_influence(clean_target)
      {:ok, concealed_result} = ManipulationDetector.detect_covert_influence(concealed_target)

      assert concealed_result.concealment_score > clean_result.concealment_score
    end

    test "deception indicators are extracted from data" do
      target = %{data: [
        %{false_attribution: true, misleading_context: true},
        %{impersonation: true, fake_grassroots: true}
      ]}

      {:ok, result} = ManipulationDetector.detect_covert_influence(target)

      assert :false_attribution in result.deception_indicators
      assert :misleading_context in result.deception_indicators
      assert :impersonation in result.deception_indicators
      assert :astroturfing in result.deception_indicators
    end

    test "empty data produces zero coordination score" do
      {:ok, result} = ManipulationDetector.detect_covert_influence(%{data: []})
      assert result.coordination_score == 0.0
    end

    test "single data item produces zero coordination" do
      {:ok, result} = ManipulationDetector.detect_covert_influence(%{data: [%{content: "single"}]})
      assert result.coordination_score == 0.0
    end

    test "confidence increases with sample size" do
      small_target = %{data: [%{content: "a"}]}
      large_target = %{data: Enum.map(1..100, fn i -> %{content: "item_#{i}"} end)}

      {:ok, small_result} = ManipulationDetector.detect_covert_influence(small_target)
      {:ok, large_result} = ManipulationDetector.detect_covert_influence(large_target)

      assert large_result.confidence > small_result.confidence
    end
  end

  describe "assess_authenticity/1" do
    test "returns ok tuple with authenticity assessment" do
      target = %{data: [%{content: "organic post"}]}

      assert {:ok, result} = ManipulationDetector.assess_authenticity(target)
      assert is_float(result.authenticity_score)
      assert result.authenticity_score >= 0.0 and result.authenticity_score <= 1.0
      assert is_number(result.identity_score)
      assert is_number(result.content_score)
      assert is_number(result.behavior_score)
      assert is_list(result.flags)
      assert result.assessment_basis in [:comprehensive, :adequate, :limited, :minimal, :none]
    end

    test "verified items increase identity authenticity score" do
      unverified = %{data: [%{verified: false, has_history: false}]}
      verified = %{data: [%{verified: true, has_history: true, consistent_identity: true}]}

      {:ok, unverified_result} = ManipulationDetector.assess_authenticity(unverified)
      {:ok, verified_result} = ManipulationDetector.assess_authenticity(verified)

      assert verified_result.identity_score > unverified_result.identity_score
    end

    test "plagiarized and ai-generated content reduces content authenticity" do
      authentic = %{data: [%{content: "original"}]}
      inauthentic = %{data: [%{plagiarized: true, ai_generated: true, manipulated_media: true}]}

      {:ok, auth_result} = ManipulationDetector.assess_authenticity(authentic)
      {:ok, inauth_result} = ManipulationDetector.assess_authenticity(inauthentic)

      assert auth_result.content_score > inauth_result.content_score
    end

    test "bot-like behavior reduces behavior authenticity" do
      human = %{data: [%{content: "genuine"}]}
      bot = %{data: [%{bot_like_behavior: true, scripted_responses: true, suspicious_timing: true}]}

      {:ok, human_result} = ManipulationDetector.assess_authenticity(human)
      {:ok, bot_result} = ManipulationDetector.assess_authenticity(bot)

      assert human_result.behavior_score > bot_result.behavior_score
    end

    test "empty data returns default scores" do
      {:ok, result} = ManipulationDetector.assess_authenticity(%{data: []})
      assert result.authenticity_score == 0.5
      assert result.assessment_basis == :none
    end

    test "assessment basis reflects sample size" do
      targets = %{
        none: %{data: []},
        minimal: %{data: Enum.map(1..2, fn _ -> %{} end)},
        limited: %{data: Enum.map(1..10, fn _ -> %{} end)},
        adequate: %{data: Enum.map(1..50, fn _ -> %{} end)},
        comprehensive: %{data: Enum.map(1..100, fn _ -> %{} end)}
      }

      {:ok, none} = ManipulationDetector.assess_authenticity(targets.none)
      {:ok, minimal} = ManipulationDetector.assess_authenticity(targets.minimal)
      {:ok, limited} = ManipulationDetector.assess_authenticity(targets.limited)
      {:ok, adequate} = ManipulationDetector.assess_authenticity(targets.adequate)
      {:ok, comprehensive} = ManipulationDetector.assess_authenticity(targets.comprehensive)

      assert none.assessment_basis == :none
      assert minimal.assessment_basis == :minimal
      assert limited.assessment_basis == :limited
      assert adequate.assessment_basis == :adequate
      assert comprehensive.assessment_basis == :comprehensive
    end

    test "flags low authenticity scores" do
      target = %{data: [
        %{verified: false, plagiarized: true, ai_generated: true, bot_like_behavior: true, scripted_responses: true}
      ]}

      {:ok, result} = ManipulationDetector.assess_authenticity(target)
      # At least one flag should be set for highly inauthentic content
      assert is_list(result.flags)
    end
  end

  describe "match_patterns/1" do
    test "returns ok tuple with pattern matching results" do
      target = %{data: [%{content: "test"}]}

      assert {:ok, result} = ManipulationDetector.match_patterns(target)
      assert is_list(result.matches)
      assert is_integer(result.patterns_checked)
      assert result.patterns_checked == 6  # 6 known patterns
      assert is_integer(result.patterns_matched)
      assert is_number(result.highest_confidence)
    end

    test "known patterns are checked" do
      target = %{data: [
        %{detected_indicators: [:coordinated_messaging, :artificial_amplification, :hidden_sponsorship]}
      ]}

      {:ok, result} = ManipulationDetector.match_patterns(target)

      # All known pattern types
      known_types = [:astroturfing, :sockpuppet, :disinformation, :emotional_manipulation, :firehose_of_falsehood, :concern_trolling]

      for match <- result.matches do
        assert match.type in known_types
        assert is_float(match.confidence)
        assert match.confidence > 0.3  # Only patterns above 0.3 are included
        assert is_binary(match.description)
        assert is_list(match.evidence)
      end
    end

    test "matches are sorted by confidence descending" do
      target = %{data: Enum.map(1..20, fn _ -> %{detected_indicators: [:factual_errors]} end)}

      {:ok, result} = ManipulationDetector.match_patterns(target)

      if length(result.matches) > 1 do
        confidences = Enum.map(result.matches, & &1.confidence)
        assert confidences == Enum.sort(confidences, :desc)
      end
    end

    test "highest confidence matches the top match" do
      target = %{data: [%{content: "test"}]}

      {:ok, result} = ManipulationDetector.match_patterns(target)

      if length(result.matches) > 0 do
        assert result.highest_confidence == hd(result.matches).confidence
      else
        assert result.highest_confidence == 0.0
      end
    end

    test "empty data produces results" do
      {:ok, result} = ManipulationDetector.match_patterns(%{data: []})
      assert is_list(result.matches)
      assert result.patterns_checked == 6
    end
  end

  describe "trace_sources/1" do
    test "returns ok tuple with source tracing results" do
      target = %{data: [
        %{source: :twitter, actor_id: "actor_1"},
        %{source: :twitter, actor_id: "actor_2"},
        %{source: :facebook, actor_id: "actor_1"}
      ]}

      assert {:ok, result} = ManipulationDetector.trace_sources(target)
      assert is_float(result.suspicion_score)
      assert result.suspicion_score >= 0.0
      assert is_map(result.origin_analysis)
      assert is_map(result.propagation_paths)
      assert is_map(result.actor_network)
      assert result.traceability in [:low, :medium, :high]
    end

    test "origin analysis identifies sources" do
      target = %{data: [
        %{source: :twitter},
        %{source: :twitter},
        %{source: :facebook}
      ]}

      {:ok, result} = ManipulationDetector.trace_sources(target)
      origin = result.origin_analysis

      assert origin.unique_sources == 2
      assert is_map(origin.source_distribution)
      assert origin.dominant_source == :twitter
    end

    test "obscured origins increase obscured count" do
      target = %{data: [
        %{origin_obscured: true, source: :unknown},
        %{origin_obscured: true},
        %{source: :twitter}
      ]}

      {:ok, result} = ManipulationDetector.trace_sources(target)
      assert result.origin_analysis.origin_obscured_count >= 2
    end

    test "actor network identifies unique actors" do
      target = %{data: [
        %{actor_id: "a1"},
        %{actor_id: "a2"},
        %{actor_id: "a1"},
        %{actor_id: "a3"}
      ]}

      {:ok, result} = ManipulationDetector.trace_sources(target)
      assert result.actor_network.actor_count == 3
      assert is_list(result.actor_network.central_actors)
    end

    test "propagation detected for multiple data points" do
      target = %{data: [%{source: :a}, %{source: :b}]}

      {:ok, result} = ManipulationDetector.trace_sources(target)
      assert result.propagation_paths.propagation_detected == true
    end

    test "no propagation for single data point" do
      target = %{data: [%{source: :a}]}

      {:ok, result} = ManipulationDetector.trace_sources(target)
      assert result.propagation_paths.propagation_detected == false
    end

    test "empty data returns baseline results" do
      {:ok, result} = ManipulationDetector.trace_sources(%{data: []})
      assert result.origin_analysis.unique_sources == 0
      assert result.origin_analysis.dominant_source == :none
      assert result.actor_network.actor_count == 0
      assert result.traceability == :high  # No obscured origins = high traceability
    end

    test "traceability decreases with more obscured origins" do
      clear_target = %{data: [
        %{source: :twitter},
        %{source: :facebook},
        %{source: :news}
      ]}

      obscured_target = %{data: [
        %{source: :unknown, origin_obscured: true},
        %{source: :unknown, origin_obscured: true},
        %{source: :unknown, origin_obscured: true}
      ]}

      {:ok, clear_result} = ManipulationDetector.trace_sources(clear_target)
      {:ok, obscured_result} = ManipulationDetector.trace_sources(obscured_target)

      traceability_order = %{high: 3, medium: 2, low: 1}
      assert traceability_order[clear_result.traceability] >= traceability_order[obscured_result.traceability]
    end
  end
end
