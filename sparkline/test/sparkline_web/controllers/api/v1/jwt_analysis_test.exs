defmodule SparklineWeb.Api.V1.JwtAnalysisTest do
  use SparklineWeb.ConnCase, async: true

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Analysis
  alias Sparkline.Auth

  describe "POST /api/v1/analyze_jwt" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Generate JWT token for user
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      %{user: user, workspace: workspace, token: token}
    end

    test "returns 202 with permalink for valid request", %{workspace: workspace, token: token} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test content for JWT endpoint"
        })

      assert %{
               "data" => %{
                 "id" => id,
                 "permalink" => permalink,
                 "status" => "pending"
               }
             } = json_response(conn, 202)

      # Verify the analysis was created
      assert analysis = Analysis.get_analysis(id)
      assert analysis.workspace_id == workspace.id
      assert analysis.status in ["pending", "processing", "completed"]

      # Verify permalink format
      assert permalink =~ "/api/v1/analyses/#{id}"
    end

    test "auto-provisions API key if none exists", %{user: user, token: token} do
      # Create a new workspace without an API key
      new_workspace = workspace_fixture(user)

      # Verify no API key exists initially
      assert [] = Auth.list_api_keys(new_workspace.id)

      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", new_workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test auto-provisioning"
        })

      assert json_response(conn, 202)

      # Verify API key was auto-provisioned
      api_keys = Auth.list_api_keys(new_workspace.id)
      assert [api_key] = api_keys
      assert api_key.name == "JWT Auto-Provisioned"
      assert api_key.workspace_id == new_workspace.id
    end

    test "returns 400 without X-Workspace-ID header", %{token: token} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test missing workspace header"
        })

      assert %{
               "error" => %{
                 "message" => "Missing X-Workspace-ID header"
               }
             } = json_response(conn, 400)
    end

    test "returns 403 when user is not member of workspace", %{token: token} do
      # Create a workspace the user doesn't belong to
      other_user = user_fixture()
      other_workspace = workspace_fixture(other_user)

      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", other_workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test unauthorized workspace"
        })

      assert %{
               "error" => %{
                 "message" => "User is not a member of this workspace"
               }
             } = json_response(conn, 403)
    end

    test "returns 401 without JWT authentication" do
      workspace = workspace_fixture(user_fixture())

      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test missing auth"
        })

      assert json_response(conn, 401)
    end

    test "supports vision analysis with image_url", %{workspace: workspace, token: token} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "What is in this image?",
          image_url: "https://example.com/test.jpg"
        })

      assert %{
               "data" => %{
                 "id" => id,
                 "permalink" => _permalink,
                 "status" => "pending"
               }
             } = json_response(conn, 202)

      # Verify the analysis was created with correct type
      assert analysis = Analysis.get_analysis(id)
      assert analysis.input_type == "combined"
      assert analysis.input_metadata["image_url"] == "https://example.com/test.jpg"
    end

    test "normalizes platform parameter", %{workspace: workspace, token: token} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post(~p"/api/v1/analyze_jwt", %{
          content: "Test content",
          # Should be normalized to "facebook"
          platform: "threads"
        })

      assert %{
               "data" => %{
                 "id" => id,
                 "permalink" => _permalink,
                 "status" => "pending"
               }
             } = json_response(conn, 202)

      # Verify platform was normalized
      assert analysis = Analysis.get_analysis(id)
      assert analysis.input_metadata["platform"] == "facebook"
    end
  end
end
