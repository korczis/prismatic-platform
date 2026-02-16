defmodule PrismaticWeb.SystemHealthPanelLiveTestHyphenated do
  @moduledoc false
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "System-health-panelLive" do
    test "renders page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system-health-panel")

      assert html =~ "System-health-panel"
    end

    test "handles refresh event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system-health-panel")

      assert render_click(view, "refresh") =~ "System-health-panel"
    end
  end
end
