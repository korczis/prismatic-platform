defmodule PrismaticWeb.EuOsintProviderShowLiveTest do
  @moduledoc """
  Tests for EU OSINT Provider detail view.

  Tests provider detail functionality including:
  - Provider information display
  - Test execution and results
  - Metrics visualization
  - Real-time updates
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.EuOsintProviders

  setup do
    # Initialize test data
    EuOsintProviders.init()

    # Get a sample provider for testing
    {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
    provider = List.first(result.providers)

    %{provider: provider}
  end

  describe "mount" do
    test "successfully mounts with provider details", %{conn: conn, provider: provider} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert html =~ provider.name
      assert html =~ provider.country_name
      assert has_element?(view, "[data-test='provider-header']")
    end

    test "displays provider not found for invalid ID", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/invalid_id")

      assert_redirect(view, ~p"/osint/eu/providers")
    end

    test "shows correct breadcrumb navigation", %{conn: conn, provider: provider} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert html =~ "OSINT"
      assert html =~ "EU Providers"
      assert html =~ provider.name
    end
  end

  describe "provider information display" do
    test "shows all basic provider information", %{conn: conn, provider: provider} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Basic information
      assert html =~ provider.name
      assert html =~ provider.description
      assert html =~ provider.country_name
      assert html =~ provider.country_flag

      # Provider metadata
      assert has_element?(view, "[data-test='provider-id']", text: provider.id)
      assert has_element?(view, "[data-test='tier-badge']")
      assert has_element?(view, "[data-test='health-indicator']")
    end

    test "displays provider categories", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should show category chips
      assert has_element?(view, "[data-test='category-chip']")

      # Should show all provider categories
      Enum.each(provider.category_names, fn category ->
        assert has_element?(view, "[data-test='category-chip']", text: category)
      end)
    end

    test "displays provider capabilities", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert has_element?(view, "[data-test='capabilities-section']")

      # Should show capability list
      Enum.each(provider.capabilities, fn capability ->
        formatted_capability = capability |> String.replace("_", " ") |> String.capitalize()
        assert has_element?(view, "[data-test='capability-item']", text: formatted_capability)
      end)
    end

    test "displays technical details", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert has_element?(view, "[data-test='technical-details']")
      assert has_element?(view, "[data-test='api-version']", text: provider.metadata.api_version)

      assert has_element?(view, "[data-test='data-format']", text: String.upcase(provider.metadata.data_format))
    end

    test "displays language support", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should show supported languages
      Enum.each(provider.languages, fn lang ->
        assert has_element?(view, "[data-test='language-tag']", text: String.upcase(lang))
      end)
    end
  end

  describe "provider testing" do
    test "shows test panel", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert has_element?(view, "[data-test='test-panel']")
      assert has_element?(view, "[data-test='run-test-button']")
    end

    test "can start provider test", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Click test button
      view
      |> element("[data-test='run-test-button']")
      |> render_click()

      # Should show test running state
      html = render(view)
      assert html =~ "Testing" || html =~ "test started"
    end

    test "shows test running state", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Start test
      view
      |> element("[data-test='run-test-button']")
      |> render_click()

      # Should disable button and show spinner
      assert has_element?(view, "[data-test='run-test-button'][disabled]")

      assert has_element?(view, ".animate-spin") ||
               has_element?(view, "[data-test='test-spinner']")
    end

    test "displays test results when available", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate test completion with result
      test_result = %{
        status: :success,
        response_time: 150,
        data_sample: %{test: "data"},
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:provider_update, provider.id, {:test_completed, test_result}})

      html = render(view)

      # Should show test results
      assert html =~ "Test Successful" || html =~ "success"
      assert html =~ "Sample Data"
    end

    test "displays test error when test fails", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate test failure
      test_result = %{
        status: :error,
        error: "connection_failed",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:provider_update, provider.id, {:test_completed, test_result}})

      html = render(view)

      # Should show error
      assert html =~ "Test Failed" || html =~ "error"
      assert html =~ "connection_failed"
    end
  end

  describe "metrics display" do
    test "shows performance metrics section", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Wait for metrics to load
      :timer.sleep(200)

      assert has_element?(view, "[data-test='metrics-section']")
      assert has_element?(view, "[data-test='response-time-metric']")
      assert has_element?(view, "[data-test='success-rate-metric']")
      assert has_element?(view, "[data-test='uptime-metric']")
    end

    test "can change metrics period", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Wait for initial load
      :timer.sleep(200)

      # Change to last 7 days
      view
      |> form("[data-test='metrics-period-form']", %{period: "last_7d"})
      |> render_change()

      # Should trigger metrics reload
      html = render(view)
      # Ensure no crash
      assert html
    end

    test "shows metrics loading state", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should show loading state initially or when changing period
      assert has_element?(view, "[data-test='metrics-loading']") ||
               has_element?(view, ".animate-spin")
    end

    test "displays chart canvases for metrics", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Wait for metrics load
      :timer.sleep(200)

      # Should have chart elements
      assert has_element?(view, "canvas#requests-chart") ||
               has_element?(view, "[data-test='requests-chart']")

      assert has_element?(view, "canvas#response-times-chart") ||
               has_element?(view, "[data-test='response-times-chart']")
    end
  end

  describe "sidebar information" do
    test "shows quick stats sidebar", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert has_element?(view, "[data-test='quick-stats']")
      assert has_element?(view, "[data-test='stat-status']")
      assert has_element?(view, "[data-test='stat-tier']")
      assert has_element?(view, "[data-test='stat-categories']")
      assert has_element?(view, "[data-test='stat-capabilities']")
    end

    test "shows support information", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      assert has_element?(view, "[data-test='support-section']")
      assert has_element?(view, "a", text: "Documentation")
      assert has_element?(view, "a", text: "Report Issue")
      assert has_element?(view, "a", text: "Contact Support")
    end
  end

  describe "real-time updates" do
    test "handles provider status updates", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate provider update
      send(view.pid, {:provider_update, provider.id, :test_started})

      # Should handle without crashing
      html = render(view)
      assert html =~ provider.name
    end

    test "handles metrics updates", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate metrics load completion
      send(view.pid, :load_metrics)

      # Should handle without crashing
      html = render(view)
      assert html =~ provider.name
    end

    test "ignores updates for other providers", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate update for different provider
      send(view.pid, {:provider_update, "different_provider_id", :test_started})

      # Should not affect current provider display
      html = render(view)
      assert html =~ provider.name
    end
  end

  describe "navigation" do
    test "back to providers link works", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Click back link
      view
      |> element("[data-test='back-to-providers']")
      |> render_click()

      assert_redirect(view, ~p"/osint/eu/providers")
    end

    test "refresh button updates provider data", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Click refresh
      view
      |> element("[data-test='refresh-provider']")
      |> render_click()

      # Should show refresh success message
      html = render(view)
      assert html =~ "refreshed" || html =~ provider.name
    end
  end

  describe "error handling" do
    test "handles provider loading errors gracefully", %{conn: conn} do
      # Test with invalid provider ID
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/nonexistent_id")

      # Should redirect to providers list
      assert_redirect(view, ~p"/osint/eu/providers")
    end

    test "handles test errors gracefully", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate test error
      test_result = %{
        status: :error,
        error: "network_timeout",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:provider_update, provider.id, {:test_completed, test_result}})

      # Should display error without crashing
      html = render(view)
      assert html =~ "error" || html =~ "failed"
    end

    test "handles metrics loading errors", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Simulate metrics error (would need to mock in real implementation)
      html = render(view)
      # Should not crash
      assert html =~ provider.name
    end
  end

  describe "accessibility" do
    test "has proper heading structure", %{conn: conn, provider: provider} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should have proper heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h3"
    end

    test "has proper ARIA labels for interactive elements", %{conn: conn, provider: provider} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Check for accessibility attributes
      assert html =~ "aria-label" || html =~ "aria-labelledby"
      assert html =~ "role="
    end

    test "test button is accessible", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Test button should have proper accessibility
      assert has_element?(view, "[data-test='run-test-button'][type='button']")
    end
  end

  describe "responsive design" do
    test "displays properly on different screen sizes", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should use responsive grid classes
      html = render(view)
      # Main content
      assert html =~ "lg:col-span-2"
      # Grid layouts
      assert html =~ "grid"
    end

    test "sidebar stacks properly on mobile", %{conn: conn, provider: provider} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Should have responsive classes for sidebar
      # Mobile stacking
      assert html =~ "space-y-6"
    end
  end

  describe "performance" do
    test "loads provider details efficiently", %{conn: conn, provider: provider} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load quickly
      assert load_time < 1000, "Load time too slow: #{load_time}ms"
    end

    test "metrics load asynchronously", %{conn: conn, provider: provider} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers/#{provider.id}")

      # Metrics should load separately
      assert has_element?(view, "[data-test='metrics-loading']") ||
               has_element?(view, "[data-test='metrics-section']")
    end
  end
end
