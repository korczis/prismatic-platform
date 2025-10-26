defmodule PrismaticWeb.SystemHealthPanelLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  # Use shared test authentication helper from ConnCase for protected route
  setup [:register_and_log_in_user]

  describe "SystemHealthPanelLive" do
    test "renders page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system-health-panel")

      assert html =~ "System Health Panel"
    end

    test "handles refresh event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system-health-panel")

      assert render_click(view, "refresh") =~ "System Health Panel"
    end
  end
end
