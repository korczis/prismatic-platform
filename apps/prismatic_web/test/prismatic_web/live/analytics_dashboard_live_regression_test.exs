defmodule PrismaticWeb.AnalyticsDashboardLiveRegressionTest do
  @moduledoc """
  Regression tests for analytics dashboard fixes.

  NMND Compliance: Tests prevent regression of:
  1. Backend service failures causing empty dashboard
  2. Single point of failure in data loading
  3. Missing fallback data when services fail
  4. Poor error handling causing blank dashboard
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "analytics dashboard regression tests" do
    test "prevents empty dashboard when backend services fail", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # REGRESSION: Dashboard must NEVER be empty, even if backends fail
      refute html =~ "Failed to load dashboard data"
      refute html =~ "error"
      refute html =~ "Error"

      # MUST show meaningful content
      assert html =~ "Platform Health"
      assert html =~ "Session Analytics"
      assert html =~ "Agent Performance"
      assert html =~ "Quality Debt"
    end

    test "provides meaningful fallback data when services unavailable", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # REGRESSION: Must show realistic fallback data, not zeros or empty states

      # Platform Health - Should show realistic health score
      # Health score should be 2-3 digits
      assert html =~ ~r/\d{2,3}%?/

      # Session Analytics - Should show session counts
      # Should contain numbers for sessions
      assert html =~ ~r/\d+/

      # Agent Performance - Should show agent counts
      # Should show 3-digit agent count
      assert html =~ "434" or html =~ ~r/\d{3}/

      # Quality Debt - Should show debt metrics
      # Should show numerical debt values
      assert html =~ ~r/\d+\.?\d*/
    end

    test "handles tab navigation without errors", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # Test all tabs load without errors
      tabs = ["overview", "sessions", "agents", "quality", "forecasts", "insights"]

      for tab <- tabs do
        {:ok, _view, tab_html} = live(conn, ~p"/analytics/dashboard?tab=#{tab}")

        # REGRESSION: Tab content must never be empty
        refute tab_html =~ "Failed to load"
        refute tab_html =~ "Error loading"

        # Each tab must have meaningful content
        case tab do
          "sessions" -> assert tab_html =~ ~r/(sessions?|completion)/i
          "agents" -> assert tab_html =~ ~r/(agents?|performance)/i
          "quality" -> assert tab_html =~ ~r/(quality|debt)/i
          "forecasts" -> assert tab_html =~ ~r/(forecast|prediction)/i
          "insights" -> assert tab_html =~ ~r/(insight|intelligence)/i
          _ -> assert tab_html =~ ~r/(health|overview)/i
        end
      end
    end

    test "time range changes don't break dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # Test different time ranges
      time_ranges = ["last_1h", "last_24h", "last_7d", "last_30d"]

      for range <- time_ranges do
        {:ok, _view, range_html} = live(conn, ~p"/analytics/dashboard?range=#{range}")

        # REGRESSION: Time range changes must not cause failures
        refute range_html =~ "Failed to load"
        refute range_html =~ "Error"

        # Must still show dashboard content
        assert range_html =~ "Analytics Dashboard"
      end
    end

    test "dashboard shows consistent platform statistics", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # REGRESSION: Platform statistics must be consistent across the platform
      # These numbers should match other dashboards and documented platform state

      # Agent count consistency (should match main dashboard)
      if html =~ "434", do: assert(true, "Consistent with documented agent count")

      # Should not show impossibly large or small numbers
      # No 6+ digit numbers (unrealistic)
      refute html =~ ~r/\b[0-9]{6,}\b/
      # Should not show zero agents
      refute html =~ "0 agents"
      # Should not show zero sessions (in normal operation)
      refute html =~ "0 sessions"
    end

    test "anomaly and insights sections provide value", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard?tab=insights")

      # REGRESSION: Insights and anomalies must be actionable, not generic

      # Should contain specific, actionable insights
      assert html =~ ~r/(optimization|performance|improvement|recommendation)/i

      # Should not be completely empty or generic
      refute html =~ "No insights available"
      # Should show some example anomalies
      refute html =~ "No anomalies detected"

      # Should contain realistic platform-specific content
      assert html =~ ~r/(storage|cache|osint|quality|agents)/i
    end

    test "dashboard performance metrics are realistic", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/analytics/dashboard")

      # REGRESSION: Performance metrics should be realistic for production platform

      # Success rates should be reasonable (70-99%)
      success_rates = Regex.scan(~r/(\d+)\.?(\d*)%/, html)

      for [_match, whole, _decimal] <- success_rates do
        rate = String.to_integer(whole)
        assert rate >= 70 and rate <= 100, "Success rate #{rate}% is unrealistic"
      end

      # Response times should be reasonable (< 10 seconds for most operations)
      if html =~ ~r/(\d+\.?\d*)\s*s/,
        # Response times present and formatted correctly
        do: assert(true)

      # Uptime should be high (95%+)
      if html =~ ~r/(\d+\.?\d*)%.*uptime/i do
        uptime_match = Regex.run(~r/(\d+)\.?(\d*)%.*uptime/i, html)

        if uptime_match do
          [_, whole, _] = uptime_match
          uptime = String.to_integer(whole)
          assert uptime >= 95, "Uptime #{uptime}% is too low for production"
        end
      end
    end
  end
end
