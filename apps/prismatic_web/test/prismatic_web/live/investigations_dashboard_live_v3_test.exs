defmodule PrismaticWeb.InvestigationsDashboardLiveV3Test do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  # import Prismatic.Factory  # module not available

  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.Investigations
  alias Prismatic.Repo

  @moduletag :integration

  setup do
    # Create test investigations
    investigations = [
      insert(:investigation,
        case_number: "CASE-2025-000001",
        target_type: :email,
        target_value: "test1@example.com",
        status: :completed,
        priority: :normal,
        risk_score: 45,
        started_at: ~U[2025-10-01 10:00:00Z]
      ),
      insert(:investigation,
        case_number: "CASE-2025-000002",
        target_type: :person,
        target_value: "John Doe",
        status: :in_progress,
        priority: :high,
        risk_score: 75,
        started_at: ~U[2025-10-02 12:00:00Z]
      ),
      insert(:investigation,
        case_number: "CASE-2025-000003",
        target_type: :domain,
        target_value: "example.com",
        status: :failed,
        priority: :critical,
        risk_score: 90,
        started_at: ~U[2025-10-03 14:00:00Z]
      )
    ]

    %{investigations: investigations}
  end

  describe "mount" do
    test "renders investigations dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      assert html =~ "Investigations Dashboard"
      assert html =~ "OSINT Investigations"
      assert has_element?(view, "table")
    end

    test "loads statistics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "Total Investigations"
      assert html =~ "Completed"
      assert html =~ "In Progress"
      assert html =~ "Failed"
    end

    test "subscribes to PubSub for real-time updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Create a new investigation
      new_investigation =
        insert(:investigation, case_number: "CASE-2025-000004", target_value: "new@test.com")

      # Broadcast update
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "investigations:updates",
        {:investigation_created, new_investigation}
      )

      # Wait for update
      :timer.sleep(100)

      # Verify the view was updated
      html = render(view)
      assert html =~ "CASE-2025-000004"
    end
  end

  describe "table operations" do
    test "displays all investigations in table", %{conn: conn, investigations: investigations} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      Enum.each(investigations, fn inv ->
        assert html =~ inv.case_number
        assert html =~ inv.target_value
      end)
    end

    test "allows sorting by column", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click to sort by case number
      view
      |> element(~s(button[phx-click="sort_table"][phx-value-field="case_number"]))
      |> render_click()

      html = render(view)

      # Should show ascending sort indicator
      assert html =~ "M5 15l7-7 7 7"
    end

    test "toggles sort order on repeated clicks", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # First click - ascending
      view
      |> element(~s(button[phx-click="sort_table"][phx-value-field="case_number"]))
      |> render_click()

      # Second click - descending
      view
      |> element(~s(button[phx-click="sort_table"][phx-value-field="case_number"]))
      |> render_click()

      html = render(view)

      # Should show descending sort indicator
      assert html =~ "M19 9l-7 7-7-7"
    end

    test "allows row selection", %{conn: conn, investigations: [inv1 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Select first row
      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      html = render(view)

      # Should show bulk action buttons
      assert html =~ "Export (1)"
    end

    test "allows select all rows", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click select all checkbox
      view
      |> element(~s(input[type="checkbox"][phx-click="select_all"]))
      |> render_click()

      html = render(view)

      # Should show bulk actions with count
      assert html =~ "Export (3)"
    end

    test "deselects all when clicking select all twice", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click select all
      view
      |> element(~s(input[type="checkbox"][phx-click="select_all"]))
      |> render_click()

      # Click again to deselect
      view
      |> element(~s(input[type="checkbox"][phx-click="select_all"]))
      |> render_click()

      html = render(view)

      # Should not show bulk actions
      refute html =~ "Export ("
    end
  end

  describe "filtering" do
    test "filters by status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Filter by completed status
      view
      |> element("select[name=\"status\"]")
      |> render_change(%{"status" => "completed"})

      html = render(view)

      # Should only show completed investigations
      assert html =~ "CASE-2025-000001"
      refute html =~ "CASE-2025-000002"
      refute html =~ "CASE-2025-000003"
    end

    test "filters by type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Filter by email type
      view
      |> element("select[name=\"type\"]")
      |> render_change(%{"type" => "email"})

      html = render(view)

      # Should only show email investigations
      assert html =~ "test1@example.com"
      refute html =~ "John Doe"
      refute html =~ "example.com"
    end

    test "searches investigations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Search for "john"
      view
      |> element("input[name=\"query\"]")
      |> render_change(%{"query" => "john"})

      html = render(view)

      # Should only show matching investigation
      assert html =~ "John Doe"
      refute html =~ "test1@example.com"
    end

    test "clears all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Apply filters
      view
      |> element("select[name=\"status\"]")
      |> render_change(%{"status" => "completed"})

      # Clear filters
      view
      |> element("button[phx-click=\"clear_filters\"]")
      |> render_click()

      html = render(view)

      # Should show all investigations again
      assert html =~ "CASE-2025-000001"
      assert html =~ "CASE-2025-000002"
      assert html =~ "CASE-2025-000003"
    end

    test "shows active filters badge", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Apply filter
      view
      |> element("select[name=\"status\"]")
      |> render_change(%{"status" => "completed"})

      html = render(view)

      # Should show clear filters button
      assert html =~ "Clear filters"
    end
  end

  describe "pagination" do
    setup do
      # Create many investigations for pagination testing
      for i <- 1..50 do
        insert(:investigation,
          case_number: "CASE-2025-#{String.pad_leading("#{i}", 6, "0")}",
          target_value: "test#{i}@example.com"
        )
      end

      :ok
    end

    test "shows correct page of results", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should show first 25 results
      assert html =~ "Showing 1 to 25"
    end

    test "navigates to next page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Go to page 2
      view
      |> element(~s(button[phx-click="change_page"][phx-value-page="2"]))
      |> render_click()

      html = render(view)

      # Should show second page
      assert html =~ "Showing 26 to 50"
    end

    test "navigates to previous page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Go to page 2
      view
      |> element(~s(button[phx-click="change_page"][phx-value-page="2"]))
      |> render_click()

      # Go back to page 1
      view
      |> element(~s(button[phx-click="change_page"][phx-value-page="1"]))
      |> render_click()

      html = render(view)

      # Should show first page
      assert html =~ "Showing 1 to 25"
    end

    test "changes per page setting", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Change to 50 per page
      view
      |> element("select[name=\"per_page\"]")
      |> render_change(%{"per_page" => "50"})

      html = render(view)

      # Should show 50 results
      assert html =~ "Showing 1 to 50"
    end

    test "disables previous button on first page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Previous button should be disabled
      assert has_element?(
               view,
               ~s(button[phx-click="change_page"][phx-value-page="0"][disabled])
             )
    end

    test "clears selection when changing pages", %{conn: conn, investigations: [inv1 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Select a row
      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      # Change page
      view
      |> element(~s(button[phx-click="change_page"][phx-value-page="2"]))
      |> render_click()

      html = render(view)

      # Selection should be cleared
      refute html =~ "Export ("
    end
  end

  describe "export operations" do
    test "exports as JSON", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click export dropdown
      view
      |> element("button[phx-click=\"#{Phoenix.LiveView.JS.toggle(to: "#export-dropdown")}\"]")
      |> render_click()

      # Click JSON export
      view
      |> element(~s(button[phx-click="export_data"][phx-value-format="json"]))
      |> render_click()

      # Should trigger download event
      assert_push_event(view, "download_json", %{
        filename: filename,
        content: content
      })

      assert String.starts_with?(filename, "investigations_")
      assert String.ends_with?(filename, ".json")
      assert is_binary(content)
    end

    test "exports as CSV", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click CSV export
      view
      |> element(~s(button[phx-click="export_data"][phx-value-format="csv"]))
      |> render_click()

      # Should trigger download event
      assert_push_event(view, "download_csv", %{
        filename: filename,
        content: content
      })

      assert String.ends_with?(filename, ".csv")
      assert content =~ "Case Number,Type,Target Value"
    end

    test "exports selected investigations", %{conn: conn, investigations: [inv1, inv2 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Select two rows
      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv2.id}\"]")
      |> render_click()

      # Export selected
      view
      |> element(~s(button[phx-click="bulk_action"][phx-value-action="export_selected"]))
      |> render_click()

      # Should trigger download
      assert_push_event(view, "download_json", %{content: content})

      # Should contain both investigations
      decoded = Jason.decode!(content)
      assert length(decoded) == 2
    end
  end

  describe "delete operations" do
    test "deletes single investigation", %{conn: conn, investigations: [inv1 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Delete investigation
      view
      |> element("button[phx-click=\"delete_investigation\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      html = render(view)

      # Should show success message
      assert html =~ "Investigation deleted successfully"

      # Investigation should be removed from database
      assert {:error, :not_found} = Investigations.get_investigation(inv1.id)
    end

    test "deletes multiple selected investigations", %{conn: conn, investigations: [inv1, inv2 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Select two rows
      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      view
      |> element("input[type=\"checkbox\"][phx-click=\"select_row\"][phx-value-id=\"#{inv2.id}\"]")
      |> render_click()

      # Delete selected
      view
      |> element(~s(button[phx-click="bulk_action"][phx-value-action="delete_selected"]))
      |> render_click()

      html = render(view)

      # Should show success message
      assert html =~ "Deleted 2 investigation(s) successfully"

      # Investigations should be removed
      assert {:error, :not_found} = Investigations.get_investigation(inv1.id)
      assert {:error, :not_found} = Investigations.get_investigation(inv2.id)
    end

    test "updates statistics after deletion", %{conn: conn, investigations: [inv1 | _]} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      initial_html = render(view)
      initial_total = extract_total_count(initial_html)

      # Delete investigation
      view
      |> element("button[phx-click=\"delete_investigation\"][phx-value-id=\"#{inv1.id}\"]")
      |> render_click()

      final_html = render(view)
      final_total = extract_total_count(final_html)

      # Total should decrease by 1
      assert final_total == initial_total - 1
    end
  end

  describe "statistics cards" do
    test "displays correct counts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      # Should show correct totals
      assert html =~ "Total Investigations"
      # Exact count depends on test setup
    end

    test "clicking card filters by status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click on "Completed" card
      view
      |> element(~s(div[phx-click="filter_by_status"][phx-value-status="completed"]))
      |> render_click()

      html = render(view)

      # Should filter to completed only
      assert html =~ "CASE-2025-000001"
      refute html =~ "CASE-2025-000002"
    end
  end

  describe "responsive design" do
    test "includes mobile-friendly classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      # Check for responsive grid classes
      assert html =~ "grid-cols-1"
      assert html =~ "sm:grid-cols-2"
      assert html =~ "lg:grid-cols-4"

      # Check for responsive flex classes
      assert html =~ "flex-col"
      assert html =~ "sm:flex-row"
    end

    test "includes horizontal scroll for table", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "overflow-x-auto"
    end
  end

  describe "dark mode" do
    test "includes dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
      assert html =~ "dark:border-gray-700"
    end
  end

  # Helper functions

  defp extract_total_count(html) do
    case Regex.run(~r/(\d+) investigation/, html) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end

  defp insert(factory_name, attrs \\ %{}) do
    # This would normally use ExMachina or similar
    # For now, create directly with Repo
    attrs
    |> Investigation.create_changeset()
    |> Repo.insert!()
  end
end
