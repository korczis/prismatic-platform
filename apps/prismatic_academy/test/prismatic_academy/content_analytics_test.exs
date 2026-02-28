defmodule PrismaticAcademy.ContentAnalyticsTest do
  use ExUnit.Case

  alias PrismaticAcademy.ContentAnalytics
  alias PrismaticAcademy.ContentEnhancer.ContentMetrics

  @table :prismatic_academy_content_metrics

  setup do
    # Clean up ETS table if it exists from a previous test
    if :ets.whereis(@table) != :undefined do
      :ets.delete(@table)
    end

    # Initialize fresh table for each test
    ContentAnalytics.init()

    on_exit(fn ->
      if :ets.whereis(@table) != :undefined do
        :ets.delete(@table)
      end
    end)

    :ok
  end

  # -- init/0 --

  describe "init/0" do
    test "creates ETS table" do
      # Table already created in setup, verify it exists
      assert :ets.whereis(@table) != :undefined
    end

    test "is idempotent - calling twice does not raise" do
      assert :ok = ContentAnalytics.init()
      assert :ok = ContentAnalytics.init()
      assert :ets.whereis(@table) != :undefined
    end

    test "creates a named, public, set table" do
      info = :ets.info(@table)
      assert Keyword.get(info, :type) == :set
      assert Keyword.get(info, :protection) == :public
      assert Keyword.get(info, :named_table) == true
    end
  end

  # -- get_content_metrics/1 --

  describe "get_content_metrics/1" do
    test "returns default metrics for unknown content" do
      {:ok, metrics} = ContentAnalytics.get_content_metrics("unknown-content-id")

      assert %ContentMetrics{} = metrics
      assert metrics.content_id == "unknown-content-id"
      assert metrics.view_count == 0
      assert metrics.unique_viewers == 0
      assert metrics.completion_rate == 0.0
      assert metrics.avg_time_spent == 0
      assert metrics.median_time_spent == 0
      assert metrics.bounce_rate == 0.0
      assert metrics.engagement_score == 0.0
      assert metrics.confusion_points == []
      assert metrics.success_indicators == []
      assert metrics.feedback_sentiment == 0.5
      assert metrics.scroll_depth_avg == 0.0
      assert metrics.interaction_count == 0
      assert metrics.help_request_count == 0
      assert metrics.content_health_score == 0.0
    end

    test "returns {:error, :not_initialized} when table is missing" do
      :ets.delete(@table)

      assert {:error, :not_initialized} = ContentAnalytics.get_content_metrics("any-id")
    end

    test "returns stored metrics for known content" do
      ContentAnalytics.track_interaction("user1", "content-42", :view)

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-42")
      assert metrics.content_id == "content-42"
      assert metrics.view_count == 1
    end

    test "default metrics include a DateTime for updated_at" do
      {:ok, metrics} = ContentAnalytics.get_content_metrics("fresh-content")
      assert %DateTime{} = metrics.updated_at
    end
  end

  # -- track_interaction/4 --

  describe "track_interaction/4" do
    test "increments view_count for :view interaction" do
      assert :ok = ContentAnalytics.track_interaction("user1", "content-1", :view)

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.view_count == 1
    end

    test "increments view_count multiple times" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)
      ContentAnalytics.track_interaction("user2", "content-1", :view)
      ContentAnalytics.track_interaction("user3", "content-1", :view)

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.view_count == 3
    end

    test "does not increment view_count for non-view interactions" do
      ContentAnalytics.track_interaction("user1", "content-1", :scroll)
      ContentAnalytics.track_interaction("user1", "content-1", :click)
      ContentAnalytics.track_interaction("user1", "content-1", :copy)
      ContentAnalytics.track_interaction("user1", "content-1", :bookmark)

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.view_count == 0
    end

    test "updates updated_at timestamp" do
      before = DateTime.utc_now()
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert DateTime.compare(metrics.updated_at, before) in [:gt, :eq]
    end

    test "returns :ok on success" do
      result = ContentAnalytics.track_interaction("user1", "content-1", :view, %{source: "web"})
      assert result == :ok
    end

    test "accepts optional metadata map" do
      assert :ok =
               ContentAnalytics.track_interaction("user1", "content-1", :click, %{
                 element: "button",
                 position: 42
               })
    end

    test "isolates metrics between different content IDs" do
      ContentAnalytics.track_interaction("user1", "content-A", :view)
      ContentAnalytics.track_interaction("user1", "content-A", :view)
      ContentAnalytics.track_interaction("user1", "content-B", :view)

      {:ok, metrics_a} = ContentAnalytics.get_content_metrics("content-A")
      {:ok, metrics_b} = ContentAnalytics.get_content_metrics("content-B")

      assert metrics_a.view_count == 2
      assert metrics_b.view_count == 1
    end
  end

  # -- record_engagement/3 --

  describe "record_engagement/3" do
    test "updates avg_time_spent" do
      # First track a view so view_count > 0
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 120,
        scroll_depth: 80,
        interactions: 3
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      # With 1 view, avg = (0 * 0 + 120) / 1 = 120
      assert metrics.avg_time_spent == 120
    end

    test "updates engagement_score based on weighted formula" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 300,
        scroll_depth: 100,
        interactions: 5
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      # scroll: min(100/100, 1.0) * 0.3 = 0.3
      # time: min(300/300, 1.0) * 0.4 = 0.4
      # interactions: min(5/5, 1.0) * 0.3 = 0.3
      # total = 1.0
      assert metrics.engagement_score == 1.0
    end

    test "engagement_score with partial values" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 150,
        scroll_depth: 50,
        interactions: 2
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      # scroll: min(50/100, 1.0) * 0.3 = 0.15
      # time: min(150/300, 1.0) * 0.4 = 0.2
      # interactions: min(2/5, 1.0) * 0.3 = 0.12
      # total = 0.47
      assert metrics.engagement_score == 0.47
    end

    test "engagement_score caps at 1.0 for extreme values" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 9999,
        scroll_depth: 500,
        interactions: 100
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.engagement_score == 1.0
    end

    test "updates scroll_depth_avg" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        scroll_depth: 75,
        time_spent_seconds: 60,
        interactions: 1
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.scroll_depth_avg == 75.0
    end

    test "accumulates interaction_count" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{interactions: 3})
      ContentAnalytics.record_engagement("user2", "content-1", %{interactions: 5})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.interaction_count == 8
    end

    test "handles missing engagement data keys with defaults" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.avg_time_spent == 0
      assert metrics.engagement_score == 0.0
      assert metrics.scroll_depth_avg == 0.0
    end

    test "avg_time_spent when view_count is zero uses time_spent directly" do
      # Do NOT track a view first -- view_count stays at 0
      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 200
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.avg_time_spent == 200
    end
  end

  # -- record_confusion_signal/4 --

  describe "record_confusion_signal/4" do
    test "adds a confusion point to the list" do
      ContentAnalytics.record_confusion_signal("user1", "content-1", :stuck, %{
        section: "intro"
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert length(metrics.confusion_points) == 1

      [point] = metrics.confusion_points
      assert point.type == :stuck
      assert point.section == "intro"
      assert point.user_id == "user1"
      assert %DateTime{} = point.timestamp
    end

    test "accumulates multiple confusion points" do
      ContentAnalytics.record_confusion_signal("user1", "content-1", :stuck, %{
        section: "section-1"
      })

      ContentAnalytics.record_confusion_signal("user2", "content-1", :help_requested, %{
        section: "section-2"
      })

      ContentAnalytics.record_confusion_signal("user3", "content-1", :backtrack, %{
        section: "section-1"
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert length(metrics.confusion_points) == 3
    end

    test "newest confusion point is first in list (prepended)" do
      ContentAnalytics.record_confusion_signal("user1", "content-1", :first, %{section: "a"})
      ContentAnalytics.record_confusion_signal("user2", "content-1", :second, %{section: "b"})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      [newest | _] = metrics.confusion_points
      assert newest.type == :second
    end

    test "handles nil section in context" do
      ContentAnalytics.record_confusion_signal("user1", "content-1", :confused, %{})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      [point] = metrics.confusion_points
      assert point.section == nil
    end
  end

  # -- record_success_signal/3 --

  describe "record_success_signal/3" do
    test "adds a success indicator" do
      ContentAnalytics.record_success_signal("user1", "content-1", %{
        outcome: :mastered,
        confidence: 0.95
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert length(metrics.success_indicators) == 1

      [indicator] = metrics.success_indicators
      assert indicator.outcome == :mastered
      assert indicator.confidence == 0.95
      assert indicator.user_id == "user1"
      assert %DateTime{} = indicator.timestamp
    end

    test "uses default outcome and confidence when not provided" do
      ContentAnalytics.record_success_signal("user1", "content-1", %{})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      [indicator] = metrics.success_indicators
      assert indicator.outcome == :completed
      assert indicator.confidence == 1.0
    end

    test "updates completion_rate when view_count > 0" do
      # First view
      ContentAnalytics.track_interaction("user1", "content-1", :view)
      ContentAnalytics.track_interaction("user2", "content-1", :view)

      # One success out of 2 views
      ContentAnalytics.record_success_signal("user1", "content-1", %{outcome: :completed})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.completion_rate == 0.5
    end

    test "completion_rate does not exceed 1.0" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      # Two successes for 1 view
      ContentAnalytics.record_success_signal("user1", "content-1", %{})
      ContentAnalytics.record_success_signal("user2", "content-1", %{})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.completion_rate <= 1.0
    end

    test "completion_rate stays unchanged when view_count is 0" do
      ContentAnalytics.record_success_signal("user1", "content-1", %{})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      # view_count is 0 so completed = false, keeps default 0.0
      assert metrics.completion_rate == 0.0
    end

    test "accumulates multiple success indicators" do
      ContentAnalytics.track_interaction("u1", "c1", :view)
      ContentAnalytics.track_interaction("u2", "c1", :view)
      ContentAnalytics.track_interaction("u3", "c1", :view)

      ContentAnalytics.record_success_signal("u1", "c1", %{confidence: 0.9})
      ContentAnalytics.record_success_signal("u2", "c1", %{confidence: 0.7})

      {:ok, metrics} = ContentAnalytics.get_content_metrics("c1")
      assert length(metrics.success_indicators) == 2
    end
  end

  # -- engagement score calculation edge cases --

  describe "engagement score calculation" do
    test "zero engagement data yields 0.0 score" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 0,
        scroll_depth: 0,
        interactions: 0
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert metrics.engagement_score == 0.0
    end

    test "engagement score is a float rounded to 3 decimals" do
      ContentAnalytics.track_interaction("user1", "content-1", :view)

      ContentAnalytics.record_engagement("user1", "content-1", %{
        time_spent_seconds: 100,
        scroll_depth: 33,
        interactions: 1
      })

      {:ok, metrics} = ContentAnalytics.get_content_metrics("content-1")
      assert is_float(metrics.engagement_score)
      # Verify at most 3 decimal places
      str = Float.to_string(metrics.engagement_score)
      parts = String.split(str, ".")

      if length(parts) == 2 do
        decimal_part = Enum.at(parts, 1)
        assert String.length(decimal_part) <= 3
      end
    end
  end
end
