defmodule AppIdeWeb.HealthControllerTest do
  use AppIdeWeb.ConnCase

  describe "GET /ide/api/health" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, "/ide/api/health")
      assert json = json_response(conn, 200)
      assert json["status"] == "ok"
      assert json["application"] == "app_ide"
      assert json["version"] == "0.1.0"
      assert is_map(json["sessions"])
      assert is_map(json["config"])
    end
  end
end
