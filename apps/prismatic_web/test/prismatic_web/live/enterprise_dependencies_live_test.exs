defmodule PrismaticWeb.EnterpriseDependenciesLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseDependenciesLive.
  
  Tests dependency management functionality including:
  - Dependency mapping and visualization
  - Risk analysis for critical dependencies
  - Critical path identification
  - Dependency health monitoring
  - Impact assessment analysis
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "mount and initialization" do
    test "mounts successfully with dependency data", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise/dependencies")
      
      assert html =~ "Enterprise Dependencies"
      assert view.assigns.page_title == "Enterprise Dependencies"
      assert view.assigns.active_tab == "overview"
      assert view.assigns.analysis_running == false
    end
    
    test "initializes with comprehensive dependency data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      dependency_data = view.assigns.dependency_data
      assert is_map(dependency_data)
      
      # Test dependency counts
      assert Map.has_key?(dependency_data, :total_dependencies)
      assert Map.has_key?(dependency_data, :critical_dependencies)
      assert Map.has_key?(dependency_data, :high_risk_dependencies)
      assert Map.has_key?(dependency_data, :outdated_dependencies)
      
      # Validate dependency counts
      assert dependency_data.total_dependencies > 0
      assert dependency_data.critical_dependencies > 0
      assert dependency_data.critical_dependencies <= dependency_data.total_dependencies
      assert dependency_data.high_risk_dependencies <= dependency_data.total_dependencies
    end
    
    test "initializes dependency categories", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      dependency_data = view.assigns.dependency_data
      categories = dependency_data.categories
      
      assert is_list(categories)
      assert length(categories) >= 3
      
      # Validate category structure
      Enum.each(categories, fn category ->
        assert Map.has_key?(category, :name)
        assert Map.has_key?(category, :count)
        assert Map.has_key?(category, :risk_level)
        
        # Validate category data
        assert is_binary(category.name)
        assert category.count > 0
        assert category.risk_level in ["low", "medium", "high", "critical"]
      end)
      
      # Sum of category counts should match total dependencies
      total_categorized = Enum.sum(Enum.map(categories, & &1.count))
      assert total_categorized <= dependency_data.total_dependencies
    end
    
    test "initializes recent dependency changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      dependency_data = view.assigns.dependency_data
      recent_changes = dependency_data.recent_changes
      
      assert is_list(recent_changes)
      assert length(recent_changes) >= 2
      
      # Validate change structure
      Enum.each(recent_changes, fn change ->
        assert Map.has_key?(change, :name)
        assert Map.has_key?(change, :change)
        assert Map.has_key?(change, :timestamp)
        assert Map.has_key?(change, :impact)
        
        # Validate change data
        assert is_binary(change.name)
        assert change.change in ["Updated", "Deprecated", "Security Patch", "Added", "Removed"]
        assert is_binary(change.timestamp)
        assert change.impact in ["low", "medium", "high", "critical"]
      end)
    end
    
    test "initializes risk analysis data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      risk_analysis = view.assigns.risk_analysis
      assert is_list(risk_analysis)
      assert length(risk_analysis) >= 3
      
      # Validate risk analysis structure
      Enum.each(risk_analysis, fn risk_item ->
        assert Map.has_key?(risk_item, :name)
        assert Map.has_key?(risk_item, :type)
        assert Map.has_key?(risk_item, :risk_level)
        assert Map.has_key?(risk_item, :business_impact)
        assert Map.has_key?(risk_item, :failure_probability)
        assert Map.has_key?(risk_item, :last_incident)
        assert Map.has_key?(risk_item, :sla)
        assert Map.has_key?(risk_item, :mitigation_status)
        assert Map.has_key?(risk_item, :dependencies)
        
        # Validate risk data
        assert is_binary(risk_item.name)
        assert risk_item.type in ["External Service", "Internal Service", "Infrastructure", "Database"]
        assert risk_item.risk_level in ["low", "medium", "high", "critical"]
        assert risk_item.business_impact in ["low", "medium", "high", "critical"]
        assert risk_item.failure_probability >= 0 and risk_item.failure_probability <= 100
        assert is_binary(risk_item.sla)
        assert risk_item.mitigation_status in ["in_progress", "completed", "planned", "monitored"]
        assert is_list(risk_item.dependencies)
      end)
    end
    
    test "initializes critical paths data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      critical_paths = view.assigns.critical_paths
      assert is_list(critical_paths)
      assert length(critical_paths) >= 2
      
      # Validate critical path structure
      Enum.each(critical_paths, fn path ->
        assert Map.has_key?(path, :name)
        assert Map.has_key?(path, :dependencies)
        assert Map.has_key?(path, :risk_score)
        assert Map.has_key?(path, :estimated_impact)
        assert Map.has_key?(path, :last_test)
        assert Map.has_key?(path, :status)
        
        # Validate path data
        assert is_binary(path.name)
        assert is_list(path.dependencies)
        assert length(path.dependencies) >= 2
        assert path.risk_score >= 0 and path.risk_score <= 100
        assert is_binary(path.estimated_impact)
        assert is_binary(path.last_test)
        assert path.status in ["healthy", "warning", "critical", "degraded"]
      end)
    end
  end
  
  describe "tab navigation and interaction" do
    test "switches between dependency tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Switch to risk analysis tab
      view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "risk_analysis"})
      
      assert view.assigns.active_tab == "risk_analysis"
      
      # Switch to critical paths tab
      view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "critical_paths"})
      
      assert view.assigns.active_tab == "critical_paths"
      
      # Switch to mapping tab
      view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "mapping"})
      
      assert view.assigns.active_tab == "mapping"
      
      # Switch back to overview
      view
      |> element("[phx-click='switch_tab']")
      |> render_click(%{"tab" => "overview"})
      
      assert view.assigns.active_tab == "overview"
    end
  end
  
  describe "dependency management" do
    test "refreshes dependency data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      initial_data = view.assigns.dependency_data
      
      # Refresh dependencies
      html = view
      |> element("[phx-click='refresh_dependencies']")
      |> render_click()
      
      # Data should be refreshed
      updated_data = view.assigns.dependency_data
      assert is_map(updated_data)
      assert Map.has_key?(updated_data, :total_dependencies)
      
      # Risk analysis should be updated
      updated_risk = view.assigns.risk_analysis
      assert is_list(updated_risk)
      
      # Critical paths should be updated
      updated_paths = view.assigns.critical_paths
      assert is_list(updated_paths)
    end
    
    test "exports dependency reports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Test dependency report export
      html = view
      |> element("[phx-click='export_dependency_report']")
      |> render_click()
      
      # Should handle export without errors
      assert html =~ "Dependencies"
    end
  end
  
  describe "dependency analysis" do
    test "analyzes specific dependency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Analyze a specific dependency
      html = view
      |> element("[phx-click='analyze_dependency']")
      |> render_click(%{"id" => "payment_gateway"})
      
      assert view.assigns.analysis_running == true
      
      # Simulate analysis completion
      send(view.pid, {:analysis_complete, "payment_gateway"})
      
      assert view.assigns.analysis_running == false
      
      # Risk analysis should be updated
      risk_analysis = view.assigns.risk_analysis
      assert is_list(risk_analysis)
    end
    
    test "handles multiple dependency analyses", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Start multiple analyses
      dependency_ids = ["payment_gateway", "auth_service", "database"]
      
      Enum.each(dependency_ids, fn id ->
        view
        |> element("[phx-click='analyze_dependency']")
        |> render_click(%{"id" => id})
      end)
      
      # Should handle multiple analyses
      assert view.assigns.analysis_running == true
      
      # Complete all analyses
      Enum.each(dependency_ids, fn id ->
        send(view.pid, {:analysis_complete, id})
      end)
    end
  end
  
  describe "dependency validation" do
    test "validates dependency count consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      dependency_data = view.assigns.dependency_data
      
      # Critical dependencies should be subset of total
      assert dependency_data.critical_dependencies <= dependency_data.total_dependencies
      
      # High risk dependencies should be subset of total
      assert dependency_data.high_risk_dependencies <= dependency_data.total_dependencies
      
      # Outdated dependencies should be subset of total
      assert dependency_data.outdated_dependencies <= dependency_data.total_dependencies
      
      # Critical dependencies should be reasonable portion
      critical_ratio = dependency_data.critical_dependencies / dependency_data.total_dependencies
      assert critical_ratio >= 0.01 and critical_ratio <= 0.5  # 1-50%
    end
    
    test "validates risk level distributions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      risk_analysis = view.assigns.risk_analysis
      
      # Count risk levels
      risk_counts = Enum.reduce(risk_analysis, %{}, fn item, acc ->
        Map.update(acc, item.risk_level, 1, &(&1 + 1))
      end)
      
      # Should have variety of risk levels
      assert Map.keys(risk_counts) |> length >= 2
      
      # Critical and high risk items should be monitored
      critical_high_count = Map.get(risk_counts, "critical", 0) + Map.get(risk_counts, "high", 0)
      assert critical_high_count >= 1  # At least some high-risk items
    end
    
    test "validates failure probability ranges", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      risk_analysis = view.assigns.risk_analysis
      
      Enum.each(risk_analysis, fn risk_item ->
        # Failure probability should be 0-100%
        assert risk_item.failure_probability >= 0
        assert risk_item.failure_probability <= 100
        
        # High risk items should have higher failure probability
        if risk_item.risk_level in ["high", "critical"] do
          assert risk_item.failure_probability >= 10
        end
      end)
    end
    
    test "validates critical path risk scores", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      critical_paths = view.assigns.critical_paths
      
      Enum.each(critical_paths, fn path ->
        # Risk scores should be 0-100
        assert path.risk_score >= 0 and path.risk_score <= 100
        
        # Paths with warning/critical status should have higher risk scores
        case path.status do
          "critical" -> assert path.risk_score >= 70
          "warning" -> assert path.risk_score >= 40
          "degraded" -> assert path.risk_score >= 30
          "healthy" -> assert path.risk_score <= 50
        end
      end)
    end
  end
  
  describe "visualization and chart data" do
    test "generates dependency network visualization data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      dependency_data = view.assigns.dependency_data
      risk_analysis = view.assigns.risk_analysis
      
      # Generate network chart data
      chart_data = %{
        nodes: Enum.map(risk_analysis, fn item ->
          %{
            id: String.replace(item.name, " ", "_"),
            label: item.name,
            type: item.type,
            risk_level: item.risk_level
          }
        end),
        edges: generate_dependency_edges(risk_analysis)
      }
      
      # Validate network structure
      assert Map.has_key?(chart_data, :nodes)
      assert Map.has_key?(chart_data, :edges)
      assert is_list(chart_data.nodes)
      assert is_list(chart_data.edges)
      assert length(chart_data.nodes) >= 3
    end
    
    test "generates risk distribution chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      risk_analysis = view.assigns.risk_analysis
      
      # Count risk levels
      risk_counts = Enum.reduce(risk_analysis, %{"low" => 0, "medium" => 0, "high" => 0, "critical" => 0}, fn item, acc ->
        Map.update!(acc, item.risk_level, &(&1 + 1))
      end)
      
      chart_data = %{
        labels: ["Low", "Medium", "High", "Critical"],
        datasets: [
          %{
            label: "Risk Distribution",
            data: [risk_counts["low"], risk_counts["medium"], risk_counts["high"], risk_counts["critical"]],
            backgroundColor: ["#10b981", "#f59e0b", "#ef4444", "#7c2d12"]
          }
        ]
      }
      
      assert_valid_chart_data(chart_data)
    end
    
    test "generates critical path timeline data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      critical_paths = view.assigns.critical_paths
      
      # Generate timeline chart data
      chart_data = %{
        labels: Enum.map(critical_paths, & &1.name),
        datasets: [
          %{
            label: "Risk Score",
            data: Enum.map(critical_paths, & &1.risk_score),
            backgroundColor: "rgba(239, 68, 68, 0.6)",
            borderColor: "rgb(239, 68, 68)"
          }
        ]
      }
      
      assert_valid_chart_data(chart_data)
    end
  end
  
  describe "real-time monitoring" do
    test "handles dependency status updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Send dependency status update
      status_update = %{
        dependency_id: "payment_gateway",
        new_status: "degraded",
        risk_score: 75,
        updated_at: DateTime.utc_now()
      }
      
      send(view.pid, {:dependency_status_update, status_update})
      
      # Should process update
      html = render(view)
      assert html =~ "Dependencies"
    end
    
    test "handles critical path alerts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Send critical path alert
      alert = %{
        path_name: "Customer Onboarding Flow",
        severity: "high",
        message: "Dependency failure detected",
        affected_services: ["Identity Verification", "Payment Setup"]
      }
      
      send(view.pid, {:critical_path_alert, alert})
      
      # Should handle alert
      html = render(view)
      assert html =~ "Dependencies"
    end
  end
  
  describe "performance and load testing" do
    test "handles large dependency datasets", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Generate large dependency dataset
      large_dependencies = for i <- 1..1000 do
        %{
          id: i,
          name: "Dependency #{i}",
          type: Enum.random(["External Service", "Internal Service", "Infrastructure"]),
          risk_level: Enum.random(["low", "medium", "high", "critical"]),
          business_impact: Enum.random(["low", "medium", "high", "critical"]),
          failure_probability: :rand.uniform(100),
          last_incident: "#{:rand.uniform(365)} days ago",
          sla: "99.#{90 + :rand.uniform(9)}%",
          mitigation_status: Enum.random(["in_progress", "completed", "planned", "monitored"]),
          dependencies: ["Service #{rem(i, 10)}", "Service #{rem(i, 15)}"]
        }
      end
      
      # Update with large dataset
      send(view.pid, {:dependency_bulk_update, large_dependencies})
      
      # Should handle without performance issues
      html = render(view)
      assert html =~ "Dependencies"
    end
    
    test "measures dependency analysis performance", %{conn: conn} do
      {_view, duration} = measure_performance(fn ->
        {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
        
        # Trigger dependency analysis
        view
        |> element("[phx-click='analyze_dependency']")
        |> render_click(%{"id" => "test_dependency"})
        
        send(view.pid, {:analysis_complete, "test_dependency"})
        render(view)
        
        view
      end)
      
      # Dependency analysis should be fast
      assert duration < 300, "Dependency analysis took #{duration}ms, expected < 300ms"
    end
  end
  
  describe "error handling and edge cases" do
    test "handles invalid dependency data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Send invalid dependency data
      invalid_data = %{invalid_field: "invalid_value"}
      send(view.pid, {:dependency_data_update, invalid_data})
      
      # View should remain functional
      html = render(view)
      assert html =~ "Dependencies"
    end
    
    test "handles missing critical path data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Send empty critical path data
      send(view.pid, {:critical_path_update, []})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Dependencies"
    end
    
    test "handles analysis timeouts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")
      
      # Start analysis
      view
      |> element("[phx-click='analyze_dependency']")
      |> render_click(%{"id" => "slow_dependency"})
      
      # Send timeout message
      send(view.pid, {:analysis_timeout, "slow_dependency"})
      
      # Should handle timeout gracefully
      html = render(view)
      assert html =~ "Dependencies"
    end
  end
  
  describe "accessibility and user experience" do
    test "includes proper accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/dependencies")
      
      assert_accessibility_features(html)
    end
    
    test "includes responsive design elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/dependencies")
      
      assert_responsive_design(html)
      assert_flowbite_compatibility(html)
    end
    
    test "provides clear dependency visualization", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise/dependencies")
      
      # Should have dependency indicators
      assert html =~ "Dependencies"
      assert html =~ "Risk"
      
      # Should use color coding for risk levels
      assert html =~ "bg-green-" or html =~ "bg-yellow-" or html =~ "bg-red-"
    end
  end
  
  # Helper functions
  defp generate_dependency_edges(risk_analysis) do
    # Generate simple dependency relationships
    risk_analysis
    |> Enum.take(5)
    |> Enum.with_index()
    |> Enum.flat_map(fn {item, index} ->
      if index < 4 do
        next_item = Enum.at(risk_analysis, index + 1)
        if next_item do
          [%{
            from: String.replace(item.name, " ", "_"),
            to: String.replace(next_item.name, " ", "_"),
            strength: "medium"
          }]
        else
          []
        end
      else
        []
      end
    end)
  end
end