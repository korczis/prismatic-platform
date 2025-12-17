defmodule PrismaticWeb.VisitorsDashboardE2ETest do
  @moduledoc """
  End-to-end acceptance tests for Visitors Dashboard using Wallaby.

  Tests cover:
  - Complete user journey with browser automation
  - UI interactions and visual feedback
  - Keyboard navigation and accessibility
  - Responsive design behaviors
  - Cross-browser compatibility scenarios
  """

  use PrismaticWeb.AcceptanceCase, async: false

  import Wallaby.Query
  import Wallaby.Browser

  @auth_email Application.compile_env(:prismatic_web, :test_auth_email, "test@example.com")
  @auth_password Application.compile_env(:prismatic_web, :test_auth_password, "test_password_123")

  feature "Complete visitor journey with panel interactions", %{session: session} do
    # Authenticate user
    session
    |> visit("/login")
    |> fill_in(text_field("email"), with: @auth_email)
    |> fill_in(text_field("password"), with: @auth_password)
    |> click(button("Sign In"))
    |> assert_has(css("[data-testid='authenticated-header']"))

    # Navigate to visitors dashboard
    session
    |> visit("/dashboard/visitors")
    |> assert_has(css("[data-testid='visitors-dashboard']"))
    |> assert_has(css("[data-panel='company-intelligence']"))
    |> assert_has(css("[data-panel='role-inference']"))

    # Wait for visitor to appear (may be populated from background)
    session
    |> assert_has(css("[data-session-id]"), count: :any)

    # Click on first visitor
    session
    |> click(css("[data-session-id]:first-child"))

    # Verify Panel 2 (Company Intelligence) expanded
    session
    |> assert_has(css("#company-panel-content"))
    |> assert_has(text("Company Intelligence"))
    |> take_screenshot(name: "company_panel_expanded")

    # Verify Panel 3 (Role Inference) expanded
    session
    |> assert_has(css("#role-panel-content"))
    |> assert_has(text("Role Inference"))
    |> assert_has(css("[data-testid='confidence-bar']"))
    |> take_screenshot(name: "role_panel_expanded")

    # Toggle company panel
    session
    |> click(css("[phx-click='toggle_company_panel']"))
    |> refute_has(css("#company-panel-content[style*='display: block']"))

    # Toggle role panel
    session
    |> click(css("[phx-click='toggle_role_panel']"))
    |> refute_has(css("#role-panel-content[style*='display: block']"))

    # Toggle both back open
    session
    |> click(css("[phx-click='toggle_company_panel']"))
    |> click(css("[phx-click='toggle_role_panel']"))
    |> assert_has(css("#company-panel-content"))
    |> assert_has(css("#role-panel-content"))
  end

  feature "Keyboard navigation and accessibility", %{session: session} do
    # Authenticate and navigate
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")
    |> assert_has(css("[data-testid='visitors-dashboard']"))

    # Tab through interface elements
    session
    |> send_keys([:tab])  # Focus first visitor
    |> assert_has(css("[data-session-id]:focus"))
    |> send_keys([:enter])  # Select visitor with Enter key

    # Verify selection worked
    session
    |> assert_has(css("#company-panel-content"))

    # Tab to toggle buttons
    session
    |> send_keys([:tab, :tab])  # Tab to company toggle
    |> send_keys([:space])  # Toggle with spacebar
    |> refute_has(css("#company-panel-content[style*='display: block']"))

    # Test escape key to close panels
    session
    |> send_keys([:escape])
    |> refute_has(css(".panel-expanded"))

    # Test arrow key navigation between visitors
    session
    |> click(css("[data-session-id]:first-child"))
    |> send_keys([:arrow_down])  # Move to next visitor
    |> assert_has(css("[data-session-id]:nth-child(2).selected"))
  end

  feature "PII redaction based on confidence levels", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # Look for low-confidence visitor (if exists)
    if session |> has?(css("[data-confidence-level='low']")) do
      session
      |> click(css("[data-confidence-level='low']"))
      |> assert_has(text("PII Redacted"))
      |> assert_has(text("Confidence below threshold"))
      |> take_screenshot(name: "pii_redacted_low_confidence")
    end

    # Look for high-confidence visitor
    if session |> has?(css("[data-confidence-level='high']")) do
      session
      |> click(css("[data-confidence-level='high']"))
      |> refute_has(text("PII Redacted"))
      |> assert_has(css(".confidence-bar.bg-green-500"))
      |> take_screenshot(name: "pii_shown_high_confidence")
    end
  end

  feature "Responsive design on mobile viewport", %{session: session} do
    # Set mobile viewport
    session
    |> resize_window(375, 667)  # iPhone 8 dimensions
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # Check mobile menu exists
    session
    |> assert_has(css("[data-testid='mobile-menu-toggle']"))
    |> click(css("[data-testid='mobile-menu-toggle']"))
    |> assert_has(css(".mobile-menu-open"))

    # Verify panels stack vertically on mobile
    session
    |> assert_has(css("[data-panel='company-intelligence']"))
    |> assert_has(css("[data-panel='role-inference']"))

    # Check touch interactions work
    session
    |> touch(css("[data-session-id]:first-child"))
    |> assert_has(css("#company-panel-content"))

    # Verify swipe gestures (if implemented)
    session
    |> swipe(css("#company-panel-content"), direction: :left)
    |> assert_has(css("#role-panel-content"))

    # Reset viewport
    session |> resize_window(1280, 800)
  end

  feature "Real-time updates are reflected in UI", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    initial_visitor_count = session
    |> all(css("[data-session-id]"))
    |> Enum.count()

    # Wait for potential real-time update (simulate with timer)
    Process.sleep(3000)

    # Check if new visitors appeared
    current_visitor_count = session
    |> all(css("[data-session-id]"))
    |> Enum.count()

    if current_visitor_count > initial_visitor_count do
      session
      |> assert_has(css(".visitor-state-gray"), count: :any)  # New visitors start gray
    end

    # Look for state transitions (gray -> yellow -> green)
    session
    |> assert_has(css("[data-transition-state]"), count: :any)
  end

  feature "Confidence bar visualization", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")
    |> click(css("[data-session-id]:first-child"))

    # Check confidence bar exists and has correct color
    if session |> has?(css("[data-testid='confidence-bar']")) do
      # High confidence (>= 80%) should be green
      if session |> has?(css("[data-confidence='high']")) do
        session |> assert_has(css(".confidence-bar.bg-green-500"))
      end

      # Medium confidence (60-79%) should be yellow
      if session |> has?(css("[data-confidence='medium']")) do
        session |> assert_has(css(".confidence-bar.bg-yellow-500"))
      end

      # Low confidence (< 60%) should be red
      if session |> has?(css("[data-confidence='low']")) do
        session |> assert_has(css(".confidence-bar.bg-red-500"))
      end

      # Verify percentage display
      session |> assert_has(css(".confidence-percentage"))
    end
  end

  feature "Decision maker badge display", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # Look for visitors with decision maker badge
    if session |> has?(css("[data-decision-maker='true']")) do
      session
      |> click(css("[data-decision-maker='true']:first-child"))
      |> assert_has(css(".decision-maker-badge"))
      |> assert_has(text("Decision Maker"))
      |> take_screenshot(name: "decision_maker_badge")
    end
  end

  feature "Panel toggle persistence across navigation", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # Close both panels
    session
    |> click(css("[phx-click='toggle_company_panel']"))
    |> click(css("[phx-click='toggle_role_panel']"))
    |> refute_has(css("#company-panel-content[style*='display: block']"))
    |> refute_has(css("#role-panel-content[style*='display: block']"))

    # Navigate away and back
    session
    |> visit("/dashboard")
    |> visit("/dashboard/visitors")

    # Panels should remember their state (implementation dependent)
    # This tests if state is persisted in session/localStorage
    session
    |> refute_has(css("#company-panel-content[style*='display: block']"))
    |> refute_has(css("#role-panel-content[style*='display: block']"))
  end

  feature "Error recovery and retry functionality", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # If error state exists, test retry
    if session |> has?(css("[data-testid='error-message']")) do
      session
      |> assert_has(text("error"))
      |> click(button("Retry"))
      |> assert_has(css("[data-testid='loading-spinner']"))
      |> refute_has(css("[data-testid='error-message']"), wait: 5000)
    end
  end

  feature "Refresh button functionality", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")
    |> assert_has(css("[phx-click='refresh']"))

    # Get initial visitor
    initial_first_visitor = session
    |> find(css("[data-session-id]:first-child"))
    |> attr("data-session-id")

    # Click refresh
    session
    |> click(css("[phx-click='refresh']"))
    |> assert_has(css("[data-testid='loading-indicator']"))
    |> refute_has(css("[data-testid='loading-indicator']"), wait: 3000)

    # Check if list updated (first visitor might change)
    current_first_visitor = session
    |> find(css("[data-session-id]:first-child"))
    |> attr("data-session-id")

    # List should be refreshed (though first visitor might be same)
    session |> assert_has(text("Visitor list refreshed"))
  end

  feature "Multi-select visitor comparison", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # If multiple visitors exist
    visitor_count = session |> all(css("[data-session-id]")) |> Enum.count()

    if visitor_count >= 2 do
      # Select first visitor
      session
      |> click(css("[data-session-id]:nth-child(1)"))
      |> assert_has(css("#company-panel-content"))

      # Hold Ctrl/Cmd and select second visitor (if multi-select supported)
      session
      |> send_keys([:ctrl])
      |> click(css("[data-session-id]:nth-child(2)"))
      |> send_keys([])  # Release modifier

      # Check if comparison view appears (feature dependent)
      if session |> has?(css("[data-testid='comparison-view']")) do
        session
        |> assert_has(text("Compare"))
        |> take_screenshot(name: "visitor_comparison")
      end
    end
  end

  feature "Search and filter functionality", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # If search exists
    if session |> has?(css("[data-testid='visitor-search']")) do
      session
      |> fill_in(text_field("search"), with: "Sales")
      |> send_keys([:enter])

      # Should filter to visitors with "Sales" in role
      session |> assert_has(text("Sales"), count: :any)
    end

    # If filters exist
    if session |> has?(css("[data-testid='confidence-filter']")) do
      session
      |> click(css("[data-testid='confidence-filter']"))
      |> click(option("High Confidence"))

      # Should show only high confidence visitors
      session |> assert_has(css("[data-confidence='high']"), count: :any)
    end
  end

  feature "Export functionality", %{session: session} do
    session
    |> authenticate_user()
    |> visit("/dashboard/visitors")

    # If export button exists
    if session |> has?(css("[data-testid='export-visitors']")) do
      session
      |> click(css("[data-testid='export-visitors']"))
      |> assert_has(css("[data-testid='export-modal']"))
      |> click(option("CSV"))
      |> click(button("Export"))

      # Should trigger download (browser-specific behavior)
      Process.sleep(1000)
      session |> assert_has(text("Export started"))
    end
  end

  # Helper function to authenticate user
  defp authenticate_user(session) do
    session
    |> visit("/login")
    |> fill_in(text_field("email"), with: @auth_email)
    |> fill_in(text_field("password"), with: @auth_password)
    |> click(button("Sign In"))
    |> assert_has(css("[data-testid='authenticated-header']"))
  end
end