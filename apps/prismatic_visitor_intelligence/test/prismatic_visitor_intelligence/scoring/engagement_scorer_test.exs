defmodule PrismaticVisitorIntelligence.Scoring.EngagementScorerTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Scoring.EngagementScorer

  describe "calculate/1" do
    test "returns base score for minimal event" do
      event = %{page_views: 1}
      score = EngagementScorer.calculate(event)
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "returns higher score for more page views" do
      low_views = EngagementScorer.calculate(%{page_views: 1})
      high_views = EngagementScorer.calculate(%{page_views: 10})
      assert high_views > low_views
    end

    test "returns higher score for longer time on site" do
      short_time = EngagementScorer.calculate(%{time_on_site_seconds: 30})
      long_time = EngagementScorer.calculate(%{time_on_site_seconds: 600})
      assert long_time > short_time
    end

    test "returns higher score for deeper scroll" do
      shallow = EngagementScorer.calculate(%{scroll_depth_percent: 25})
      deep = EngagementScorer.calculate(%{scroll_depth_percent: 90})
      assert deep > shallow
    end

    test "returns higher score for interactions" do
      no_clicks = EngagementScorer.calculate(%{click_count: 0})
      many_clicks = EngagementScorer.calculate(%{click_count: 10})
      assert many_clicks > no_clicks
    end

    test "returns higher score for return visitors" do
      new_visitor = EngagementScorer.calculate(%{is_returning: false})
      return_visitor = EngagementScorer.calculate(%{is_returning: true, visit_count: 3})
      assert return_visitor > new_visitor
    end

    test "returns higher score for high-value pages" do
      blog_page = EngagementScorer.calculate(%{pages_visited: ["/blog/post-1"]})
      pricing_page = EngagementScorer.calculate(%{pages_visited: ["/pricing"]})
      assert pricing_page > blog_page
    end

    test "returns higher score for high-value referrers" do
      direct = EngagementScorer.calculate(%{referrer: nil})
      google = EngagementScorer.calculate(%{referrer: "https://google.com/search"})
      linkedin = EngagementScorer.calculate(%{referrer: "https://linkedin.com"})

      assert google > direct
      assert linkedin > google  # LinkedIn is in high_value_referrers
    end

    test "calculates weighted score correctly" do
      full_event = %{
        page_views: 5,
        time_on_site_seconds: 300,
        scroll_depth_percent: 75,
        click_count: 5,
        is_returning: true,
        visit_count: 3,
        pages_visited: ["/pricing", "/demo"],
        referrer: "https://google.com"
      }

      score = EngagementScorer.calculate(full_event)
      assert score >= 0.5  # High engagement
      assert score <= 1.0
    end

    test "returns 0.0 for non-map input" do
      assert EngagementScorer.calculate(nil) == 0.0
      assert EngagementScorer.calculate("invalid") == 0.0
      assert EngagementScorer.calculate([]) == 0.0
    end
  end

  describe "calculate_session_score/1" do
    test "calculates session-level engagement" do
      session = %{
        events: [%{page_url: "/home"}, %{page_url: "/pricing"}],
        page_views: 5,
        total_time_seconds: 200,
        unique_pages: 3,
        is_returning: true
      }

      score = EngagementScorer.calculate_session_score(session)
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "adds multi-page bonus" do
      single_page = %{
        events: [],
        page_views: 1,
        total_time_seconds: 60,
        unique_pages: 1
      }

      multi_page = %{
        events: [],
        page_views: 5,
        total_time_seconds: 60,
        unique_pages: 5
      }

      single_score = EngagementScorer.calculate_session_score(single_page)
      multi_score = EngagementScorer.calculate_session_score(multi_page)

      assert multi_score > single_score
    end

    test "caps score at 1.0" do
      high_engagement = %{
        events: Enum.map(1..20, fn i -> %{page_url: "/page-#{i}"} end),
        page_views: 50,
        total_time_seconds: 1800,
        unique_pages: 20,
        is_returning: true
      }

      score = EngagementScorer.calculate_session_score(high_engagement)
      assert score <= 1.0
    end
  end
end
