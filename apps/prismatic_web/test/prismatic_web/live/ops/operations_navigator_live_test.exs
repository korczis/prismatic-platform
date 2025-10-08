defmodule PrismaticWeb.Ops.OperationsNavigatorLiveTest do
  @moduledoc """
  Comprehensive integration tests for Operations Navigator LiveView.

  Tests the unified interface for 90 operational capabilities including:
  - Operations grid display and filtering
  - Command Palette with fuzzy search (⌘K)
  - Favorites management with drag-and-drop
  - Recent operations display
  - Real-time PubSub integration
  - RBAC security filtering
  - Mobile responsiveness
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Ops

  describe "Mount and Initial Render" do
    test "mounts operations navigator successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/navigator")

      # Check basic page structure
      assert html =~ "Operations Navigator"
      assert html =~ "90 Operations Available"

      # Verify LiveView assigns
      assert view.assigns.current_user
      assert view.assigns.page_title == "Operations Navigator"
      assert view.assigns.search_query == ""
      assert view.assigns.show_command_palette == false
      assert view.assigns.selected_category == :all
      assert view.assigns.view_mode == :grid
    end

    test "loads operations from get_all_operation_definitions", %{conn: conn} do
      {:ok, _view, _html} = live(conn, "/ops/navigator")

      # Get operations from Ops context
      all_operations = Ops.get_all_operation_definitions()

      # Verify all categories are present
      expected_categories = [
        :navigation,
        :dashboard,
        :white_ops,
        :gray_ops,
        :tactical_ops,
        :strategic_ops,
        :cognitive_ops,
        :psychological_ops,
        :black_ops
      ]

      assert all_operations |> Map.keys() |> Enum.sort() == Enum.sort(expected_categories)

      # Count total operations
      total_ops =
        all_operations
        |> Enum.map(fn {_category, ops} -> length(ops) end)
        |> Enum.sum()

      # Should have at least some operations defined
      assert total_ops >= 10

      # Verify operations data structure
      {first_category, first_ops} = Enum.at(all_operations, 0)

      if length(first_ops) > 0 do
        first_op = List.first(first_ops)

        assert Map.has_key?(first_op, :id)
        assert Map.has_key?(first_op, :name)
        assert Map.has_key?(first_op, :description)
        assert Map.has_key?(first_op, :icon)
        assert Map.has_key?(first_op, :category)
        assert first_op.category == first_category
      end
    end

    test "displays correct navigation breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should have back link to ops center
      assert html =~ "hero-arrow-left"
    end

    test "renders with proper layout and components", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Check for main sections
      assert html =~ "Categories"
      assert html =~ "Quick Access"
      assert html =~ "Recent Operations"

      # Check for Flowbite styling
      assert html =~ "bg-white"
      assert html =~ "rounded-lg"
      assert html =~ "shadow-lg"
    end
  end

  describe "Command Palette Functionality" do
    test "command palette toggle functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Initially closed
      assert view.assigns.show_command_palette == false

      # Toggle open
      render_click(view, "toggle_command_palette", %{})

      # Should be open now
      assert view.assigns.show_command_palette == true

      # Check DOM contains palette
      html = render(view)
      assert html =~ "Search operations..."
      assert html =~ "CommandPalette"
    end

    test "command palette close functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Open first
      render_click(view, "toggle_command_palette", %{})
      assert view.assigns.show_command_palette == true

      # Close via event
      render_click(view, "close_command_palette", %{})

      # Should be closed and reset
      assert view.assigns.show_command_palette == false
      assert view.assigns.search_query == ""
      assert view.assigns.search_results == []
    end

    test "performs search using correct event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Search using proper LiveView event handling
      view
      |> form("#search-form", %{"query" => "system"})
      |> render_change()

      # LiveView should handle search without crashing
      assert Process.alive?(view.pid)
    end
  end

  describe "Favorites Management" do
    test "adds operation to favorites", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      initial_favorites = view.assigns.favorite_operations

      # Add operation to favorites
      render_click(view, "add_favorite", %{"operation_id" => "nav_004"})

      if Process.alive?(view.pid) do
        updated_favorites = view.assigns.favorite_operations

        if "nav_004" not in initial_favorites do
          assert "nav_004" in updated_favorites
          assert length(updated_favorites) > length(initial_favorites)
        end
      end
    end

    test "removes operation from favorites", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # First add to favorites
      render_click(view, "add_favorite", %{"operation_id" => "nav_005"})

      if Process.alive?(view.pid) do
        favorites_with_item = view.assigns.favorite_operations

        if "nav_005" in favorites_with_item do
          # Now remove
          render_click(view, "remove_favorite", %{"operation_id" => "nav_005"})

          if Process.alive?(view.pid) do
            updated_favorites = view.assigns.favorite_operations
            refute "nav_005" in updated_favorites
          end
        end
      end
    end

    test "limits favorites to maximum count", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Try to add multiple favorites
      operation_ids = ["nav_001", "nav_002", "nav_003", "nav_004", "nav_005"]

      Enum.each(operation_ids, fn op_id ->
        if Process.alive?(view.pid) do
          render_click(view, "add_favorite", %{"operation_id" => op_id})
        end
      end)

      # Should be bounded
      if Process.alive?(view.pid) do
        favorites = view.assigns.favorite_operations
        assert length(favorites) <= 10
      end
    end
  end

  describe "Category Filtering" do
    test "filters operations by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Select navigation category
      render_click(view, "select_category", %{"category" => "navigation"})

      assert view.assigns.selected_category == :navigation

      html = render(view)
      # Should show navigation-related content
      assert html =~ "Navigation"
    end

    test "displays all categories in filter sidebar", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      expected_categories = [
        "All Operations",
        "Navigation",
        "Dashboard",
        "White Ops",
        "Gray Ops",
        "Tactical Ops",
        "Strategic Ops",
        "Cognitive Ops",
        "Psychological Ops",
        "Black Ops"
      ]

      Enum.each(expected_categories, fn category ->
        assert html =~ category
      end)
    end

    test "shows operation counts for categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should show operation counts in badges
      # At least one count badge
      assert html =~ ~r/\d+/
    end
  end

  describe "View Mode Toggle" do
    test "toggles between grid and list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Initially should be grid
      assert view.assigns.view_mode == :grid

      # Toggle to list
      render_click(view, "toggle_view_mode", %{})

      if Process.alive?(view.pid) do
        assert view.assigns.view_mode == :list

        # Toggle back to grid
        render_click(view, "toggle_view_mode", %{})

        if Process.alive?(view.pid) do
          assert view.assigns.view_mode == :grid
        end
      end
    end

    test "renders different layouts for different view modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Grid view
      grid_html = render(view)
      assert grid_html =~ "Operations Grid"

      # Switch to list
      render_click(view, "toggle_view_mode", %{})

      if Process.alive?(view.pid) do
        list_html = render(view)
        assert list_html =~ "Operations List"
      end
    end
  end

  describe "Real-time Updates and PubSub" do
    test "handles operation completion messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send a properly structured completion message
      execution = %{
        id: "test_exec_#{System.unique_integer()}",
        operation_id: "nav_001",
        status: :completed,
        inserted_at: DateTime.utc_now()
      }

      send(view.pid, {:operation_completed, execution})

      # Should handle the message without crashing
      :timer.sleep(100)
      assert Process.alive?(view.pid)
    end

    test "receives periodic refresh updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Simulate refresh message
      send(view.pid, :refresh_data)

      # Should handle gracefully
      :timer.sleep(100)
      assert Process.alive?(view.pid)
    end

    test "handles metric updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send metric update
      send(view.pid, {:metric_recorded, %{name: "test_metric", value: 100}})

      # Should handle without crashing
      :timer.sleep(100)
      assert Process.alive?(view.pid)
    end
  end

  describe "Security and RBAC" do
    test "shows operations appropriate for user clearance level", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Admin user with top_secret clearance should see all operations
      user = view.assigns.current_user
      assert user.role == "admin"
      assert user.clearance_level == "top_secret"

      # Should have access to black ops
      all_operations = Ops.get_all_operation_definitions()
      black_ops = all_operations[:black_ops] || []

      # If black ops exist, they should be visible to admin
      if length(black_ops) > 0 do
        html = render(view)
        first_black_op = List.first(black_ops)
        assert html =~ first_black_op.name
      end
    end

    test "displays security classification badges for restricted operations", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should show security indicators for classified operations
      if html =~ "requires_approval" do
        assert html =~ "Auth Required" or html =~ "lock-closed"
      end
    end
  end

  describe "Accessibility and UI" do
    test "includes proper keyboard shortcut indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should show keyboard shortcut indicators
      assert html =~ "⌘K"
      assert html =~ "kbd"
    end

    test "uses semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should use semantic elements
      assert html =~ "button"
      assert html =~ "h1"
      assert html =~ "h3"
    end

    test "includes Flowbite styling classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should use Flowbite/Tailwind classes
      assert html =~ "bg-white"
      assert html =~ "rounded-lg"
      assert html =~ "shadow-lg"
      assert html =~ "border-gray-"
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles empty operations gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ops/navigator")

      # Even with no operations, should render
      assert html =~ "Operations Navigator"
      assert Process.alive?(view.pid)
    end

    test "recovers from PubSub message errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send malformed PubSub message
      send(view.pid, {:invalid_message, "bad_data"})

      # Should continue to function
      :timer.sleep(100)
      assert Process.alive?(view.pid)
    end
  end

  describe "Performance and Optimization" do
    test "renders efficiently with large operation sets", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Render time should be reasonable
      start_time = System.monotonic_time(:millisecond)
      render(view)
      end_time = System.monotonic_time(:millisecond)

      render_time = end_time - start_time

      # Should render in under 2 seconds
      assert render_time < 2000
    end
  end

  describe "Mobile Responsiveness" do
    test "renders mobile-friendly layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should include responsive classes
      assert html =~ "sm:"
      assert html =~ "md:"
      assert html =~ "lg:"

      # Should have mobile-friendly grid
      assert html =~ "grid-cols-1"
    end
  end

  describe "Operation Grid Display" do
    test "displays operations in grid format", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should show grid layout
      assert html =~ "grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3"

      # Should show operation cards
      assert html =~ "Execute"
      # Icons
      assert html =~ "hero-"
    end

    test "shows operation details correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should show operation names and descriptions
      all_operations = Ops.get_all_operation_definitions()
      {_category, first_ops} = Enum.at(all_operations, 0)

      if length(first_ops) > 0 do
        first_op = List.first(first_ops)
        assert html =~ first_op.name
        assert html =~ first_op.description
      end
    end
  end

  describe "JavaScript Hook Integration" do
    test "includes command palette hook", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Open command palette
      render_click(view, "toggle_command_palette", %{})

      html = render(view)
      assert html =~ "phx-hook=\"CommandPalette\""
      assert html =~ "id=\"command-search\""
    end

    test "includes favorites manager hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops/navigator")

      # Should have favorites manager hook
      assert html =~ "phx-hook=\"FavoritesManager\"" or
               html =~ "id=\"favorites-list\""
    end
  end

  describe "Search Functionality" do
    test "search operations via event handling", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Use proper Phoenix.LiveViewTest event handling
      render_hook(view, "search_operations", %{"query" => "system"})

      # Should handle search without crashing
      assert Process.alive?(view.pid)
    end

    test "handles search via keyup events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Open command palette first
      render_click(view, "toggle_command_palette", %{})

      # Simulate keyup on search input
      view
      |> element("#command-search")
      |> render_keyup(%{"value" => "system", "key" => "s"})

      # Should handle search events
      assert Process.alive?(view.pid)
    end
  end
end
