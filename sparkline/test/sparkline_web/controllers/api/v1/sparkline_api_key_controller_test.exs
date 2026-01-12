defmodule SparklineWeb.Api.V1.SparklineApiKeyControllerTest do
  use SparklineWeb.ConnCase
  import Sparkline.CanonicalFixtures
  import Sparkline.AuthFixtures
  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  setup %{conn: conn} do
    # Create test user, workspace, and membership using canonical fixture
    {user, workspace, _api_key} = create_user_with_workspace_and_api_key()

    # Create membership for the user in the workspace
    {:ok, _membership} = Workspace.create_membership(workspace, user, "owner")

    # Generate JWT tokens
    {:ok, access_token, _refresh_token} = Guardian.generate_tokens(user)

    # Setup authenticated connection
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> put_req_header("authorization", "Bearer #{access_token}")

    {:ok, conn: conn, user: user, workspace: workspace, access_token: access_token}
  end

  describe "POST /api/v1/sparkline_api_key" do
    test "creates new API key when none exists", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key", %{})

      assert %{"data" => %{"key" => key}} = json_response(conn, 201)
      assert is_binary(key)
      assert String.starts_with?(key, "sk_")

      # Verify key was created (fixture creates one, we create another)
      api_keys = Auth.list_api_keys(workspace.id)
      assert length(api_keys) == 2

      # Find the Lovable Integration key
      lovable_key = Enum.find(api_keys, fn k -> k.name == "Lovable Integration" end)
      assert lovable_key
      assert lovable_key.workspace_id == workspace.id
    end

    test "returns has_key: true when Lovable Integration key already exists", %{
      conn: conn,
      workspace: workspace
    } do
      # Create existing Lovable Integration key
      {:ok, _existing_key, _raw_key} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Lovable Integration",
          "description" => "Existing key"
        })

      conn =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key", %{})

      assert %{"data" => %{"has_key" => true}} = json_response(conn, 200)

      # Verify no duplicate keys were created
      api_keys = Auth.list_api_keys(workspace.id)
      # The fixture creates one key, and we created a "Lovable Integration" key
      assert length(api_keys) == 2

      # Verify we have the Lovable Integration key
      assert Enum.any?(api_keys, fn k -> k.name == "Lovable Integration" end)
    end

    test "accepts workspace_id in request body", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> post("/api/v1/sparkline_api_key", %{"workspace_id" => workspace.id})

      assert %{"data" => %{"key" => key}} = json_response(conn, 201)
      assert is_binary(key)
    end

    test "uses default workspace when no workspace_id provided", %{
      conn: conn,
      workspace: workspace
    } do
      # The LoadWorkspace plug should assign the default workspace
      conn = post(conn, "/api/v1/sparkline_api_key", %{})

      assert %{"data" => %{"key" => key}} = json_response(conn, 201)
      assert is_binary(key)

      # Verify key was created for default workspace
      api_keys = Auth.list_api_keys(workspace.id)
      # Fixture creates one, we create another
      assert length(api_keys) == 2
      assert Enum.any?(api_keys, fn k -> k.name == "Lovable Integration" end)
    end

    test "allows regular members (not just admins) to provision API keys", %{workspace: workspace} do
      # Create a regular member user
      member_user = user_fixture()
      {:ok, _membership} = Workspace.create_membership(workspace, member_user, "member")

      # Generate JWT for member
      {:ok, access_token, _} = Guardian.generate_tokens(member_user)

      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("content-type", "application/json")
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key", %{})

      # Member should be able to create API key
      assert %{"data" => %{"key" => key}} = json_response(conn, 201)
      assert String.starts_with?(key, "sk_")
    end

    test "returns error when user is not a member of workspace", %{conn: conn} do
      # Create a workspace where user doesn't have access (not a member)
      {_other_user, other_workspace, _} = create_user_with_workspace_and_api_key()

      conn =
        conn
        |> put_req_header("x-workspace-id", other_workspace.id)
        |> post("/api/v1/sparkline_api_key")

      assert %{"error" => %{"message" => message}} = json_response(conn, 403)
      assert message =~ "permission" or message =~ "access"
    end

    test "returns error for non-existent workspace", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-workspace-id", Ecto.UUID.generate())
        |> post("/api/v1/sparkline_api_key", %{})

      assert %{"error" => %{"message" => _}} = json_response(conn, 404)
    end

    test "idempotent - multiple calls don't create duplicate keys", %{
      conn: conn,
      workspace: workspace
    } do
      # First call creates key
      conn1 =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key")

      assert %{"data" => %{"key" => _}} = json_response(conn1, 201)

      # Second call returns exists status
      conn2 =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key")

      assert %{"data" => %{"has_key" => true}} = json_response(conn2, 200)

      # Third call also returns exists status
      conn3 =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key")

      assert %{"data" => %{"has_key" => true}} = json_response(conn3, 200)

      # Verify only one Lovable Integration key exists
      api_keys = Auth.list_api_keys(workspace.id)
      # Fixture creates one, but only one "Lovable Integration" should exist
      lovable_keys = Enum.filter(api_keys, fn k -> k.name == "Lovable Integration" end)
      assert length(lovable_keys) == 1
    end

    test "doesn't return existing revoked key", %{conn: conn, workspace: workspace, user: user} do
      # Create and revoke a Lovable Integration key
      {:ok, existing_key, _raw_key} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Lovable Integration",
          "description" => "Old key"
        })

      {:ok, _} = Auth.revoke_api_key(existing_key.id, user.id, "Testing")

      # Should create a new key since old one is revoked
      conn =
        conn
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key", %{})

      assert %{"data" => %{"key" => key}} = json_response(conn, 201)
      assert is_binary(key)

      # Verify new key was created (revoked keys are filtered out by list_api_keys)
      api_keys = Auth.list_api_keys(workspace.id)
      # Fixture creates one, plus the new Lovable Integration key
      assert length(api_keys) == 2

      # Find the Lovable Integration key and verify it's not the revoked one
      lovable_key = Enum.find(api_keys, fn k -> k.name == "Lovable Integration" end)
      assert lovable_key
      assert lovable_key.id != existing_key.id
    end

    test "requires authentication", %{workspace: workspace} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/sparkline_api_key", %{})

      assert json_response(conn, 401)
    end

    test "handles OPTIONS preflight requests", %{workspace: workspace} do
      conn =
        build_conn()
        |> put_req_header("accept", "application/json")
        |> put_req_header("origin", "https://lovableproject.com")
        |> put_req_header("x-workspace-id", workspace.id)
        |> options("/api/v1/sparkline_api_key")

      # CORS may return 200 or 204 depending on the implementation
      assert conn.status in [200, 204]
      # The important part is that CORS headers are present
      assert get_resp_header(conn, "access-control-allow-origin") != []
    end
  end

  describe "enhanced existing API key endpoint" do
    test "accepts flat payload format", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> post("/api/v1/workspaces/#{workspace.id}/api_keys", %{
          "name" => "Test Key from Lovable",
          "description" => "Created with flat payload"
        })

      assert %{"data" => data} = json_response(conn, 201)
      assert data["key"]
      assert data["api_key"]["name"] == "Test Key from Lovable"
      assert data["message"] =~ "Store this key securely"
    end

    test "accepts nested payload format", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> post("/api/v1/workspaces/#{workspace.id}/api_keys", %{
          "api_key" => %{
            "name" => "Test Key Traditional",
            "description" => "Created with nested payload"
          }
        })

      assert %{"data" => data} = json_response(conn, 201)
      assert data["key"]
      assert data["api_key"]["name"] == "Test Key Traditional"
    end

    test "generates default name when not provided", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> post("/api/v1/workspaces/#{workspace.id}/api_keys", %{})

      assert %{"data" => data} = json_response(conn, 201)
      assert data["key"]
      assert String.starts_with?(data["api_key"]["name"], "API Key")
    end
  end
end
