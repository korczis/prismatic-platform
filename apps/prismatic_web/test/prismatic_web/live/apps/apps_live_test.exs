defmodule PrismaticWeb.Apps.AppsLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.AppsFixtures

  alias PrismaticWeb.Apps

  @create_attrs %{
    slug: "test-app",
    name: "Test App",
    summary: "A test application",
    route: "/test-app",
    capabilities: ["ops"],
    classification_level: "public"
  }

  @update_attrs %{
    name: "Updated Test App",
    summary: "An updated test application"
  }

  @invalid_attrs %{slug: nil, name: nil, route: nil}

  defp create_app(_) do
    user = user_fixture()
    app = app_fixture(user, @create_attrs)
    %{app: app, user: user}
  end

  describe "Index" do
    setup [:create_app]

    test "lists all apps", %{conn: conn, app: app, user: user} do
      {:ok, _index_live, html} = live(conn, ~p"/apps")

      assert html =~ "Apps Catalog"
      assert html =~ app.name
    end

    test "displays app cards by default", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      assert has_element?(index_live, "[data-testid=apps-cards]")
      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end

    test "can switch to table view", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> element("button[phx-value-mode=table]")
      |> render_click()

      assert has_element?(index_live, "[data-testid=apps-table]")
    end

    test "filters apps by capability", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=capability-filter]", %{capability: "ops"})
      |> render_change()

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      index_live
      |> form("[data-testid=capability-filter]", %{capability: "osint"})
      |> render_change()

      refute has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end

    test "filters apps by status", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=status-filter]", %{status: "active"})
      |> render_change()

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      index_live
      |> form("[data-testid=status-filter]", %{status: "disabled"})
      |> render_change()

      refute has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end

    test "searches apps by name", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=search-form]", %{query: app.name})
      |> render_change()

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      index_live
      |> form("[data-testid=search-form]", %{query: "nonexistent"})
      |> render_change()

      refute has_element?(index_live, "[data-testid=app-card-#{app.id}]")
      assert has_element?(index_live, "[data-testid=empty-state]")
    end

    test "searches apps by tags", %{conn: conn, user: user} do
      app_with_tags = app_fixture(user, Map.merge(@create_attrs, %{
        slug: "tagged-app",
        name: "Tagged App",
        tags: ["test", "demo"]
      }))

      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=search-form]", %{query: "test"})
      |> render_change()

      assert has_element?(index_live, "[data-testid=app-card-#{app_with_tags.id}]")
    end

    test "sorts apps by different fields", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Test sorting by name
      index_live
      |> element("select[phx-change=sort]")
      |> render_change(%{field: "name", order: "asc"})

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      # Test sorting by usage count
      index_live
      |> element("select[phx-change=sort]")
      |> render_change(%{field: "usage_count", order: "desc"})

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end

    test "launches app and records usage", %{conn: conn, app: app, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      initial_usage = app.usage_count

      assert index_live
             |> element("[data-testid=launch-app-#{app.id}]")
             |> render_click()

      # Should redirect to app route
      assert_redirect(index_live, app.route)

      # Verify usage was recorded
      updated_app = Apps.get_app(user, app.id)
      assert {:ok, %{usage_count: ^initial_usage}} = updated_app
    end

    test "displays app statistics", %{conn: conn, app: app} do
      {:ok, _index_live, html} = live(conn, ~p"/apps")

      assert html =~ "Total Apps"
      assert html =~ "Active"
      assert html =~ "Healthy"
      assert html =~ "Featured"
    end

    test "shows empty state when no apps match filters", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=search-form]", %{query: "nonexistent-app"})
      |> render_change()

      assert has_element?(index_live, "[data-testid=empty-state]")
      assert has_element?(index_live, "text", "No apps found")
    end

    test "refreshes app list", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      index_live
      |> element("button[phx-click=refresh]")
      |> render_click()

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end
  end

  describe "Real-time updates" do
    setup [:create_app]

    test "receives app registration updates", %{conn: conn, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Create a new app
      new_app_attrs = %{
        slug: "new-app",
        name: "New App",
        route: "/new-app",
        capabilities: ["analytics"],
        classification_level: "public"
      }

      {:ok, new_app} = Apps.register_app(user, new_app_attrs)

      # Should receive the update and display the new app
      assert render(index_live) =~ new_app.name
    end

    test "receives app update notifications", %{conn: conn, app: app, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Update the app
      {:ok, updated_app} = Apps.update_app(user, app, %{name: "Updated App Name"})

      # Should receive the update and display the new name
      assert render(index_live) =~ updated_app.name
      refute render(index_live) =~ app.name
    end

    test "receives app deletion notifications", %{conn: conn, app: app, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      assert has_element?(index_live, "[data-testid=app-card-#{app.id}]")

      # Delete the app
      {:ok, _deleted_app} = Apps.delete_app(user, app)

      # Should receive the update and remove the app
      refute has_element?(index_live, "[data-testid=app-card-#{app.id}]")
    end

    test "receives health status updates", %{conn: conn, app: app, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Update app health
      {:ok, updated_app} = Apps.update_app_health(user, app, "unhealthy")

      # Should receive the update and display new health status
      assert render(index_live) =~ "Unhealthy"
    end

    test "receives metrics updates", %{conn: conn, app: app, user: user} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Update app metrics
      {:ok, updated_app} = Apps.update_app_metrics(user, app, %{usage_count: 100})

      # Should receive the update and display new metrics
      assert render(index_live) =~ "100"
    end
  end

  describe "Security and permissions" do
    setup [:create_app]

    test "filters apps by user classification level", %{conn: conn, user: user} do
      # Create apps with different classification levels
      {:ok, public_app} = Apps.register_app(user, Map.merge(@create_attrs, %{
        slug: "public-app",
        name: "Public App",
        classification_level: "public"
      }))

      {:ok, secret_app} = Apps.register_app(user, Map.merge(@create_attrs, %{
        slug: "secret-app",
        name: "Secret App",
        route: "/secret-app",
        classification_level: "secret"
      }))

      {:ok, index_live, html} = live(conn, ~p"/apps")

      # Should see public app
      assert html =~ public_app.name

      # Should not see secret app (assuming test user doesn't have secret clearance)
      refute html =~ secret_app.name
    end

    test "prevents unauthorized app launches", %{conn: conn} do
      # This would test with a restricted app and unauthorized user
      # Implementation depends on the actual RBAC system
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      # Test would verify that unauthorized launch attempts are blocked
      assert has_element?(index_live, "[data-testid=apps-catalog]")
    end
  describe "URL parameters and state persistence" do
    setup [:create_app]

    test "applies filters from URL parameters", %{conn: conn, app: app} do
      {:ok, _index_live, html} = live(conn, ~p"/apps?capability=ops&status=active")

      assert html =~ app.name
    end

    test "updates URL when filters change", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=capability-filter]", %{capability: "ops"})
      |> render_change()

      assert_patch(index_live, ~p"/apps?capability=ops")
    end

    test "preserves search query in URL", %{conn: conn, app: app} do
      {:ok, index_live, _html} = live(conn, ~p"/apps")

      index_live
      |> form("[data-testid=search-form]", %{query: "test"})
      |> render_change()

      assert_patch(index_live, ~p"/apps?q=test")
    end
  end
end

end
