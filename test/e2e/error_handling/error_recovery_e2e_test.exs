defmodule PrismaticWeb.E2E.ErrorRecoveryTest do
  @moduledoc """
  Comprehensive E2E tests for Error Handling and Recovery.

  Tests cover:
  - 404 Not Found pages
  - 500 Server Error pages
  - Network error handling
  - Session expiry handling
  - Form submission errors
  - API error handling
  - Graceful degradation

  ## Test Categories
  - **HTTP Errors**: 404, 500, 503
  - **Network**: Timeout, offline, reconnection
  - **Session**: Expiry, concurrent login
  - **Recovery**: Retry, refresh, navigation
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :errors
  @moduletag :recovery

  describe "Error Handling - 404 Pages" do
    test "404 page for non-existent route", %{session: session} do
      session
      |> visit("/this-page-does-not-exist")
      |> assert_has(css(".error-page"))
      |> assert_has(css(".error-code", text: "404"))
      |> assert_has(css(".error-message", text: "Page not found"))
    end

    test "404 page has navigation options", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> assert_has(css(".go-home-link"))
      |> assert_has(css(".go-back-link"))
    end

    test "404 page go home link works", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> click(css(".go-home-link"))
      |> assert_path("/")
    end

    test "404 page has search option", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> assert_has(css(".search-input"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "404 for non-existent investigation", %{session: session} do
      session
      |> visit("/investigations/non-existent-id-99999")
      |> assert_has(css(".error-page"))
      |> assert_has(css(".error-code", text: "404"))
    end
  end

  describe "Error Handling - Server Errors" do
    test "500 error page displays correctly", %{session: session} do
      session
      |> visit("/trigger-500-error")
      |> assert_has(css(".error-page"))
      |> assert_has(css(".error-code", text: "500"))
      |> assert_has(css(".error-message", text: "Something went wrong"))
    end

    test "500 error page has retry option", %{session: session} do
      session
      |> visit("/trigger-500-error")
      |> assert_has(css(".retry-button"))
    end

    test "500 error page has support contact", %{session: session} do
      session
      |> visit("/trigger-500-error")
      |> assert_has(css(".support-link"))
    end

    test "503 maintenance page", %{session: session} do
      session
      |> visit("/trigger-503-error")
      |> assert_has(css(".maintenance-page"))
      |> assert_has(css(".maintenance-message"))
    end
  end

  describe "Error Handling - Network Errors" do
    @tag :authenticated
    test "offline indicator appears when disconnected", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.dispatchEvent(new Event('offline'))")
      |> assert_has(css(".offline-indicator"))
      |> assert_has(css(".offline-message", text: "You appear to be offline"))
    end

    @tag :authenticated
    test "online indicator appears when reconnected", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.dispatchEvent(new Event('offline'))")
      |> assert_has(css(".offline-indicator"))
      |> execute_script("window.dispatchEvent(new Event('online'))")
      |> wait_for_disappear(css(".offline-indicator"))
    end

    @tag :authenticated
    test "pending actions shown when offline", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.dispatchEvent(new Event('offline'))")
      |> click(css(".refresh-button"))
      |> assert_has(css(".pending-action-indicator"))
    end

    @tag :authenticated
    test "pending actions executed when online", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.dispatchEvent(new Event('offline'))")
      |> click(css(".refresh-button"))
      |> assert_has(css(".pending-action-indicator"))
      |> execute_script("window.dispatchEvent(new Event('online'))")
      |> wait_for_disappear(css(".pending-action-indicator"))
    end
  end

  describe "Error Handling - LiveView Connection" do
    @tag :authenticated
    test "connection lost indicator appears", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".phx-disconnected"))
      |> assert_has(css(".connection-lost-banner"))
    end

    @tag :authenticated
    test "auto-reconnection attempt shown", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".reconnecting-indicator"))
    end

    @tag :authenticated
    test "reconnection success clears indicator", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".connection-lost-banner"))
      |> execute_script("window.liveSocket.connect()")
      |> wait_for_disappear(css(".connection-lost-banner"))
    end

    @tag :authenticated
    test "refresh page option available after timeout", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> wait_for(css(".refresh-page-button"), timeout: 15_000)
    end
  end

  describe "Error Handling - Session Errors" do
    @tag :authenticated
    test "session expiry redirects to login", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("document.cookie = 'user_token=; expires=Thu, 01 Jan 1970 00:00:00 UTC; path=/;'")
      |> click(css(".refresh-button"))
      |> assert_path("/login")
      |> assert_has(css(".alert-info", text: "session expired"))
    end

    @tag :authenticated
    test "session expiry preserves return URL", %{session: session} do
      session
      |> visit("/investigations/123")
      |> execute_script("document.cookie = 'user_token=; expires=Thu, 01 Jan 1970 00:00:00 UTC; path=/;'")
      |> click(css(".save-button"))
      |> assert_path("/login")
      |> assert_has(css("input[name='return_to'][value='/investigations/123']", visible: false))
    end

    test "concurrent login notification", %{session: session} do
      user = create_test_user()

      session
      |> authenticate_session(user)
      |> visit("/dashboard")
      # Simulate another login invalidating this session
      |> execute_script("window.sessionInvalidated = true")
      |> click(css(".refresh-button"))
      |> assert_has(css(".alert-warning", text: "logged in from another device"))
    end
  end

  describe "Error Handling - Form Errors" do
    @tag :authenticated
    test "validation errors displayed inline", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error"))
    end

    @tag :authenticated
    test "server validation errors displayed", %{session: session} do
      session
      |> visit("/investigations/new?simulate_validation_error=true")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css(".alert-danger"))
    end

    @tag :authenticated
    test "form preserved after error", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "preserved@example.com")
      |> click(css(".submit-button"))
      |> assert_has(css("#identifier-input[value='preserved@example.com']"))
    end

    @tag :authenticated
    test "can correct errors and resubmit", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error"))
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "corrected@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_path("/investigations/:id")
    end
  end

  describe "Error Handling - API Errors" do
    @tag :authenticated
    test "API timeout shows retry option", %{session: session} do
      session
      |> visit("/dashboard?simulate_api_timeout=true")
      |> wait_for(css(".api-error"), timeout: 15_000)
      |> assert_has(css(".retry-button"))
    end

    @tag :authenticated
    test "API rate limit shows wait message", %{session: session} do
      session
      |> visit("/dashboard?simulate_rate_limit=true")
      |> assert_has(css(".rate-limit-message"))
      |> assert_has(css(".retry-countdown"))
    end

    @tag :authenticated
    test "API error with retry countdown", %{session: session} do
      session
      |> visit("/investigations?simulate_api_error=true")
      |> assert_has(css(".api-error"))
      |> assert_has(css(".auto-retry-countdown"))
    end

    @tag :authenticated
    test "successful retry clears error", %{session: session} do
      session
      |> visit("/dashboard?simulate_transient_error=true")
      |> wait_for(css(".api-error"), timeout: 5_000)
      |> click(css(".retry-button"))
      |> wait_for_disappear(css(".api-error"))
    end
  end

  describe "Error Handling - Graceful Degradation" do
    @tag :authenticated
    test "dashboard shows cached data on error", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".metrics-card"))
      # Simulate API failure
      |> execute_script("window.fetch = () => Promise.reject(new Error('API error'))")
      |> click(css(".refresh-button"))
      |> assert_has(css(".cached-data-indicator"))
      |> assert_has(css(".metrics-card"))
    end

    @tag :authenticated
    test "partial failure shows available data", %{session: session} do
      session
      |> visit("/dashboard?partial_failure=true")
      |> assert_has(css(".partial-data-warning"))
      |> assert_has(css(".available-section"))
      |> assert_has(css(".unavailable-section"))
    end

    @tag :authenticated
    test "unavailable features are disabled", %{session: session} do
      session
      |> visit("/investigations?feature_unavailable=true")
      |> assert_has(css(".export-button[disabled]"))
      |> assert_has(css(".unavailable-tooltip"))
    end
  end

  describe "Error Handling - User Feedback" do
    @tag :authenticated
    test "error includes reference ID", %{session: session} do
      session
      |> visit("/trigger-tracked-error")
      |> assert_has(css(".error-reference"))
      |> assert_has(css(".reference-id"))
    end

    @tag :authenticated
    test "error can be reported", %{session: session} do
      session
      |> visit("/trigger-500-error")
      |> click(css(".report-error-button"))
      |> assert_has(css(".error-report-modal"))
      |> fill_in(css("#error-description"), with: "This happened when I clicked...")
      |> click(css(".submit-report-button"))
      |> assert_has(css(".alert-success", text: "Report submitted"))
    end

    @tag :authenticated
    test "error includes troubleshooting tips", %{session: session} do
      session
      |> visit("/trigger-500-error")
      |> assert_has(css(".troubleshooting-tips"))
    end
  end

  describe "Error Handling - Navigation Errors" do
    @tag :authenticated
    test "broken link detection", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css("a[href='/broken-link']"))
      |> assert_has(css(".error-page"))
    end

    @tag :authenticated
    test "can go back after navigation error", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css("a[href='/broken-link']"))
      |> assert_has(css(".error-page"))
      |> click(css(".go-back-link"))
      |> assert_path("/dashboard")
    end

    @tag :authenticated
    test "breadcrumb navigation works from error page", %{session: session} do
      session
      |> visit("/investigations/broken-link")
      |> assert_has(css(".error-page"))
      |> click(css(".breadcrumb a[href='/investigations']"))
      |> assert_path("/investigations")
    end
  end

  describe "Error Handling - Accessibility" do
    @tag :a11y
    test "error pages have proper heading structure", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> assert_has(css("h1.error-title"))
    end

    @tag :a11y
    test "error messages announced to screen readers", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> assert_has(css(".error-message[role='alert']"))
    end

    @tag :authenticated
    @tag :a11y
    test "focus moves to error on appearance", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error:focus-within"))
    end

    @tag :a11y
    test "error page has skip links", %{session: session} do
      session
      |> visit("/non-existent-page")
      |> assert_has(css(".skip-link"))
    end
  end
end
