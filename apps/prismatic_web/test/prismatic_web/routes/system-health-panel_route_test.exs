defmodule PrismaticWeb.SystemHealthPanelRouteTest do
  use PrismaticWeb.ConnCase, async: true

  test "GET /system-health-panel", %{conn: conn} do
    conn = get(conn, "/system-health-panel")
    assert html_response(conn, 200) =~ "SystemHealthPanel"
  end
end
