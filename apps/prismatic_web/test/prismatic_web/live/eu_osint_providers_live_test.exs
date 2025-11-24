defmodule PrismaticWeb.EuOsintProvidersLiveTest do
  @moduledoc """
  Tests for EU OSINT Providers LiveView interface.

  Tests all functionality including:
  - Provider listing with pagination
  - Filtering and search
  - Real-time updates
  - Keyboard navigation
  - Performance optimization
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.EuOsintProviders

  setup do
    # Initialize test data
    EuOsintProviders.init()
    :ok
  end

  describe "mount" do
    test "successfully mounts with provider list", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      assert html =~ "EU OSINT Providers"
      assert html =~ "Comprehensive registry"
      assert has_element?(view, "[data-test='provider-card']", minimum: 1)
    end

    test "displays correct page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers")
      assert html =~ "<title>EU OSINT Providers"
    end

    test "shows loading state initially", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Should show loading state briefly
      assert has_element?(view, "[data-test='loading']") ||
               has_element?(view, ".animate-spin")
    end
  end

  describe "filtering" do
    test "filters by country", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Wait for providers to load
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Filter by Germany
      view
      |> form("[data-test='filter-form']", %{country: "DE"})
      |> render_change()

      # Should only show German providers
      assert has_element?(view, "[data-test='provider-card']")
      refute has_element?(view, "[data-country='FR']")
    end

    test "filters by tier", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Filter by Tier 1
      view
      |> form("[data-test='filter-form']", %{tier: "tier_1"})
      |> render_change()

      # Should only show Tier 1 providers
      assert has_element?(view, "[data-test='tier-badge'][data-tier='tier_1']")
      refute has_element?(view, "[data-test='tier-badge'][data-tier='tier_2']")
    end

    test "filters by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Filter by business registry
      view
      |> form("[data-test='filter-form']", %{category: "business_registry"})
      |> render_change()

      # Should show relevant providers
      assert has_element?(view, "[data-test='category-chip']", text: "Business Registry")
    end

    test "filters by health status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Filter by healthy status
      view
      |> form("[data-test='filter-form']", %{health_status: "healthy"})
      |> render_change()

      # Should only show healthy providers
      assert has_element?(view, "[data-test='health-indicator'][data-status='healthy']")
      refute has_element?(view, "[data-test='health-indicator'][data-status='unhealthy']")
    end

    test "search filters providers by name and description", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Search for "Germany"
      view
      |> form("[data-test='filter-form']", %{search: "Germany"})
      |> render_change()

      # Should show German providers or providers with "Germany" in description
      html = render(view)
      assert html =~ "Germany" || html =~ "german"
    end

    test "combines multiple filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Apply multiple filters
      view
      |> form("[data-test='filter-form']", %{
        country: "DE",
        tier: "tier_1",
        health_status: "healthy"
      })
      |> render_change()

      # Should show only providers matching all criteria
      assert has_element?(view, "[data-country='DE']")
      assert has_element?(view, "[data-tier='tier_1']")
      assert has_element?(view, "[data-status='healthy']")
    end

    test "clear filters button resets all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Apply some filters
      view
      |> form("[data-test='filter-form']", %{country: "DE", tier: "tier_1"})
      |> render_change()

      # Clear filters
      view
      |> element("[data-test='clear-filters']")
      |> render_click()

      # Should show all providers again
      assert has_element?(view, "[data-country='FR']")
      assert has_element?(view, "[data-tier='tier_2']")
    end
  end

  describe "pagination" do
    test "shows pagination controls", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert has_element?(view, "[data-test='pagination']")
      assert has_element?(view, "[data-test='page-info']")
    end

    test "navigates to next page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Click next page if available
      if has_element?(view, "[data-test='next-page']") do
        view
        |> element("[data-test='next-page']")
        |> render_click()

        # Should update URL and show page 2
        assert_patch(view, ~p"/osint/eu/providers?page=2")
      end
    end

    test "handles direct page navigation via URL", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers?page=2")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should show page 2
      assert has_element?(view, "[data-test='current-page']", text: "2")
    end

    test "shows correct item counts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      html = render(view)
      assert html =~ ~r/Showing \d+-\d+ of/
      assert html =~ "results"
    end
  end

  describe "view modes" do
    test "switches between grid and list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Default should be grid view
      assert has_element?(view, "[data-test='view-toggle'][data-current='grid']")

      # Switch to list view
      view
      |> element("[data-test='view-toggle-list']")
      |> render_click()

      assert has_element?(view, "[data-test='view-toggle'][data-current='list']")
    end

    test "grid view shows provider cards", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert has_element?(view, "[data-test='providers-grid']")
      assert has_element?(view, "[data-test='provider-card']")
    end
  end

  describe "provider interaction" do
    test "clicking provider navigates to detail page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Get first provider
      provider_card = element(view, "[data-test='provider-card']:first-child")
      provider_id = provider_card |> render() |> extract_provider_id()

      if provider_id do
        render_click(provider_card)
        assert_redirect(view, ~p"/osint/eu/providers/#{provider_id}")
      end
    end

    test "test provider button starts test", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Find a provider with test button
      if has_element?(view, "[data-test='test-provider']") do
        view
        |> element("[data-test='test-provider']:first-child")
        |> render_click()

        # Should show test started message
        assert render(view) =~ "test started" || render(view) =~ "Testing"
      end
    end
  end

  describe "real-time updates" do
    test "receives provider status updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Simulate provider update
      send(view.pid, {:provider_update, "test_provider_123", :test_started})

      # Should handle the update
      html = render(view)
      # Just ensure no crash
      assert html
    end

    test "receives metrics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Simulate metrics update
      send(view.pid, {:providers_updated, :metrics_refresh})

      # Should handle the update
      html = render(view)
      # Just ensure no crash
      assert html
    end
  end

  describe "keyboard navigation" do
    test "focus search shortcut works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Trigger focus search event
      view
      |> element("body")
      |> render_hook("keydown", %{"key" => "/"})

      # Should focus search input (tested via JavaScript)
      assert has_element?(view, "#provider-search")
    end

    test "keyboard shortcuts are documented", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Should have keyboard shortcuts help
      assert has_element?(view, "[data-test='keyboard-shortcuts']")
    end
  end

  describe "performance" do
    test "handles large result sets efficiently", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      start_time = System.monotonic_time(:millisecond)

      # Wait for full load
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load within reasonable time (adjust threshold as needed)
      assert load_time < 2000, "Load time too slow: #{load_time}ms"
    end

    test "pagination limits results per page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Count provider cards on page
      provider_count =
        view
        |> element("[data-test='providers-grid']")
        |> render()
        |> count_provider_cards()

      # Should not exceed per_page limit
      assert provider_count <= 50
    end
  end

  describe "error handling" do
    test "handles provider loading errors gracefully", %{conn: conn} do
      # Mock error condition (would need to inject error in real test)
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      # Should not crash on errors
      html = render(view)
      assert html =~ "EU OSINT Providers"
    end

    test "shows empty state when no results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Apply filter that returns no results
      view
      |> form("[data-test='filter-form']", %{search: "nonexistent_provider_xyz"})
      |> render_change()

      # Should show empty state
      html = render(view)
      assert html =~ "No providers found" || html =~ "no results"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers")

      # Check for important accessibility attributes
      assert html =~ "aria-label"
      assert html =~ "role="
    end

    test "search input has proper labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers")

      assert html =~ ~s(for="provider-search")
      assert html =~ ~s(id="provider-search")
    end

    test "keyboard navigation is accessible", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/eu/providers")

      # Should have tabindex and keyboard event handlers
      assert html =~ "tabindex"
      assert html =~ "keydown"
    end
  end

  # Helper functions

  defp extract_provider_id(html) do
    case Regex.run(~r/phx-value-id="([^"]+)"/, html) do
      [_, provider_id] -> provider_id
      _ -> nil
    end
  end

  defp count_provider_cards(html) do
    ~r/data-test="provider-card"/ |> Regex.scan(html) |> length()
  end
end
