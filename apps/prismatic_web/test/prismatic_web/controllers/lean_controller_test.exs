defmodule PrismaticWeb.LeanControllerTest do
  use PrismaticWeb.ConnCase, async: true

  test "POST /api/lean/run with valid code", %{conn: conn} do
    code = "theorem hello_world : 2 + 2 = 4 := rfl"
    conn = post(conn, "/api/lean/run", %{"code" => code})
    assert json_response(conn, 200)["output"] != nil
  end

  test "POST /api/lean/run with invalid code", %{conn: conn} do
    code = "this is not valid lean code"
    conn = post(conn, "/api/lean/run", %{"code" => code})
    assert json_response(conn, 400)["error"] != nil
  end
end
