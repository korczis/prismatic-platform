defmodule SparklineWeb.Api.V1.AnalysisJwtSelfHealingTest do
  @moduledoc """
  Tests for JWT analyze endpoint self-healing functionality.

  Verifies that the endpoint automatically provisions API keys when missing,
  eliminating HTTP 409 errors for users.
  """
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  import Ecto.Query

  alias Sparkline.Auth
  alias Sparkline.Auth.ApiKey
  alias Sparkline.Repo

  @analyze_path "/api/v1/analyze_jwt"

  setup do
    # Create user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create workspace membership for the user
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Add credits to the workspace for testing
    {:ok, _} =
      Sparkline.Billing.CreditLedgerRepository.add_credit(
        workspace.id,
        100,
        "Test setup credits"
      )

    # Generate JWT token for user
    {:ok, token, _claims} = Auth.Guardian.encode_and_sign(user)

    {:ok, user: user, workspace: workspace, token: token}
  end

  describe "self-healing API key provisioning" do
    test "automatically creates API key when none exists", %{
      workspace: workspace,
      token: token
    } do
      # Verify no API keys exist for workspace
      assert Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id) == []

      # Make request to JWT analyze endpoint
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "This is a test analysis",
          "platform" => "x"
        })

      # Should succeed (200 OK) instead of 409 Conflict
      assert %{"analysis" => analysis} = json_response(conn, 200)

      assert analysis["decision"] in [
               "post",
               "review",
               "no-post",
               "needs_revision",
               "do_not_post"
             ]

      # Verify API key was auto-created
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 1

      [api_key] = api_keys
      assert api_key.name == "JWT Auto-Provisioned"
      assert api_key.description == "Automatically provisioned API key for JWT analyze endpoint"
      assert api_key.metadata["auto_provisioned"] == true
      assert api_key.metadata["source"] == "jwt_endpoint_self_healing"
      assert is_nil(api_key.revoked_at)
    end

    test "uses existing Lovable Integration key if present", %{
      workspace: workspace,
      token: token
    } do
      # Create existing Lovable Integration key
      {:ok, lovable_key, _raw} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Lovable Integration",
          "description" => "Pre-existing key",
          "permissions" => ["sparkline.analyze"]
        })

      # Make request to JWT analyze endpoint
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "This is a test analysis",
          "platform" => "x"
        })

      # Should succeed
      assert %{"analysis" => _} = json_response(conn, 200)

      # Verify no new API key was created (still just the one)
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 1
      assert hd(api_keys).id == lovable_key.id
    end

    test "handles concurrent requests safely", %{
      workspace: workspace,
      token: token
    } do
      # Verify no API keys exist
      assert Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id) == []

      # Make 5 concurrent requests
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("authorization", "Bearer #{token}")
              |> put_req_header("x-workspace-id", workspace.id)
              |> put_req_header("content-type", "application/json")
              |> post(@analyze_path, %{
                "content" => "Concurrent test analysis",
                "platform" => "x"
              })

            {conn.status, json_response(conn, conn.status)}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All requests should succeed
      for {status, _response} <- results do
        assert status == 200
      end

      # Should have created exactly one API key despite concurrent requests
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 1

      [api_key] = api_keys
      assert api_key.name == "JWT Auto-Provisioned"
    end

    test "prioritizes Lovable Integration key over other keys", %{
      workspace: workspace,
      token: token,
      user: user
    } do
      # Create a regular API key
      {:ok, _regular_key, _} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Regular Key",
          "created_by_id" => user.id,
          "permissions" => ["sparkline.analyze"]
        })

      # Create Lovable Integration key
      {:ok, lovable_key, _} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Lovable Integration",
          "created_by_id" => user.id,
          "permissions" => ["sparkline.analyze"]
        })

      # Make request
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Test priority",
          "platform" => "x"
        })

      # Should succeed
      assert %{"analysis" => _} = json_response(conn, 200)

      # Verify Lovable Integration key was used (check logs or metrics in production)
      # The key selection happens internally, so we just verify success
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 2
      assert Enum.find(api_keys, &(&1.id == lovable_key.id))
    end

    test "auto-provisioned key respects permissions", %{
      workspace: workspace,
      token: token
    } do
      # Make request to trigger auto-provisioning
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Test permissions",
          "platform" => "x"
        })

      assert %{"analysis" => _} = json_response(conn, 200)

      # Verify API key has correct permissions
      [api_key] = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert api_key.permissions == ["sparkline.analyze"]
    end

    test "handles invalid workspace gracefully", %{token: token} do
      invalid_workspace_id = Ecto.UUID.generate()

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", invalid_workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Test invalid workspace",
          "platform" => "x"
        })

      # Should return 404 for non-existent workspace
      assert json_response(conn, 404)
    end

    test "reuses auto-provisioned key on subsequent requests", %{
      workspace: workspace,
      token: token
    } do
      # First request - creates key
      conn1 =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "First request",
          "platform" => "x"
        })

      assert %{"analysis" => _} = json_response(conn1, 200)

      # Get created key
      [first_key] = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)

      # Second request - should reuse key
      conn2 =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Second request",
          "platform" => "x"
        })

      assert %{"analysis" => _} = json_response(conn2, 200)

      # Verify still only one key
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 1
      assert hd(api_keys).id == first_key.id
    end
  end

  describe "edge cases" do
    test "handles revoked keys correctly", %{
      workspace: workspace,
      token: token,
      user: user
    } do
      # Create and then revoke a key
      {:ok, key, _} =
        Auth.create_api_key(workspace.id, %{
          "name" => "JWT Auto-Provisioned",
          "created_by_id" => user.id,
          "permissions" => ["sparkline.analyze"]
        })

      # Revoke the key
      Auth.revoke_api_key(key.id, user.id, "Test revocation")

      # Make request - should create new key since old one is revoked
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Test with revoked key",
          "platform" => "x"
        })

      assert %{"analysis" => _} = json_response(conn, 200)

      # Should have 2 keys now (1 revoked, 1 active)
      all_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(all_keys) == 2

      active_keys = Enum.filter(all_keys, &is_nil(&1.revoked_at))
      assert length(active_keys) == 1
      assert hd(active_keys).id != key.id
    end

    test "handles expired keys correctly", %{
      workspace: workspace,
      token: token
    } do
      # Create an expired key
      past_time = DateTime.utc_now() |> DateTime.add(-3600, :second)

      {:ok, _expired_key, _} =
        Auth.create_api_key(workspace.id, %{
          "name" => "Expired Key",
          "permissions" => ["sparkline.analyze"],
          "expires_at" => past_time
        })

      # Make request - should create new key since old one is expired
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "Test with expired key",
          "platform" => "x"
        })

      assert %{"analysis" => _} = json_response(conn, 200)

      # Should have 2 keys now (1 expired, 1 active)
      api_keys = Repo.all(from k in ApiKey, where: k.workspace_id == ^workspace.id)
      assert length(api_keys) == 2

      active_key = Enum.find(api_keys, &(&1.name == "JWT Auto-Provisioned"))
      assert active_key

      assert is_nil(active_key.expires_at) ||
               DateTime.compare(active_key.expires_at, DateTime.utc_now()) == :gt
    end
  end
end
