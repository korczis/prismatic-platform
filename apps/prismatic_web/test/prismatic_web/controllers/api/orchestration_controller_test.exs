defmodule PrismaticWeb.API.OrchestrationControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias Prismatic.OrchestrationFixtures

  setup %{conn: conn} do
    # Set up authenticated connection (bypass auth in test)
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn}
  end

  describe "POST /api/prismatic/sessions" do
    test "creates session with valid email params", %{conn: conn} do
      params = %{
        identifier: "test@example.com",
        identifier_type: "email",
        priority: "high"
      }

      conn = post(conn, ~p"/api/prismatic/sessions", params)

      assert %{
               "session_id" => session_id,
               "identifier" => "test@example.com",
               "identifier_type" => "email",
               "status" => "initialized",
               "priority" => "high"
             } = json_response(conn, 201)

      assert session_id
      assert get_resp_header(conn, "location") == [~p"/api/prismatic/sessions/#{session_id}"]
    end

    test "creates session with valid IČO params", %{conn: conn} do
      params = %{
        identifier: "12345678",
        identifier_type: "ico",
        priority: "normal"
      }

      conn = post(conn, ~p"/api/prismatic/sessions", params)

      assert %{
               "identifier" => "12345678",
               "identifier_type" => "ico"
             } = json_response(conn, 201)
    end

    test "returns 422 for invalid params", %{conn: conn} do
      conn = post(conn, ~p"/api/prismatic/sessions", %{})

      assert json_response(conn, 422)
    end
  end

  describe "GET /api/prismatic/sessions/:session_id" do
    test "returns session details", %{conn: conn} do
      session = OrchestrationFixtures.session_fixture()

      conn = get(conn, ~p"/api/prismatic/sessions/#{session.session_id}")

      assert %{
               "session_id" => session_id,
               "identifier" => identifier,
               "status" => "initialized"
             } = json_response(conn, 200)

      assert session_id == session.session_id
      assert identifier == session.identifier
    end

    test "returns 404 for non-existent session", %{conn: conn} do
      conn = get(conn, ~p"/api/prismatic/sessions/#{Ecto.UUID.generate()}")

      assert %{"error" => "not_found"} = json_response(conn, 404)
    end
  end

  describe "GET /api/prismatic/sessions" do
    test "lists sessions", %{conn: conn} do
      session1 = OrchestrationFixtures.session_fixture(%{identifier: "test1@example.com"})
      session2 = OrchestrationFixtures.session_fixture(%{identifier: "test2@example.com"})

      conn = get(conn, ~p"/api/prismatic/sessions")

      assert %{
               "sessions" => sessions,
               "total_count" => total
             } = json_response(conn, 200)

      assert is_list(sessions)
      assert total >= 2
      session_ids = Enum.map(sessions, & &1["session_id"])
      assert session1.session_id in session_ids
      assert session2.session_id in session_ids
    end

    test "filters sessions by status", %{conn: conn} do
      _active = OrchestrationFixtures.session_fixture(%{status: :active})

      conn = get(conn, ~p"/api/prismatic/sessions?status=active")

      assert %{"sessions" => sessions} = json_response(conn, 200)
      assert Enum.all?(sessions, &(&1["status"] == "active"))
    end

    test "filters sessions by priority", %{conn: conn} do
      _high = OrchestrationFixtures.session_fixture(%{priority: :high})

      conn = get(conn, ~p"/api/prismatic/sessions?priority=high")

      assert %{"sessions" => sessions} = json_response(conn, 200)
      assert Enum.all?(sessions, &(&1["priority"] == "high"))
    end

    test "limits results", %{conn: conn} do
      for i <- 1..5 do
        OrchestrationFixtures.session_fixture(%{identifier: "test#{i}@example.com"})
      end

      conn = get(conn, ~p"/api/prismatic/sessions?limit=2")

      assert %{"sessions" => sessions} = json_response(conn, 200)
      assert length(sessions) <= 2
    end
  end

  describe "POST /api/prismatic/sessions/:session_id/jobs" do
    test "starts job for session", %{conn: conn} do
      session = OrchestrationFixtures.session_fixture()

      conn = post(conn, ~p"/api/prismatic/sessions/#{session.session_id}/jobs")

      assert %{
               "job_id" => job_id,
               "session_id" => session_id,
               "status" => "pending"
             } = json_response(conn, 201)

      assert job_id
      assert session_id == session.session_id
      assert get_resp_header(conn, "location") == [~p"/api/prismatic/jobs/#{job_id}"]
    end

    test "returns 404 for non-existent session", %{conn: conn} do
      conn = post(conn, ~p"/api/prismatic/sessions/#{Ecto.UUID.generate()}/jobs")

      assert %{"error" => "not_found"} = json_response(conn, 404)
    end
  end

  describe "GET /api/prismatic/jobs/:job_id" do
    test "returns job status", %{conn: conn} do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      conn = get(conn, ~p"/api/prismatic/jobs/#{job.job_id}")

      assert %{
               "job_id" => job_id,
               "status" => status,
               "phase" => phase,
               "completion_pct" => completion
             } = json_response(conn, 200)

      assert job_id == job.job_id
      assert status
      assert phase
      assert is_integer(completion)
    end

    test "returns 404 for non-existent job", %{conn: conn} do
      conn = get(conn, ~p"/api/prismatic/jobs/#{Ecto.UUID.generate()}")

      assert %{"error" => "not_found"} = json_response(conn, 404)
    end
  end

  describe "GET /api/prismatic/jobs/:job_id/artifacts" do
    test "lists artifacts for job", %{conn: conn} do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      conn = get(conn, ~p"/api/prismatic/jobs/#{workflow.job.job_id}/artifacts")

      assert %{
               "artifacts" => artifacts,
               "total_count" => total
             } = json_response(conn, 200)

      assert is_list(artifacts)
      assert total == 2
      assert Enum.all?(artifacts, &(&1["job_id"] == workflow.job.job_id))
    end

    test "filters artifacts by type", %{conn: conn} do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      conn = get(conn, ~p"/api/prismatic/jobs/#{workflow.job.job_id}/artifacts?type=osint_data")

      assert %{"artifacts" => artifacts} = json_response(conn, 200)
      assert Enum.all?(artifacts, &(&1["type"] == "osint_data"))
    end

    test "returns empty list for job with no artifacts", %{conn: conn} do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      conn = get(conn, ~p"/api/prismatic/jobs/#{job.job_id}/artifacts")

      assert %{"artifacts" => [], "total_count" => 0} = json_response(conn, 200)
    end
  end

  describe "GET /api/prismatic/jobs/:job_id/report" do
    test "returns final report for completed job", %{conn: conn} do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      conn = get(conn, ~p"/api/prismatic/jobs/#{workflow.job.job_id}/report")

      assert %{
               "report_id" => _report_id,
               "job_id" => job_id,
               "summary" => summary,
               "confidence_score" => confidence
             } = json_response(conn, 200)

      assert job_id == workflow.job.job_id
      assert summary
      assert is_float(confidence)
    end

    test "returns 404 for job without report", %{conn: conn} do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      conn = get(conn, ~p"/api/prismatic/jobs/#{job.job_id}/report")

      assert %{"error" => "not_found"} = json_response(conn, 404)
    end
  end

  describe "authentication" do
    test "allows requests in development without API key", %{conn: conn} do
      # Development mode bypass should allow this
      conn =
        post(conn, ~p"/api/prismatic/sessions", %{
          identifier: "test@example.com",
          identifier_type: "email"
        })

      assert json_response(conn, 201)
    end

    # Skip in test environment (auth bypassed)
    @tag :skip
    test "requires API key in production", %{conn: conn} do
      # This test would need production environment setup
      # Skipped in development/test mode
    end
  end

  describe "error handling" do
    test "returns 400 for malformed JSON", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/prismatic/sessions", "{invalid json")

      assert conn.status in [400, 422]
    end

    test "returns 404 for unknown routes", %{conn: conn} do
      conn = get(conn, "/api/prismatic/nonexistent")

      assert conn.status == 404
    end
  end

  describe "concurrent session handling" do
    test "handles multiple concurrent session creations", %{conn: conn} do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            params = %{
              identifier: "concurrent#{i}@example.com",
              identifier_type: "email"
            }

            post(conn, ~p"/api/prismatic/sessions", params)
          end)
        end

      results = Task.await_many(tasks)

      assert Enum.all?(results, fn conn ->
               conn.status == 201
             end)

      session_ids =
        Enum.map(results, fn conn ->
          json_response(conn, 201)["session_id"]
        end)

      # All session IDs should be unique
      assert length(Enum.uniq(session_ids)) == 10
    end
  end

  describe "rate limiting" do
    # Rate limiting tested separately
    @tag :skip
    test "enforces rate limits", %{conn: conn} do
      # Make 101 requests (exceeds limit of 100 per minute)
      for _i <- 1..101 do
        get(conn, ~p"/api/prismatic/sessions")
      end

      # Last request should be rate limited
      conn = get(conn, ~p"/api/prismatic/sessions")
      assert conn.status == 429
    end
  end
end
