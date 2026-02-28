defmodule SparklineWeb.App.SubscriptionLiveTest do
  use SparklineWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Sparkline.Auth
  alias Sparkline.Workspace

  setup do
    # Create a test user with a strong password and unique email
    unique_id = :rand.uniform(999_999_999)

    {:ok, user} =
      Auth.register_user(%{
        email: "test_#{unique_id}@example.com",
        password: "Password123!@#"
      })

    # Create a workspace for the user
    {:ok, workspace} =
      Workspace.create_workspace(user, %{
        name: "Test Workspace",
        slug: "test-workspace-#{unique_id}"
      })

    %{user: user, workspace: workspace}
  end

  describe "authentication" do
    test "redirects to login when not authenticated", %{conn: conn} do
      {:error, {:redirect, %{to: path}}} = live(conn, "/app/subscription")
      assert path == "/auth/log-in"
    end

    test "renders subscription page when authenticated", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, _view, html} = live(conn, "/app/subscription")

      assert html =~ "Subscription Management"
      assert html =~ "Current Plan"
      assert html =~ "Available Plans"
    end
  end

  describe "subscription display" do
    test "shows plan details when subscription exists", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, _view, html} = live(conn, "/app/subscription")

      # The mount function creates a free subscription automatically
      assert html =~ "Free Plan" || html =~ "analysis credits"
      assert html =~ "Manage Billing"
    end

    test "shows available plans", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, _view, html} = live(conn, "/app/subscription")

      # Check that plans are displayed
      assert html =~ "Available Plans"
      # At minimum we should see some plan names or pricing
      assert html =~ "Free" || html =~ "Starter" || html =~ "Professional" || html =~ "$"
    end
  end

  describe "user interactions" do
    test "manage billing button is clickable", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, view, _html} = live(conn, "/app/subscription")

      # Check that the manage billing button exists
      assert has_element?(view, "button", "Manage Billing")
    end

    test "change plan buttons exist for available plans", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, view, html} = live(conn, "/app/subscription")

      # Should have buttons for changing plans
      assert html =~ "phx-click=\"change_plan\"" ||
               has_element?(view, "[phx-click='change_plan']")
    end
  end

  # Helper function to log in a user
  defp log_in_user(conn, user) do
    token = Sparkline.Auth.generate_user_session_token(user)

    conn
    |> init_test_session(%{})
    |> put_session(:user_token, token)
  end
end
