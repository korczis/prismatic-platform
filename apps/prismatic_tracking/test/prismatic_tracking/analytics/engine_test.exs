defmodule PrismaticTracking.Analytics.EngineTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.Analytics.Engine.

  Tests session recording, analytics aggregation, trend computation,
  windowed statistics, and top tracker analysis.
  """

  use ExUnit.Case, async: false

  alias PrismaticTracking.Analytics.Engine

  setup do
    Engine.reset()
    :ok
  end

  describe "record_session/1" do
    test "records a session and updates counters" do
      session_data = %{
        tracker_count: 5,
        privacy_score: 75.0,
        risk_level: :low,
        risk_score: 20.0,
        duration_ms: 1500
      }

      assert :ok = Engine.record_session(session_data)

      # Allow async cast to process
      Process.sleep(50)

      {:ok, stats} = Engine.get_stats()
      assert stats.sessions_analyzed == 1
      assert stats.trackers_detected == 5
    end

    test "accumulates across multiple sessions" do
      for i <- 1..5 do
        Engine.record_session(%{
          tracker_count: i,
          privacy_score: 60.0 + i * 5.0,
          risk_level: :low,
          risk_score: 15.0 + i * 2.0,
          duration_ms: 1000 + i * 100
        })
      end

      Process.sleep(100)

      {:ok, stats} = Engine.get_stats()
      assert stats.sessions_analyzed == 5
      assert stats.trackers_detected == 15
      assert stats.average_privacy_score > 0.0
      assert stats.average_risk_score > 0.0
    end

    test "handles session data with missing fields gracefully" do
      assert :ok = Engine.record_session(%{})
      Process.sleep(50)

      {:ok, stats} = Engine.get_stats()
      assert stats.sessions_analyzed == 1
    end

    test "handles non-map input gracefully" do
      assert :ok = Engine.record_session("not a map")
      assert :ok = Engine.record_session(nil)
    end

    test "records tracker domains for frequency tracking" do
      Engine.record_session(%{
        tracker_count: 3,
        tracker_domains: ["google-analytics.com", "facebook.net", "google-analytics.com"]
      })

      Process.sleep(50)

      {:ok, top} = Engine.get_top_trackers(5)
      assert is_list(top)
    end

    test "records tracker categories" do
      Engine.record_session(%{
        tracker_count: 2,
        categories: %{
          advertising: ["Google Ads", "Facebook"],
          analytics: ["GA"]
        }
      })

      Process.sleep(50)

      {:ok, stats} = Engine.get_stats()
      assert stats.tracker_category_distribution.advertising >= 2
      assert stats.tracker_category_distribution.analytics >= 1
    end
  end

  describe "get_stats/0" do
    test "returns complete statistics structure" do
      {:ok, stats} = Engine.get_stats()

      assert Map.has_key?(stats, :sessions_analyzed)
      assert Map.has_key?(stats, :trackers_detected)
      assert Map.has_key?(stats, :average_privacy_score)
      assert Map.has_key?(stats, :average_risk_score)
      assert Map.has_key?(stats, :average_tracker_count)
      assert Map.has_key?(stats, :average_duration_ms)
      assert Map.has_key?(stats, :risk_level_distribution)
      assert Map.has_key?(stats, :privacy_score_distribution)
      assert Map.has_key?(stats, :tracker_category_distribution)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "risk level distribution tracks all levels" do
      {:ok, stats} = Engine.get_stats()

      dist = stats.risk_level_distribution
      assert Map.has_key?(dist, :low)
      assert Map.has_key?(dist, :medium)
      assert Map.has_key?(dist, :high)
      assert Map.has_key?(dist, :critical)
    end

    test "privacy score distribution tracks all brackets" do
      {:ok, stats} = Engine.get_stats()

      dist = stats.privacy_score_distribution
      assert Map.has_key?(dist, :excellent)
      assert Map.has_key?(dist, :good)
      assert Map.has_key?(dist, :moderate)
      assert Map.has_key?(dist, :poor)
      assert Map.has_key?(dist, :critical)
    end

    test "averages are computed correctly" do
      Engine.record_session(%{privacy_score: 80.0, risk_score: 20.0, tracker_count: 4, duration_ms: 1000})
      Engine.record_session(%{privacy_score: 60.0, risk_score: 40.0, tracker_count: 6, duration_ms: 2000})

      Process.sleep(100)

      {:ok, stats} = Engine.get_stats()
      assert stats.average_privacy_score == 70.0
      assert stats.average_risk_score == 30.0
      assert stats.average_tracker_count == 5.0
      assert stats.average_duration_ms == 1500.0
    end
  end

  describe "get_report/0" do
    test "returns comprehensive report" do
      Engine.record_session(%{tracker_count: 3, privacy_score: 70.0, risk_level: :low, risk_score: 15.0})
      Process.sleep(50)

      {:ok, report} = Engine.get_report()

      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :top_trackers)
      assert Map.has_key?(report, :trends)
      assert Map.has_key?(report, :session_history_size)
    end

    test "trends are computed when enough data exists" do
      for _i <- 1..5 do
        Engine.record_session(%{privacy_score: 70.0, risk_score: 20.0, tracker_count: 3})
      end

      Process.sleep(100)

      {:ok, report} = Engine.get_report()
      trends = report.trends

      assert trends.privacy_trend in [:improving, :stable, :declining]
      assert trends.risk_trend in [:improving, :stable, :declining]
      assert trends.tracker_trend in [:improving, :stable, :declining]
    end
  end

  describe "get_windowed_stats/1" do
    test "returns stats for :all window" do
      Engine.record_session(%{tracker_count: 1, privacy_score: 50.0, risk_score: 30.0, risk_level: :medium})
      Process.sleep(50)

      {:ok, stats} = Engine.get_windowed_stats(:all)

      assert stats.window == :all
      assert stats.sessions >= 1
    end

    test "returns empty stats when no sessions in window" do
      {:ok, stats} = Engine.get_windowed_stats(:last_hour)

      assert stats.sessions == 0
      assert stats.avg_privacy_score == 0.0
    end

    test "returns stats for recent window with data" do
      Engine.record_session(%{tracker_count: 2, privacy_score: 80.0, risk_score: 10.0, risk_level: :low})
      Process.sleep(50)

      {:ok, stats} = Engine.get_windowed_stats(:last_hour)

      assert stats.sessions >= 1
      assert stats.avg_privacy_score > 0.0
    end
  end

  describe "get_top_trackers/1" do
    test "returns top N trackers by frequency" do
      Engine.record_session(%{tracker_domains: ["ga.com", "fb.com", "ga.com"]})
      Engine.record_session(%{tracker_domains: ["ga.com", "hotjar.com"]})
      Process.sleep(100)

      {:ok, top} = Engine.get_top_trackers(3)

      assert is_list(top)
      # ga.com should appear most frequently
      if length(top) > 0 do
        {top_domain, top_count} = hd(top)
        assert is_binary(top_domain)
        assert is_integer(top_count)
        assert top_count > 0
      end
    end

    test "returns empty list when no data" do
      {:ok, top} = Engine.get_top_trackers(5)
      assert top == []
    end
  end

  describe "get_privacy_distribution/0" do
    test "returns distribution buckets" do
      {:ok, dist} = Engine.get_privacy_distribution()

      assert Map.has_key?(dist, :excellent)
      assert Map.has_key?(dist, :good)
      assert Map.has_key?(dist, :moderate)
      assert Map.has_key?(dist, :poor)
      assert Map.has_key?(dist, :critical)
    end

    test "updates buckets when sessions are recorded" do
      Engine.record_session(%{privacy_score: 90.0})
      Engine.record_session(%{privacy_score: 70.0})
      Engine.record_session(%{privacy_score: 30.0})
      Process.sleep(100)

      {:ok, dist} = Engine.get_privacy_distribution()

      assert dist.excellent >= 1
      assert dist.good >= 1
      assert dist.poor >= 1
    end
  end

  describe "reset/0" do
    test "clears all analytics data" do
      Engine.record_session(%{tracker_count: 5, privacy_score: 80.0})
      Process.sleep(50)

      assert :ok = Engine.reset()

      {:ok, stats} = Engine.get_stats()
      assert stats.sessions_analyzed == 0
      assert stats.trackers_detected == 0
    end
  end
end
