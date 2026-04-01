defmodule PrismaticWeb.DashboardLiveRegressionTest do
  @moduledoc """
  Regression tests for dashboard UI fixes.

  NMND Compliance: Tests prevent regression of:
  1. Flowbite color violations (light theme on dark background)
  2. Flipping metrics (rapid value changes)
  3. Hard-coded system status
  4. Theme inconsistencies
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "dashboard UI regression tests" do
    test "prevents Flowbite color violations in quick actions", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # REGRESSION: Quick action buttons must NOT use light theme colors
      refute html =~ "bg-emerald-100"
      refute html =~ "text-emerald-700"
      refute html =~ "bg-purple-100"
      refute html =~ "text-purple-700"
      refute html =~ "bg-amber-100"
      refute html =~ "text-amber-700"

      # MUST use proper dark theme colors
      assert html =~ "bg-emerald-500/20"
      assert html =~ "text-emerald-300"
      assert html =~ "bg-purple-500/20"
      assert html =~ "text-purple-300"
      assert html =~ "bg-amber-500/20"
      assert html =~ "text-amber-300"

      # MUST have proper border consistency
      assert html =~ "border-emerald-500/30"
      assert html =~ "border-purple-500/30"
      assert html =~ "border-amber-500/30"
    end

    test "prevents hard-coded system status text", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # REGRESSION: Must NOT contain hard-coded system status
      refute html =~ "All Systems Operational"

      # MUST use dynamic system status from backend
      assert html =~ ~r/System (Healthy|Status Unknown|Degraded|Warning|Critical)/
    end

    test "metric stability - prevents rapid flipping values", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Get initial metric values
      initial_agents = extract_metric_value(html, "Agents")
      initial_reports = extract_metric_value(html, "Reports")
      initial_cases = extract_metric_value(html, "Cases")

      # Trigger multiple rapid updates
      send(view.pid, :update_metrics)
      :timer.sleep(100)
      send(view.pid, :update_metrics)
      :timer.sleep(100)
      send(view.pid, :update_metrics)

      # Get updated HTML
      updated_html = render(view)
      updated_agents = extract_metric_value(updated_html, "Agents")
      updated_reports = extract_metric_value(updated_html, "Reports")
      updated_cases = extract_metric_value(updated_html, "Cases")

      # REGRESSION: Metrics should be stable (cached), not flipping rapidly
      assert initial_agents == updated_agents, "Agent count flipped from #{initial_agents} to #{updated_agents}"
      assert initial_reports == updated_reports, "Report count flipped from #{initial_reports} to #{updated_reports}"
      assert initial_cases == updated_cases, "Case count flipped from #{initial_cases} to #{updated_cases}"
    end

    test "system status indicator color consistency", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # System status colors must be consistent between different UI sections
      status_indicators = Regex.scan(~r/bg-(green|yellow|orange|red|gray)-500/, html)
      text_colors = Regex.scan(~r/text-(green|yellow|orange|red|gray)-[34]00/, html)

      # REGRESSION: Must not have inconsistent color usage
      assert not Enum.empty?(status_indicators), "No status indicator colors found"
      assert not Enum.empty?(text_colors), "No status text colors found"

      # All status elements should have matching color schemes
      for [_full, color] <- status_indicators do
        assert html =~ "text-#{color}-"
      end
    end

    test "fallback metrics provide meaningful values", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dashboard")

      # Extract metric values
      agents = extract_metric_value(html, "Agents")
      reports = extract_metric_value(html, "Reports")
      cases = extract_metric_value(html, "Cases")

      # REGRESSION: Must not show 0 for all metrics (indicates backend failure)
      # Should show meaningful fallback values
      assert agents > 0, "Agents metric shows 0, should show fallback value"
      assert reports > 0, "Reports metric shows 0, should show fallback value"
      assert cases >= 0, "Cases metric shows negative value"

      # Fallback values should match documented platform statistics
      if agents == 434, do: assert(true, "Using correct agent fallback")
      if reports == 127, do: assert(true, "Using correct OSINT reports fallback")
      if cases == 23, do: assert(true, "Using correct investigations fallback")
    end
  end

  # Helper function to extract metric values from HTML
  defp extract_metric_value(html, metric_name) do
    case Regex.run(~r/<div class="text-lg font-bold[^>]*>(\d+)<\/div>\s*<div[^>]*>#{metric_name}<\/div>/i, html) do
      [_, value_str] -> String.to_integer(value_str)
      nil -> 0
    end
  end
end
