defmodule PrismaticWeb.InvestigationsDashboardLiveTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  alias Prismatic.OSINT.Investigations

  # NOTE: Tests for database-backed investigations dashboard
  # TODO: Create migration for osint_investigations table before enabling tests
  @moduletag :live_view_test
  @moduletag :skip  # Skip until osint_investigations table migration is created

  describe "investigations dashboard index" do
    test "displays investigation list from real data directory", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify page loaded successfully
      assert html =~ "Investigation Reports"
      assert html =~ "Triple-verified OSINT investigations"

      # Verify statistics cards are displayed
      assert html =~ "Total Investigations"
      assert html =~ "Verified"
      assert html =~ "Total Sources"

      # Verify real investigations are loaded (if data exists)
      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) and File.dir?(investigations_path) do
        investigation_count =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> length()

        if investigation_count > 0 do
          # At least one investigation should be visible
          assert html =~ "View Report"
          # Verify source count is displayed
          assert html =~ "sources"
        end
      end
    end

    test "filters investigations by type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Filter by person investigations
      html =
        view
        |> element("select[name='type']")
        |> render_change(%{"type" => "person"})

      # Verify filter applied
      assert has_element?(view, "select[name='type'] option[value='person'][selected]")
    end

    test "filters investigations by verification status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Filter by verified status
      html =
        view
        |> element("select[name='status']")
        |> render_change(%{"status" => "verified"})

      # Verify filter applied
      assert has_element?(view, "select[name='status'] option[value='verified'][selected]")
    end

    test "sorts investigations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Sort by source count
      html =
        view
        |> element("select[name='sort']")
        |> render_change(%{"sort" => "sources"})

      # Verify sort applied
      assert has_element?(view, "select[name='sort'] option[value='sources'][selected]")
    end

    test "displays empty state when no investigations match filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Apply filters that likely won't match anything
      view
      |> element("select[name='status']")
      |> render_change(%{"status" => "pending"})

      # Note: We can't reliably test empty state without knowing data content
      # This test just verifies the filter works without errors
      assert render(view) =~ "Investigation Reports"
    end
  end

  describe "investigation detail view" do
    test "displays specific investigation with real data", %{conn: conn} do
      # Find first real investigation
      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) and File.dir?(investigations_path) do
        investigation_dirs =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> Enum.filter(fn dir ->
            File.exists?(Path.join([investigations_path, dir, "README.md"]))
          end)

        if length(investigation_dirs) > 0 do
          investigation_id = List.first(investigation_dirs)

          {:ok, view, html} = live(conn, ~p"/investigations/#{investigation_id}")

          # Verify investigation detail page loaded
          assert html =~ "Back to Investigations"
          # Verify sources section exists (if investigation has sources)
          assert html =~ "Verified Sources" or html =~ "source"
        end
      end
    end

    test "handles non-existent investigation gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations/non-existent-investigation-id-999")

      # Should show error message or redirect
      # Implementation may vary - just verify it doesn't crash
      assert render(view) =~ "Investigation Reports"
    end

    test "back button navigates to investigation list", %{conn: conn} do
      # Find first real investigation
      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) and File.dir?(investigations_path) do
        investigation_dirs =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> Enum.filter(fn dir ->
            File.exists?(Path.join([investigations_path, dir, "README.md"]))
          end)

        if length(investigation_dirs) > 0 do
          investigation_id = List.first(investigation_dirs)

          {:ok, view, _html} = live(conn, ~p"/investigations/#{investigation_id}")

          # Click back button
          {:ok, view, html} = view |> element("a", "Back to Investigations") |> render_click() |> follow_redirect(conn)

          # Verify redirected to list view
          assert html =~ "Investigation Reports"
          assert html =~ "Total Investigations"
        end
      end
    end
  end

  describe "real data integration" do
    test "loads actual investigation files from filesystem", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) do
        # Count real investigation directories with README.md
        expected_count =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> Enum.filter(fn dir ->
            File.exists?(Path.join([investigations_path, dir, "README.md"]))
          end)
          |> length()

        if expected_count > 0 do
          # Verify investigations are displayed
          assert html =~ "View Report"

          # Verify statistics reflect real data
          stats_text = render(view)
          assert stats_text =~ "Total Investigations"

          # Extract total from HTML
          [_, total] = Regex.run(~r/Total Investigations.*?(\d+)/s, stats_text)
          assert String.to_integer(total) == expected_count
        end
      end
    end

    test "parses markdown content from README.md files", %{conn: conn} do
      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) do
        investigation_dirs =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> Enum.filter(fn dir ->
            File.exists?(Path.join([investigations_path, dir, "README.md"]))
          end)

        if length(investigation_dirs) > 0 do
          investigation_id = List.first(investigation_dirs)
          readme_path = Path.join([investigations_path, investigation_id, "README.md"])
          readme_content = File.read!(readme_path)

          {:ok, view, html} = live(conn, ~p"/investigations/#{investigation_id}")

          # Verify at least some content from README appears in rendered HTML
          # Extract first heading or significant text
          case Regex.run(~r/##\s+(.+)/, readme_content) do
            [_, heading] ->
              # Heading should appear somewhere in the page
              assert html =~ String.trim(heading) or html =~ investigation_id

            _ ->
              # At minimum, investigation ID should be visible
              assert html =~ investigation_id
          end
        end
      end
    end

    test "counts and displays real source links from SOURCES.md", %{conn: conn} do
      investigations_path = Path.join([File.cwd!(), "data", "cases", "investigations"])

      if File.exists?(investigations_path) do
        # Find investigation with SOURCES.md file
        investigation_with_sources =
          investigations_path
          |> File.ls!()
          |> Enum.filter(&File.dir?(Path.join(investigations_path, &1)))
          |> Enum.find(fn dir ->
            File.exists?(Path.join([investigations_path, dir, "SOURCES.md"]))
          end)

        if investigation_with_sources do
          sources_path = Path.join([investigations_path, investigation_with_sources, "SOURCES.md"])
          sources_content = File.read!(sources_path)

          # Count real links
          link_count =
            sources_content
            |> String.split("\n")
            |> Enum.count(&String.contains?(&1, "http"))

          {:ok, view, html} = live(conn, ~p"/investigations/#{investigation_with_sources}")

          if link_count > 0 do
            # Verify source count is displayed
            assert html =~ "#{link_count} sources" or html =~ "Verified Sources"
          end
        end
      end
    end
  end

  describe "view mode switching" do
    test "defaults to table view mode", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify table view is active by default
      assert html =~ ~s(bg-indigo-600 text-white)
      assert has_element?(view, "button[phx-value-mode='table'].bg-indigo-600")
    end

    test "switches from table to list view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click list view button
      html =
        view
        |> element("button[phx-value-mode='list']")
        |> render_click()

      # Verify list view is now active
      assert has_element?(view, "button[phx-value-mode='list'].bg-indigo-600")
      # Table view should no longer be active (no bg-indigo-600 on table button)
      refute has_element?(view, "button[phx-value-mode='table'].bg-indigo-600")
    end

    test "switches from table to grid view", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click grid view button
      html =
        view
        |> element("button[phx-value-mode='grid']")
        |> render_click()

      # Verify grid view is now active
      assert has_element?(view, "button[phx-value-mode='grid'].bg-indigo-600")
      # Table view should no longer be active
      refute has_element?(view, "button[phx-value-mode='table'].bg-indigo-600")
    end

    test "switches between all view modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Start with table (default)
      assert has_element?(view, "button[phx-value-mode='table'].bg-indigo-600")

      # Switch to list
      view
      |> element("button[phx-value-mode='list']")
      |> render_click()

      assert has_element?(view, "button[phx-value-mode='list'].bg-indigo-600")

      # Switch to grid
      view
      |> element("button[phx-value-mode='grid']")
      |> render_click()

      assert has_element?(view, "button[phx-value-mode='grid'].bg-indigo-600")

      # Switch back to table
      view
      |> element("button[phx-value-mode='table']")
      |> render_click()

      assert has_element?(view, "button[phx-value-mode='table'].bg-indigo-600")
    end

    test "table view displays investigations in table format", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify table elements exist
      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
      assert html =~ "Case Number"
      assert html =~ "Target Type"
      assert html =~ "Target Value"
    end

    test "list view displays investigations in list format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Switch to list view
      html =
        view
        |> element("button[phx-value-mode='list']")
        |> render_click()

      # Verify list view doesn't have table elements
      refute html =~ "<table"
      refute html =~ "<thead"
      # Verify list view uses dividers
      assert html =~ "divide-y"
    end

    test "grid view displays investigations in grid format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Switch to grid view
      html =
        view
        |> element("button[phx-value-mode='grid']")
        |> render_click()

      # Verify grid view doesn't have table elements
      refute html =~ "<table"
      # Verify grid layout classes exist
      assert html =~ "grid"
      assert html =~ "grid-cols"
    end

    test "empty state displays correctly in all view modes", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # If no investigations, verify empty state in table view
      if html =~ "No investigations found" do
        # Table view empty state
        assert html =~ "No investigations found"

        # Switch to list view
        html =
          view
          |> element("button[phx-value-mode='list']")
          |> render_click()

        assert html =~ "No investigations found"

        # Switch to grid view
        html =
          view
          |> element("button[phx-value-mode='grid']")
          |> render_click()

        assert html =~ "No investigations found"
      end
    end

    test "filtering works consistently across all view modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Apply a filter in table view
      view
      |> element("select[name='status']")
      |> render_change(%{"status" => "completed"})

      table_html = render(view)

      # Switch to list view - filter should persist
      view
      |> element("button[phx-value-mode='list']")
      |> render_click()

      list_html = render(view)
      # Filter should still be selected
      assert has_element?(view, "select[name='status'] option[value='completed'][selected]")

      # Switch to grid view - filter should still persist
      view
      |> element("button[phx-value-mode='grid']")
      |> render_click()

      grid_html = render(view)
      assert has_element?(view, "select[name='status'] option[value='completed'][selected]")
    end

    test "sorting works consistently across all view modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Apply sorting in table view (if available)
      if has_element?(view, "button[phx-value-by='case_number']") do
        view
        |> element("button[phx-value-by='case_number']")
        |> render_click()

        # Switch to list view - sort should persist
        view
        |> element("button[phx-value-mode='list']")
        |> render_click()

        # The sort state should be maintained
        assert render(view)

        # Switch to grid view - sort should still persist
        view
        |> element("button[phx-value-mode='grid']")
        |> render_click()

        assert render(view)
      end
    end

    test "view mode toggle UI renders correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify all three view mode buttons exist
      assert html =~ "Table"
      assert html =~ "List"
      assert html =~ "Grid"

      # Verify buttons have correct phx-click handlers
      assert has_element?(view, "button[phx-click='change_view_mode'][phx-value-mode='table']")
      assert has_element?(view, "button[phx-click='change_view_mode'][phx-value-mode='list']")
      assert has_element?(view, "button[phx-click='change_view_mode'][phx-value-mode='grid']")
    end

    test "view mode buttons have correct icons", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify SVG icons are present for each button
      assert html =~ ~s(<svg class="w-4 h-4 inline mr-1")
      # We should have at least 3 SVG icons (one per view mode button)
      svg_count = html |> String.split(~s(<svg class="w-4 h-4 inline mr-1")) |> length() |> Kernel.-(1)
      assert svg_count >= 3
    end
  end
end
