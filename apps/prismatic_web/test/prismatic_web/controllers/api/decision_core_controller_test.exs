defmodule PrismaticWeb.API.DecisionCoreControllerTest do
  @moduledoc false

  use PrismaticWeb.ConnCase, async: false

  setup %{conn: conn} do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    {:ok, conn: put_req_header(conn, "content-type", "application/json")}
  end

  describe "POST /api/v1/decisions" do
    test "creates decision with full pipeline", %{conn: conn} do
      params = %{
        "title" => "Test investment decision",
        "problem_statement" => "Should we invest in company X?",
        "structured_data" => %{"revenue" => 1_000_000},
        "source_type" => "api"
      }

      conn = post(conn, "/api/v1/decisions", params)
      response = json_response(conn, 201)

      assert response["data"]["input"]["title"] == "Test investment decision"
      assert length(response["data"]["hypotheses"]) >= 3
      assert length(response["data"]["evaluations"]) >= 3
      assert response["data"]["decision"]["decision_score"] != nil
      assert response["data"]["decision"]["deterministic_fingerprint"] != nil
    end

    test "returns 422 for invalid input", %{conn: conn} do
      conn = post(conn, "/api/v1/decisions", %{"title" => ""})

      assert json_response(conn, 422) || json_response(conn, 400)
    end
  end

  describe "GET /api/v1/decisions/:id" do
    test "returns full trace", %{conn: conn} do
      # Create a decision first
      params = %{
        "title" => "Trace test",
        "problem_statement" => "Testing trace endpoint"
      }

      create_conn = post(conn, "/api/v1/decisions", params)
      create_response = json_response(create_conn, 201)
      input_id = create_response["data"]["input"]["id"]

      # Get trace
      conn = get(conn, "/api/v1/decisions/#{input_id}")
      response = json_response(conn, 200)

      assert response["data"]["input"]["id"] == input_id
      assert length(response["data"]["hypotheses"]) >= 3
      assert response["data"]["decision"] != nil
    end

    test "returns 404 for non-existent id", %{conn: conn} do
      conn = get(conn, "/api/v1/decisions/#{Ecto.UUID.generate()}")

      assert json_response(conn, 404)
    end
  end

  describe "POST /api/v1/decisions/:id/outcomes" do
    test "attaches outcome and returns calibration", %{conn: conn} do
      # Create decision
      create_conn =
        post(conn, "/api/v1/decisions", %{
          "title" => "Outcome test",
          "problem_statement" => "Testing outcome API"
        })

      input_id = json_response(create_conn, 201)["data"]["input"]["id"]

      # Attach outcome
      outcome_params = %{
        "outcome_label" => "success",
        "success_score" => 0.85,
        "notes" => "Worked well",
        "measured_at" => DateTime.to_iso8601(DateTime.utc_now())
      }

      conn = post(conn, "/api/v1/decisions/#{input_id}/outcomes", outcome_params)
      response = json_response(conn, 201)

      assert response["data"]["outcome"]["outcome_label"] == "success"
      assert response["data"]["outcome"]["success_score"] == 0.85
      assert response["data"]["calibration"]["calibration_delta"] != nil
      assert response["data"]["calibration"]["bucket"] != nil
    end
  end

  describe "GET /api/v1/decisions" do
    test "lists decision inputs", %{conn: conn} do
      # Create a couple decisions
      post(conn, "/api/v1/decisions", %{
        "title" => "List test 1",
        "problem_statement" => "P1"
      })

      post(conn, "/api/v1/decisions", %{
        "title" => "List test 2",
        "problem_statement" => "P2"
      })

      conn = get(conn, "/api/v1/decisions")
      response = json_response(conn, 200)

      assert is_list(response["data"])
      assert length(response["data"]) >= 2
    end
  end

  describe "GET /api/v1/decisions/calibration" do
    test "returns calibration summary", %{conn: conn} do
      conn = get(conn, "/api/v1/decisions/calibration")
      response = json_response(conn, 200)

      assert response["data"]["total_events"] != nil
      assert response["data"]["mean_absolute_error"] != nil
    end
  end
end
