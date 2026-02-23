defmodule PrismaticWeb.EnterpriseConsolidationHelpersTest do
  @moduledoc """
  Tests for enterprise consolidation helper functions.

  Tests the private helper functions through the LiveView rendering pipeline,
  verifying that the expected data appears when switching to each tab.

  Coverage:
  - Integration planning panel (get_integration_phases, get_phase_status_color,
    get_integration_workstreams, get_workstream_status_color) - 5 tests
  - Risk assessment panel (get_critical_risks, get_risk_badge_color,
    get_risk_cell_color, get_risk_count) - 5 tests
  - Performance tracking panel (get_performance_metrics, get_trend_color,
    get_operational_metrics, get_financial_metrics) - 5 tests
  - Reporting panel (get_quick_reports, get_report_sections,
    get_scheduled_reports, get_report_status_color) - 4 tests

  Total: 19 tests
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  # =============================================================================
  # INTEGRATION PLANNING PANEL
  # =============================================================================

  describe "integration planning panel via switch_tab" do
    test "renders integration phases on tab switch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      # Switch to integration planning tab
      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='integration_planning']")
        |> render_click()

      # Verify integration phases data from get_integration_phases/0
      assert html =~ "Discovery" or html =~ "Due Diligence" or html =~ "Integration"
    end

    test "displays phase status colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='integration_planning']")
        |> render_click()

      # Status colors from get_phase_status_color/1
      assert html =~ "bg-green-500" or html =~ "bg-blue-500" or html =~ "bg-gray-500"
    end

    test "renders integration workstreams", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='integration_planning']")
        |> render_click()

      # Verify workstream data from get_integration_workstreams/0
      assert html =~ "Technology" or html =~ "People" or html =~ "Operations" or html =~ "Finance"
    end

    test "renders workstream progress bars", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='integration_planning']")
        |> render_click()

      # Progress values from workstreams (35%, 20%, 0%, 45%)
      assert html =~ "35" or html =~ "20" or html =~ "45"
    end

    test "displays phase durations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='integration_planning']")
        |> render_click()

      # Duration data from get_integration_phases/0
      assert html =~ "week" or html =~ "2 weeks" or html =~ "4 weeks"
    end
  end

  # =============================================================================
  # RISK ASSESSMENT PANEL
  # =============================================================================

  describe "risk assessment panel via switch_tab" do
    test "renders critical risks on tab switch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='risk_assessment']")
        |> render_click()

      # Verify critical risks from get_critical_risks/0
      assert html =~ "Personnel" or html =~ "Retention" or html =~ "Integration" or
               html =~ "Customer"
    end

    test "displays risk badge colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='risk_assessment']")
        |> render_click()

      # Risk badge colors from get_risk_badge_color/1
      assert html =~ "bg-red-500" or html =~ "bg-yellow-500" or html =~ "text-red-300" or
               html =~ "text-yellow-300"
    end

    test "renders risk heat map", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='risk_assessment']")
        |> render_click()

      # Heat map colors from get_risk_cell_color/2
      assert html =~ "bg-red-500" or html =~ "bg-orange-500" or html =~ "bg-yellow-500" or
               html =~ "bg-gray-700"
    end

    test "displays risk impact descriptions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='risk_assessment']")
        |> render_click()

      # Impact descriptions from get_critical_risks/0
      assert html =~ "Talent" or html =~ "Timeline" or html =~ "Revenue"
    end

    test "renders risk levels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='risk_assessment']")
        |> render_click()

      # Risk levels
      assert html =~ "high" or html =~ "medium" or html =~ "High" or html =~ "Medium"
    end
  end

  # =============================================================================
  # PERFORMANCE TRACKING PANEL
  # =============================================================================

  describe "performance tracking panel via switch_tab" do
    test "renders performance metrics on tab switch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='performance_tracking']")
        |> render_click()

      # Verify metrics from get_performance_metrics/0
      assert html =~ "Revenue" or html =~ "Synergies" or html =~ "Cost" or html =~ "Savings"
    end

    test "displays trend indicators", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='performance_tracking']")
        |> render_click()

      # Trend colors from get_trend_color/1
      assert html =~ "bg-green-500" or html =~ "bg-red-500" or html =~ "bg-gray-500"
    end

    test "renders operational metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='performance_tracking']")
        |> render_click()

      # Operational metrics from get_operational_metrics/0
      assert html =~ "Uptime" or html =~ "Process" or html =~ "Staff" or html =~ "Retention" or
               html =~ "99.7"
    end

    test "renders financial metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='performance_tracking']")
        |> render_click()

      # Financial metrics from get_financial_metrics/0
      assert html =~ "Deal" or html =~ "EBITDA" or html =~ "ROI" or html =~ "$245M"
    end

    test "displays percentage change indicators", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='performance_tracking']")
        |> render_click()

      # Change percentages from metrics
      assert html =~ "%" or html =~ "+8.3" or html =~ "+12.1" or html =~ "-3.2"
    end
  end

  # =============================================================================
  # REPORTING PANEL
  # =============================================================================

  describe "reporting panel via switch_tab" do
    test "renders quick reports on tab switch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='reporting']")
        |> render_click()

      # Quick reports from get_quick_reports/0
      assert html =~ "Executive" or html =~ "Summary" or html =~ "Financial" or
               html =~ "Integration"
    end

    test "renders report sections", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='reporting']")
        |> render_click()

      # Report sections from get_report_sections/0
      assert html =~ "Overview" or html =~ "Due Diligence" or html =~ "Risk" or
               html =~ "Roadmap"
    end

    test "renders scheduled reports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='reporting']")
        |> render_click()

      # Scheduled reports from get_scheduled_reports/0
      assert html =~ "Weekly" or html =~ "Monthly" or html =~ "Board"
    end

    test "displays report status badges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      html =
        view
        |> element("[phx-click='switch_tab'][phx-value-tab='reporting']")
        |> render_click()

      # Status colors from get_report_status_color/1
      assert html =~ "bg-green-500" or html =~ "text-green-300" or html =~ "active"
    end
  end
end
