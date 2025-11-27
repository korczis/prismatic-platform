defmodule PrismaticPlatform.E2E.SampleDashboardTest do
  @moduledoc """
  Sample E2E test demonstrating the unified E2E framework.

  This test serves as both:
  1. **Documentation** - Shows how to use PrismaticPlatform.E2ECase
  2. **Smoke Test** - Verifies basic dashboard functionality

  ## Test Coverage

  - Dashboard page loads successfully
  - Basic navigation works
  - Charts render
  - Authenticated user can access protected routes
  - Performance meets SLA (<3 seconds page load)
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :smoke

  describe "Dashboard - Unauthenticated" do
    @tag :public
    test "home page loads successfully", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("h1"))
      |> assert_load_time(3000)
    end

    @tag :public
    test "health check endpoint responds", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          visit(s, "/health")
        end)

      session
      |> assert_has(css("body"))

      assert duration < 1000, "Health check too slow: #{duration}ms"
    end
  end

  describe "Dashboard - Authenticated" do
    @tag :authenticated
    test "authenticated user can view dashboard", %{session: session, user: user} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h1", text: "Dashboard"))
      |> assert_has(css(".user-email", text: user.email))
      |> assert_load_time(3000)
    end

    @tag :authenticated
    @tag :slow
    test "dashboard renders real-time metrics", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css(".metrics-card"), timeout: @default_timeout)
      |> assert_has(css(".metrics-card", count: :any))
      |> take_screenshot("dashboard-metrics-loaded")
    end

    @tag :authenticated
    test "user can navigate to investigations", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(link("Investigations"))
      |> assert_path("/investigations")
      |> assert_has(css("h1", text: "Investigations"))
    end

    @tag :authenticated
    test "user can log out", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(button("Logout"))
      |> assert_path("/")
      |> assert_element_not_present(css(".user-email"))
    end
  end

  describe "Dashboard - Navigation" do
    @tag :authenticated
    test "navigation menu is present", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("nav"))
      |> assert_has(link("Dashboard"))
      |> assert_has(link("Investigations"))
      |> assert_has(link("Analytics"))
    end

    @tag :authenticated
    test "breadcrumbs work correctly", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css(".breadcrumb"))
      |> assert_has(css(".breadcrumb", text: "Investigations"))
      |> assert_has(css(".breadcrumb", text: "New"))
    end
  end

  describe "Dashboard - Performance" do
    @tag :authenticated
    @tag :perf
    test "dashboard loads within SLA", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          s
          |> visit("/dashboard")
          |> wait_for(css(".metrics-card"))
        end)

      # SLA: Dashboard must load in under 3 seconds
      assert duration < 3000,
             "Dashboard load exceeded SLA: #{duration}ms (expected < 3000ms)"

      session
    end

    @tag :authenticated
    @tag :perf
    test "charts render within acceptable time", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css(".metrics-card"))

      {duration, session} =
        measure_time(session, fn s ->
          wait_for(s, css("canvas.chart"), timeout: @chart_timeout)
        end)

      # Charts should render within 5 seconds
      assert duration < 5000,
             "Chart rendering too slow: #{duration}ms (expected < 5000ms)"

      session
    end
  end

  describe "Dashboard - Error Handling" do
    @tag :authenticated
    test "shows error message for failed API call", %{session: session} do
      # This would require mocking a failed API response
      # For now, just verify error UI exists
      session
      |> visit("/dashboard")
      |> execute_script("window.simulateAPIError && window.simulateAPIError()")
      |> wait_for(css(".alert-danger"), timeout: 2000)
      |> assert_has(css(".alert-danger", text: "Error"))
    end

    @tag :negative
    test "redirects unauthenticated user to login", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_path("/login")
      |> assert_flash(:info, "You must log in to access this page")
    end
  end

  describe "Dashboard - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "has proper heading hierarchy", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h1", count: 1))
      |> assert_has(css("h2", count: :any))
    end

    @tag :authenticated
    @tag :a11y
    test "has aria labels for interactive elements", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("button[aria-label]", count: :any))
      |> assert_has(css("a[aria-label]", count: :any))
    end

    @tag :authenticated
    @tag :a11y
    test "supports keyboard navigation", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:tab, :tab, :enter])
      # Should navigate to first focusable element
      |> assert_has(css(":focus"))
    end
  end

  describe "Dashboard - Responsive Design" do
    @tag :authenticated
    test "renders correctly on mobile viewport", %{session: session} do
      session
      |> resize_window(375, 667)  # iPhone SE
      |> visit("/dashboard")
      |> assert_has(css(".mobile-menu"))
      |> assert_element_not_present(css(".desktop-sidebar"))
    end

    @tag :authenticated
    test "renders correctly on tablet viewport", %{session: session} do
      session
      |> resize_window(768, 1024)  # iPad
      |> visit("/dashboard")
      |> assert_has(css("nav"))
      |> assert_has(css(".metrics-card"))
    end

    @tag :authenticated
    test "renders correctly on desktop viewport", %{session: session} do
      session
      |> resize_window(1920, 1080)  # Full HD
      |> visit("/dashboard")
      |> assert_has(css(".desktop-sidebar"))
      |> assert_has(css(".metrics-grid"))
    end
  end
end
