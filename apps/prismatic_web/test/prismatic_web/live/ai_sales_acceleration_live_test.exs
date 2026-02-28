defmodule PrismaticWebWeb.AiSalesAccelerationLiveTest do
  @moduledoc """
  Tests for AI Sales Acceleration Dashboard LiveView

  This test suite verifies the real-time customer acquisition command center
  interface, testing all interactive features, real-time updates, and
  breakthrough sales acceleration controls.
  """

  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :ai_sales_acceleration

  describe "AI Sales Acceleration Dashboard" do
    test "displays main dashboard with performance metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify main dashboard components
      assert html =~ "AI Sales Acceleration Engine"
      assert html =~ "Customer Acquisition Singularity Command Center"
      assert html =~ "Singularity Active"

      # Verify real-time metrics cards
      assert html =~ "Leads Generated Today"
      assert html =~ "Meetings Booked"
      assert html =~ "Deals Accelerated"
      assert html =~ "Pipeline Value"
      assert html =~ "AI Confidence"

      # Verify metrics show actual values
      # leads generated today
      assert html =~ "47"
      # meetings booked
      assert html =~ "12"
      # deals accelerated
      assert html =~ "3"

      # Verify AI confidence display
      # AI confidence score
      assert html =~ "89.0%"

      # Verify navigation tabs are present
      assert html =~ "Dashboard"
      assert html =~ "Lead Generation"
      assert html =~ "Deal Acceleration"
      assert html =~ "Fortune 500"
      assert html =~ "Analytics"
    end

    test "shows active AI campaigns with metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify active campaigns section
      assert html =~ "Active AI Campaigns"
      assert html =~ "Enterprise Security Leadership Campaign"
      assert html =~ "Fortune 500 Executive Outreach"
      assert html =~ "Competitive Displacement Initiative"

      # Verify campaign metrics
      # prospects targeted
      assert html =~ "347"
      # response rate
      assert html =~ "18.0%"
      # meetings booked
      assert html =~ "62"
    end

    test "displays Fortune 500 pipeline overview", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify Fortune 500 pipeline section
      assert html =~ "Fortune 500 Pipeline"
      # total opportunities
      assert html =~ "156"
      # total value
      assert html =~ "78,500,000"
      # success probability
      assert html =~ "67.0%"

      # Verify pipeline action button
      assert html =~ "Generate New Pipeline"
    end

    test "shows AI insights and optimization opportunities", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify AI insights section
      assert html =~ "AI Insights"
      assert html =~ "Pipeline Health"
      # pipeline health status
      assert html =~ "Strong"

      # Verify optimization opportunities
      assert html =~ "Optimization Opportunities"
      assert html =~ "demo-to-close conversion rate"
      assert html =~ "deal velocity"
      assert html =~ "lead qualification"
    end

    test "refresh analytics updates performance data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Click refresh analytics button
      html = view |> element("button", "Refresh Analytics") |> render_click()

      # Verify flash message
      assert html =~ "Analytics refreshed with latest AI insights"

      # Verify updated content is displayed
      assert html =~ "AI Insights"
      assert html =~ "Pipeline Health"
    end
  end

  describe "Lead Generation Tab" do
    test "displays lead generation interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Verify lead generation content
      assert html =~ "Autonomous Lead Generation"
      assert html =~ "Deploy AI-powered prospect identification"
      assert html =~ "Target Quantity"

      # Verify target profile display
      assert html =~ "Target Profile"
      assert html =~ "Industry:"
      assert html =~ "Cybersecurity"
      assert html =~ "Company Size:"
      assert html =~ "Enterprise"
      assert html =~ "Decision Makers:"
      assert html =~ "CISO, CTO, CEO"

      # Verify generation controls
      assert html =~ "Execute"
      assert html =~ "Ready to generate leads"
    end

    test "executes autonomous lead generation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Submit lead generation form
      html =
        view
        |> form("form", %{"target_quantity" => "75"})
        |> render_submit()

      # Verify execution started
      assert html =~ "Executing autonomous lead generation for 75 prospects"
      assert html =~ "Executing AI lead generation..."
    end

    test "displays generation performance metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Verify performance metrics section
      assert html =~ "Generation Performance"
      assert html =~ "Today's Leads"
      assert html =~ "Quality Score"

      # Verify progress bars
      # today's leads progress
      assert html =~ "47%"
      # quality score progress
      assert html =~ "89%"
    end

    test "shows generation results when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Simulate lead generation completion
      send(
        view.pid,
        {:lead_generation_complete,
         %{
           prospects: Enum.map(1..50, fn i -> %{id: i, name: "Prospect #{i}"} end),
           confidence_score: 0.94,
           projected_pipeline: %{total_value: 25_000_000}
         }}
      )

      html = render(view)

      # Verify results display
      assert html =~ "Latest Results"
      # prospects generated
      assert html =~ "50"
      # confidence score
      assert html =~ "94.0%"
      # projected pipeline
      assert html =~ "25,000,000"
    end
  end

  describe "Deal Acceleration Tab" do
    test "displays deal acceleration interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/deal-acceleration")

      # Verify deal acceleration content
      assert html =~ "Breakthrough Deal Acceleration"
      assert html =~ "Accelerate deal velocity by 75%"

      # Verify active deals section
      assert html =~ "Active Deals for Acceleration"
      assert html =~ "Deal deal_001"
      assert html =~ "Deal deal_002"
      assert html =~ "Deal deal_003"
      assert html =~ "Enterprise Security Platform"

      # Verify acceleration buttons
      assert html =~ "Accelerate"
    end

    test "executes deal acceleration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration/deal-acceleration")

      # Click accelerate button for a deal
      html =
        view
        |> element("button[phx-value-deal_id='deal_001']", "Accelerate")
        |> render_click()

      # Verify acceleration started
      assert html =~ "Initiating breakthrough acceleration for deal deal_001"
      assert html =~ "Executing breakthrough acceleration..."
    end

    test "shows acceleration performance metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/deal-acceleration")

      # Verify acceleration performance section
      assert html =~ "Acceleration Performance"
      assert html =~ "Average Acceleration:"
      assert html =~ "47% faster"
      assert html =~ "Success Rate:"
      assert html =~ "84%"
      assert html =~ "Deals Accelerated Today:"
      assert html =~ "3"
    end

    test "displays active acceleration strategies", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/deal-acceleration")

      # Verify acceleration strategies
      assert html =~ "Active Strategies"
      assert html =~ "Executive sponsor engagement"
      assert html =~ "Technical deep-dive acceleration"
      assert html =~ "Competitive differentiation"
      assert html =~ "Urgency creation through value"
    end
  end

  describe "Fortune 500 Tab" do
    test "displays Fortune 500 acquisition interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/fortune-500")

      # Verify Fortune 500 content
      assert html =~ "Fortune 500 Customer Acquisition"
      assert html =~ "Target Fortune 500 prospects with enterprise-grade intelligence"

      # Verify top opportunities
      assert html =~ "Top Fortune 500 Opportunities"
      assert html =~ "Microsoft"
      assert html =~ "Apple"
      assert html =~ "Amazon"
      assert html =~ "Google"

      # Verify opportunity values and probabilities
      # Microsoft opportunity value
      assert html =~ "15,000,000"
      # Microsoft probability
      assert html =~ "78.0%"
    end

    test "shows Fortune 500 pipeline summary", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/fortune-500")

      # Verify pipeline summary
      assert html =~ "Pipeline Summary"
      assert html =~ "Total Opportunities:"
      assert html =~ "156"
      assert html =~ "Total Value:"
      assert html =~ "78,500,000"
      assert html =~ "Weighted Value:"
      assert html =~ "52,400,000"
      assert html =~ "Average Deal Size:"
      assert html =~ "503,205"
    end

    test "generates new Fortune 500 pipeline", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration/fortune-500")

      # Click generate pipeline button
      html =
        view
        |> element("button", "Generate Fortune 500 Pipeline")
        |> render_click()

      # Verify generation started
      assert html =~ "Generating Fortune 500 customer acquisition pipeline"
    end

    test "shows opportunity progress bars", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/fortune-500")

      # Verify progress bars for opportunities
      # Microsoft: 78% probability
      assert html =~ "width: 78%"
      # Apple: 65% probability
      assert html =~ "width: 65%"
      # Amazon: 72% probability
      assert html =~ "width: 72%"
      # Google: 59% probability
      assert html =~ "width: 59%"
    end
  end

  describe "Analytics Tab" do
    test "displays comprehensive performance analytics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/analytics")

      # Verify pipeline analytics
      assert html =~ "Pipeline Analytics"
      # total pipeline value
      assert html =~ "50,000,000"
      # qualified opportunities
      assert html =~ "156"
      # average deal size
      assert html =~ "750,000"
      # velocity
      assert html =~ "16 weeks average"

      # Verify conversion rates
      assert html =~ "Conversion Rates"
      assert html =~ "Lead to Opportunity"
      assert html =~ "Opportunity to Close"
      assert html =~ "Overall Conversion"

      # Verify revenue metrics
      assert html =~ "Revenue Metrics"
      assert html =~ "Monthly New Revenue:"
      assert html =~ "2,100,000"
      assert html =~ "Growth Rate:"
      assert html =~ "34.0%"
    end

    test "shows conversion rate progress bars", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/analytics")

      # Verify progress bars show conversion percentages
      # lead to opportunity conversion
      assert html =~ "width: 23%"
      # opportunity to close conversion
      assert html =~ "width: 31%"
      # overall conversion (7.1%)
      assert html =~ "width: 7.1%"
    end

    test "displays AI optimization recommendations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/analytics")

      # Verify optimization recommendations section
      assert html =~ "AI Optimization Recommendations"
      assert html =~ "Velocity acceleration"
      assert html =~ "Conversion optimization"
      assert html =~ "Competitive positioning"
      assert html =~ "Customer success"

      # Verify recommendation details
      assert html =~ "high impact"
      assert html =~ "medium effort"
      # timeline
      assert html =~ "8-12 weeks"
    end
  end

  describe "Real-time Updates" do
    test "handles lead generation completion updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Simulate lead generation completion message
      send(
        view.pid,
        {:lead_generation_complete,
         %{
           prospects: Enum.map(1..100, fn i -> %{id: i, name: "Prospect #{i}"} end),
           confidence_score: 0.91,
           projected_pipeline: %{total_value: 50_000_000}
         }}
      )

      html = render(view)

      # Verify success message
      assert html =~ "Autonomous lead generation completed: 100 prospects generated with 91.0% confidence"
    end

    test "handles deal acceleration completion updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Simulate deal acceleration completion
      send(
        view.pid,
        {:deal_acceleration_complete, "deal_123",
         %{
           timeline_reduction: 47.5,
           success_probability: 0.84
         }}
      )

      html = render(view)

      # Verify success message
      assert html =~ "Deal deal_123 acceleration complete: 47.5% timeline reduction with 84.0% success probability"
    end

    test "handles Fortune 500 pipeline generation updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Simulate Fortune 500 pipeline completion
      send(
        view.pid,
        {:fortune_500_pipeline_complete,
         %{
           fortune_500_pipeline: %{
             total_opportunities: 89,
             total_value: 445_000_000
           }
         }}
      )

      html = render(view)

      # Verify success message
      assert html =~ "Fortune 500 pipeline generated: 89 opportunities worth $445,000,000"
    end

    test "handles error messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Simulate lead generation failure
      send(view.pid, {:lead_generation_failed, "Network timeout"})

      html = render(view)

      # Verify error message
      assert html =~ "Lead generation failed"
      assert html =~ "Network timeout"
    end
  end

  describe "Navigation and Routing" do
    test "navigates between tabs correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Navigate to lead generation
      html = view |> element("a", "Lead Generation") |> render_click()
      assert html =~ "Autonomous Lead Generation"

      # Navigate to deal acceleration
      html = view |> element("a", "Deal Acceleration") |> render_click()
      assert html =~ "Breakthrough Deal Acceleration"

      # Navigate to Fortune 500
      html = view |> element("a", "Fortune 500") |> render_click()
      assert html =~ "Fortune 500 Customer Acquisition"

      # Navigate to analytics
      html = view |> element("a", "Analytics") |> render_click()
      assert html =~ "Pipeline Analytics"

      # Navigate back to dashboard
      html = view |> element("a", "Dashboard") |> render_click()
      assert html =~ "Customer Acquisition Singularity Command Center"
    end

    test "handles direct navigation to specific tabs", %{conn: conn} do
      # Test direct navigation to each tab
      tabs = [
        {"/ai-sales-acceleration/lead-generation", "Autonomous Lead Generation"},
        {"/ai-sales-acceleration/deal-acceleration", "Breakthrough Deal Acceleration"},
        {"/ai-sales-acceleration/fortune-500", "Fortune 500 Customer Acquisition"},
        {"/ai-sales-acceleration/analytics", "Pipeline Analytics"}
      ]

      Enum.each(tabs, fn {path, expected_content} ->
        {:ok, _view, html} = live(conn, path)
        assert html =~ expected_content
      end)
    end
  end

  describe "Accessibility and UX" do
    test "includes proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify semantic HTML structure
      assert html =~ ~r/<main|<section|<header/
      assert html =~ ~r/role=|aria-label=/

      # Verify proper heading hierarchy
      assert html =~ ~r/<h1[^>]*>AI Sales Acceleration Engine<\/h1>/
      assert html =~ ~r/<h2[^>]*>/
    end

    test "includes loading states and visual feedback", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Verify loading states
      assert html =~ "Ready to generate leads"
      assert html =~ "Singularity Active"
      assert html =~ "animate-pulse"

      # Verify status indicators
      # success indicators
      assert html =~ "bg-green-400"
      # info indicators
      assert html =~ "bg-blue-400"
    end

    test "handles mobile responsiveness classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-sales-acceleration")

      # Verify responsive grid classes
      assert html =~ "grid-cols-1 md:grid-cols-2 lg:grid-cols-5"
      assert html =~ "sm:px-6 lg:px-8"
      assert html =~ "lg:col-span-3"

      # Verify mobile-friendly navigation
      # desktop spacing
      assert html =~ "space-x-8"
    end
  end

  describe "Performance and Error Handling" do
    test "renders within acceptable time limits" do
      start_time = System.monotonic_time()

      {:ok, conn: _conn} = Plug.Test.init_test_session(build_conn(), %{})
      {:ok, _view, _html} = live(build_conn(), "/ai-sales-acceleration")

      end_time = System.monotonic_time()
      duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Dashboard should render within 500ms
      assert duration_ms < 500, "Dashboard took #{duration_ms}ms to render, expected < 500ms"
    end

    test "handles invalid form submissions gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration/lead-generation")

      # Submit form with invalid data
      html =
        view
        |> form("form", %{"target_quantity" => "invalid"})
        |> render_submit()

      # Should handle gracefully without crashing
      refute html =~ "error"
      assert Process.alive?(view.pid)
    end

    test "maintains state consistency during updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-sales-acceleration")

      # Perform multiple state updates
      view |> element("button", "Refresh Analytics") |> render_click()

      send(
        view.pid,
        {:lead_generation_complete,
         %{
           prospects: [],
           confidence_score: 0.8,
           projected_pipeline: %{total_value: 0}
         }}
      )

      html = render(view)

      # View should remain responsive and consistent
      assert html =~ "AI Sales Acceleration Engine"
      assert Process.alive?(view.pid)
    end
  end
end
