defmodule SparklineWeb.Api.V1.JwtWorkspaceFallbackTest do
  @moduledoc """
  Tests that JWT endpoints work without X-Workspace-ID header,
  falling back to user's default workspace.
  """
  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Auth.Guardian

  describe "JWT endpoints without X-Workspace-ID header" do
    setup do
      # Create a user with a workspace
      unique_email = "test-#{Ecto.UUID.generate()}@example.com"
      user = user_fixture(%{email: unique_email})
      workspace = workspace_fixture(user, %{name: "Default Workspace"})

      # Create JWT token
      {:ok, token, _claims} = Guardian.encode_and_sign(user, %{}, token_type: "access")

      %{user: user, workspace: workspace, token: token}
    end

    test "POST /api/v1/analyze_jwt works without X-Workspace-ID header", %{
      token: token,
      workspace: workspace
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # NOTE: No X-Workspace-ID header
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "twitter"
        })

      # Should return success with the default workspace
      assert response = json_response(conn, 202)
      assert %{"meta" => %{"request_id" => analysis_id}} = response
      assert analysis_id

      # Verify it used the correct workspace
      analysis = Sparkline.Analysis.get_analysis(analysis_id)
      assert analysis.workspace_id == workspace.id
    end

    test "GET /api/v1/analyses/:id works without X-Workspace-ID header", %{
      user: user,
      token: token,
      workspace: workspace
    } do
      # Create an analysis in the workspace
      {:ok, analysis} =
        Sparkline.Analysis.create_analysis(%{
          workspace_id: workspace.id,
          user_id: user.id,
          input_content: "Test content",
          platform: "twitter",
          status: "completed"
        })

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        # NOTE: No X-Workspace-ID header
        |> get("/api/v1/analyses/#{analysis.id}")

      # Should return the analysis in canonical format
      assert response = json_response(conn, 200)
      assert %{"meta" => %{"request_id" => request_id}} = response
      assert request_id == analysis.id
    end

    test "GET /api/v1/history works without X-Workspace-ID header", %{
      user: user,
      token: token,
      workspace: workspace
    } do
      # Create some analyses in the workspace
      {:ok, _} =
        Sparkline.Analysis.create_analysis(%{
          workspace_id: workspace.id,
          user_id: user.id,
          input_content: "Test 1",
          platform: "twitter",
          status: "completed"
        })

      {:ok, _} =
        Sparkline.Analysis.create_analysis(%{
          workspace_id: workspace.id,
          user_id: user.id,
          input_content: "Test 2",
          platform: "facebook",
          status: "completed"
        })

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        # NOTE: No X-Workspace-ID header
        |> get("/api/v1/history")

      # Should return analyses from the default workspace
      assert response = json_response(conn, 200)
      assert %{"data" => analyses, "meta" => %{"count" => 2}} = response
      assert length(analyses) == 2
    end

    test "User with no workspaces gets appropriate error", %{} do
      # Create a user with NO workspace
      unique_email = "noworkspace-#{Ecto.UUID.generate()}@example.com"
      user_no_workspace = user_fixture(%{email: unique_email})

      {:ok, token, _claims} =
        Guardian.encode_and_sign(user_no_workspace, %{}, token_type: "access")

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # NOTE: No X-Workspace-ID header
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "twitter"
        })

      # Should return error about no workspaces
      assert response = json_response(conn, 400)
      assert %{"error" => %{"message" => error_msg}} = response
      assert error_msg =~ "no workspaces"
    end

    test "X-Workspace-ID header overrides default when provided", %{
      user: user,
      token: token,
      workspace: default_workspace
    } do
      # Create a second workspace for the user
      other_workspace = workspace_fixture(user, %{name: "Other Workspace"})

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # Explicitly specify different workspace
        |> put_req_header("x-workspace-id", other_workspace.id)
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "twitter"
        })

      # Should use the explicitly specified workspace
      assert response = json_response(conn, 202)
      assert %{"meta" => %{"request_id" => analysis_id}} = response

      analysis = Sparkline.Analysis.get_analysis(analysis_id)
      assert analysis.workspace_id == other_workspace.id
      assert analysis.workspace_id != default_workspace.id
    end

    test "User can only access analyses from their own workspaces", %{
      token: token,
      workspace: workspace
    } do
      # Create another user with their own workspace
      unique_email = "other#{Ecto.UUID.generate()}@example.com"
      other_user = user_fixture(%{email: unique_email})
      other_workspace = workspace_fixture(other_user, %{name: "Other User Workspace"})

      # Create an analysis in the other user's workspace
      {:ok, other_analysis} =
        Sparkline.Analysis.create_analysis(%{
          workspace_id: other_workspace.id,
          user_id: other_user.id,
          input_content: "Other user's content",
          platform: "twitter",
          status: "completed"
        })

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        # Try to access other user's analysis without X-Workspace-ID
        |> get("/api/v1/analyses/#{other_analysis.id}")

      # Should fail because analysis is in a different workspace
      assert json_response(conn, 404)
    end
  end

  describe "Multiple workspaces behavior" do
    setup do
      unique_email = "multi-#{Ecto.UUID.generate()}@example.com"
      user = user_fixture(%{email: unique_email})
      workspace1 = workspace_fixture(user, %{name: "First Workspace"})
      workspace2 = workspace_fixture(user, %{name: "Second Workspace"})

      {:ok, token, _claims} = Guardian.encode_and_sign(user, %{}, token_type: "access")

      %{user: user, workspace1: workspace1, workspace2: workspace2, token: token}
    end

    test "Uses first workspace when user has multiple workspaces", %{
      token: token,
      workspace1: workspace1
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")
        # NOTE: No X-Workspace-ID header
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "twitter"
        })

      # Should use the first workspace
      assert response = json_response(conn, 202)
      assert %{"meta" => %{"request_id" => analysis_id}} = response

      analysis = Sparkline.Analysis.get_analysis(analysis_id)
      # The first workspace returned by list_user_workspaces should be used
      assert analysis.workspace_id == workspace1.id
    end
  end
end
