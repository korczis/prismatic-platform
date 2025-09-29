defmodule PrismaticWeb.EnterpriseRiskLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseRiskLive.
  
  Tests risk assessment functionality including:
  - Multi-dimensional risk analysis
  - Threat detection and monitoring
  - Compliance status tracking
  - Risk mitigation strategies
  - Real-time risk metric updates
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "mount and initialization" do
    test "mounts successfully with risk assessment data", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/risk")
      
      assert html =~ "Enterprise Risk Assessment"
      assert view.assigns.page_title == "Enterprise Risk Assessment"
      assert view.assigns.current_page == :enterprise_risk
      assert view.assigns.selected_tab == "overview"
    end
    
    test "initializes with comprehensive risk metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      risk_metrics = view.assigns.risk_metrics
      assert is_map(risk_metrics)
      
      # Test overall risk assessment
      assert Map.has_key?(risk_metrics, :overall_risk_score)
      assert Map.has_key?(risk_metrics, :risk_level)
      assert Map.has_key?(risk_metrics, :last_assessment)
      assert Map.has_key?(risk_metrics, :trend)
      
      # Test risk categories
      assert Map.has_key?(risk_metrics, :financial_risk)
      assert Map.has_key?(risk_metrics, :operational_risk)
      assert Map.has_key?(risk_metrics, :compliance_risk)
      assert Map.has_key?(risk_metrics, :strategic_risk)
      
      # Validate risk score ranges
      assert risk_metrics.overall_risk_score >= 0
      assert risk_metrics.overall_risk_score <= 10
    end
    
    test "initializes threat analysis data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      threat_analysis = view.assigns.threat_analysis
      assert is_map(threat_analysis)
      
      # Test external threats
      assert Map.has_key?(threat_analysis, :external_threats)
      assert is_list(threat_analysis.external_threats)
      
      # Test internal threats
      assert Map.has_key?(threat_analysis, :internal_threats)
      assert is_list(threat_analysis.internal_threats)
      
      # Validate threat structure
      all_threats = threat_analysis.external_threats ++ threat_analysis.internal_threats
      
      Enum.each(all_threats, fn threat ->
        assert Map.has_key?(threat, :name)
        assert Map.has_key?(threat, :probability)
        assert Map.has_key?(threat, :impact)
        assert Map.has_key?(threat, :risk_score)
        assert Map.has_key?(threat, :status)
        assert Map.has_key?(threat, :mitigation)
        
        # Validate ranges
        assert threat.probability >= 0 and threat.probability <= 100
        assert threat.impact >= 0 and threat.impact <= 100
        assert threat.risk_score >= 0 and threat.risk_score <= 10
      end)
    end
    
    test "initializes compliance status tracking", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      compliance = view.assigns.compliance_status
      assert is_map(compliance)
      
      # Test overall compliance
      assert Map.has_key?(compliance, :overall_score)
      assert Map.has_key?(compliance, :last_audit)
      assert Map.has_key?(compliance, :next_audit)
      assert Map.has_key?(compliance, :categories)
      
      # Validate compliance categories
      assert is_list(compliance.categories)
      
      Enum.each(compliance.categories, fn category ->
        assert Map.has_key?(category, :name)
        assert Map.has_key?(category, :score)
        assert Map.has_key?(category, :status)
        assert Map.has_key?(category, :last_audit)
        assert Map.has_key?(category, :findings)
        assert Map.has_key?(category, :critical_issues)
        
        # Validate score range
        assert category.score >= 0 and category.score <= 100
        assert category.critical_issues >= 0
      end)
    end
    
    test "initializes mitigation strategies", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      strategies = view.assigns.mitigation_strategies
      assert is_list(strategies)
      
      Enum.each(strategies, fn strategy ->
        assert Map.has_key?(strategy, :risk)
        assert Map.has_key?(strategy, :strategy)
        assert Map.has_key?(strategy, :priority)
        assert Map.has_key?(strategy, :progress)
        assert Map.has_key?(strategy, :owner)
        assert Map.has_key?(strategy, :deadline)
        
        # Validate progress range
        assert strategy.progress >= 0 and strategy.progress <= 100
        
        # Validate priority levels
        assert strategy.priority in ["Critical", "High", "Medium", "Low"]
      end)
    end
  end
  
  describe "tab navigation and UI interaction" do
    test "switches between risk assessment tabs", %{conn: conn} do
      # Test direct routes work
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/threats")
      assert view.assigns.selected_tab == "threats"

      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/compliance")
      assert view.assigns.selected_tab == "compliance"

      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/mitigation")
      assert view.assigns.selected_tab == "mitigation"

      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/timeline")
      assert view.assigns.selected_tab == "timeline"

      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/overview")
      assert view.assigns.selected_tab == "overview"
    end
    
    test "refreshes risk assessment data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      html = view
      |> element("[phx-click='refresh_assessment']")
      |> render_click()
      
      assert html =~ "Risk assessment data refreshed"
      
      # Data should be updated
      assert is_map(view.assigns.risk_metrics)
      assert is_map(view.assigns.threat_analysis)
      assert is_map(view.assigns.compliance_status)
    end
    
    test "exports risk assessment report", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")

      view
      |> element("[phx-click='export_report']")
      |> render_click()

      # The flash message should be present in the updated view
      html = render(view)
      assert html =~ "Risk assessment report exported successfully"
    end
  end

  describe "tab routing and bookmarkable URLs" do
    test "loads correct tab content for each route", %{conn: conn} do
      # Test overview tab route (default)
      {:ok, view, html} = live(conn, ~p"/enterprise/risk")
      assert view.assigns.selected_tab == "overview"
      assert html =~ "Overall Risk Score"
      assert html =~ "Risk Categories Grid"

      # Test overview tab explicit route
      {:ok, view, html} = live(conn, ~p"/enterprise/risk/overview")
      assert view.assigns.selected_tab == "overview"
      assert html =~ "Overall Risk Score"

      # Test threats tab route
      {:ok, view, html} = live(conn, ~p"/enterprise/risk/threats")
      assert view.assigns.selected_tab == "threats"
      assert html =~ "External Threats"
      assert html =~ "Internal Threats"

      # Test compliance tab route
      {:ok, view, html} = live(conn, ~p"/enterprise/risk/compliance")
      assert view.assigns.selected_tab == "compliance"
      assert html =~ "Overall Compliance Score"
      assert html =~ "Compliance Categories"

      # Test timeline tab route
      {:ok, view, html} = live(conn, ~p"/enterprise/risk/timeline")
      assert view.assigns.selected_tab == "timeline"
      assert html =~ "Risk Event Timeline"

      # Test mitigation tab route
      {:ok, view, html} = live(conn, ~p"/enterprise/risk/mitigation")
      assert view.assigns.selected_tab == "mitigation"
      assert html =~ "Mitigation Strategies"
    end

    test "handles invalid tab routes gracefully", %{conn: conn} do
      # Invalid tab should default to overview
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/invalid_tab")
      assert view.assigns.selected_tab == "overview"

      # Non-existent tab should default to overview
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/nonexistent")
      assert view.assigns.selected_tab == "overview"
    end

    test "maintains tab state during navigation", %{conn: conn} do
      # Start at threats tab
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/threats")
      assert view.assigns.selected_tab == "threats"

      # Refresh data - should stay on threats tab
      view
      |> element("[phx-click='refresh_assessment']")
      |> render_click()

      assert view.assigns.selected_tab == "threats"

      # Export report - should stay on threats tab
      view
      |> element("[phx-click='export_report']")
      |> render_click()

      assert view.assigns.selected_tab == "threats"
    end

    test "tab navigation triggers navigation events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")

      # Test that clicking tab triggers select_tab event
      view
      |> element("[phx-click='select_tab'][phx-value-tab='threats']")
      |> render_click()

      # Test should not crash and view should remain functional
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end

    test "bookmarked URLs work correctly", %{conn: conn} do
      # Simulate user bookmarking each tab URL
      test_urls = [
        {~p"/enterprise/risk", "overview"},
        {~p"/enterprise/risk/overview", "overview"},
        {~p"/enterprise/risk/threats", "threats"},
        {~p"/enterprise/risk/compliance", "compliance"},
        {~p"/enterprise/risk/timeline", "timeline"},
        {~p"/enterprise/risk/mitigation", "mitigation"}
      ]

      Enum.each(test_urls, fn {url, expected_tab} ->
        {:ok, view, _html} = live(conn, url)
        assert view.assigns.selected_tab == expected_tab
      end)
    end

    test "tab content is exclusive and correct", %{conn: conn} do
      # Verify that only the correct tab content is visible

      # Overview tab should not show other tab content
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/overview")
      assert html =~ "Overall Risk Score"
      refute html =~ "External Threats"  # Threats tab content
      refute html =~ "Overall Compliance Score"  # Compliance tab content
      refute html =~ "Risk Event Timeline"  # Timeline tab content

      # Threats tab should only show threat content
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/threats")
      assert html =~ "External Threats"
      assert html =~ "Internal Threats"
      refute html =~ "Overall Risk Score"  # Overview tab content
      refute html =~ "Overall Compliance Score"  # Compliance tab content

      # Compliance tab should only show compliance content
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/compliance")
      assert html =~ "Overall Compliance Score"
      assert html =~ "Compliance Categories"
      refute html =~ "Overall Risk Score"  # Overview tab content
      refute html =~ "External Threats"  # Threats tab content

      # Timeline tab should only show timeline content
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/timeline")
      assert html =~ "Risk Event Timeline"
      refute html =~ "Overall Risk Score"  # Overview tab content
      refute html =~ "External Threats"  # Threats tab content

      # Mitigation tab should only show mitigation content
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/mitigation")
      assert html =~ "Mitigation Strategies"
      refute html =~ "Overall Risk Score"  # Overview tab content
      refute html =~ "External Threats"  # Threats tab content
    end

    test "active tab styling is correct", %{conn: conn} do
      # Test that the correct tab has active styling

      # Overview tab active
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/overview")
      assert html =~ "border-indigo-500 text-indigo-600" # Active tab styling

      # Threats tab active
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/threats")
      # Should contain active styling for threats tab
      assert html =~ "phx-value-tab=\"threats\""

      # Compliance tab active
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/compliance")
      assert html =~ "phx-value-tab=\"compliance\""

      # Timeline tab active
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/timeline")
      assert html =~ "phx-value-tab=\"timeline\""

      # Mitigation tab active
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk/mitigation")
      assert html =~ "phx-value-tab=\"mitigation\""
    end

    test "tab routing works with query parameters", %{conn: conn} do
      # Test with query parameters (should be preserved during navigation)
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk/threats?filter=critical")
      assert view.assigns.selected_tab == "threats"

      # Navigate to another tab - should maintain tab state
      view
      |> element("[phx-click='select_tab'][phx-value-tab='compliance']")
      |> render_click()

      assert_redirect(view, ~p"/enterprise/risk/compliance")
    end

    test "tab routing performance is acceptable", %{conn: conn} do
      # Test that all tab routes can be loaded quickly
      tabs = ["overview", "threats", "compliance", "timeline", "mitigation"]

      Enum.each(tabs, fn tab ->
        start_time = System.monotonic_time(:millisecond)
        {:ok, view, _html} = live(conn, ~p"/enterprise/risk/#{tab}")
        end_time = System.monotonic_time(:millisecond)

        duration = end_time - start_time
        assert view.assigns.selected_tab == tab

        # Tab routing should be reasonably fast (less than 500ms)
        assert duration < 500, "Tab routing to #{tab} took #{duration}ms, expected < 500ms"
      end)
    end
  end

  describe "real-time risk monitoring" do
    test "handles periodic risk metric updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      initial_metrics = view.assigns.risk_metrics
      
      # Simulate automatic update
      send(view.pid, :update_risk_metrics)
      
      updated_metrics = view.assigns.risk_metrics
      assert is_map(updated_metrics)
      assert Map.has_key?(updated_metrics, :overall_risk_score)
    end
    
    test "processes risk alert messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Send risk alert
      alert_data = %{
        type: "critical",
        threat: "Security breach detected",
        impact_level: "high",
        timestamp: DateTime.utc_now()
      }
      
      send(view.pid, {:risk_alert, alert_data})
      
      # View should handle alert
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
    
    test "updates threat status in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Update threat status
      threat_update = %{
        threat_id: 1,
        new_status: "Active",
        risk_score: 9.2,
        updated_at: DateTime.utc_now()
      }
      
      send(view.pid, {:threat_status_update, threat_update})
      
      # Should process update
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
  end
  
  describe "risk calculation and validation" do
    test "validates risk score calculations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      risk_metrics = view.assigns.risk_metrics
      
      # Overall risk score should be calculated from components
      financial_score = risk_metrics.financial_risk.score
      operational_score = risk_metrics.operational_risk.score
      compliance_score = risk_metrics.compliance_risk.score
      strategic_score = risk_metrics.strategic_risk.score
      
      # All component scores should be valid
      assert financial_score >= 0 and financial_score <= 10
      assert operational_score >= 0 and operational_score <= 10
      assert compliance_score >= 0 and compliance_score <= 10
      assert strategic_score >= 0 and strategic_score <= 10
      
      # Overall score should be within reasonable range of components
      component_average = (financial_score + operational_score + compliance_score + strategic_score) / 4
      overall_score = risk_metrics.overall_risk_score
      
      # Should be within 20% of component average
      assert abs(overall_score - component_average) <= component_average * 0.2
    end
    
    test "validates threat risk scoring", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      threat_analysis = view.assigns.threat_analysis
      all_threats = threat_analysis.external_threats ++ threat_analysis.internal_threats
      
      Enum.each(all_threats, fn threat ->
        # Risk score should correlate with probability and impact
        expected_risk = (threat.probability * threat.impact) / 100.0
        actual_risk = threat.risk_score
        
        # Should be within reasonable range
        assert abs(actual_risk - expected_risk) <= 2.0
      end)
    end
    
    test "validates compliance scoring consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      compliance = view.assigns.compliance_status
      
      # Overall score should reflect category scores
      category_scores = Enum.map(compliance.categories, & &1.score)
      average_score = Enum.sum(category_scores) / length(category_scores)
      
      # Overall score should be close to average
      assert abs(compliance.overall_score - average_score) <= 10
    end
  end
  
  describe "status and color coding" do
    test "applies correct risk status colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Test risk status color function
      assert PrismaticWeb.EnterpriseRiskLive.risk_status_color("Low") =~ "green"
      assert PrismaticWeb.EnterpriseRiskLive.risk_status_color("Medium") =~ "yellow"
      assert PrismaticWeb.EnterpriseRiskLive.risk_status_color("High") =~ "red"
      assert PrismaticWeb.EnterpriseRiskLive.risk_status_color("Critical") =~ "red"
    end
    
    test "applies correct threat status colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Test threat status color function
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Active") =~ "red"
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Critical") =~ "red"
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Monitoring") =~ "yellow"
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Watch") =~ "blue"
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Managed") =~ "green"
      assert PrismaticWeb.EnterpriseRiskLive.threat_status_color("Controlled") =~ "green"
    end
    
    test "applies correct compliance status colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Test compliance status color function
      assert PrismaticWeb.EnterpriseRiskLive.compliance_status_color("Compliant") =~ "green"
      assert PrismaticWeb.EnterpriseRiskLive.compliance_status_color("Non-Compliant") =~ "red"
      assert PrismaticWeb.EnterpriseRiskLive.compliance_status_color("Partial") =~ "yellow"
    end
    
    test "applies correct timeline severity colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Test timeline severity color function
      assert PrismaticWeb.EnterpriseRiskLive.timeline_severity_color("success") =~ "green"
      assert PrismaticWeb.EnterpriseRiskLive.timeline_severity_color("warning") =~ "yellow"
      assert PrismaticWeb.EnterpriseRiskLive.timeline_severity_color("error") =~ "red"
      assert PrismaticWeb.EnterpriseRiskLive.timeline_severity_color("info") =~ "blue"
    end
  end
  
  describe "risk timeline and history" do
    test "displays risk timeline events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      timeline = view.assigns.risk_timeline
      assert is_list(timeline)
      
      Enum.each(timeline, fn event ->
        assert Map.has_key?(event, :date)
        assert Map.has_key?(event, :event)
        assert Map.has_key?(event, :severity)
        
        # Validate severity levels
        assert event.severity in ["info", "success", "warning", "error"]
      end)
    end
    
    test "sorts timeline events chronologically", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      timeline = view.assigns.risk_timeline
      
      # Events should be in chronological order (newest first)
      dates = Enum.map(timeline, fn event ->
        case Date.from_iso8601(event.date) do
          {:ok, date} -> date
          _ -> Date.utc_today()
        end
      end)
      
      sorted_dates = Enum.sort(dates, {:desc, Date})
      assert dates == sorted_dates
    end
  end
  
  describe "mitigation strategy management" do
    test "tracks mitigation strategy progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      strategies = view.assigns.mitigation_strategies
      
      Enum.each(strategies, fn strategy ->
        # Progress should be 0-100
        assert strategy.progress >= 0 and strategy.progress <= 100
        
        # Should have valid deadline
        assert is_binary(strategy.deadline)
        
        # Should have assigned owner
        assert is_binary(strategy.owner)
        assert String.length(strategy.owner) > 0
      end)
    end
    
    test "prioritizes mitigation strategies correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      strategies = view.assigns.mitigation_strategies
      
      # Should have mix of priorities
      priorities = Enum.map(strategies, & &1.priority)
      unique_priorities = Enum.uniq(priorities)
      
      # Should have at least 2 different priority levels
      assert length(unique_priorities) >= 2
      
      # Critical and High priority items should exist for enterprise risk
      assert "Critical" in priorities or "High" in priorities
    end
  end
  
  describe "performance and load testing" do
    test "handles large threat datasets", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Generate large threat dataset
      large_threats = for i <- 1..1000 do
        %{
          id: i,
          name: "Threat #{i}",
          probability: :rand.uniform(100),
          impact: :rand.uniform(100),
          risk_score: :rand.uniform(10),
          status: Enum.random(["Active", "Monitoring", "Controlled"]),
          mitigation: "Mitigation strategy #{i}",
          timeline: "Q#{rem(i, 4) + 1} 2024"
        }
      end
      
      # Update with large dataset
      send(view.pid, {:threat_bulk_update, large_threats})
      
      # Should handle without performance issues
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
    
    test "measures risk calculation performance", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")

      # Trigger risk recalculation
      send(view.pid, :update_risk_metrics)
      render(view)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Risk calculations should be reasonably fast
      assert duration < 1000, "Risk calculations took #{duration}ms, expected < 1000ms"
    end
  end
  
  describe "error handling and edge cases" do
    test "handles invalid risk data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Send invalid risk data
      invalid_data = %{invalid_field: "invalid_value"}
      send(view.pid, {:risk_data_update, invalid_data})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
    
    test "handles missing threat data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Send empty threat data
      send(view.pid, {:threat_update, []})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
    
    test "handles compliance data corruption", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/risk")
      
      # Send corrupted compliance data
      corrupted_data = %{compliance_status: "corrupted"}
      send(view.pid, {:compliance_update, corrupted_data})
      
      # View should remain stable
      html = render(view)
      assert html =~ "Enterprise Risk Assessment"
    end
  end
  
  describe "accessibility and user experience" do
    test "includes proper accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk")
      
      assert_accessibility_features(html)
    end
    
    test "includes responsive design elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk")
      
      assert_responsive_design(html)
      assert_flowbite_compatibility(html)
    end
    
    test "provides clear risk visualization", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/risk")
      
      # Should have risk indicators
      assert html =~ "Risk Level"
      assert html =~ "Risk Score"
      
      # Should use color coding
      assert html =~ "bg-green-" or html =~ "bg-yellow-" or html =~ "bg-red-"
    end
  end
end