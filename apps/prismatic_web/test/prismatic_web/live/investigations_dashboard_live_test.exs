defmodule PrismaticWeb.InvestigationsDashboardLiveTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  # NOTE: These tests use REAL data from data/cases/investigations/
  # No mocks, no stubs - only functional tests with actual filesystem data
  @moduletag :live_view_test
  @moduletag :filesystem_integration
  @moduletag :skip  # Skip until investigation data exists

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
end
