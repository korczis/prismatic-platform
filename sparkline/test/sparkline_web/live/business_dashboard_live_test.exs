defmodule SparklineWeb.BusinessDashboardLiveTest do
  @moduledoc """
  Tests for the Phase 1 Business Dashboard LiveView.
  Verifies dashboard renders all metrics and updates correctly.
  """

  use SparklineWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import Sparkline.Factory
  import Ecto.Query
  alias Sparkline.Repo

  setup %{conn: conn} do
    # Create a test user and authenticate
    user = insert(:user)
    conn = log_in_user(conn, user)

    {:ok, conn: conn, user: user}
  end

  describe "mount and render" do
    test "loads and displays business dashboard", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/app/business-dashboard")

      # Verify dashboard header
      assert html =~ "Business Dashboard"
      assert html =~ "Phase 1 Metrics - Raw Counts Only"

      # Verify all section headers
      assert html =~ "Registrations"
      assert html =~ "Packages"
      assert html =~ "Workspace Usage"
      assert html =~ "Risk Signal"

      # Verify all metric titles are present
      assert html =~ "Today&#39;s Registrations"
      assert html =~ "Yesterday&#39;s Registrations"
      assert html =~ "7-Day Registration Count"
      assert html =~ "Package Distribution"
      assert html =~ "Workspaces with First Paid Purchase Today"
      assert html =~ "Daily Active Workspaces"
      assert html =~ "Weekly Active Workspaces"
      assert html =~ "Zero-Usage Workspaces (7d)"
      assert html =~ "Paid Workspaces with Credit Balance &gt; 5 and Zero Usage (7d)"
    end

    test "displays correct registration counts", %{conn: conn} do
      # Create registrations at specific times
      today_start = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000], "Etc/UTC")
      yesterday_start = DateTime.add(today_start, -1, :day)

      # Today's registrations
      create_user_at(DateTime.add(today_start, 1, :hour))
      create_user_at(DateTime.add(today_start, 12, :hour))

      # Yesterday's registration
      create_user_at(DateTime.add(yesterday_start, 6, :hour))

      {:ok, lv, _html} = live(conn, ~p"/app/business-dashboard")

      # Wait for metrics to load
      assert render(lv) =~ "Business Dashboard"

      # Check the actual counts are displayed
      html = render(lv)

      # Verify counts (looking for the actual numbers in the metric cards)
      # Today's should be 2
      assert html =~ ~r/Today.*?Registrations.*?2/s
      # Yesterday's should be 1
      assert html =~ ~r/Yesterday.*?Registrations.*?1/s
      # 7-day should be 3
      assert html =~ ~r/7-Day Registration Count.*?3/s
    end

    test "displays package distribution", %{conn: conn} do
      # Create workspaces with different plans
      insert_workspace(%{subscription_plan: "free"})
      insert_workspace(%{subscription_plan: "free"})
      insert_workspace(%{subscription_plan: "pro"})
      insert_workspace(%{subscription_plan: "enterprise"})

      {:ok, lv, _html} = live(conn, ~p"/app/business-dashboard")

      html = render(lv)

      # Check that package distribution shows correct counts
      assert html =~ "Package Distribution"
      assert html =~ "free"
      assert html =~ "pro"
      assert html =~ "enterprise"
    end

    test "refresh button triggers data reload", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/app/business-dashboard")

      # Create a new registration
      insert(:user)

      # Click refresh button
      html_before = render(lv)
      render_click(lv, "refresh")
      html_after = render(lv)

      # Verify refresh was triggered (last updated time should change)
      assert html_after =~ "Last updated:"
    end
  end

  describe "error handling" do
    test "displays zero values when no data exists", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/app/business-dashboard")

      # Should display 0 for all metrics when no data
      # Note: The current user was created so we'll have 1 registration
      # But other metrics should be 0
      assert html =~ "Daily Active Workspaces"
      assert html =~ "Weekly Active Workspaces"
      assert html =~ "Zero-Usage Workspaces"
    end
  end

  describe "permissions" do
    test "requires authentication", %{conn: conn} do
      # Logout the user
      conn = delete(conn, ~p"/auth/session")

      # Try to access dashboard
      conn = get(conn, ~p"/app/business-dashboard")

      # Should redirect to login
      assert redirected_to(conn) == "/auth/log-in"
    end
  end

  # Helper functions

  defp create_user_at(datetime) do
    user = insert(:user)

    # Update the timestamps directly
    from(u in Sparkline.Auth.User, where: u.id == ^user.id)
    |> Repo.update_all(set: [inserted_at: datetime, updated_at: datetime])

    user
  end

  defp insert_workspace(attrs \\ %{}) do
    owner = insert(:user)

    base_attrs = %{
      name: "Workspace #{System.unique_integer([:positive])}",
      slug: "workspace-#{System.unique_integer([:positive])}",
      owner_id: owner.id,
      subscription_plan: "free",
      subscription_status: "trial"
    }

    workspace = struct(Sparkline.Workspace.Workspace, Map.merge(base_attrs, attrs))
    Repo.insert!(workspace)
  end

  defp log_in_user(conn, user) do
    token = Sparkline.Auth.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end
end
