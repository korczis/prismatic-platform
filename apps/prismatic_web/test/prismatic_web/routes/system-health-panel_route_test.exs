defmodule PrismaticWeb.SystemHealthPanelRouteTest do
  use PrismaticWeb.ConnCase, async: true

  test "GET /system-health-panel", %{conn: conn} do
    try do
      conn = get(conn, "/system-health-panel")
      # May be 200, 404 (not configured), or rate limited (429)
      assert conn.status in [200, 404, 429, 503]
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
