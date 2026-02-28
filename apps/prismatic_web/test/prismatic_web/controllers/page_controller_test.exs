defmodule PrismaticWeb.PageControllerTest do
  use PrismaticWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    response = html_response(conn, 200)
    assert response =~ "Prismatic Storage Platform"
    assert response =~ "Unified Storage"
  end
end
