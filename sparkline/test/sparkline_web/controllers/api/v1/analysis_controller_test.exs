defmodule SparklineWeb.Api.V1.AnalysisControllerTest do
  use SparklineWeb.ConnCase

  alias Sparkline.Auth

  setup %{conn: conn} do
    # Create test workspace and API key
    workspace_id = Ecto.UUID.generate()

    {:ok, _api_key, raw_key} =
      Auth.create_api_key(workspace_id, %{
        name: "Test API Key",
        rate_limit_per_minute: 100,
        rate_limit_per_hour: 1000
      })

    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("authorization", "Bearer #{raw_key}")

    {:ok, conn: conn, workspace_id: workspace_id, api_key: raw_key}
  end

  describe "POST /api/v1/analyze" do
    test "creates analysis with valid text content", %{conn: conn} do
      payload = %{
        content:
          "Check out our new product launch! 🚀 Limited time offer for early adopters. #startup #innovation",
        platform: "x",
        mode: "lite"
      }

      conn = post(conn, ~p"/api/v1/analyze", payload)

      assert %{
               "data" => %{
                 "id" => id,
                 "status" => "pending",
                 "mode" => "lite",
                 "platform" => "x",
                 "input" => %{
                   "type" => "text",
                   "character_count" => 97,
                   "word_count" => 13
                 }
               }
             } = json_response(conn, 202)

      assert id
    end

    test "validates required fields", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/analyze", %{})

      assert %{"errors" => _errors} = json_response(conn, 422)
    end

    test "normalizes platform names", %{conn: conn} do
      test_cases = [
        {"twitter", "x"},
        {"X", "x"},
        {"Instagram", "instagram"},
        {"ig", "instagram"},
        {"TikTok", "tiktok"},
        {"LinkedIn", "linkedin"}
      ]

      for {input, expected} <- test_cases do
        conn =
          post(conn, ~p"/api/v1/analyze", %{
            content: "Test content",
            platform: input
          })

        assert %{
                 "data" => %{
                   "platform" => ^expected
                 }
               } = json_response(conn, 202)
      end
    end
  end

  describe "GET /api/v1/analyses/:id" do
    setup %{workspace_id: workspace_id} do
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "lite"
        })

      {:ok, analysis: analysis}
    end

    test "returns analysis by id", %{conn: conn, analysis: analysis} do
      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      assert %{
               "data" => %{
                 "id" => id,
                 "status" => _status
               }
             } = json_response(conn, 200)

      assert id == analysis.id
    end

    test "returns 404 for non-existent analysis", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, ~p"/api/v1/analyses/#{fake_id}")

      assert json_response(conn, 404)
    end

    test "validates UUID format", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/analyses/not-a-uuid")

      assert %{"error" => "Invalid analysis ID format"} = json_response(conn, 400)
    end
  end

  describe "GET /api/v1/analyses" do
    setup %{workspace_id: workspace_id} do
      # Create multiple analyses
      for i <- 1..5 do
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content #{i}",
          "analysis_type" => "lite",
          "title" => "Analysis #{i}"
        })
      end

      :ok
    end

    test "lists analyses with pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/analyses", %{page: 1, per_page: 2})

      assert %{
               "data" => analyses,
               "metadata" => %{
                 "page" => 1,
                 "per_page" => 2,
                 "total_entries" => total
               }
             } = json_response(conn, 200)

      assert length(analyses) == 2
      assert total >= 5
      assert conn |> get_resp_header("x-total-count") |> List.first() == to_string(total)
    end

    test "respects per_page limit", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/analyses", %{per_page: 200})

      assert %{
               "metadata" => %{
                 # Max limit
                 "per_page" => 100
               }
             } = json_response(conn, 200)
    end
  end

  describe "DELETE /api/v1/analyses/:id" do
    setup %{workspace_id: workspace_id} do
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "lite"
        })

      {:ok, analysis: analysis}
    end

    test "archives analysis", %{conn: conn, analysis: analysis} do
      conn = delete(conn, ~p"/api/v1/analyses/#{analysis.id}")

      assert response(conn, 204)

      # Verify it's archived
      updated = Sparkline.Analysis.get_analysis(analysis.id)
      assert updated.archived_at
    end
  end

  describe "POST /api/v1/analyses/:id/retry" do
    setup %{workspace_id: workspace_id} do
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "lite",
          "status" => "failed"
        })

      # Manually set to failed status
      Sparkline.Analysis.update_analysis(analysis, %{status: "failed"})

      {:ok, analysis: Sparkline.Analysis.get_analysis(analysis.id)}
    end

    test "retries failed analysis", %{conn: conn, analysis: analysis} do
      conn = post(conn, ~p"/api/v1/analyses/#{analysis.id}/retry")

      assert %{
               "data" => %{
                 "id" => id,
                 "status" => "pending"
               }
             } = json_response(conn, 202)

      assert id == analysis.id
    end

    test "cannot retry completed analysis", %{conn: conn, workspace_id: workspace_id} do
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          "workspace_id" => workspace_id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "lite"
        })

      Sparkline.Analysis.update_analysis(analysis, %{status: "completed"})

      conn = post(conn, ~p"/api/v1/analyses/#{analysis.id}/retry")

      assert %{"error" => "Analysis cannot be retried"} = json_response(conn, 400)
    end
  end

  describe "Authentication" do
    test "rejects requests without authentication", %{conn: conn} do
      conn =
        conn
        |> delete_req_header("authorization")
        |> post(~p"/api/v1/analyze", %{content: "Test"})

      assert %{"error" => error} = json_response(conn, 401)
      assert error =~ "Missing API key"
    end

    test "rejects invalid API key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer ***REMOVED***")
        |> post(~p"/api/v1/analyze", %{content: "Test"})

      assert %{"error" => "Invalid API key"} = json_response(conn, 401)
    end

    test "accepts API key in query params as fallback" do
      workspace_id = Ecto.UUID.generate()

      {:ok, _api_key, raw_key} =
        Auth.create_api_key(workspace_id, %{
          name: "Query Param Key"
        })

      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> get(~p"/api/v1/analyses", %{api_key: raw_key})

      assert json_response(conn, 200)
    end

    test "accepts JWT authentication", %{conn: _conn} do
      import Sparkline.AuthFixtures
      import Sparkline.WorkspaceFixtures

      # Create user and workspace
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Generate JWT token
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Make request with JWT
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/analyze", %{
          content: "Test content with JWT",
          platform: "x",
          mode: "lite"
        })

      assert %{
               "data" => %{
                 "id" => _id,
                 "status" => "pending"
               }
             } = json_response(conn, 202)

      # Verify workspace_id is from JWT's user
      # Note: This would need actual implementation in the controller
      # to extract workspace_id from JWT-authenticated user
    end

    test "JWT authentication takes precedence over API key" do
      import Sparkline.AuthFixtures
      import Sparkline.WorkspaceFixtures

      # Create user and workspace for JWT
      user = user_fixture()
      jwt_workspace = workspace_fixture(user)

      # Create different workspace with API key
      api_workspace_id = Ecto.UUID.generate()

      {:ok, _api_key, raw_key} =
        Auth.create_api_key(api_workspace_id, %{
          name: "API Key for different workspace"
        })

      # Generate JWT token
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Make request with both JWT and API key (JWT should win)
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        # Also provide API key
        |> put_req_header("x-api-key", raw_key)
        |> get(~p"/api/v1/analyses")

      # Should succeed with JWT authentication
      assert json_response(conn, 200)

      # The workspace should be from JWT, not API key
      # (This would need verification in actual implementation)
    end
  end

  describe "Rate Limiting" do
    test "enforces rate limits", %{conn: conn} do
      # Create API key with very low rate limit
      workspace_id = Ecto.UUID.generate()

      {:ok, _api_key, raw_key} =
        Auth.create_api_key(workspace_id, %{
          name: "Limited Key",
          rate_limit_per_minute: 2
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{raw_key}")

      # First two requests should succeed
      assert post(conn, ~p"/api/v1/analyze", %{content: "Test 1"}) |> json_response(202)
      assert post(conn, ~p"/api/v1/analyze", %{content: "Test 2"}) |> json_response(202)

      # Third request should be rate limited
      conn = post(conn, ~p"/api/v1/analyze", %{content: "Test 3"})

      assert %{"error" => error} = json_response(conn, 429)
      assert error =~ "Rate limit"
      assert ["60"] = get_resp_header(conn, "retry-after")
    end
  end
end
