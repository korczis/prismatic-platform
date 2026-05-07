defmodule SparklineWeb.Plugs.LoadWorkspaceTest do
  @moduledoc """
  Tests for the LoadWorkspace plug that bridges JWT auth to workspace context.
  """
  use SparklineWeb.ConnCase
  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace
  alias SparklineWeb.Plugs.LoadWorkspace

  describe "LoadWorkspace plug" do
    setup do
      # Create a test user
      {:ok, user} =
        Auth.register_user(%{
          email: "test@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!"
        })

      # Create a workspace for the user
      {:ok, workspace} =
        Workspace.create_workspace(user, %{
          name: "Test Workspace",
          subscription_plan: "free"
        })

      {:ok, user: user, workspace: workspace}
    end

    test "loads workspace for authenticated user", %{conn: conn, user: user, workspace: workspace} do
      # Simulate JWT authentication by setting current_resource
      conn =
        conn
        |> Guardian.Plug.put_current_resource(user)
        |> LoadWorkspace.call([])

      assert conn.assigns[:current_workspace] == workspace
      assert conn.assigns[:current_workspace_id] == workspace.id
      assert get_resp_header(conn, "x-workspace-id") == [workspace.id]
    end

    test "handles user with no workspace", %{conn: conn} do
      # Create user with no workspace
      {:ok, user_no_workspace} =
        Auth.register_user(%{
          email: "noworkspace@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!"
        })

      conn =
        conn
        |> Guardian.Plug.put_current_resource(user_no_workspace)
        |> LoadWorkspace.call([])

      refute conn.assigns[:current_workspace]
      refute conn.assigns[:current_workspace_id]
    end

    test "skips when no authenticated user", %{conn: conn} do
      conn = LoadWorkspace.call(conn, [])

      refute conn.assigns[:current_workspace]
      refute conn.assigns[:current_workspace_id]
    end

    test "loads specific workspace when workspace_id provided", %{conn: conn, user: user} do
      # Create a second workspace
      {:ok, workspace2} =
        Workspace.create_workspace(user, %{
          name: "Second Workspace",
          subscription_plan: "pro"
        })

      conn =
        conn
        |> Map.put(:params, %{"workspace_id" => workspace2.id})
        |> Guardian.Plug.put_current_resource(user)
        |> LoadWorkspace.call([])

      assert conn.assigns[:current_workspace] == workspace2
      assert conn.assigns[:current_workspace_id] == workspace2.id
    end

    test "rejects workspace_id user doesn't have access to", %{conn: conn, user: user} do
      # Create another user with their own workspace
      {:ok, other_user} =
        Auth.register_user(%{
          email: "other@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!"
        })

      {:ok, other_workspace} =
        Workspace.create_workspace(other_user, %{
          name: "Other Workspace",
          subscription_plan: "free"
        })

      conn =
        conn
        |> Map.put(:params, %{"workspace_id" => other_workspace.id})
        |> Guardian.Plug.put_current_resource(user)
        |> LoadWorkspace.call([])

      # Should not load the workspace user doesn't have access to
      refute conn.assigns[:current_workspace] == other_workspace
    end
  end

  describe "integration with billing controller" do
    setup do
      # Create user and workspace
      {:ok, user} =
        Auth.register_user(%{
          email: "billing@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!"
        })

      {:ok, workspace} =
        Workspace.create_workspace(user, %{
          name: "Billing Test Workspace",
          subscription_plan: "free"
        })

      # Generate JWT token
      {:ok, token, _claims} = Guardian.encode_and_sign(user)

      {:ok, user: user, workspace: workspace, token: token}
    end

    test "billing endpoint works with JWT auth and LoadWorkspace plug", %{
      conn: conn,
      token: token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> get("/api/v1/billing/subscription")

      # Should not get FunctionClauseError anymore
      # Response might be 404 if no subscription exists, but not 500
      assert conn.status in [200, 404]
      refute conn.status == 500
    end
  end
end
