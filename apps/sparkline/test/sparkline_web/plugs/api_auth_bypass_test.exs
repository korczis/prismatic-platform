defmodule SparklineWeb.Plugs.ApiAuthBypassTest do
  @moduledoc """
  Tests to ensure dev-only API bypass works correctly and is properly disabled in test/prod.
  """
  use SparklineWeb.ConnCase

  describe "dev bypass security" do
    test "bypass is disabled in test environment", %{conn: conn} do
      # This should always be false in test environment
      refute Application.get_env(:sparkline, :dev_api_bypass)
    end

    test "returns 401 without auth in test environment", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> post("/api/v1/analyze", %{content: "test"})

      assert json_response(conn, 401)["error"]["message"] =~ "Missing API key"
    end
  end
end
