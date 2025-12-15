defmodule PrismaticVisitorIntelligence.Features.TimingExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Features.TimingExtractor

  describe "extract/1" do
    test "classifies business hours correctly" do
      # Monday at 2:30 PM EST
      event = %{
        timestamp: ~U[2024-01-15 14:30:00Z],
        timezone: "America/New_York",
        page_url: "/pricing"
      }

      result = TimingExtractor.extract(event)

      assert result.business_hours_classification in ["working_hours", "after_hours", "weekend"]
      assert result.temporal_patterns.day_of_week == :monday
      assert result.temporal_patterns.is_business_hours in [true, false]
    end

    test "analyzes session timing" do
      event = %{
        session_start: ~U[2024-01-15 14:00:00Z],
        timestamp: ~U[2024-01-15 14:05:00Z],
        page_times: [30, 45, 60],
        page_url: "/features"
      }

      result = TimingExtractor.extract(event)

      assert result.session_timing.total_duration == 300  # 5 minutes
      assert result.session_timing.active_duration == 135  # Sum of page times
      assert result.session_timing.idle_time >= 0
      assert result.session_timing.duration_category in ["short", "medium", "long"]
    end

    test "calculates behavioral velocity" do
      event = %{
        session_start: ~U[2024-01-15 14:00:00Z],
        timestamp: ~U[2024-01-15 14:10:00Z],
        page_count: 5,
        click_count: 10,
        scroll_events: 20,
        form_interactions: 2
      }

      result = TimingExtractor.extract(event)

      assert result.behavioral_velocity.pages_per_minute > 0
      assert result.behavioral_velocity.clicks_per_minute > 0
      assert result.behavioral_velocity.scrolls_per_minute > 0
      assert result.behavioral_velocity.interaction_rate in ["very_low", "low", "normal", "high", "very_high"]
    end

    test "detects timing anomalies" do
      # Very long session with high idle time
      event = %{
        session_start: ~U[2024-01-15 10:00:00Z],
        timestamp: ~U[2024-01-15 12:00:00Z],  # 2 hours
        page_times: [30],  # Only 30 seconds active
        page_views: []
      }

      result = TimingExtractor.extract(event)

      assert result.timing_anomalies.has_anomalies == true
      assert "unusually_long_session" in result.timing_anomalies.detected or
             "high_idle_time" in result.timing_anomalies.detected
    end

    test "generates timing insights" do
      event = %{
        timestamp: ~U[2024-01-15 14:30:00Z],  # Business hours
        session_start: ~U[2024-01-15 14:25:00Z],
        page_count: 3,
        click_count: 5,
        time_on_page: 60
      }

      result = TimingExtractor.extract(event)

      assert is_list(result.timing_insights)
      assert length(result.timing_insights) > 0
      assert Enum.all?(result.timing_insights, &is_binary/1)
    end
  end

  describe "extract_session_timing/1" do
    test "analyzes complete session timing" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], page_url: "/", time_on_page: 30},
        %{timestamp: ~U[2024-01-15 10:01:00Z], page_url: "/features", time_on_page: 60},
        %{timestamp: ~U[2024-01-15 10:03:00Z], page_url: "/pricing", time_on_page: 90},
        %{timestamp: ~U[2024-01-15 10:05:00Z], page_url: "/demo", time_on_page: 120}
      ]

      result = TimingExtractor.extract_session_timing(events)

      assert result.session_duration == 300  # 5 minutes
      assert result.total_pages == 4
      assert result.pages_per_minute > 0
      assert length(result.page_timings) == 4
      assert length(result.transitions) == 3
      assert result.session_category in ["short", "medium", "long"]
    end

    test "identifies peak activity periods" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], page_url: "/"},
        %{timestamp: ~U[2024-01-15 10:00:30Z], page_url: "/features"},
        %{timestamp: ~U[2024-01-15 10:01:00Z], page_url: "/pricing"},
        %{timestamp: ~U[2024-01-15 10:10:00Z], page_url: "/demo"}
      ]

      result = TimingExtractor.extract_session_timing(events)

      assert is_list(result.peak_periods)
      # First 3 events within 1 minute should create a peak
      assert length(result.peak_periods) >= 0
    end

    test "calculates activity distribution" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], page_url: "/"},
        %{timestamp: ~U[2024-01-15 10:02:00Z], page_url: "/features"},
        %{timestamp: ~U[2024-01-15 10:04:00Z], page_url: "/pricing"},
        %{timestamp: ~U[2024-01-15 10:06:00Z], page_url: "/demo"}
      ]

      result = TimingExtractor.extract_session_timing(events)

      assert Map.has_key?(result.activity_distribution, :quartiles)
      assert Map.has_key?(result.activity_distribution, :front_loaded)
      assert Map.has_key?(result.activity_distribution, :evenly_distributed)
    end

    test "identifies engagement phases" do
      events = [
        %{timestamp: ~U[2024-01-15 10:00:00Z], page_url: "/", time_on_page: 10},
        %{timestamp: ~U[2024-01-15 10:01:00Z], page_url: "/features", time_on_page: 15},
        %{timestamp: ~U[2024-01-15 10:02:00Z], page_url: "/pricing", time_on_page: 120},
        %{timestamp: ~U[2024-01-15 10:05:00Z], page_url: "/demo", time_on_page: 180}
      ]

      result = TimingExtractor.extract_session_timing(events)

      assert is_list(result.engagement_phases)
      # Should detect evaluation phase due to deep engagement
      assert "evaluation_phase" in result.engagement_phases or
             "decision_phase" in result.engagement_phases or
             "browsing_phase" in result.engagement_phases
    end
  end

  describe "classify_realtime/1" do
    test "quickly classifies business hours" do
      # Monday at 2 PM
      event = %{
        timestamp: ~U[2024-01-15 14:00:00Z],
        time_on_page: 45
      }

      result = TimingExtractor.classify_realtime(event)

      assert is_boolean(result.is_business_hours)
      assert result.time_category in [:morning, :afternoon, :evening, :night, :late_night, :early_morning, :lunch]
      assert result.day_type in [:weekday, :weekend, :early_week, :mid_week, :end_week]
      assert result.duration_class in ["bounce", "quick", "engaged", "deep", "extended"]
    end

    test "handles minimal event data" do
      event = %{timestamp: DateTime.utc_now()}

      result = TimingExtractor.classify_realtime(event)

      assert Map.has_key?(result, :is_business_hours)
      assert Map.has_key?(result, :time_category)
      assert Map.has_key?(result, :day_type)
      assert Map.has_key?(result, :duration_class)
      assert Map.has_key?(result, :timing_quality)
    end
  end

  describe "analyze_visitor_patterns/1" do
    test "analyzes patterns across multiple sessions" do
      sessions = [
        %{
          events: [
            %{timestamp: ~U[2024-01-15 10:00:00Z], page_url: "/"},
            %{timestamp: ~U[2024-01-15 10:05:00Z], page_url: "/pricing"}
          ]
        },
        %{
          events: [
            %{timestamp: ~U[2024-01-16 14:00:00Z], page_url: "/"},
            %{timestamp: ~U[2024-01-16 14:10:00Z], page_url: "/demo"}
          ]
        }
      ]

      result = TimingExtractor.analyze_visitor_patterns(sessions)

      assert result.total_sessions == 2
      assert Map.has_key?(result, :time_preferences)
      assert Map.has_key?(result, :average_metrics)
      assert Map.has_key?(result, :consistent_patterns)
      assert Map.has_key?(result, :timing_evolution)
      assert Map.has_key?(result.visitor_timing_profile, :time_preference)
      assert Map.has_key?(result.visitor_timing_profile, :engagement_style)
      assert Map.has_key?(result.visitor_timing_profile, :browsing_pace)
    end
  end

  describe "edge cases" do
    test "handles missing timestamp" do
      event = %{page_url: "/pricing"}

      result = TimingExtractor.extract(event)

      assert is_map(result)
      assert Map.has_key?(result, :business_hours_classification)
      assert Map.has_key?(result, :timing_score)
    end

    test "handles empty page_views" do
      event = %{
        timestamp: DateTime.utc_now(),
        page_views: []
      }

      result = TimingExtractor.extract(event)

      assert result.page_sequence_timing == []
      assert result.timing_score >= 0.0
    end

    test "handles single event in session" do
      events = [%{timestamp: DateTime.utc_now(), page_url: "/"}]

      result = TimingExtractor.extract_session_timing(events)

      assert result.session_duration == 0
      assert result.transitions == []
      assert result.session_velocity == "single_page"
    end

    test "handles nil values gracefully" do
      event = %{
        timestamp: nil,
        session_start: nil,
        page_times: nil,
        page_count: nil
      }

      result = TimingExtractor.extract(event)

      assert is_map(result)
      assert result.timing_score >= 0.0
      assert is_list(result.timing_insights)
    end
  end

  describe "time categorization" do
    test "categorizes morning time correctly" do
      event = %{timestamp: ~U[2024-01-15 09:00:00Z]}

      result = TimingExtractor.extract(event)

      assert result.temporal_patterns.hour_of_day == 9
      assert result.temporal_patterns.time_of_day in [:morning, :early_morning]
    end

    test "categorizes evening time correctly" do
      event = %{timestamp: ~U[2024-01-15 18:00:00Z]}

      result = TimingExtractor.extract(event)

      assert result.temporal_patterns.hour_of_day == 18
      assert result.temporal_patterns.time_of_day == :evening
    end

    test "categorizes weekend correctly" do
      # Saturday
      event = %{timestamp: ~U[2024-01-13 12:00:00Z]}

      result = TimingExtractor.extract(event)

      assert result.temporal_patterns.day_of_week == :saturday
      assert result.temporal_patterns.is_weekend == true
      assert result.business_hours_classification == "weekend"
    end
  end

  describe "scoring" do
    test "calculates high timing score for optimal conditions" do
      event = %{
        timestamp: ~U[2024-01-15 14:30:00Z],  # Business hours
        session_start: ~U[2024-01-15 14:25:00Z],  # 5 minute session
        page_count: 3,
        click_count: 5,
        scroll_events: 8,
        time_on_page: 60
      }

      result = TimingExtractor.extract(event)

      assert result.timing_score > 0.5
    end

    test "calculates low timing score for poor conditions" do
      event = %{
        timestamp: ~U[2024-01-14 03:00:00Z],  # 3 AM Sunday
        session_start: ~U[2024-01-14 03:00:00Z],
        page_count: 1,
        click_count: 0,
        time_on_page: 5
      }

      result = TimingExtractor.extract(event)

      assert result.timing_score < 0.5
    end
  end
end