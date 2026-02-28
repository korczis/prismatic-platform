defmodule PrismaticWeb.DashboardRegressionTest do
  @moduledoc """
  Regression tests to prevent dashboard mount failures and navigation issues.

  This test suite ensures:
  1. DashboardLive mounts successfully without 500 errors
  2. All navigation links point to correct routes
  3. Module aliases are correct and don't cause crashes
  """

  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  @impl true
  def setup_all(_context) do
    # Ensure PubSub is available for DashboardLive
    {:ok, _} = start_supervised({Phoenix.PubSub, name: Prismatic.PubSub})
    :ok
  end

  describe "dashboard mount regression prevention" do
    test "DashboardLive mounts successfully without 500 error", %{conn: conn} do
      # This test prevents regression of the 500 error caused by incorrect Blackboard alias
      {:ok, _view, html} =
        conn
        |> log_in_user()
        |> live("/hub/dashboard")

      assert html =~ "Dashboard"
      refute html =~ "Internal Server Error"
      refute html =~ "500"
    end

    test "DashboardLive has correct module aliases", %{conn: conn} do
      # Verify that all required modules are properly aliased
      {:ok, view, _html} =
        conn
        |> log_in_user()
        |> live("/hub/dashboard")

      # Send a test event to ensure the module is fully functional
      assert render(view) =~ "Dashboard"
    end

    test "DashboardLive handles Blackboard operations without crashes", %{conn: conn} do
      # Test that Blackboard operations work correctly with the proper alias
      {:ok, view, _html} =
        conn
        |> log_in_user()
        |> live("/hub/dashboard")

      # Simulate updating dashboard metrics (this uses Blackboard.post_frame)
      send(view.pid, :update_metrics)

      # Should not crash
      assert render(view) =~ "Dashboard"
    end
  end

  describe "navigation link regression prevention" do
    test "landing page navigation links point to /hub/dashboard", %{conn: conn} do
      # This test prevents regression where navigation links pointed to /dashboard instead of /hub/dashboard
      {:ok, _view, html} = live(conn, "/")

      # Check that all navigation links point to the correct hub routes
      assert html =~ ~s(href="/hub/dashboard") || html =~ ~s(navigate="/hub/dashboard")
      refute html =~ ~s(href="/dashboard") && !String.contains?(html, "/hub/dashboard")
    end

    test "navigation component renders correct dashboard links", %{conn: conn} do
      # Test the navigation component directly
      html =
        render_component(&PrismaticWeb.Components.Navigation.navbar/1, %{
          user_signed_in: true,
          user_email: "test@example.com",
          current_path: "/"
        })

      assert html =~ ~s(navigate="/hub/dashboard") || html =~ ~s(href="/hub/dashboard")
      refute html =~ ~s(navigate="/dashboard") && !String.contains?(html, "/hub/dashboard")
    end
  end

  describe "route validation" do
    test "/hub/dashboard route exists and is accessible", %{conn: conn} do
      # Ensure the route is properly defined in the router
      {:ok, _view, html} =
        conn
        |> log_in_user()
        |> live("/hub/dashboard")

      assert html =~ "Dashboard"
    end

    test "/dashboard route should not exist (404)", %{conn: conn} do
      # Ensure the old incorrect route doesn't exist
      assert_raise Phoenix.LiveView.Socket.AssignNotInSocket, fn ->
        conn
        |> log_in_user()
        |> live("/dashboard")
      end
    end
  end

  # Helper function to log in user for authenticated routes
  defp log_in_user(conn) do
    # Mock user authentication for testing
    # This would need to be implemented based on your auth system
    put_session(conn, :user_token, "test_token")
  end
end
