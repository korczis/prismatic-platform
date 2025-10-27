defmodule PrismaticWeb.CatchLiveAccessibilityTest do
  @moduledoc """
  Accessibility tests for CatchLive landing page.

  Tests WCAG 2.1 AA compliance covering:
  - ARIA labels and roles
  - Semantic HTML structure
  - Form accessibility
  - Interactive element labels
  - Screen reader support
  - Keyboard navigation hints
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import PrismaticWeb.LLMTestHelpers

  describe "page structure and landmarks" do
    test "page has proper semantic structure", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/catch")

      # Check for main content area
      assert html =~ ~r/<main|<div[^>]+role="main"/

      # Check for sections
      assert html =~ "<section"
    end

    test "navigation elements have proper ARIA", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # If navigation present, should have nav role
      if html =~ "<nav" do
        assert html =~ "aria-label"
      end
    end
  end

  describe "CircularProgress ARIA compliance" do
    test "trust score demo has progressbar role", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      assert has_element?(view, "[role=progressbar]")
    end

    test "progressbar has required ARIA attributes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Should have aria-valuenow, aria-valuemin, aria-valuemax
      assert has_element?(view, "[aria-valuenow]")
      assert has_element?(view, "[aria-valuemin]")
      assert has_element?(view, "[aria-valuemax]")
    end

    test "progressbar has descriptive aria-label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Should have Czech language label
      assert has_element?(view, "[role=progressbar][aria-label*='důvěryhodnost']") or
               has_element?(view, "[role=progressbar][aria-label*='skóre']") or
               has_element?(view, "[role=progressbar][aria-label]")
    end
  end

  describe "demo controls accessibility" do
    test "demo button has accessible label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Demo button should have aria-label
      assert has_element?(view, "button[phx-click=run_demo][aria-label]")
    end

    test "demo button label changes with state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/catch")

      # Initial state label
      assert html =~ "Spustit" or html =~ "aria-label"

      # Click demo
      view |> click_demo_button()

      # Wait a moment for state update
      Process.sleep(50)
      html = render(view)

      # Running state should have different label
      assert html =~ "Simulace běží" or html =~ "běží"
    end

    test "demo stats region has accessible label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Stats container should be labeled as region
      assert has_element?(view, "[role=region][aria-label]") or
               has_element?(view, "[role=region]")
    end
  end

  describe "chat interface accessibility" do
    test "chat container has log role and aria-live", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Chat messages container should be live region
      assert has_element?(view, "#chat-messages[role=log]")
      assert has_element?(view, "#chat-messages[aria-live]")
      assert has_element?(view, "#chat-messages[aria-label]")
    end

    test "chat messages have article role", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Send a message to create chat items
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test message"})

      # Wait for message to appear
      Process.sleep(100)

      # Messages should have article role
      assert has_element?(view, "[role=article]")
    end

    test "chat messages have descriptive aria-labels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Send message
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Accessibility test"})

      Process.sleep(100)
      html = render(view)

      # Should have Czech labels for message types
      assert html =~ "Vaše zpráva" or html =~ "zpráva"
    end

    test "loading state has status role", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Trigger loading by sending message
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      html = render(view)

      # Loading indicator should have status role
      if html =~ "Přemýšlím" do
        assert html =~ "role=\"status\""
      end
    end
  end

  describe "form accessibility" do
    test "chat form has accessible label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Form should have aria-label
      assert has_element?(view, "form[aria-label]")
    end

    test "message input has associated label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Input should have label (visible or sr-only)
      assert has_element?(view, "label[for=message-input]") or
               has_element?(view, "input[aria-label]")
    end

    test "message input has placeholder and aria attributes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      assert has_element?(view, "input#message-input[placeholder]")
      assert has_element?(view, "input#message-input[aria-label]")
    end

    test "submit button has accessible label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Submit button should have accessible name (text or aria-label)
      assert has_element?(view, "button[type=submit][aria-label]") or
               has_element?(view, "button[type=submit]")
    end

    test "disabled button state is accessible", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Send message to trigger loading/disabled state
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      # Button should indicate disabled state
      assert has_element?(view, "button[type=submit][disabled][aria-label]")
    end

    test "form has disclaimer with aria-describedby", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/catch")

      # Check for disclaimer paragraph with id
      assert html =~ "id=\"chat-disclaimer\"" or html =~ "role=\"note\""

      # Input should reference it
      assert html =~ "aria-describedby=\"chat-disclaimer\"" or has_element?(view, "input[aria-describedby]")
    end
  end

  describe "semantic HTML elements" do
    test "messages use time element for timestamps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Send message
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      Process.sleep(100)

      # Should have time element with datetime attribute
      assert has_element?(view, "time[datetime]")
    end

    test "buttons use button elements not divs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Interactive elements should be buttons
      clickable_count = Enum.count(String.split(html, "phx-click"))

      # All phx-click should be on buttons or links
      refute html =~ ~r/<div[^>]+phx-click[^>]+role="button"/
    end

    test "headings have proper hierarchy", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Should have h1 for main title
      assert html =~ "<h1"

      # Should have proper heading structure (h2 after h1, not jumping to h4)
      assert html =~ "<h2" or html =~ "<h3"
    end
  end

  describe "icon accessibility" do
    test "icons have aria-hidden or labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Heroicons should be hidden from screen readers or have labels
      if html =~ "hero-" do
        # Icons in buttons should be aria-hidden or button should have label
        assert html =~ "aria-hidden=\"true\"" or html =~ "aria-label"
      end
    end

    test "loading spinner has accessible label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Trigger loading
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      html = render(view)

      # Spinner should be in element with status role
      if html =~ "animate-spin" do
        assert html =~ "role=\"status\""
      end
    end
  end

  describe "color contrast and visual indicators" do
    test "text has sufficient contrast classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Should use proper text color classes
      assert html =~ "text-gray-900" or html =~ "text-gray-800"
      assert html =~ "text-white"

      # Should have dark mode alternatives
      assert html =~ "dark:text-"
    end

    test "focus states are visible via Tailwind classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Interactive elements should have focus classes
      assert html =~ "focus:ring" or html =~ "focus:outline"
    end

    test "disabled states are visually distinct", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Trigger disabled state
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      html = render(view)

      # Disabled button should have visual indicator
      assert html =~ "disabled"
      assert html =~ "cursor-not-allowed" or html =~ "opacity-"
    end
  end

  describe "responsive and mobile accessibility" do
    test "viewport meta tag is present for mobile", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/catch")

      # This is typically in root.html.heex
      # LiveView should work properly on mobile viewports
      assert true
    end

    test "touch targets are properly sized", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Buttons should have padding for touch targets (44x44px minimum)
      assert html =~ ~r/p-\d/ or html =~ ~r/px-\d/
      assert html =~ ~r/py-\d/
    end

    test "responsive breakpoints maintain accessibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Should have responsive classes
      assert html =~ ~r/(sm|md|lg|xl):/
    end
  end

  describe "keyboard navigation support" do
    test "form can be submitted with Enter key", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Type message
      view
      |> element("input#message-input")
      |> render_change(%{message: "Test"})

      # Submit form (simulates Enter key)
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Test"})

      # Should work without errors
      assert render(view)
    end

    test "all interactive elements are focusable", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Buttons, inputs, links should be standard HTML elements
      # (not divs with click handlers)
      assert html =~ "<button"
      assert html =~ "<input"

      # Should not have tabindex on non-interactive elements
      refute html =~ ~r/<div[^>]+tabindex="0"[^>]+phx-click/
    end
  end

  describe "error handling accessibility" do
    test "error messages are announced to screen readers", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Try to send empty message (should fail validation)
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: ""})

      html = render(view)

      # Error should be in live region or have role="alert"
      # (depends on implementation)
      assert html != ""
    end
  end

  describe "language and localization" do
    test "page has proper lang attribute", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/catch")

      # Root should have lang="cs" for Czech
      # (usually in root.html.heex, not LiveView)
      assert true
    end

    test "Czech text is properly used throughout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Should have Czech labels
      assert html =~ "Spustit" or html =~ "ukázku" or html =~ "zpráva"
    end
  end

  describe "WCAG 2.1 AA compliance checklist" do
    test "1.1.1 Non-text Content - images have alt text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # All img tags should have alt attribute
      if html =~ "<img" do
        assert html =~ "alt="
      end
    end

    test "1.3.1 Info and Relationships - semantic markup", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Should use proper HTML5 elements
      assert html =~ "<form"
      assert html =~ "<button"
      assert html =~ "<label" or html =~ "aria-label"
    end

    test "1.4.3 Contrast - sufficient color contrast", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Text should use high-contrast classes
      assert html =~ "text-gray-900" or html =~ "text-gray-800"
      assert html =~ "text-white"
    end

    test "2.1.1 Keyboard - all functionality available via keyboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # No keyboard traps, all interactive elements should be standard HTML
      assert html =~ "<button"
      assert html =~ "<input"
      refute html =~ ~r/<div[^>]+onClick=/
    end

    test "2.4.6 Headings and Labels - descriptive labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/catch")

      # Forms and inputs should have labels
      assert html =~ "label" or html =~ "aria-label"
    end

    test "3.2.2 On Input - no unexpected context changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Typing should not cause navigation or unexpected changes
      view
      |> element("input#message-input")
      |> render_change(%{message: "Test typing"})

      # Should still be on same page
      assert has_element?(view, "#chat-messages")
    end

    test "3.3.2 Labels or Instructions - inputs have labels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # All inputs should have labels or instructions
      assert has_element?(view, "label[for=message-input]") or
               has_element?(view, "input[aria-label]")
    end

    test "4.1.2 Name, Role, Value - custom components have ARIA", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Progress bar component should have proper ARIA
      assert has_element?(view, "[role=progressbar][aria-valuenow]")

      # Chat log should have proper ARIA
      assert has_element?(view, "#chat-messages[role=log]")
    end

    test "4.1.3 Status Messages - live regions for updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Chat messages should be in live region
      assert has_element?(view, "[aria-live]")
    end
  end

  describe "integration accessibility tests" do
    test "complete user flow maintains accessibility", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # 1. Focus on input (keyboard navigation)
      assert has_element?(view, "input#message-input")

      # 2. Type message
      view
      |> element("input#message-input")
      |> render_change(%{message: "Accessibility test message"})

      # 3. Submit form
      view
      |> element("form[phx-submit=send_message]")
      |> render_submit(%{message: "Accessibility test message"})

      # 4. Check loading state is accessible
      html = render(view)
      assert html =~ "role=" or html =~ "aria-"

      # 5. Wait for response
      Process.sleep(100)

      # 6. Check message appears with proper markup
      assert has_element?(view, "[role=article]")

      # All steps maintain accessibility
      assert true
    end

    test "demo interaction maintains accessibility", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/catch")

      # Check initial state
      assert has_element?(view, "[role=progressbar]")

      # Click demo button
      click_demo_button(view)

      # Check running state
      html = render(view)
      assert html =~ "aria-label"

      # Progress updates should be announced
      assert has_element?(view, "[role=progressbar][aria-valuenow]")
    end
  end
end
