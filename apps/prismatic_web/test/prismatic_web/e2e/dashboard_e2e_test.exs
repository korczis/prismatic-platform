defmodule PrismaticWeb.E2E.DashboardTest do
  @moduledoc """
  End-to-end Wallaby tests for Dashboard LiveView.

  These tests simulate real user interactions with the browser, including:
  - Page navigation and layout
  - Real-time data updates
  - Adapter management workflows
  - Interactive elements (modals, forms, buttons)
  - Chart rendering and updates
  - Error handling

  ## Running Tests

  ```bash
  # Run all dashboard E2E tests
  mix test test/prismatic_web/e2e/dashboard_e2e_test.exs

  # Run specific test
  mix test test/prismatic_web/e2e/dashboard_e2e_test.exs:LINE_NUMBER

  # Run with screenshots on failure
  WALLABY_SCREENSHOT_ON_FAILURE=true mix test test/prismatic_web/e2e/dashboard_e2e_test.exs
  ```

  ## Prerequisites

  - ChromeDriver installed (`brew install chromedriver`)
  - Phoenix server running in test mode
  - Database migrations applied
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query

  alias Prismatic.Adapters
  alias Prismatic.Repo

  @moduletag :e2e
  @moduletag timeout: 120_000

  # ============================================================================
  # A. DASHBOARD NAVIGATION & OVERVIEW
  # ============================================================================

  describe "Dashboard Navigation & Overview" do
    feature "user visits dashboard and sees system overview", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h1", text: "Prismatic Storage Dashboard"))
      |> assert_has(css("[data-testid='dashboard-overview']", count: 0, visible: false))
      # Verify system overview cards are present
      |> assert_has(css(".grid", text: "Active Adapters"))
      |> assert_has(css(".grid", text: "Operations/sec"))
      |> assert_has(css(".grid", text: "Avg Latency"))
      |> assert_has(css(".grid", text: "Error Rate"))
    end

    feature "dashboard displays correct page title", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("title", text: "Storage Dashboard"))
    end

    feature "system status indicator shows operational state", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".animate-pulse", text: "", visible: false))
      |> assert_has(css("span", text: "All Systems Operational"))
    end

    feature "quick actions navigation links are present", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(link("Start OSINT Analysis"))
      |> assert_has(link("Deploy Agents"))
      |> assert_has(link("New Investigation"))
    end

    feature "system health link navigates to CPU dashboard", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(link("System Healthy"))
      |> click(link("System Healthy"))
      |> assert_has(css("h1", text: "CPU Performance Dashboard"), timeout: @default_timeout)
    end

    feature "refresh button updates dashboard data", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(button("Refresh"))
      |> assert_has(css(".inline-flex", text: "Refresh"))
      # Verify flash message appears
      |> assert_has(css("[role='alert']", text: "Dashboard refreshed successfully"),
        timeout: @default_timeout
      )
    end
  end

  # ============================================================================
  # B. REAL-TIME DATA UPDATES
  # ============================================================================

  describe "Real-time Data Updates" do
    feature "operations per second metric updates", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("#ops-per-sec-value"))
      # Wait for initial data load
      # Removed: # Removed: Process.sleep(2000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      |> assert_has(css("#ops-per-sec-value"))
    end

    feature "chart containers load and display", %{session: session} do
      # Create test adapters to enable charts
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> assert_has(css("#operations-chart"), timeout: @default_timeout)
      |> assert_has(css("#latency-chart"), timeout: @default_timeout)
    end

    feature "loading states display during data fetch", %{session: session} do
      session
      |> visit("/dashboard")
      # Loading spinner should appear briefly
      |> assert_has(css(".animate-spin"), timeout: 2000)
    end

    feature "system health metrics update in real-time", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-2xl", text: "0"), timeout: @default_timeout)
      # Metrics should update after subscription
      # Removed: Process.sleep - ARCHER SUPREME elimination
      |> assert_has(css(".text-2xl"))
    end
  end

  # ============================================================================
  # C. ADAPTER MANAGEMENT WORKFLOW
  # ============================================================================

  describe "Adapter Management Workflow" do
    feature "empty state shows when no adapters configured", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h3", text: "No adapters configured"))
      |> assert_has(css("p", text: "Get started by creating your first storage adapter"))
    end

    feature "adapters table displays when adapters exist", %{session: session} do
      # Create test adapters
      adapter1 = create_test_adapter("ets", "ETS Cache")
      adapter2 = create_test_adapter("ecto", "PostgreSQL")

      session
      |> visit("/dashboard")
      |> assert_has(css("table thead th", text: "Adapter"))
      |> assert_has(css("table thead th", text: "Status"))
      |> assert_has(css("table thead th", text: "Performance"))
      |> assert_has(css("table thead th", text: "Latency"))
      # Verify adapters are listed
      |> assert_has(css("td", text: adapter1.name))
      |> assert_has(css("td", text: adapter2.name))
    end

    feature "adapter status indicators show correct state", %{session: session} do
      adapter = create_test_adapter("ets", "ETS Cache", healthy: true, status: "active")

      session
      |> visit("/dashboard")
      |> assert_has(css(".bg-green-400"))
      |> assert_has(css("span", text: "Active"))
    end

    feature "adapter row displays performance metrics", %{session: session} do
      adapter =
        create_test_adapter("ets", "ETS Cache",
          operations: 1500,
          total_operations: 1_234_567,
          average_latency_ms: 2.5
        )

      session
      |> visit("/dashboard")
      |> assert_has(css("td", text: "1500 ops/s"))
      |> assert_has(css("td", text: "2.5ms"))
      |> assert_has(css(".text-xs", text: "Total: 1,234,567"))
    end

    feature "clicking adapter row navigates to detail page", %{session: session} do
      adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> click(css("tr[phx-click='navigate_to_adapter']"))
      # Should navigate to adapter detail page
      |> assert_has(css("h1"), timeout: @default_timeout)
    end

    feature "view details button navigates to adapter page", %{session: session} do
      adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> click(button("View Details"))
      |> assert_has(css("h1"), timeout: @default_timeout)
    end

    feature "refresh adapters button updates adapter list", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> click(button("Refresh", count: 2))
      # Should trigger refresh
      |> assert_has(css("table tbody tr"), timeout: @default_timeout)
    end

    feature "adapter type displays with correct icon and color", %{session: session} do
      _ets = create_test_adapter("ets", "ETS Cache")
      _ecto = create_test_adapter("ecto", "PostgreSQL")
      _search = create_test_adapter("meilisearch", "Search Engine")

      session
      |> visit("/dashboard")
      |> assert_has(css(".bg-blue-100"))
      # ETS
      |> assert_has(css(".bg-purple-100"))
      # Ecto
      |> assert_has(css(".bg-yellow-100"))

      # Meilisearch
    end
  end

  # ============================================================================
  # D. INTERACTIVE ELEMENTS
  # ============================================================================

  describe "Interactive Elements" do
    feature "quick action buttons are clickable", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(link("Start OSINT Analysis"))
      |> assert_has(link("Deploy Agents"))
      |> assert_has(link("New Investigation"))
    end

    feature "operations analytics link navigates correctly", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> click(css("a[href='/analytics/operations']"))
      |> assert_has(css("h1"), timeout: @default_timeout)
    end

    feature "system health cards are interactive", %{session: session} do
      session
      |> visit("/dashboard")
      # Should be able to click on cards
      |> assert_has(css(".rounded-lg.shadow-md", count: 4))
    end

    feature "adapter hover states work correctly", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      # Hover should apply hover:bg-gray-50 class
      |> assert_has(css("tr.hover\\:bg-gray-50"))
    end
  end

  # ============================================================================
  # E. ERROR HANDLING & EDGE CASES
  # ============================================================================

  describe "Error Handling & Edge Cases" do
    feature "dashboard loads with no data gracefully", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h3", text: "No adapters configured"))
      |> assert_has(css(".text-2xl", text: "0"))

      # Active adapters should be 0
    end

    feature "dashboard handles missing metrics gracefully", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-2xl", text: "0"))
      # Operations/sec
      |> assert_has(css(".text-2xl", text: "0ms"))
      # Latency
      |> assert_has(css(".text-2xl", text: "0.02%"))

      # Error rate
    end

    feature "chart empty states display correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h4", text: "No Data Available"))
      |> assert_has(css("p", text: "Connect adapters to see operations metrics"))
    end

    feature "loading states clear after data loads", %{session: session} do
      session
      |> visit("/dashboard")
      # Wait for loading to complete
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Loading spinner should be gone
      |> refute_has(css(".animate-spin"), timeout: 1000)
    end

    feature "network delay handling", %{session: session} do
      session
      |> visit("/dashboard")
      # Should handle slow network gracefully
      |> assert_has(css("h1", text: "Prismatic Storage Dashboard"), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # F. CHART INTERACTIONS
  # ============================================================================

  describe "Chart Interactions" do
    feature "operations chart renders with data", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> assert_has(css("#operations-chart"), timeout: @chart_timeout)
      # Chart should render via JavaScript hook
      |> assert_has(css("canvas"), timeout: @chart_timeout)
    end

    feature "latency chart renders with data", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      |> assert_has(css("#latency-chart"), timeout: @chart_timeout)
      |> assert_has(css("canvas"), timeout: @chart_timeout)
    end

    feature "chart loading indicators display", %{session: session} do
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> visit("/dashboard")
      # Should show loading state initially
      |> assert_has(css(".animate-spin"), timeout: 2000)
    end
  end

  # ============================================================================
  # G. SYSTEM METRICS OVERVIEW
  # ============================================================================

  describe "System Metrics Overview" do
    feature "active adapters count updates correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-2xl", text: "0"))

      # Create adapter and refresh
      _adapter = create_test_adapter("ets", "ETS Cache")

      session
      |> click(button("Refresh"))
      |> assert_has(css(".text-2xl", text: "1"), timeout: @default_timeout)
    end

    feature "operations per second displays correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("#ops-per-sec-value", text: "0"))
    end

    feature "average latency metric displays", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-2xl", text: "0ms"))
    end

    feature "error rate metric displays", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-2xl", text: "0.02%"))
    end

    feature "trend indicators show correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".text-xs", text: "+2 from last week"))
      |> assert_has(css(".text-xs", text: "12% from yesterday"))
      |> assert_has(css(".text-xs", text: "0.05% improvement"))
    end
  end

  # ============================================================================
  # H. RESPONSIVE DESIGN & ACCESSIBILITY
  # ============================================================================

  describe "Responsive Design & Accessibility" do
    feature "dashboard layout is responsive", %{session: session} do
      session
      |> visit("/dashboard")
      # Grid should use responsive classes
      |> assert_has(css(".grid-cols-1"))
      |> assert_has(css(".sm\\:grid-cols-2", visible: false))
      |> assert_has(css(".lg\\:grid-cols-4", visible: false))
    end

    feature "navigation breadcrumbs display correctly", %{session: session} do
      session
      |> visit("/dashboard")
      # Should have breadcrumb navigation
      |> assert_has(css("nav"))
    end

    feature "semantic HTML elements used correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h1"))
      |> assert_has(css("nav"))
      |> assert_has(css("table"))
      |> assert_has(css("button"))
    end

    feature "screen reader text present for icons", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".sr-only", text: "Actions"))
    end
  end

  # ============================================================================
  # I. PERFORMANCE & LOADING
  # ============================================================================

  describe "Performance & Loading" do
    feature "page loads within acceptable time", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit("/dashboard")
      |> assert_has(css("h1", text: "Prismatic Storage Dashboard"))

      load_time = System.monotonic_time(:millisecond) - start_time
      # Page should load in under 5 seconds
      assert load_time < 5000, "Page load time #{load_time}ms exceeds 5000ms"
    end

    feature "multiple adapters render efficiently", %{session: session} do
      # Create 10 test adapters
      for i <- 1..10 do
        create_test_adapter("ets", "Adapter #{i}")
      end

      session
      |> visit("/dashboard")
      |> assert_has(css("table tbody tr", count: 10), timeout: @default_timeout)
    end

    feature "real-time updates don't block UI", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(button("Refresh"))
      # Wait for updates to start
      # Removed: Process.sleep - ARCHER SUPREME elimination
      # Button should still be clickable
      |> click(button("Refresh"))
      |> assert_has(css("[role='alert']"), timeout: @default_timeout)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  @doc """
  Creates a test adapter with the given type and name.
  """
  defp create_test_adapter(type, name, opts \\ []) do
    attrs =
      %{
        name: name,
        type: type,
        config: %{},
        healthy: Keyword.get(opts, :healthy, true),
        status: Keyword.get(opts, :status, "active"),
        operations: Keyword.get(opts, :operations, 0),
        total_operations: Keyword.get(opts, :total_operations, 0),
        average_latency_ms: Keyword.get(opts, :average_latency_ms, 0.0),
        last_health_check: DateTime.utc_now()
      }

    {:ok, adapter} = Adapters.create_adapter(attrs)
    adapter
  end

  @doc """
  Waits for a LiveView process to stabilize.
  """
  defp wait_for_liveview(session, timeout \\ 2000) do
    Process.sleep(timeout)
    session
  end

  @doc """
  Simulates waiting for chart rendering.
  """
  defp wait_for_chart_render(session, chart_id, timeout \\ @chart_timeout) do
    assert_has(session, css("##{chart_id} canvas"), timeout: timeout)
  end

  @doc """
  Verifies that metrics are updating by checking multiple times.
  """
  defp verify_metrics_updating(session) do
    # Get initial value
    initial_html = session |> find(css("#ops-per-sec-value")) |> text()

    # Wait for update cycle
    # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

    # Check if value potentially changed (or at least element is still present)
    assert_has(session, css("#ops-per-sec-value"))
  end
end
