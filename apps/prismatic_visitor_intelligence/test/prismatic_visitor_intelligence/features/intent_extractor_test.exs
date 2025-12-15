defmodule PrismaticVisitorIntelligence.Features.IntentExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Features.IntentExtractor

  describe "extract/1" do
    test "extracts high intent from pricing page visit" do
      event = %{
        page_url: "/pricing",
        time_on_page: 60,
        scroll_depth_percent: 80,
        interaction_count: 3,
        is_returning: false
      }

      result = IntentExtractor.extract(event)

      assert result.intent_score >= 0.3
      assert result.intent_category == "transactional"
      assert "pricing_page" in Enum.map(result.intent_signals, & &1.signal)
      assert result.page_intents["/pricing"] == "transactional"
      assert length(result.recommendations) > 0
    end

    test "detects investigation intent from feature comparison" do
      event = %{
        page_url: "/compare",
        pages_visited: ["/features", "/compare"],
        time_on_page: 45,
        scroll_depth_percent: 60,
        interaction_count: 2
      }

      result = IntentExtractor.extract(event)

      assert result.intent_category in ["investigational", "transactional"]
      assert "compare_page" in Enum.map(result.intent_signals, & &1.signal)
      assert result.page_intents["/compare"] == "investigational"
    end

    test "identifies high conversion path sequence" do
      event = %{
        page_url: "/signup",
        pages_visited: ["/pricing", "/demo", "/signup"],
        time_on_page: 30,
        scroll_depth_percent: 100,
        interaction_count: 5,
        is_returning: true
      }

      result = IntentExtractor.extract(event)

      assert result.intent_score >= 0.7
      assert result.intent_category == "transactional"
      assert "high_conversion_path" in Enum.map(result.sequence_patterns, & &1.pattern)
      assert result.intent_phase in ["decision", "ready_to_buy"]
    end

    test "handles informational content browsing" do
      event = %{
        page_url: "/blog/article",
        pages_visited: ["/blog", "/resources"],
        time_on_page: 120,
        scroll_depth_percent: 90,
        interaction_count: 1
      }

      result = IntentExtractor.extract(event)

      assert result.intent_category == "informational"
      assert result.intent_score < 0.5
      assert result.intent_phase in ["research", "awareness"]
    end

    test "calculates behavioral modifiers correctly" do
      event = %{
        page_url: "/demo",
        time_on_page: 90,  # High dwell time
        scroll_depth_percent: 95,  # Deep scroll
        interaction_count: 8,  # High interaction
        is_returning: true  # Returning visitor
      }

      result = IntentExtractor.extract(event)

      # High behavioral engagement should boost score
      assert result.behavioral_indicators.dwell_time == 90
      assert result.behavioral_indicators.scroll_depth == 95
      assert result.behavioral_indicators.interaction_count == 8
      assert result.behavioral_indicators.is_returning == true
      assert result.intent_score >= 0.6
    end
  end

  describe "extract_session_intent/1" do
    test "analyzes intent evolution across multiple events" do
      events = [
        %{page_url: "/", timestamp: ~U[2024-01-01 10:00:00Z]},
        %{page_url: "/features", timestamp: ~U[2024-01-01 10:05:00Z]},
        %{page_url: "/pricing", timestamp: ~U[2024-01-01 10:10:00Z]},
        %{page_url: "/demo", timestamp: ~U[2024-01-01 10:15:00Z]}
      ]

      result = IntentExtractor.extract_session_intent(events)

      assert result.session_intent_score >= 0.5
      assert result.dominant_category in ["transactional", "investigational"]
      assert length(result.intent_evolution) == 4
      assert length(result.strongest_signals) > 0
      assert result.pages_analyzed == 4
    end

    test "detects increasing intent pattern" do
      events = [
        %{page_url: "/blog", time_on_page: 20},
        %{page_url: "/features", time_on_page: 40},
        %{page_url: "/pricing", time_on_page: 60},
        %{page_url: "/demo", time_on_page: 80}
      ]

      result = IntentExtractor.extract_session_intent(events)

      # Should detect progression towards higher intent
      assert result.session_intent_score >= 0.6
      assert "Intent increasing - prioritize engagement" in result.session_recommendations
    end
  end

  describe "classify_realtime/1" do
    test "quickly classifies transactional intent" do
      event = %{page_url: "/pricing"}

      result = IntentExtractor.classify_realtime(event)

      assert result.intent_category == :transactional
      assert result.intent_score == 0.8
      assert result.is_high_intent == true
      assert result.requires_followup == true
    end

    test "quickly classifies support intent" do
      event = %{page_url: "/support/help"}

      result = IntentExtractor.classify_realtime(event)

      assert result.intent_category == :support
      assert result.intent_score == 0.5
      assert result.is_high_intent == false
      assert result.requires_followup == true
    end

    test "quickly classifies informational intent" do
      event = %{page_url: "/blog/article"}

      result = IntentExtractor.classify_realtime(event)

      assert result.intent_category == :informational
      assert result.intent_score == 0.3
      assert result.is_high_intent == false
      assert result.requires_followup == false
    end

    test "handles unknown pages" do
      event = %{page_url: "/random/page"}

      result = IntentExtractor.classify_realtime(event)

      assert result.intent_category == :unknown
      assert result.intent_score == 0.2
      assert result.is_high_intent == false
      assert result.requires_followup == false
    end
  end

  describe "edge cases" do
    test "handles missing page_url" do
      event = %{timestamp: DateTime.utc_now()}

      result = IntentExtractor.extract(event)

      assert is_map(result)
      assert result.intent_score >= 0.0
      assert result.intent_category in ["unknown", "informational"]
    end

    test "handles empty pages_visited" do
      event = %{
        page_url: "/pricing",
        pages_visited: []
      }

      result = IntentExtractor.extract(event)

      assert is_map(result)
      assert result.page_intents["/pricing"] == "transactional"
      assert length(result.sequence_patterns) == 0  # No sequences with single page
    end

    test "handles nil values gracefully" do
      event = %{
        page_url: nil,
        pages_visited: nil,
        time_on_page: nil,
        scroll_depth_percent: nil
      }

      result = IntentExtractor.extract(event)

      assert is_map(result)
      assert result.intent_score >= 0.0
      assert is_list(result.recommendations)
    end
  end

  describe "recommendations" do
    test "provides high-intent recommendations" do
      event = %{
        page_url: "/demo",
        pages_visited: ["/pricing", "/demo"],
        time_on_page: 60,
        scroll_depth_percent: 90
      }

      result = IntentExtractor.extract(event)

      recommendations = result.recommendations
      assert is_list(recommendations)
      assert length(recommendations) > 0

      # Should include sales-focused recommendations
      assert Enum.any?(recommendations, &String.contains?(&1, "sales"))
    end

    test "provides enterprise-specific recommendations" do
      event = %{
        page_url: "/enterprise",
        pages_visited: ["/enterprise", "/contact"],
        time_on_page: 45
      }

      result = IntentExtractor.extract(event)

      assert "Connect with enterprise team" in result.recommendations or
             "Schedule executive briefing" in result.recommendations
    end
  end
end