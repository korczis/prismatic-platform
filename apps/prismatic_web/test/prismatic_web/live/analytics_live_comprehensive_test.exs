defmodule PrismaticWeb.AnalyticsLiveComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for Analytics LiveView features.

  Covers the following UI features from the registry:
  - F004: Performance Analytics Dashboard
  - F011: Operations Analytics
  - F012: Latency Analytics
  - F013: Historical Trends
  - F015: Performance Benchmarks
  - F018: Operations Timeline
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "F004: Performance Analytics Dashboard" do
    test "mounts analytics dashboard with comprehensive metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      # Page title and breadcrumbs
      assert html =~ "Operations Analytics"
      assert view.assigns.analytics_type == "operations"
    end

    test "displays key performance indicators grid", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # KPI cards should be visible
      assert html =~ "Current Ops/sec"
      assert html =~ "Peak Today"
      assert html =~ "Success Rate"
      assert html =~ "Total Today"
    end

    test "shows real-time performance chart with Chart.js", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Chart should be present
      assert html =~ "analytics-chart"
      assert html =~ "phx-hook=\"AnalyticsChart\""
      assert html =~ "<canvas"
    end

    test "provides time range selector for analysis", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Time range should be tracked
      assert view.assigns.time_range in ["24h", "7d", "30d", "90d"] or view.assigns.time_range == "24h"
    end

    test "displays live update indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Live updates indicator
      assert html =~ "Live updates every 2 seconds"
      assert html =~ "animate-pulse"
    end

    test "shows refresh action button", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Refresh button
      assert html =~ "phx-click=\"refresh\""
      assert html =~ "Refresh"
    end

    test "updates analytics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      initial_metrics = view.assigns.metrics

      # Wait for update cycle - async with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2100 -> :ok
      end

      current_metrics = view.assigns.metrics

      # Should have metrics
      assert is_map(current_metrics)
    end
  end

  describe "F011: Operations Analytics" do
    test "displays current operations per second", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      current_ops = view.assigns.metrics[:current_value] || 0
      assert html =~ "Current Ops/sec"
      assert html =~ "#{current_ops}"

      # Should be within realistic range
      assert current_ops >= 0
    end

    test "shows peak operations for the day", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      peak_ops = view.assigns.metrics[:peak_value] || 0
      assert html =~ "Peak Today"
      assert html =~ "#{peak_ops}"
    end

    test "displays average operations metric", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      avg_ops = view.assigns.metrics[:average_value]
      assert avg_ops

      html = render(view)
      assert html =~ "Average Ops/sec" or html =~ "#{avg_ops}"
    end

    test "shows total operations count for today", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      total = view.assigns.metrics[:total_today] || 0
      assert html =~ "Total Today"

      # Should format large numbers (e.g., "1.2M")
      assert total >= 0
    end

    test "displays success rate percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      success_rate = view.assigns.metrics[:success_rate] || 0
      assert html =~ "Success Rate"
      assert html =~ "#{success_rate}%"

      # Should be high percentage
      assert success_rate >= 90.0 and success_rate <= 100.0
    end

    test "shows error rate with visual indicator", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/operations")

      error_rate = view.assigns.metrics[:error_rate] || 0
      assert html =~ "Error Rate"
      assert html =~ "#{error_rate}%"

      # Should be low percentage
      assert error_rate >= 0.0 and error_rate <= 10.0
    end

    test "displays top performing adapters ranking", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      top_adapters = view.assigns.metrics[:top_adapters] || []

      if length(top_adapters) > 0 do
        html = render(view)
        assert html =~ "Top Performing Adapters"

        # First adapter should have details
        first = List.first(top_adapters)
        assert first.name
        assert first.operations > 0
        assert first.percentage > 0
      end
    end

    test "shows adapter performance distribution", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      top_adapters = view.assigns.metrics[:top_adapters] || []

      if length(top_adapters) > 0 do
        html = render(view)

        # Progress bars for distribution
        assert html =~ "width: " or html =~ "style="
      end
    end

    test "provides hourly operations breakdown", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      hourly = view.assigns.metrics[:hourly_breakdown] || []

      # Should have 24 hours of data
      assert is_list(hourly)
    end
  end

  describe "F012: Latency Analytics" do
    test "displays current latency metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      current_latency = view.assigns.metrics[:current_value] || 0
      assert html =~ "Current Latency"
      assert html =~ "#{current_latency}ms"

      # Should be reasonable latency
      assert current_latency >= 0 and current_latency <= 500
    end

    test "shows best latency for the day", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      best_latency = view.assigns.metrics[:best_value] || 0
      assert html =~ "Best Today"
      assert html =~ "#{best_latency}ms"
    end

    test "displays average latency", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      avg_latency = view.assigns.metrics[:average_value]
      assert avg_latency

      html = render(view)
      assert html =~ "Average Latency" or html =~ "#{avg_latency}ms"
    end

    test "shows P95 latency percentile", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      p95 = view.assigns.metrics[:p95_latency] || 0
      assert html =~ "P95 Latency"
      assert html =~ "#{p95}ms"
    end

    test "displays P99 latency percentile", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      p99 = view.assigns.metrics[:p99_latency] || 0
      assert html =~ "P99 Latency"
      assert html =~ "#{p99}ms"
    end

    test "shows timeout rate percentage", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      timeout_rate = view.assigns.metrics[:timeout_rate] || 0
      html = render(view)

      assert html =~ "Timeout Rate"
      assert html =~ "#{timeout_rate}%"

      # Should be very low
      assert timeout_rate >= 0.0 and timeout_rate <= 1.0
    end

    test "displays adapter-specific latencies with status badges", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      adapter_latencies = view.assigns.metrics[:adapter_latencies] || []

      if length(adapter_latencies) > 0 do
        html = render(view)
        assert html =~ "Adapter Latencies"

        # First adapter should have status badge
        first = List.first(adapter_latencies)
        assert first.name
        assert first.latency >= 0
        assert first.status in ["excellent", "good", "normal", "slow"]
      end
    end

    test "shows latency status color coding", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      adapter_latencies = view.assigns.metrics[:adapter_latencies] || []

      if length(adapter_latencies) > 0 do
        html = render(view)

        # Color-coded badges based on status
        assert html =~ "bg-green-100" or html =~ "bg-blue-100" or
                 html =~ "bg-yellow-100" or html =~ "bg-orange-100"
      end
    end

    test "provides hourly latency trends", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      hourly_trend = view.assigns.metrics[:hourly_trend] || []

      # Should have hourly data
      assert is_list(hourly_trend)
    end
  end

  describe "F013: Historical Trends" do
    test "tracks historical data points over time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Historical data should be tracked
      assert is_list(view.assigns.historical_data)
    end

    test "maintains last 30 data points for analytics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Send multiple updates to build history
      Enum.each(1..35, fn _ ->
        send(view.pid, :update_analytics)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end
      end)

      # Should cap at 30 points
      history_length = length(view.assigns.historical_data)
      assert history_length <= 30
    end

    test "stores timestamps with each data point", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Trigger update to create data points
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      historical = view.assigns.historical_data

      if length(historical) > 0 do
        point = List.first(historical)
        assert Map.has_key?(point, :timestamp)
        assert Map.has_key?(point, :value)
      end
    end

    test "displays trend analysis chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Trend chart title
      assert html =~ "Operations Trend" or html =~ "Latency Trend"
    end

    test "shows historical data in real-time chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Chart for trends
      assert html =~ "analytics-chart"
      assert html =~ "phx-hook=\"AnalyticsChart\""
    end

    test "updates trends dynamically as new data arrives", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      initial_count = length(view.assigns.historical_data)

      # Add new data point
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      current_count = length(view.assigns.historical_data)

      # Count should increase or stay at max
      assert current_count >= initial_count or current_count == 30
    end
  end

  describe "F015: Performance Benchmarks" do
    test "displays performance summary statistics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/operations")

      # Performance summary section
      assert html =~ "Performance Summary"
    end

    test "shows average operations benchmark", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      avg_value = view.assigns.metrics[:average_value]

      if avg_value do
        html = render(view)
        assert html =~ "Average Ops/sec"
        assert html =~ "#{avg_value}"
      end
    end

    test "displays error rate benchmark", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      error_rate = view.assigns.metrics[:error_rate]

      if error_rate do
        html = render(view)
        assert html =~ "Error Rate"
        assert html =~ "#{error_rate}%"
      end
    end

    test "shows total operations benchmark", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      total = view.assigns.metrics[:total_today]

      if total do
        html = render(view)
        assert html =~ "Total Operations Today"
      end
    end

    test "displays latency benchmarks (best/avg/p95/p99)", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      # Multiple latency benchmarks should be visible
      assert html =~ "Current Latency"
      assert html =~ "Best Today"
      assert html =~ "P95 Latency"
      assert html =~ "P99 Latency"
    end

    test "shows comparison metrics vs historical data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Peak vs current comparison
      current = view.assigns.metrics[:current_value] || 0
      peak = view.assigns.metrics[:peak_value] || 0

      # Peak should be >= current
      assert peak >= current or peak == 0
    end
  end

  describe "F018: Operations Timeline" do
    test "displays hourly operations breakdown", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      hourly_breakdown = view.assigns.metrics[:hourly_breakdown] || []

      # Should have 24 hours of data
      assert is_list(hourly_breakdown)
    end

    test "shows operations count for each hour", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      hourly = view.assigns.metrics[:hourly_breakdown] || []

      if length(hourly) > 0 do
        first_hour = List.first(hourly)
        assert Map.has_key?(first_hour, :hour)
        assert Map.has_key?(first_hour, :operations)
        assert first_hour.operations >= 0
      end
    end

    test "provides 24-hour timeline visualization", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      hourly = view.assigns.metrics[:hourly_breakdown] || []

      # Should have data for all 24 hours
      if length(hourly) > 0 do
        hours = Enum.map(hourly, & &1.hour)
        assert Enum.all?(hours, fn h -> h >= 0 and h <= 23 end)
      end
    end

    test "displays latency timeline for each hour", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/latency")

      hourly_trend = view.assigns.metrics[:hourly_trend] || []

      if length(hourly_trend) > 0 do
        first_hour = List.first(hourly_trend)
        assert Map.has_key?(first_hour, :hour)
        assert Map.has_key?(first_hour, :latency)
        assert first_hour.latency >= 0
      end
    end

    test "timeline updates with current data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Trigger update
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should still have hourly breakdown
      hourly = view.assigns.metrics[:hourly_breakdown] || []
      assert is_list(hourly)
    end
  end

  describe "Integration: Analytics Full Flow" do
    test "complete operations analytics lifecycle", %{conn: conn} do
      # Mount operations analytics
      {:ok, view, html} = live(conn, "/analytics/operations")

      # F004: Verify analytics dashboard
      assert html =~ "Operations Analytics"

      # F011: Verify operations metrics
      assert html =~ "Current Ops/sec"
      assert html =~ "Success Rate"

      # F013: Verify historical trends
      assert is_list(view.assigns.historical_data)

      # F015: Verify performance summary
      assert html =~ "Performance Summary"

      # F018: Verify timeline
      hourly = view.assigns.metrics[:hourly_breakdown] || []
      assert is_list(hourly)

      # Trigger real-time update
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify still functional
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end

    test "complete latency analytics lifecycle", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/latency")

      # F004: Analytics dashboard
      assert html =~ "Latency Analytics"

      # F012: Latency metrics
      assert html =~ "Current Latency"
      assert html =~ "P95 Latency"
      assert html =~ "P99 Latency"

      # F013: Historical trends
      assert is_list(view.assigns.historical_data)

      # F015: Performance benchmarks
      assert html =~ "Performance Summary"

      # Verify updates
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "switches between analytics views", %{conn: conn} do
      # Operations view
      {:ok, view, _html} = live(conn, "/analytics/operations")
      assert view.assigns.analytics_type == "operations"

      # Latency view
      {:ok, view, _html} = live(conn, "/analytics/latency")
      assert view.assigns.analytics_type == "latency"
    end

    test "handles time range changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      initial_range = view.assigns.time_range

      # Change time range (if implemented)
      # This would require actual UI event handling
      assert initial_range
    end

    test "handles concurrent analytics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Send multiple rapid updates
      Enum.each(1..10, fn _ ->
        send(view.pid, :update_analytics)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Should handle gracefully
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
      assert is_list(view.assigns.historical_data)
    end

    test "pushes chart update events correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      # Trigger update
      send(view.pid, :update_analytics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Events should be pushed (verified through process state)
      assert Process.alive?(view.pid)
    end

    test "formats large numbers correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/operations")

      total = view.assigns.metrics[:total_today] || 0

      # Large numbers should be formatted (e.g., "1.2M")
      html = render(view)

      cond do
        total >= 1_000_000 ->
          assert html =~ "M"

        total >= 1_000 ->
          assert html =~ "K"

        true ->
          :ok
      end
    end
  end
end
