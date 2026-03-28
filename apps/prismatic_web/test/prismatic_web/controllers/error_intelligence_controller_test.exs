defmodule PrismaticWeb.ErrorIntelligenceControllerTest do
  use PrismaticWeb.ConnCase

  describe "POST /api/error-intelligence/ingest" do
    test "accepts valid batch of events", %{conn: conn} do
      events = [
        %{"message" => "TypeError: x is not a function", "source" => "frontend_js"},
        %{"message" => "503 Service Unavailable", "source" => "network"}
      ]

      conn = post(conn, ~p"/api/error-intelligence/ingest", %{"events" => events})
      assert json_response(conn, 200)["status"] == "ok"
      assert json_response(conn, 200)["accepted"] == 2
    end

    test "rejects missing events field", %{conn: conn} do
      conn = post(conn, ~p"/api/error-intelligence/ingest", %{"invalid" => "payload"})
      assert json_response(conn, 400)["error"] == "invalid_payload"
    end

    test "limits batch size to 50", %{conn: conn} do
      events = for i <- 1..60, do: %{"message" => "error #{i}", "source" => "frontend_js"}

      conn = post(conn, ~p"/api/error-intelligence/ingest", %{"events" => events})
      response = json_response(conn, 200)
      assert response["accepted"] <= 50
    end
  end
end
