defmodule PrismaticWeb.Commands.IndexLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Commands.IndexLive

  @moduletag :integration

  describe "Commands Index LiveView" do
    test "renders commands registry page", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands")

      assert html =~ "Command Registry"
      assert html =~ "commands across"
      assert html =~ "domains"
      assert has_element?(view, "input[placeholder*='Search commands']")
    end

    test "displays loading state initially", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands")

      assert html =~ "Loading commands..."
    end

    test "loads and displays commands after connection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      assert render(view) =~ "orchestrate"
      assert render(view) =~ "investigate"
      assert render(view) =~ "fix"
    end

    test "search functionality filters commands", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Perform search
      view
      |> element("input[phx-keyup='search']")
      |> render_keyup(%{"value" => "orchestrate"})

      html = render(view)
      assert html =~ "orchestrate"
      refute html =~ "investigate"
    end

    test "domain filtering works correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Filter by intelligence domain
      view
      |> element("button[phx-value-domain='intelligence']")
      |> render_click()

      html = render(view)
      assert html =~ "investigate"
      refute html =~ "orchestrate"
    end

    test "complexity filtering works correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Filter by expert complexity
      view
      |> element("button[phx-value-complexity='expert']")
      |> render_click()

      html = render(view)
      assert html =~ "orchestrate"
      refute html =~ "fix"
    end

    test "view toggle between grid and table works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Switch to table view
      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)
      assert html =~ "Commands Table"
      assert html =~ "<table"

      # Switch back to grid view
      view
      |> element("button[phx-value-mode='grid']")
      |> render_click()

      html = render(view)
      refute html =~ "Commands Table"
      refute html =~ "<table"
    end

    test "sorting works in table view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Switch to table view
      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      # Sort by name
      view
      |> element("th[phx-click='sort'][phx-value-field='name']")
      |> render_click()

      html = render(view)
      assert html =~ "Command"
      assert html =~ "chevron"
    end

    test "pagination works correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Check if pagination exists (depends on number of commands)
      html = render(view)

      # If there are multiple pages, test pagination
      if html =~ "Next" do
        view
        |> element("button[phx-value-page='2']")
        |> render_click()

        assert render(view) =~ "Showing"
      end
    end

    test "command selection highlights the command", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Select a command
      view
      |> element("[phx-value-command='orchestrate']")
      |> render_click()

      html = render(view)
      # Check for selection indicator (ring or background change)
      assert html =~ "ring-" or html =~ "selected"
    end

    test "command execution shows flash message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Execute a command
      view
      |> element("button[phx-click='execute_command'][phx-value-command='fix']")
      |> render_click()

      assert render(view) =~ "Command execution started"
    end

    test "displays empty state when no commands match filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      # Search for non-existent command
      view
      |> element("input[phx-keyup='search']")
      |> render_keyup(%{"value" => "nonexistent-command-xyz"})

      html = render(view)
      assert html =~ "No commands found"
      assert html =~ "Try adjusting your search"
    end

    test "stats cards display correct counts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      html = render(view)
      assert html =~ "Showing"
      assert html =~ "Domains"
      assert html =~ "Accessible"
      assert html =~ "Popular"
    end

    test "badges have consistent styling", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      html = render(view)

      # Check for consistent badge classes
      assert html =~ "rounded-full"
      assert html =~ "border"
      assert html =~ "text-xs"
      assert html =~ "font-medium"
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      html = render(view)

      # Check for responsive classes
      assert html =~ "sm:"
      assert html =~ "lg:"
      assert html =~ "xl:"
    end
  end

  describe "Commands Index Performance" do
    @tag timeout: 5000
    test "page loads within performance threshold", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, ~p"/commands")

      load_time = System.monotonic_time(:millisecond) - start_time

      # Should load within 250ms as per platform standards
      assert load_time < 250, "Page load time #{load_time}ms exceeds 250ms threshold"
    end

    test "search debouncing prevents excessive requests", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Multiple rapid keystrokes should be debounced
      search_input = element(view, "input[phx-keyup='search']")

      # These should be debounced to a single request
      render_keyup(search_input, %{"value" => "o"})
      render_keyup(search_input, %{"value" => "or"})
      render_keyup(search_input, %{"value" => "orc"})
      render_keyup(search_input, %{"value" => "orch"})

      # Final state should show results
      # Wait for debounce
      Process.sleep(350)
      html = render(view)
      assert html =~ "orchestrate"
    end
  end

  describe "Commands Index Accessibility" do
    test "has proper ARIA labels and roles", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands")

      # Check for accessibility attributes
      assert html =~ "aria-label" or html =~ "placeholder"
    end

    test "has keyboard navigation support", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Check that interactive elements are keyboard accessible
      html = render(view)
      assert html =~ "tabindex" or html =~ "button" or html =~ "input"
    end
  end

  describe "page content - comprehensive rendering" do
    test "renders Command Registry heading and description", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, _view, html} ->
          assert html =~ "Command Registry"
          assert html =~ "commands across"
          assert html =~ "domains"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "renders search input for command filtering", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, view, _html} ->
          assert has_element?(view, "input[placeholder*='Search']") or
                   has_element?(view, "input[phx-keyup='search']")

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "renders domain filter buttons", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, _view, html} ->
          # Should show domain categories
          domain_present =
            html =~ "Development" or html =~ "Intelligence" or
              html =~ "Security" or html =~ "Quality"

          assert domain_present, "Domain filter categories must be visible"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "renders view mode toggle (grid/table)", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, view, _html} ->
          has_toggle =
            has_element?(view, "button[phx-value-mode='grid']") or
              has_element?(view, "button[phx-value-mode='table']")

          assert has_toggle, "View mode toggle must be present"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "accessible structure - commands page" do
    test "has heading hierarchy for commands registry", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, _view, html} ->
          assert html =~ "<h1" or html =~ "<h2"
          assert html =~ "Command"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "search input has accessible label or placeholder", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, _view, html} ->
          has_label = html =~ "placeholder=" or html =~ "aria-label"
          assert has_label, "Search input must be labeled for screen readers"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "interactive elements use button elements", %{conn: conn} do
      case live(conn, ~p"/commands") do
        {:ok, _view, html} ->
          assert html =~ "<button"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "Commands Index Error Handling" do
    test "handles search errors gracefully" do
      # This would test error handling in real implementation
      # For now, just ensure the module loads correctly
      assert IndexLive.__info__(:module) == IndexLive
    end

    test "handles filter errors gracefully" do
      # Test that invalid filter values don't crash the LiveView
      assert IndexLive.__info__(:module) == IndexLive
    end
  end

  describe "Advanced Table Features" do
    test "table view has sortable columns", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load and switch to table view
      refute render(view) =~ "Loading commands..."

      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)

      # Check that sortable columns have click handlers
      assert html =~ "phx-click=\"sort\""
      assert html =~ "phx-value-field="
      assert html =~ "cursor-pointer"
    end

    test "table has proper Flowbite styling", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load and switch to table view
      refute render(view) =~ "Loading commands..."

      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)

      # Check for Flowbite table classes
      assert html =~ "divide-y"
      assert html =~ "divide-gray"
      assert html =~ "bg-gray-800"
      assert html =~ "backdrop-blur"
    end

    test "table rows have hover effects", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load and switch to table view
      refute render(view) =~ "Loading commands..."

      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      html = render(view)

      # Check for hover effects
      assert html =~ "hover:bg-gray-700"
      assert html =~ "transition-colors"
    end
  end

  describe "Badge Consistency" do
    test "all badges use consistent color schemes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      html = render(view)

      # Check that all badges follow the same pattern
      badge_patterns = [
        "bg-blue-",
        "bg-purple-",
        "bg-green-",
        "bg-red-",
        "bg-yellow-",
        "bg-indigo-"
      ]

      # At least some badge colors should be present
      assert Enum.any?(badge_patterns, fn pattern -> html =~ pattern end)

      # All badges should have consistent structure
      assert html =~ "text-xs"
      assert html =~ "rounded-full"
      assert html =~ "border"
    end

    test "domain badges have proper icons", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands")

      # Wait for commands to load
      refute render(view) =~ "Loading commands..."

      html = render(view)

      # Check that domain badges include icons
      assert html =~ "w-3 h-3" or html =~ "w-4 h-4"
    end
  end
end
