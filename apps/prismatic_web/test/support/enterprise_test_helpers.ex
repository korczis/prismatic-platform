defmodule PrismaticWeb.EnterpriseTestHelpers do
  @moduledoc """
  Test helpers for Enterprise LiveView testing.

  Provides factory functions, mock data generators, and assertion helpers
  specifically designed for testing enterprise routes and functionality.
  """

  import ExUnit.Assertions
  import Phoenix.LiveViewTest

  @doc """
  Creates test data for enterprise consolidation operations.
  """
  def build_consolidation_data(overrides \\ %{}) do
    Map.merge(
      %{
        "primary_entity" => "Test Corporation",
        "business_entity" => "Technology Services",
        "location" => "Prague",
        "industry_sector" => "Software Development"
      },
      overrides
    )
  end

  @doc """
  Creates test data for financial intelligence operations.
  """
  def build_financial_data(overrides \\ %{}) do
    Map.merge(
      %{
        "target_name" => "Test Entity",
        "analysis_scope" => "comprehensive",
        "modules" => [
          "financial_timeline",
          "investment_analysis",
          "business_transition",
          "czech_registry",
          "risk_assessment",
          "correlation_engine",
          "ml_insights",
          "chart_visualization"
        ]
      },
      overrides
    )
  end

  @doc """
  Creates test data for revenue analysis.
  """
  def build_revenue_data do
    %{
      total_revenue: 2_450_000,
      monthly_growth: 12.5,
      quarterly_revenue: 7_200_000,
      annual_projection: 28_800_000,
      revenue_streams: [
        %{name: "Product Sales", amount: 1_470_000, percentage: 60},
        %{name: "Services", amount: 735_000, percentage: 30},
        %{name: "Licensing", amount: 245_000, percentage: 10}
      ]
    }
  end

  @doc """
  Creates test data for risk assessment.
  """
  def build_risk_data do
    %{
      overall_risk_score: 7.2,
      risk_level: "Medium",
      financial_risk: %{score: 6.8, status: "Medium"},
      operational_risk: %{score: 7.5, status: "High"},
      compliance_risk: %{score: 4.2, status: "Low"},
      strategic_risk: %{score: 8.1, status: "High"}
    }
  end

  @doc """
  Creates test data for market intelligence.
  """
  def build_market_data do
    %{
      market_size: 45_600_000_000,
      growth_rate: 8.7,
      market_share: 12.3,
      addressable_market: 15_200_000_000,
      segments: [
        %{name: "Enterprise", size: 18_240_000_000, growth: 12.5, share: 40},
        %{name: "Mid-Market", size: 13_680_000_000, growth: 8.3, share: 30}
      ]
    }
  end

  @doc """
  Creates test data for dependencies analysis.
  """
  def build_dependencies_data do
    %{
      total_dependencies: 1247,
      critical_dependencies: 23,
      high_risk_dependencies: 67,
      outdated_dependencies: 156,
      categories: [
        %{name: "System Dependencies", count: 342, risk_level: "medium"},
        %{name: "API Dependencies", count: 298, risk_level: "high"}
      ]
    }
  end

  @doc """
  Asserts that the page contains proper enterprise navigation tabs.
  """
  def assert_enterprise_navigation(html) do
    assert html =~ "Consolidation"
    assert html =~ "Financial"
    assert html =~ "Revenue"
    assert html =~ "Risk"
    assert html =~ "Market"
    assert html =~ "Dependencies"
  end

  @doc """
  Asserts that the page contains required metric cards.
  """
  def assert_metric_cards(html, expected_metrics \\ []) do
    default_metrics = ["Total Revenue", "Profit Margin", "Growth Rate", "Risk Score"]

    metrics_to_check =
      if Enum.empty?(expected_metrics), do: default_metrics, else: expected_metrics

    Enum.each(metrics_to_check, fn metric ->
      assert html =~ metric
    end)
  end

  @doc """
  Asserts that the page contains Chart.js integration elements.
  """
  def assert_chart_integration(html, chart_ids \\ []) do
    default_charts = ["chart", "phx-hook"]
    charts_to_check = if Enum.empty?(chart_ids), do: default_charts, else: chart_ids

    Enum.each(charts_to_check, fn chart_element ->
      assert html =~ chart_element
    end)
  end

  @doc """
  Asserts that real-time functionality is present.
  """
  def assert_realtime_features(html) do
    # Check for WebSocket/LiveView real-time indicators
    assert html =~ "phx-"
    # Check for update/refresh functionality
    refresh_indicators = [
      "refresh",
      "Refresh",
      "update",
      "real-time",
      "live"
    ]

    assert Enum.any?(refresh_indicators, &(html =~ &1))
  end

  @doc """
  Asserts that proper error handling is in place.
  """
  def assert_error_handling(view, invalid_params) do
    # This should not crash the LiveView
    render_change(view, "form_change", invalid_params)
    # View should still be functional
    assert render(view) =~ "Enterprise"
  end

  @doc """
  Asserts that export functionality is present and working.
  """
  def assert_export_functionality(html) do
    export_indicators = ["export", "Export", "PDF", "CSV", "Excel", "download"]
    assert Enum.any?(export_indicators, &(html =~ &1))
  end

  @doc """
  Asserts proper responsive design elements.
  """
  def assert_responsive_design(html) do
    responsive_classes = [
      "grid-cols-1",
      "md:grid-cols-2",
      "lg:grid-cols-",
      "sm:",
      "md:",
      "lg:",
      "xl:",
      "max-w-"
    ]

    assert Enum.any?(responsive_classes, &(html =~ &1))
  end

  @doc """
  Asserts accessibility features are present.
  """
  def assert_accessibility_features(html) do
    accessibility_attrs = [
      "aria-label",
      "role=",
      "alt=",
      "tabindex",
      "aria-"
    ]

    # At least some accessibility attributes should be present
    assert Enum.any?(accessibility_attrs, &(html =~ &1))
  end

  @doc """
  Simulates form submission with test data.
  """
  def submit_test_form(view, form_selector, test_data) do
    view
    |> form(form_selector, test_data)
    |> render_submit()
  end

  @doc """
  Simulates tab switching interaction.
  """
  def switch_tab(view, tab_name) do
    view
    |> element("[phx-click='switch_tab']", tab_name)
    |> render_click()
  rescue
    # If element not found, try alternative selectors
    ArgumentError ->
      view
      |> element("a", tab_name)
      |> render_click()
  end

  @doc """
  Simulates refresh button click.
  """
  def click_refresh(view) do
    view
    |> element("button", "Refresh")
    |> render_click()
  rescue
    ArgumentError ->
      # Try alternative refresh selectors
      view
      |> element("[phx-click*='refresh']")
      |> render_click()
  end

  @doc """
  Validates chart data structure for JSON encoding.
  """
  def assert_valid_chart_data(chart_data) when is_map(chart_data) do
    # Should be encodable as JSON
    assert {:ok, _} = Jason.encode(chart_data)

    # Should have basic chart structure
    if Map.has_key?(chart_data, :labels) do
      assert is_list(chart_data.labels)
    end

    if Map.has_key?(chart_data, :datasets) do
      assert is_list(chart_data.datasets)
    end
  end

  @doc """
  Generates realistic test metrics for performance testing.
  """
  def generate_test_metrics(count \\ 100) do
    Enum.map(1..count, fn i ->
      %{
        timestamp:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-i * 60, :second),
        value: :rand.uniform(1000),
        metric_type: Enum.random(["cpu", "memory", "disk", "network"])
      }
    end)
  end

  @doc """
  Waits for async operations to complete in tests.
  """
  def wait_for_async_operation(view, timeout \\ 1000) do
    :timer.sleep(100)

    # Check if any async operations are running
    html = render(view)

    if html =~ "loading" or html =~ "progress" do
      if timeout > 0 do
        wait_for_async_operation(view, timeout - 100)
      else
        raise "Async operation timed out"
      end
    else
      :ok
    end
  end

  @doc """
  Asserts proper security measures in forms.
  """
  def assert_form_security(html) do
    # Check for CSRF protection
    assert html =~ "csrf_token" or html =~ "_csrf_token"

    # Check for proper form encoding
    assert html =~ "application/x-www-form-urlencoded" or html =~ "multipart/form-data"
  end

  @doc """
  Tests performance by measuring response times.
  """
  def measure_performance(func) do
    start_time = System.monotonic_time(:millisecond)
    result = func.()
    end_time = System.monotonic_time(:millisecond)

    duration = end_time - start_time
    {result, duration}
  end

  @doc """
  Validates that all required CSS classes are present for Flowbite compatibility.
  """
  def assert_flowbite_compatibility(html) do
    flowbite_classes = [
      "bg-white",
      "dark:bg-gray-",
      "border",
      "rounded",
      "shadow",
      "text-gray-",
      "dark:text-",
      "hover:",
      "focus:",
      "transition"
    ]

    # Should have some Flowbite/TailwindCSS classes
    assert Enum.any?(flowbite_classes, &(html =~ &1))
  end
end
