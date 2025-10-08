defmodule PrismaticWeb.Apps.AppLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.AppsFixtures

  alias PrismaticWeb.Apps

  @create_attrs %{
    slug: "test-app",
    name: "Test App",
    summary: "A test application",
    description: "A detailed description of the test application",
    route: "/test-app",
    capabilities: ["ops", "analytics"],
    classification_level: "public",
    tags: ["test", "demo"],
    config: %{"feature_flag" => true, "timeout" => 30}
  }

  defp create_app(_) do
    user = user_fixture()
    app = app_fixture(user, @create_attrs)
    %{app: app, user: user}
  end

  describe "Show" do
    setup [:create_app]

    test "displays app details", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ app.name
      assert html =~ app.summary
      assert html =~ app.description
      assert html =~ app.version
      assert html =~ app.route
    end

    test "displays app capabilities", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      for capability <- app.capabilities do
        assert html =~ String.capitalize(capability)
      end
    end

    test "displays app tags", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      for tag <- app.tags do
        assert html =~ tag
      end
    end

    test "displays app configuration", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ "Configuration"
      assert html =~ "Feature_flag"
      assert html =~ "Enabled"
      assert html =~ "Timeout"
    end

    test "displays usage metrics", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ "Usage Metrics"
      assert html =~ "Total Uses"
      assert html =~ "Success Rate"
      assert html =~ to_string(app.usage_count)
    end

    test "displays status and health badges", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ String.capitalize(app.status)
      assert html =~ String.capitalize(app.health_status)
      assert html =~ String.upcase(app.classification_level)
    end

    test "shows breadcrumb navigation", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ "Home"
      assert html =~ "Apps"
      assert html =~ app.name
    end

    test "launches app and records usage", %{conn: conn, app: app, user: user} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      initial_usage = app.usage_count

      assert show_live
             |> element("button[phx-click=launch_app]")
             |> render_click()

      # Should redirect to app route
      assert_redirect(show_live, app.route)

      # Verify usage was recorded
      {:ok, updated_app} = Apps.get_app(user, app.id)
      assert updated_app.usage_count == initial_usage + 1
    end

    test "refreshes app data", %{conn: conn, app: app} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      assert has_element?(show_live, "button[phx-click=refresh]")

      show_live
      |> element("button[phx-click=refresh]")
      |> render_click()

      assert render(show_live) =~ app.name
    end

    test "redirects when app not found", %{conn: conn} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/nonexistent-app")

      assert_redirect(show_live, ~p"/apps")
      assert Phoenix.Flash.get(show_live.assigns.flash, :error) =~ "App not found"
    end
  end

  describe "Real-time updates" do
    setup [:create_app]

    test "receives app update notifications", %{conn: conn, app: app, user: user} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      # Update the app
      {:ok, updated_app} = Apps.update_app(user, app, %{name: "Updated App Name"})

      # Should receive the update and display the new name
      assert render(show_live) =~ updated_app.name
      refute render(show_live) =~ app.name
    end

    test "redirects when app is deleted", %{conn: conn, app: app, user: user} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      # Delete the app
      {:ok, _deleted_app} = Apps.delete_app(user, app)

      # Should redirect to apps index
      assert_redirect(show_live, ~p"/apps")
    end

    test "receives health status updates", %{conn: conn, app: app, user: user} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      # Update app health
      {:ok, updated_app} = Apps.update_app_health(user, app, "unhealthy")

      # Should receive the update and display new health status
      assert render(show_live) =~ "Unhealthy"
    end

    test "receives metrics updates", %{conn: conn, app: app, user: user} do
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

      # Update app metrics
    end

    {:ok, updated_app} = Apps.update_app_metrics(user, app, %{usage_count: 100})

    # Should receive the update and display new metrics
    assert render(show_live) =~ "100"
  end

  test "receives usage recording updates", %{conn: conn, app: app, user: user} do
    {:ok, show_live, _html} = live(conn, ~p"/apps/#{app.slug}")

    initial_usage = app.usage_count

    # Record usage from another source
    {:ok, updated_app} = Apps.record_app_usage(user, app)

    # Should receive the update and display new usage count
    assert render(show_live) =~ to_string(initial_usage + 1)
  end

  describe "Security and permissions" do
    setup [:create_app]

    test "prevents access to unauthorized apps", %{conn: conn, user: user} do
      # Create a secret app
      {:ok, secret_app} =
        Apps.register_app(
          user,
          Map.merge(@create_attrs, %{
            slug: "secret-app",
            name: "Secret App",
            route: "/secret-app",
            classification_level: "secret"
          })
        )

      # Assuming test user doesn't have secret clearance
      {:ok, show_live, _html} = live(conn, ~p"/apps/#{secret_app.slug}")

      assert_redirect(show_live, ~p"/apps")
      assert Phoenix.Flash.get(show_live.assigns.flash, :error) =~ "permission"
    end

    test "shows authentication requirement", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      if app.requires_auth do
        assert html =~ "Authentication required"
      end
    end
  end

  describe "App information display" do
    setup [:create_app]

    test "displays app metadata correctly", %{conn: conn, app: app} do
      {:ok, _show_live, html} = live(conn, ~p"/apps/#{app.slug}")

      assert html =~ "Information"
      assert html =~ "Version"
      assert html =~ app.version
      assert html =~ "Route"
      assert html =~ app.route
      assert html =~ "Created"
      assert html =~ "Last Updated"
    end

    test "displays health check information when available", %{conn: conn, app: app, user: user} do
      # Update health check timestamp
      {:ok, updated_app} = Apps.update_app_health(user, app, "healthy")

      {:ok, _show_live, html} = live(conn, ~p"/apps/#{updated_app.slug}")

      assert html =~ "Last Health Check"
    end

    test "handles apps without optional fields", %{conn: conn, user: user} do
      minimal_app =
        app_fixture(user, %{
          slug: "minimal-app",
          name: "Minimal App",
          route: "/minimal-app",
          capabilities: ["ops"],
          classification_level: "public"
        })

      {:ok, _show_live, html} = live(conn, ~p"/apps/#{minimal_app.slug}")

      assert html =~ minimal_app.name
      # Should handle missing summary, description, etc. gracefully
    end
  end
end
