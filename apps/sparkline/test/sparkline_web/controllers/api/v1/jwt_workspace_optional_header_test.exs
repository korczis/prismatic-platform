defmodule SparklineWeb.Api.V1.JwtWorkspaceOptionalHeaderTest do
  @moduledoc """
  Tests that X-Workspace-ID header is optional for JWT endpoints.
  Focused test for the core functionality.
  """
  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Auth.Guardian

  describe "JWT endpoints with optional X-Workspace-ID" do
    setup do
      # Create unique user and workspace
      unique_id = System.unique_integer([:positive])
      user = user_fixture(%{email: "user_#{unique_id}@test.com"})
      workspace = workspace_fixture(user, %{name: "Workspace #{unique_id}"})

      # Create JWT token
      {:ok, token, _claims} = Guardian.encode_and_sign(user, %{}, token_type: "access")

      %{user: user, workspace: workspace, token: token}
    end

    test "POST /api/v1/analyze_jwt works without header (async mode)", %{
      token: token,
      workspace: workspace
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # NOTE: No X-Workspace-ID header
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content for analysis",
          "platform" => "twitter"
        })

      # Should return 202 with canonical skeleton
      assert response = json_response(conn, 202)
      assert %{"meta" => %{"request_id" => analysis_id}} = response
      assert analysis_id

      # Verify it used the user's workspace
      analysis = Sparkline.Analysis.get_analysis(analysis_id)
      assert analysis.workspace_id == workspace.id
    end

    test "GET /api/v1/history returns user's analyses without header", %{
      user: user,
      token: token,
      workspace: workspace
    } do
      # Create an analysis
      {:ok, _} =
        Sparkline.Analysis.create_analysis(%{
          workspace_id: workspace.id,
          user_id: user.id,
          input_content: "Historical test content",
          platform: "twitter",
          status: "completed"
        })

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        # NOTE: No X-Workspace-ID header
        |> get("/api/v1/history")

      # Should return the analysis
      assert response = json_response(conn, 200)
      assert %{"data" => analyses, "meta" => meta} = response
      assert length(analyses) >= 1
      assert meta["count"] >= 1
    end

    test "X-Workspace-ID header still works when provided", %{
      token: token,
      workspace: workspace
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # Explicitly provide header
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test with explicit workspace",
          "platform" => "twitter"
        })

      # Should still work normally
      assert response = json_response(conn, 202)
      assert %{"meta" => %{"request_id" => analysis_id}} = response
      assert analysis_id
    end

    test "Invalid workspace ID in header returns error", %{
      token: token
    } do
      invalid_id = Ecto.UUID.generate()

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # Invalid workspace
        |> put_req_header("x-workspace-id", invalid_id)
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test with invalid workspace",
          "platform" => "twitter"
        })

      # Should return an error
      assert json_response(conn, 404)
    end
  end

  describe "User without workspace" do
    test "Returns meaningful error when user has no workspaces" do
      # Create user without workspace
      unique_id = System.unique_integer([:positive])
      user_no_workspace = user_fixture(%{email: "noworkspace_#{unique_id}@test.com"})

      {:ok, token, _claims} =
        Guardian.encode_and_sign(user_no_workspace, %{}, token_type: "access")

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # No X-Workspace-ID header and user has no workspaces
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "twitter"
        })

      # Should return error
      assert response = json_response(conn, 400)
      assert %{"error" => %{"message" => message}} = response
      assert message =~ "no workspaces"
    end
  end
end
