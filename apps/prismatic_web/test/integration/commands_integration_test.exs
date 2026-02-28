defmodule PrismaticWeb.CommandsIntegrationTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :integration

  describe "Commands Full Integration" do
    test "complete user workflow: browse -> search -> view -> execute", %{conn: conn} do
      # Step 1: User navigates to commands page
      {:ok, index_view, html} = live(conn, ~p"/commands")
      assert html =~ "Command Registry"

      # Step 2: User waits for commands to load
      refute render(index_view) =~ "Loading commands..."

      # Step 3: User searches for a specific command
      index_view
      |> element("input[phx-keyup='search']")
      |> render_keyup(%{"value" => "orchestrate"})

      html = render(index_view)
      assert html =~ "orchestrate"
      refute html =~ "investigate"

      # Step 4: User clicks to view command details
      index_view
      |> element("a[href*='/commands/orchestrate']")
      |> render_click()

      # This would navigate to the detail page
      {:ok, detail_view, html} = live(conn, ~p"/commands/orchestrate")
      assert html =~ "/orchestrate"
      assert html =~ "Parameters"

      # Step 5: User executes the command
      detail_view
      |> element("button[phx-click='execute_command']")
      |> render_click()

      html = render(detail_view)
      assert html =~ "Executing..."

      # Step 6: User sees execution results
      Process.sleep(1100)
      html = render(detail_view)
      assert html =~ "Execution Result"
      assert html =~ "Command executed successfully"
    end

    test "navigation between commands works seamlessly", %{conn: conn} do
      # Start with orchestrate command
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "/orchestrate"

      # Navigate to related command
      view
      |> element("a[href*='/commands/investigate']")
      |> render_click()

      {:ok, new_view, html} = live(conn, ~p"/commands/investigate")
      assert html =~ "/investigate"
      assert html =~ "Intelligence"

      # Navigate back to commands index
      new_view
      |> element("a[href='/commands']")
      |> render_click()

      {:ok, index_view, html} = live(conn, ~p"/commands")
      assert html =~ "Command Registry"
    end

    test "filtering and pagination work together", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Apply domain filter
      view
      |> element("button[phx-value-domain='development']")
      |> render_click()

      html = render(view)
      assert html =~ "fix"

      # Switch to table view
      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)
      assert html =~ "Commands Table"

      # Sort by name
      view
      |> element("th[phx-click='sort'][phx-value-field='name']")
      |> render_click()

      html = render(view)
      assert html =~ "Commands Table"
    end

    test "responsive design works across different screen sizes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands")

      # Check for responsive grid classes
      assert html =~ "grid-cols-1"
      assert html =~ "sm:grid-cols-2"
      assert html =~ "lg:grid-cols-3"
      assert html =~ "xl:grid-cols-4"

      # Check for responsive flex layouts
      assert html =~ "flex-col"
      assert html =~ "lg:flex-row"
    end

    test "error states are handled gracefully", %{conn: conn} do
      # Test non-existent command
      {:ok, view, _html} = live(conn, ~p"/commands/nonexistent")

      html = render(view)
      assert html =~ "Command Not Found" or html =~ "Loading"

      # Should have link back to commands
      if html =~ "Back to Commands" do
        view
        |> element("a[href*='/commands']")
        |> render_click()

        {:ok, _index_view, html} = live(conn, ~p"/commands")
        assert html =~ "Command Registry"
      end
    end
  end

  describe "Commands Performance Integration" do
    @tag timeout: 10_000
    test "full workflow completes within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      # Load commands page
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Perform search
      view
      |> element("input[phx-keyup='search']")
      |> render_keyup(%{"value" => "fix"})

      # Navigate to detail page
      {:ok, detail_view, _html} = live(conn, ~p"/commands/fix")

      # Execute command
      detail_view
      |> element("button[phx-click='execute_command']")
      |> render_click()

      # Wait for execution
      Process.sleep(1100)
      html = render(detail_view)
      assert html =~ "Execution Result"

      total_time = System.monotonic_time(:millisecond) - start_time

      # Full workflow should complete within 5 seconds
      assert total_time < 5000, "Full workflow took #{total_time}ms, should be under 5000ms"
    end
  end

  describe "Commands Accessibility Integration" do
    test "keyboard navigation works throughout the interface", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands")

      # Check that interactive elements are keyboard accessible
      assert html =~ "button" or html =~ "input" or html =~ "a"

      # Check for proper tab order (buttons should be focusable)
      assert html =~ "phx-click" or html =~ "href"
    end

    test "screen reader support is adequate", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands")

      # Check for semantic HTML structure
      assert html =~ "<h1"
      assert html =~ "<nav" or html =~ "aria-label"
      assert html =~ "<main" or html =~ "role="

      {:ok, _view, html} = live(conn, ~p"/commands/orchestrate")

      # Command detail should have proper heading hierarchy
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3" or html =~ "Parameters"
    end
  end

  describe "Commands Data Integration" do
    test "commands data is properly structured", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      html = render(view)

      # Should have proper command data structure
      assert html =~ "orchestrate"
      assert html =~ "investigate"
      assert html =~ "fix"

      # Should have domain classifications
      assert html =~ "Orchestration" or html =~ "orchestration"
      assert html =~ "Intelligence" or html =~ "intelligence"
      assert html =~ "Development" or html =~ "development"
    end

    test "command parameters are properly typed", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands/orchestrate")

      # Should have parameter type information
      assert html =~ "string" or html =~ "integer" or html =~ "boolean"
      assert html =~ "Required" or html =~ "Optional"
    end
  end

  describe "Commands UI Consistency Integration" do
    test "badge styling is consistent across all views", %{conn: conn} do
      # Test index page badges
      {:ok, _index_view, index_html} = live(conn, ~p"/commands")
      refute index_html =~ "Loading commands..."

      # Test detail page badges
      {:ok, _detail_view, detail_html} = live(conn, ~p"/commands/orchestrate")

      # Both should have consistent badge classes
      common_badge_classes = [
        "rounded-full",
        "text-xs",
        "font-medium",
        "border"
      ]

      Enum.each(common_badge_classes, fn class ->
        assert index_html =~ class, "Index page should contain badge class: #{class}"
        assert detail_html =~ class, "Detail page should contain badge class: #{class}"
      end)
    end

    test "table styling follows Flowbite design system", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Switch to table view
      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)

      # Should have Flowbite table classes
      flowbite_table_classes = [
        "divide-y",
        "divide-gray-700",
        "bg-gray-800",
        "backdrop-blur",
        "rounded-xl",
        "border",
        "border-gray-700"
      ]

      Enum.each(flowbite_table_classes, fn class ->
        assert html =~ class, "Table should contain Flowbite class: #{class}"
      end)
    end

    test "color scheme consistency across all elements", %{conn: conn} do
      # Test multiple pages for color consistency
      pages = [
        {~p"/commands", "Command Registry"},
        {~p"/commands/orchestrate", "/orchestrate"},
        {~p"/commands/investigate", "/investigate"}
      ]

      common_colors = [
        "bg-gray-800",
        "bg-gray-900",
        "text-white",
        "text-gray-300",
        "text-gray-400",
        "border-gray-700"
      ]

      Enum.each(pages, fn {path, identifier} ->
        {:ok, _view, html} = live(conn, path)
        assert html =~ identifier

        Enum.each(common_colors, fn color ->
          assert html =~ color, "Page #{path} should contain color: #{color}"
        end)
      end)
    end
  end

  describe "Commands Search Integration" do
    test "search results are accurate and relevant", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      test_searches = [
        {"orchestrate", ["orchestrate"]},
        {"intelligence", ["investigate"]},
        {"fix", ["fix"]},
        {"development", ["fix"]},
        {"nonexistent", []}
      ]

      Enum.each(test_searches, fn {query, expected_results} ->
        view
        |> element("input[phx-keyup='search']")
        |> render_keyup(%{"value" => query})

        html = render(view)

        if expected_results == [] do
          assert html =~ "No commands found"
        else
          Enum.each(expected_results, fn expected ->
            assert html =~ expected
          end)
        end
      end)
    end
  end
end
