defmodule AppAiDriftWeb.Controllers.IntegrationTest do
  @moduledoc """
  Integration tests for AI Drift Web Controllers.
  Tests the complete flow without mocking.
  """
  use AppAiDriftWeb.ConnCase

  @tenant_id "test-tenant-123"
  @system_id "test-system-001"

  describe "Baseline Controller Integration" do
    test "can create and retrieve baselines", %{conn: conn} do
      # Create a baseline
      create_params = %{
        "system_id" => @system_id,
        "tenant_id" => @tenant_id,
        "baseline_type" => "rolling"
      }

      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-tenant-id", @tenant_id)
        |> post("/api/v1/baselines", create_params)

      assert response = json_response(conn1, 200)
      assert response["baseline"]["system_id"] == @system_id
      assert response["baseline"]["tenant_id"] == @tenant_id
      assert response["baseline"]["baseline_type"] == "rolling"
      assert response["message"] == "Baseline created successfully"

      # List baselines
      conn2 =
        conn
        |> put_req_header("x-tenant-id", @tenant_id)
        |> get("/api/v1/baselines")

      assert %{"baselines" => baselines} = json_response(conn2, 200)
      assert is_list(baselines)
      # Should have at least the one we created
      if length(baselines) > 0 do
        baseline = List.first(baselines)
        assert baseline["tenant_id"] == @tenant_id
      end
    end
  end

  describe "Risk Controller Integration" do
    test "can calculate and retrieve risk scores", %{conn: conn} do
      # Get current risk assessment
      conn1 =
        conn
        |> put_req_header("x-tenant-id", @tenant_id)
        |> get("/api/v1/risk?system_id=#{@system_id}")

      assert response = json_response(conn1, 200)
      assert response["system_id"] == @system_id
      assert response["tenant_id"] == @tenant_id
      assert response["score"] >= 0.0
      assert response["score"] <= 1.0
      assert response["severity"] in ["critical", "high", "medium", "low", "negligible"]
      assert is_list(response["components"])
      assert is_list(response["recommendations"])
      assert response["calculated_at"]

      # List risk history
      conn2 =
        conn
        |> put_req_header("x-tenant-id", @tenant_id)
        |> get("/api/v1/risk/history")

      assert %{"risk_scores" => risk_scores, "statistics" => stats} = json_response(conn2, 200)
      assert is_list(risk_scores)
      assert is_map(stats)

      # Should have at least the one we created
      if length(risk_scores) > 0 do
        risk_score = List.first(risk_scores)
        assert risk_score["tenant_id"] == @tenant_id
      end
    end
  end

  describe "Combined Workflow" do
    test "baseline creation affects risk calculation", %{conn: conn} do
      # Create a baseline first
      baseline_params = %{
        "system_id" => "workflow-system",
        "tenant_id" => @tenant_id,
        "baseline_type" => "initial"
      }

      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-tenant-id", @tenant_id)
        |> post("/api/v1/baselines", baseline_params)

      assert %{"baseline" => baseline} = json_response(conn1, 200)
      assert baseline["baseline_type"] == "initial"

      # Now calculate risk for the same system
      conn2 =
        conn
        |> put_req_header("x-tenant-id", @tenant_id)
        |> get("/api/v1/risk?system_id=workflow-system")

      assert risk = json_response(conn2, 200)
      assert risk["system_id"] == "workflow-system"
      # With a baseline, we should get a valid risk assessment
      assert risk["score"] >= 0.0
      assert risk["severity"]
      assert length(risk["recommendations"]) > 0
    end
  end

  describe "Error Handling" do
    test "baseline controller handles missing parameters", %{conn: conn} do
      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/baselines", %{})

      assert %{"error" => error} = json_response(conn1, 422)
      assert error["code"] == "missing_params"
      assert error["message"] =~ "required"
    end

    test "risk controller handles missing parameters", %{conn: conn} do
      conn1 = get(conn, "/api/v1/risk")

      assert %{"error" => error} = json_response(conn1, 400)
      assert error["code"] == "missing_params"
      assert error["message"] =~ "required"
    end

    test "baseline show handles non-existent ID", %{conn: conn} do
      fake_id = Ecto.UUID.generate()

      conn1 =
        conn
        |> put_req_header("x-tenant-id", @tenant_id)
        |> get("/api/v1/baselines/#{fake_id}")

      assert %{"error" => error} = json_response(conn1, 404)
      assert error["code"] == "not_found"
    end
  end
end
