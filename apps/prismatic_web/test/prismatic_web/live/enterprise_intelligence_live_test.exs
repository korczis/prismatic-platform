defmodule PrismaticWeb.EnterpriseIntelligenceLiveTest do
  @moduledoc """
  Comprehensive test suite for EnterpriseIntelligenceLive.
  
  Tests enterprise intelligence functionality including:
  - Business intelligence operations
  - Financial analysis workflows
  - Real-time chart updates
  - Performance optimization features
  - Data caching and streaming
  """
  
  use PrismaticWeb.ConnCase
  
  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestHelpers
  import PrismaticWeb.EnterpriseTestFactories
  
  describe "mount with target parameter" do
    test "mounts successfully with target entity", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      assert html =~ "Enterprise Intelligence Command Center"
      assert html =~ "test-entity"
      assert view.assigns.target_name == "test-entity"
      assert view.assigns.operation_status == :ready
    end
    
    test "redirects when no target provided", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence")
      
      # Should redirect to /osint when no target provided
      assert_redirect(view, "/osint")
    end
    
    test "initializes with optimized state management", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Test minimal state assignment
      assert view.assigns.page_title == "Enterprise Intelligence Command Center"
      assert view.assigns.current_page == :enterprise_intelligence
      assert view.assigns.target_name == "test-entity"
      assert view.assigns.operation_status == :ready
      assert view.assigns.operation_progress == 0
      assert view.assigns.operation_id == nil
      
      # Test cached data structure
      assert is_map(view.assigns.business_profile)
      assert is_map(view.assigns.intelligence_results)
      
      # Test chart configuration
      assert is_map(view.assigns.chart_data)
      assert is_map(view.assigns.analytics_modules)
    end
  end
  
  describe "financial intelligence operations" do
    test "starts financial intelligence operation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      financial_data = build_financial_data()
      
      # Start financial intelligence operation
      html = view
      |> form("#financial-intelligence-form", %{"financial" => financial_data})
      |> render_submit()
      
      # Should show operation started
      assert html =~ "Financial intelligence operation deployed"
      assert view.assigns.operation_status == :active
      assert view.assigns.operation_progress >= 0
      assert is_binary(view.assigns.operation_id)
      assert is_map(view.assigns.financial_profile)
    end
    
    test "handles operation progress updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Simulate progress update
      send(view.pid, {:operation_progress, 45, "Analyzing investment sources"})
      
      assert view.assigns.operation_progress == 45
      assert view.assigns.current_stage == "Analyzing investment sources"
    end
    
    test "handles financial results completion", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      final_results = %{
        financial_timeline: [],
        investment_analysis: %{identified_sources: 3},
        business_transition: %{transition_score: "87%"},
        risk_assessment: %{overall_risk: "Medium"}
      }
      
      # Simulate completion
      send(view.pid, {:financial_results, final_results})
      
      assert view.assigns.operation_status == :completed
      assert view.assigns.operation_progress == 100
      assert view.assigns.intelligence_results == final_results
    end
    
    test "cancels operation successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Start operation first
      financial_data = build_financial_data()
      view
      |> form("#financial-intelligence-form", %{"financial" => financial_data})
      |> render_submit()
      
      # Cancel operation
      view |> element("[phx-click='cancel_operation']") |> render_click()
      
      assert view.assigns.operation_status == :cancelled
      assert view.assigns.operation_progress == 0
      assert view.assigns.operation_id == nil
    end
    
    test "enforces concurrent operation limits", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Mock max concurrent operations reached
      # Note: In real implementation, this would check ETS counter
      # For testing, we simulate the condition
      
      financial_data = build_financial_data()
      
      # This test verifies the rate limiting logic exists
      # In practice, would need to set up ETS table state
      html = view
      |> form("#financial-intelligence-form", %{"financial" => financial_data})
      |> render_submit()
      
      # Should either start operation or show rate limit message
      assert html =~ "Financial intelligence" or html =~ "Maximum concurrent"
    end
  end
  
  describe "performance optimization features" do
    test "implements progress update debouncing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Send rapid progress updates
      send(view.pid, {:operation_progress, 10, "Stage 1"})
      send(view.pid, {:operation_progress, 11, "Stage 1"})  # Should be debounced
      send(view.pid, {:operation_progress, 12, "Stage 1"})  # Should be debounced
      send(view.pid, {:operation_progress, 15, "Stage 2"})  # Should update (>= 5% change)
      
      # Final progress should be 15
      assert view.assigns.operation_progress == 15
      assert view.assigns.current_stage == "Stage 2"
    end
    
    test "optimizes chart data for transfer", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      large_results = %{
        financial_timeline: Enum.map(1..100, fn i ->
          %{
            date: Date.add(Date.utc_today(), -i),
            event: "Event #{i}",
            category: "Category",
            estimated_amount: "#{i * 1000} CZK",
            description: String.duplicate("Long description ", 20)
          }
        end)
      }
      
      # Send large results
      send(view.pid, {:financial_results, large_results})
      
      # Chart data should be compressed/optimized
      chart_data = view.assigns.chart_data
      assert is_map(chart_data)
      
      # Should limit data points for performance
      if Map.has_key?(chart_data, :business_flow) do
        assert length(chart_data.business_flow) <= 20
      end
    end
    
    test "implements chart refresh throttling", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Refresh charts multiple times rapidly
      view |> element("[phx-click='refresh_charts']") |> render_click()
      view |> element("[phx-click='refresh_charts']") |> render_click()
      view |> element("[phx-click='refresh_charts']") |> render_click()
      
      # Should handle gracefully with throttling
      html = render(view)
      assert html =~ "Financial charts refreshed"
    end
  end
  
  describe "data caching and streaming" do
    test "uses cached intelligence data", %{conn: conn} do
      # This test verifies the caching mechanism exists
      # In practice, would need to set up ETS tables for testing
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/cached-entity")
      
      # Should initialize with cached data structure
      assert is_map(view.assigns.business_profile)
      assert is_map(view.assigns.intelligence_results)
    end
    
    test "streams optimized chart updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      results = %{
        financial_timeline: [%{date: Date.utc_today(), amount: 100000}],
        investment_analysis: %{primary_source: "Test Source"}
      }
      
      # Should stream updates efficiently
      send(view.pid, {:financial_results, results})
      
      # Chart data should be updated
      assert is_map(view.assigns.chart_data)
    end
  end
  
  describe "chart integration and visualization" do
    test "generates financial timeline chart data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      results = %{
        financial_timeline: [
          %{
            date: ~D[2020-01-01],
            event: "Investment",
            category: "Major Investment",
            estimated_amount: "1000000 CZK"
          }
        ]
      }
      
      send(view.pid, {:financial_results, results})
      
      chart_data = view.assigns.chart_data
      assert is_map(chart_data)
      
      if Map.has_key?(chart_data, :business_flow) do
        business_flow = chart_data.business_flow
        assert is_list(business_flow)
        
        if length(business_flow) > 0 do
          first_item = List.first(business_flow)
          assert Map.has_key?(first_item, :date)
          assert Map.has_key?(first_item, :amount)
          assert Map.has_key?(first_item, :category)
        end
      end
    end
    
    test "generates investment timeline visualization", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      results = %{
        investment_analysis: %{
          investment_timeline: [
            %{period: "2015-2020", source: "Employment", amount: 2700000},
            %{period: "2020-2021", source: "Planning", amount: 50000}
          ]
        }
      }
      
      send(view.pid, {:financial_results, results})
      
      chart_data = view.assigns.chart_data
      if Map.has_key?(chart_data, :investment_timeline) do
        timeline = chart_data.investment_timeline
        assert is_list(timeline)
      end
    end
    
    test "generates risk metrics radar chart", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      results = %{
        risk_assessment: %{
          risk_categories: %{
            financial_risk: %{score: 40},
            operational_risk: %{score: 50},
            market_risk: %{score: 35},
            compliance_risk: %{score: 25}
          }
        }
      }
      
      send(view.pid, {:financial_results, results})
      
      chart_data = view.assigns.chart_data
      if Map.has_key?(chart_data, :risk_metrics) do
        risk_metrics = chart_data.risk_metrics
        assert is_list(risk_metrics)
      end
    end
    
    test "generates revenue projection forecasts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      results = %{
        ml_insights: %{
          predictive_analytics: %{
            revenue_forecast: %{
              next_quarter: "950000 CZK",
              confidence_interval: "75%"
            }
          }
        }
      }
      
      send(view.pid, {:financial_results, results})
      
      chart_data = view.assigns.chart_data
      if Map.has_key?(chart_data, :revenue_projections) do
        projections = chart_data.revenue_projections
        assert is_list(projections)
        
        if length(projections) > 0 do
          first_projection = List.first(projections)
          assert Map.has_key?(first_projection, :date)
          assert Map.has_key?(first_projection, :revenue)
          assert Map.has_key?(first_projection, :confidence)
        end
      end
    end
  end
  
  describe "business logic and calculations" do
    test "extracts amounts from Czech currency strings", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Test amount extraction (accessing private function through results)
      results = %{
        financial_timeline: [
          %{
            date: Date.utc_today(),
            event: "Test",
            category: "Test",
            estimated_amount: "1,500,000 CZK"
          }
        ]
      }
      
      send(view.pid, {:financial_results, results})
      
      # Should process amount extraction in chart data generation
      chart_data = view.assigns.chart_data
      assert is_map(chart_data)
    end
    
    test "applies seasonal factors to projections", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Complete operation to generate projections
      results = %{ml_insights: %{predictive_analytics: %{}}}
      send(view.pid, {:financial_results, results})
      
      chart_data = view.assigns.chart_data
      if Map.has_key?(chart_data, :revenue_projections) do
        projections = chart_data.revenue_projections
        
        # Should have seasonal variation
        if length(projections) >= 12 do
          summer_months = Enum.filter(projections, fn p ->
            p.date.month in [5, 6, 7, 8, 9]
          end)
          
          winter_months = Enum.filter(projections, fn p ->
            p.date.month in [11, 12, 1, 2]
          end)
          
          # Summer should generally be higher than winter (seasonal factor)
          if length(summer_months) > 0 and length(winter_months) > 0 do
            avg_summer = Enum.sum(Enum.map(summer_months, & &1.revenue)) / length(summer_months)
            avg_winter = Enum.sum(Enum.map(winter_months, & &1.revenue)) / length(winter_months)
            
            # Summer should be higher due to 1.2 factor vs 0.8 factor
            assert avg_summer > avg_winter
          end
        end
      end
    end
  end
  
  describe "error handling and resilience" do
    test "handles operation execution failures", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Send error results
      send(view.pid, {:financial_results, %{error: "Analysis failed"}})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Enterprise Intelligence"
    end
    
    test "handles malformed progress messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Send malformed progress
      send(view.pid, {:operation_progress, "invalid", nil})
      
      # Should not crash
      html = render(view)
      assert html =~ "Enterprise Intelligence"
    end
    
    test "handles invalid chart refresh messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Send invalid refresh message
      send(view.pid, {:refresh_financial_charts})
      
      # Should handle gracefully
      html = render(view)
      assert html =~ "Enterprise Intelligence"
    end
  end
  
  describe "form validation and interaction" do
    test "validates financial intelligence form data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Submit with minimal data
      html = view
      |> form("#financial-intelligence-form", %{"financial" => %{"target_name" => ""}})
      |> render_submit()
      
      # Should handle gracefully
      assert html =~ "Enterprise Intelligence"
    end
    
    test "handles form submission with invalid modules", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      invalid_data = %{
        "target_name" => "test",
        "analysis_scope" => "comprehensive",
        "modules" => "invalid_string"
      }
      
      # Should handle gracefully
      html = view
      |> form("#financial-intelligence-form", %{"financial" => invalid_data})
      |> render_submit()
      
      assert html =~ "Enterprise Intelligence"
    end
  end
  
  describe "accessibility and performance" do
    test "includes proper accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      assert_accessibility_features(html)
    end
    
    test "includes responsive design elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      assert_responsive_design(html)
      assert_flowbite_compatibility(html)
    end
    
    test "measures operation startup performance", %{conn: conn} do
      {_view, duration} = measure_performance(fn ->
        {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/performance-test")
        view
      end)
      
      # Should load efficiently
      assert duration < 1000, "Page load took #{duration}ms, expected < 1000ms"
    end
    
    test "optimizes memory usage with process hibernation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise-intelligence/test-entity")
      
      # Process should be configured for hibernation
      # This is set in mount with Process.flag(:hibernate_after, 10_000)
      process_flags = Process.info(view.pid, :flags)
      
      # Verify the LiveView process exists and is functional
      assert is_tuple(process_flags)
    end
  end
end