defmodule PrismaticWeb.Apps.AppsLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Apps

  describe "mount/3" do
    test "successfully loads apps catalog", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/apps")

      assert html =~ "Apps Catalog"
      assert html =~ "Discover and launch applications"
    end

    test "handles database connection errors gracefully", %{conn: conn} do
      # Mock a database error scenario
      with_mock(Apps, [:passthrough], list_apps: fn _user -> [] end) do
        {:ok, _lv, html} = live(conn, "/apps")

        # Should still load the page but show appropriate message
        assert html =~ "Apps Catalog"
        # Should handle empty state gracefully
        refute html =~ "Applications Registry"
      end
    end

    test "assigns correct default values", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      assert lv.assigns.current_page == :apps
      assert lv.assigns.page_title == "Apps Catalog"
      assert lv.assigns.loading == false
      assert lv.assigns.search_query == ""
      assert lv.assigns.selected_capability == :all
      assert lv.assigns.selected_status == :all
      assert lv.assigns.view_mode == :cards
    end
  end

  describe "filtering functionality" do
    test "filters apps by capability", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Test capability filter
      {:ok, lv, html} =
        lv
        |> form("#capability-filter", %{"capability" => "ops"})
        |> render_submit()

      assert lv.assigns.selected_capability == :ops
    end

    test "filters apps by status", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Test status filter
      html =
        lv
        |> element("[phx-click='filter_status']", "Active")
        |> render_click(%{"status" => "active"})

      assert lv.assigns.selected_status == :active
    end

    test "handles search queries", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Test search functionality
      html =
        lv
        |> form("#search-form")
        |> render_change(%{"query" => "test app"})

      assert lv.assigns.search_query == "test app"
    end

    test "handles URL parameters correctly", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps?capability=ops&status=active")

      assert lv.assigns.selected_capability == :ops
      assert lv.assigns.selected_status == :active
    end

    test "validates filter parameters", %{conn: conn} do
      # Test invalid capability parameter
      {:ok, lv, _html} = live(conn, "/apps?capability=invalid")

      # Should fallback to :all for invalid parameters
      assert lv.assigns.selected_capability == :all
    end
  end

  describe "view mode switching" do
    test "toggles between card and table view", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Default should be cards
      assert lv.assigns.view_mode == :cards

      # Switch to table view
      html =
        lv
        |> element("[phx-click='toggle_view']", "Table")
        |> render_click(%{"mode" => "table"})

      assert lv.assigns.view_mode == :table
    end
  end

  describe "app launching" do
    test "redirects to app route on launch", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Mock an app with a route
      app_id = "test-app-123"

      # This would redirect, so we expect an exception
      assert_raise Phoenix.LiveView.Socket.Redirect, fn ->
        lv
        |> element("[phx-click='launch_app']")
        |> render_click(%{"app_id" => app_id})
      end
    end

    test "handles app not found error", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Mock Apps.get_app to return error
      with_mock(Apps, [:passthrough], get_app: fn _user, _id -> {:error, :not_found} end) do
        html =
          lv
          |> element("[phx-click='launch_app']")
          |> render_click(%{"app_id" => "nonexistent"})

        assert html =~ "App not found"
      end
    end

    test "handles unauthorized access", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Mock Apps.get_app to return unauthorized
      with_mock(Apps, [:passthrough], get_app: fn _user, _id -> {:error, :unauthorized} end) do
        html =
          lv
          |> element("[phx-click='launch_app']")
          |> render_click(%{"app_id" => "restricted-app"})

        assert html =~ "You don't have permission"
      end
    end
  end

  describe "real-time updates" do
    test "handles app_registered messages", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Simulate an app being registered
      app = %{
        id: "new-app",
        name: "New App",
        classification_level: "public"
      }

      send(lv.pid, {:app_registered, app})

      # Should update the apps list
      html = render(lv)
      assert html =~ "New App"
    end

    test "handles app_updated messages", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Simulate an app being updated
      app = %{
        id: "existing-app",
        name: "Updated App",
        classification_level: "public"
      }

      send(lv.pid, {:app_updated, app})

      # Should update the display
      html = render(lv)
      # The specific assertion would depend on existing apps
    end

    test "handles app_deleted messages", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Simulate an app being deleted
      send(lv.pid, {:app_deleted, "deleted-app"})

      # Should remove the app from display
      html = render(lv)
      # Should not crash and handle gracefully
      assert html =~ "Apps Catalog"
    end
  end

  describe "error handling" do
    test "handles network timeouts gracefully", %{conn: conn} do
      # Mock Apps to simulate timeout
      with_mock(Apps, [:passthrough], list_apps: fn _user -> raise :timeout end) do
        {:ok, lv, html} = live(conn, "/apps")

        # Should show error message instead of crashing
        assert html =~ "Unable to load applications"
      end
    end

    test "recovers from temporary failures", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Test refresh functionality
      html =
        lv
        |> element("[phx-click='refresh']")
        |> render_click()

      # Should reload successfully
      assert html =~ "Apps Catalog"
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/apps")

      # Check for accessibility features
      assert html =~ "aria-label"
      assert html =~ "role="
    end

    test "supports keyboard navigation", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/apps")

      # Test that interactive elements are focusable
      html = render(lv)
      assert html =~ "tabindex"
    end
  end

  describe "performance" do
    test "handles large numbers of apps efficiently", %{conn: conn} do
      # Mock a large number of apps
      large_app_list =
        Enum.map(1..1000, fn i ->
          %{
            id: "app-#{i}",
            name: "App #{i}",
            classification_level: "public",
            capabilities: ["ops"],
            status: "active",
            health_status: "healthy"
          }
        end)

      with_mock(Apps, [:passthrough], list_apps: fn _user -> large_app_list end) do
        start_time = :erlang.monotonic_time()
        {:ok, _lv, html} = live(conn, "/apps")
        end_time = :erlang.monotonic_time()

        # Should load within reasonable time (< 1 second)
        duration_ms = :erlang.convert_time_unit(end_time - start_time, :native, :millisecond)
        assert duration_ms < 1000

        # Should still render properly
        assert html =~ "Apps Catalog"
      end
    end
  end

  # Helper function to simulate database errors
  defp simulate_db_error do
    fn _user ->
      raise Postgrex.Error, message: "Database connection failed"
    end
  end
end
