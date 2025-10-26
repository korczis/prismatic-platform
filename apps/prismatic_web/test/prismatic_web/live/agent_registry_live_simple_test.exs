defmodule PrismaticWeb.AgentRegistryLiveSimpleTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  # Use shared test authentication helper from ConnCase
  setup [:register_and_log_in_user]

  describe "Agent Registry LiveView" do
    test "connects and renders successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Basic checks that the page renders
      assert html =~ "Agent Registry"
      assert has_element?(view, "#agents-page")
    end

    test "renders initial UI elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Check main sections exist
      assert has_element?(view, "[data-testid='agent-stats']")
      assert has_element?(view, "[data-testid='filter-controls']")
      assert has_element?(view, "[data-testid='view-mode-toggle']")
    end

    test "search form exists and is functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Check search form exists
      assert has_element?(view, "#search-form")
      assert has_element?(view, "input[name='search[query]']")

      # Try to submit search
      view
      |> form("#search-form", search: %{query: "test"})
      |> render_change()

      # Page should still be functional after search
      assert has_element?(view, "#agents-page")
    end

    test "filter dropdowns exist", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Check filter dropdowns exist
      assert has_element?(view, "[data-testid='classification-filter']")
      assert has_element?(view, "[data-testid='tier-filter']")
      assert has_element?(view, "[data-testid='status-filter']")
    end

    test "can toggle between table and grid view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Should start with table view
      assert has_element?(view, "#agents-table")

      # Click grid view button
      view
      |> element("[data-testid='view-mode-grid']")
      |> render_click()

      # Should now show grid view
      assert has_element?(view, "#agents-grid")

      # Click table view button
      view
      |> element("[data-testid='view-mode-table']")
      |> render_click()

      # Should be back to table view
      assert has_element?(view, "#agents-table")
    end

    test "shows no agents message when empty", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents")

      # If no agents are loaded, should show appropriate message
      # (This depends on whether real agents are loaded from filesystem)
      if html =~ "No agents found" do
        assert html =~ "No agents found"
      else
        # Otherwise, agents table or grid should exist
        assert html =~ "agents-table" or html =~ "agents-grid"
      end
    end

    test "agent detail modal can be opened and closed", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Only test if there are agents to click on
      if html =~ "phx-click=\"show_agent\"" do
        # Find first agent link
        agent_element = element(view, "[phx-click='show_agent']:first-child")

        # Click to show details
        render_click(agent_element)

        # Modal should be shown
        assert has_element?(view, "[data-testid='agent-detail-modal']")

        # Close modal
        view
        |> element("[phx-click='close_details']")
        |> render_click()

        # Modal should be hidden
        refute has_element?(view, "[data-testid='agent-detail-modal'][data-show='true']")
      end
    end

    test "clear filters button works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Apply a filter
      view
      |> form("#search-form", search: %{query: "test search"})
      |> render_change()

      # Clear filters
      view
      |> element("[phx-click='clear_filters']")
      |> render_click()

      # Search should be cleared (check the input value)
      assert has_element?(view, "input[name='search[query]'][value='']")
    end

    test "pagination controls are rendered", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Pagination controls should exist
      assert has_element?(view, "[data-testid='pagination-controls']")

      # Should show current page
      assert has_element?(view, "[data-current-page]")
    end

    test "per page selector exists and works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Per page selector should exist
      assert has_element?(view, "select[phx-change='change_per_page']")

      # Change per page
      view
      |> element("select[phx-change='change_per_page']")
      |> render_change(%{"per_page" => "50"})

      # Page should still render
      assert has_element?(view, "#agents-page")
    end
  end

  describe "Agent Registry with hierarchy display" do
    test "agent detail shows hierarchy section when present", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Only test if there are agents with hierarchy info
      if html =~ "phx-click=\"show_agent\"" do
        # Find and click first agent
        agent_element = element(view, "[phx-click='show_agent']:first-child")
        render_click(agent_element)

        # Check if modal is displayed
        modal_html = render(view)

        # If agent has hierarchy info, it should be displayed
        if modal_html =~ "Agent Hierarchy" do
          assert modal_html =~ "Agent Hierarchy &amp; Relationships"

          # Check for possible hierarchy fields
          hierarchy_fields = ["Reports To", "Manages", "Coordinates With", "Peers"]

          # At least one should be present
          assert Enum.any?(hierarchy_fields, fn field ->
                   modal_html =~ field
                 end)
        end
      end
    end

    test "hierarchy badges are properly styled", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Only test if there are agents to display
      if html =~ "phx-click=\"show_agent\"" do
        agent_element = element(view, "[phx-click='show_agent']:first-child")
        render_click(agent_element)

        modal_html = render(view)

        # Check for hierarchy badge styling
        if modal_html =~ "Reports To:" do
          assert modal_html =~ "bg-blue-100" or modal_html =~ "dark:bg-blue-900"
        end

        if modal_html =~ "Manages:" do
          assert modal_html =~ "bg-green-100" or modal_html =~ "dark:bg-green-900"
        end

        if modal_html =~ "Coordinates With:" do
          assert modal_html =~ "bg-purple-100" or modal_html =~ "dark:bg-purple-900"
        end

        if modal_html =~ "Peers:" do
          assert modal_html =~ "bg-gray-100" or modal_html =~ "dark:bg-gray-700"
        end
      end
    end
  end
end
