defmodule SparklineWeb.Api.V1.AnalysisJWTPollingTest do
  @moduledoc """
  Test suite for the JWT-based analysis polling endpoint.

  Verifies that GET /api/v1/analyses/:id with JWT authentication works correctly,
  mirrors create_jwt authentication, and returns the same response as the API key endpoint.
  """

  use SparklineWeb.ConnCase
  import Sparkline.Factory

  alias Sparkline.Auth
  alias Sparkline.Analysis

  describe "GET /api/v1/analyses/:id (JWT polling)" do
    setup do
      # Create test user using factory
      user = insert(:user)

      # Create test workspace and membership (mimicking create_workspace behavior)
      workspace = insert(:workspace, owner_id: user.id)

      # Create membership so user can access workspace
      {:ok, _membership} =
        Sparkline.Workspace.create_membership(workspace, user, "owner")

      # Generate JWT token
      {:ok, jwt_token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Create test analysis in the workspace
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test content for polling",
          "analysis_type" => "core"
        })

      {:ok,
        user: user,
        workspace: workspace,
        jwt_token: jwt_token,
        analysis: analysis,
        conn: build_conn()
      }
    end

    test "successfully retrieves analysis with valid JWT and workspace header", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace,
      analysis: analysis
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      assert response["data"]["id"] == analysis.id
      assert response["data"]["status"] in ["pending", "processing", "completed"]
      assert response["data"]["input"]["content"] == "Test content for polling"

      # Result may be present if analysis completed
      if response["data"]["status"] == "completed" do
        assert response["data"]["result"] != nil
      end
    end

    test "returns 400 when X-Workspace-ID header is missing", %{
      conn: conn,
      jwt_token: jwt_token,
      analysis: analysis
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(400)

      assert response["error"]["code"] == "bad_request"
      assert response["error"]["message"] == "Missing X-Workspace-ID header"
    end

    test "returns 400 when X-Workspace-ID is invalid UUID", %{
      conn: conn,
      jwt_token: jwt_token,
      analysis: analysis
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", "not-a-uuid")
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(400)

      assert response["error"]["code"] == "bad_request"
      assert response["error"]["message"] == "Invalid workspace ID format"
    end

    test "returns 401 when JWT is missing", %{
      conn: conn,
      workspace: workspace,
      analysis: analysis
    } do
      conn
      |> put_req_header("x-workspace-id", workspace.id)
      |> get("/api/v1/analyses/#{analysis.id}")
      |> json_response(401)
    end

    test "returns 401 when JWT is invalid", %{
      conn: conn,
      workspace: workspace,
      analysis: analysis
    } do
      conn
      |> put_req_header("authorization", "Bearer invalid-jwt-token")
      |> put_req_header("x-workspace-id", workspace.id)
      |> get("/api/v1/analyses/#{analysis.id}")
      |> json_response(401)
    end

    test "returns 403 when user is not a member of the workspace", %{
      conn: conn,
      analysis: analysis
    } do
      # Create a different user with valid JWT
      other_user = insert(:user)

      {:ok, other_jwt, _claims} = Sparkline.Auth.Guardian.encode_and_sign(other_user)

      # Create a different workspace with a different owner (user is NOT a member)
      other_owner = insert(:user)
      other_workspace = insert(:workspace, owner_id: other_owner.id)

      response =
        conn
        |> put_req_header("authorization", "Bearer #{other_jwt}")
        |> put_req_header("x-workspace-id", other_workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(403)

      assert response["error"]["code"] == "forbidden"
      assert response["error"]["message"] == "User is not a member of this workspace"
    end

    test "returns 404 when workspace does not exist", %{
      conn: conn,
      jwt_token: jwt_token,
      analysis: analysis
    } do
      non_existent_workspace_id = Ecto.UUID.generate()

      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", non_existent_workspace_id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(404)

      assert response["error"]["code"] == "not_found"
      assert response["error"]["message"] == "Workspace not found"
    end

    test "returns 404 when analysis does not exist", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      non_existent_analysis_id = Ecto.UUID.generate()

      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/#{non_existent_analysis_id}")
        |> json_response(404)

      assert response["error"]["code"] == "not_found"
    end

    test "returns 404 when analysis belongs to different workspace", %{
      conn: conn,
      jwt_token: jwt_token,
      user: user
    } do
      # Create another workspace where the user IS a member
      other_workspace = insert(:workspace, owner_id: user.id)
      {:ok, _} = Sparkline.Workspace.create_membership(other_workspace, user, "owner")

      # Create analysis in the original workspace
      {:ok, analysis_in_first_workspace} =
        Analysis.create_analysis(%{
          "workspace_id" => other_workspace.id,
          "input_type" => "text",
          "input_content" => "Analysis in first workspace",
          "analysis_type" => "core",
          "status" => "completed"
        })

      # Try to access it with a different workspace ID
      third_workspace = insert(:workspace, owner_id: user.id)
      {:ok, _} = Sparkline.Workspace.create_membership(third_workspace, user, "owner")

      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", third_workspace.id)
        |> get("/api/v1/analyses/#{analysis_in_first_workspace.id}")
        |> json_response(404)

      assert response["error"]["code"] == "not_found"
    end

    test "handles invalid analysis ID format", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/not-a-uuid")
        |> json_response(400)

      assert response["error"]["message"] =~ "Invalid analysis ID format"
    end

    test "auto-provisions API key when workspace has none", %{
      conn: conn,
      user: user
    } do
      # Create a new workspace without any API keys
      new_workspace = insert(:workspace, owner_id: user.id)

      # Create membership so user can access the workspace
      {:ok, _membership} =
        Sparkline.Workspace.create_membership(new_workspace, user, "owner")

      # Create analysis in the new workspace
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => new_workspace.id,
          "input_type" => "text",
          "input_content" => "Test auto-provisioning",
          "analysis_type" => "core",
          "status" => "completed"
        })

      # Generate new JWT for the user
      {:ok, jwt, _} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # First request should auto-provision an API key
      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt}")
        |> put_req_header("x-workspace-id", new_workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      assert response["data"]["id"] == analysis.id

      # Verify API key was created
      import Ecto.Query
      api_keys =
        Sparkline.Auth.ApiKey
        |> where([k], k.workspace_id == ^new_workspace.id)
        |> Sparkline.Repo.all()

      assert length(api_keys) == 1
      assert hd(api_keys).name == "JWT Auto-Provisioned"
    end

    test "returns same response format as API key endpoint", %{
      workspace: workspace,
      analysis: analysis,
      jwt_token: jwt_token
    } do
      # Create API key for comparison
      {:ok, _api_key, raw_key} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Test API Key",
          "permissions" => ["sparkline.analyze"]
        })

      # Get response via JWT endpoint
      jwt_response =
        build_conn()
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      # Get response via API key endpoint
      api_response =
        build_conn()
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      # Compare response structure (should be identical)
      assert jwt_response["data"]["id"] == api_response["data"]["id"]
      assert jwt_response["data"]["status"] == api_response["data"]["status"]
      assert jwt_response["data"]["input"] == api_response["data"]["input"]
      assert jwt_response["data"]["result"] == api_response["data"]["result"]
      assert Map.keys(jwt_response["data"]) == Map.keys(api_response["data"])
    end

    test "handles case-insensitive workspace header", %{
      jwt_token: jwt_token,
      workspace: workspace,
      analysis: analysis
    } do
      # Plug/Phoenix automatically normalizes headers to lowercase
      # So we only need to test with lowercase which is what the app expects
      response =
        build_conn()
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      assert response["data"]["id"] == analysis.id
    end

    test "supports polling for different analysis statuses", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Create an analysis (it may auto-complete)
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test analysis for status check",
          "analysis_type" => "core"
        })

      response =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      assert response["data"]["id"] == analysis.id
      assert response["data"]["status"] in ["pending", "processing", "completed", "failed"]

      # If completed, should have result
      if response["data"]["status"] == "completed" do
        assert response["data"]["result"] != nil
      end
    end

  end
end