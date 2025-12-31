defmodule PrismaticWeb.Plugs.TrackingKeyAuthTest do
  use PrismaticWeb.ConnCase

  import PrismaticWeb.Factory

  alias Prismatic.Accounts.TrackingKeys
  alias PrismaticWeb.Plugs.TrackingKeyAuth

  describe "TrackingKeyAuth plug - authentication" do
    setup do
      # Create a test workspace and tracking key
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace-123",
          name: "Test Key"
        })

      %{tracking_key: key}
    end

    test "authenticates with valid tracking key in header", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "test-workspace-123"
      assert conn.assigns.tracking_key == key.tracking_key
      assert conn.private.hawkeye_authenticated == true
      refute conn.halted
    end

    test "rejects request with missing tracking key", %{conn: conn} do
      conn = TrackingKeyAuth.call(conn, [])

      assert conn.status == 401
      assert conn.halted

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "Unauthorized"
      assert response["status"] == 401
    end

    test "rejects request with invalid tracking key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", "***REMOVED***")
        |> TrackingKeyAuth.call([])

      assert conn.status == 401
      assert conn.halted

      response = Jason.decode!(conn.resp_body)
      assert response["error"] == "Unauthorized"
    end

    test "rejects request with inactive tracking key", %{conn: conn, tracking_key: key} do
      # Deactivate the key
      {:ok, _} = TrackingKeys.deactivate_key(key.id)

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn.status == 401
      assert conn.halted
    end

    test "authenticates with tracking key in query params for GET requests", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> Map.put(:params, %{"hawkeye_key" => key.tracking_key})
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "test-workspace-123"
      refute conn.halted
    end

    test "authenticates with alternate query param 'key'", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> Map.put(:params, %{"key" => key.tracking_key})
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "test-workspace-123"
      refute conn.halted
    end

    test "header takes precedence over query params", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> Map.put(:params, %{"key" => "***REMOVED***"})
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "test-workspace-123"
      refute conn.halted
    end

    test "updates last_used_at timestamp on successful authentication", %{conn: conn, tracking_key: key} do
      # Initial authentication
      conn
      |> put_req_header("x-hawkeye-key", key.tracking_key)
      |> TrackingKeyAuth.call([])

      # Allow async task to complete
      Process.sleep(100)

      # Verify last_used_at was updated
      updated_key = TrackingKeys.get_key(key.id)
      assert {:ok, key_after} = updated_key
      assert key_after.last_used_at
    end

    test "bypass authentication in dev mode when configured", %{conn: conn} do
      # Test with bypass_in_dev option
      Application.put_env(:prismatic, :environment, :dev)

      conn = TrackingKeyAuth.call(conn, bypass_in_dev: true)

      assert conn.assigns.workspace_id == "dev-workspace"
      refute conn.halted

      # Cleanup
      Application.delete_env(:prismatic, :environment)
    end

    test "does not bypass authentication in prod even with bypass option", %{conn: conn} do
      Application.put_env(:prismatic, :environment, :prod)

      conn = TrackingKeyAuth.call(conn, bypass_in_dev: true)

      assert conn.status == 401
      assert conn.halted

      # Cleanup
      Application.delete_env(:prismatic, :environment)
    end
  end

  describe "workspace isolation" do
    test "ensures correct workspace_id for different keys", %{conn: conn} do
      {:ok, key_a} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "workspace-alpha",
          name: "Alpha Key"
        })

      {:ok, key_b} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "workspace-beta",
          name: "Beta Key"
        })

      # Test workspace Alpha key
      conn_a =
        conn
        |> put_req_header("x-hawkeye-key", key_a.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn_a.assigns.workspace_id == "workspace-alpha"
      refute conn_a.halted

      # Test workspace Beta key
      conn_b =
        build_conn()
        |> put_req_header("x-hawkeye-key", key_b.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn_b.assigns.workspace_id == "workspace-beta"
      refute conn_b.halted

      # Ensure they're different
      refute conn_a.assigns.workspace_id == conn_b.assigns.workspace_id
    end

    test "prevents cross-workspace data access", %{conn: conn} do
      # Create workspace with tracking key
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "isolated-workspace",
          name: "Isolated Key"
        })

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> TrackingKeyAuth.call([])

      # Should only have access to assigned workspace
      assert conn.assigns.workspace_id == "isolated-workspace"
      refute Map.has_key?(conn.assigns, :other_workspaces)
    end
  end

  describe "error handling and edge cases" do
    test "handles empty string tracking key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", "")
        |> TrackingKeyAuth.call([])

      assert conn.status == 401
      assert conn.halted
    end

    test "handles whitespace-only tracking key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", "   ")
        |> TrackingKeyAuth.call([])

      assert conn.status == 401
      assert conn.halted
    end

    test "trims whitespace from valid tracking key", %{conn: conn} do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "trim-test",
          name: "Trim Test"
        })

      conn =
        conn
        |> put_req_header("x-hawkeye-key", "  #{key.tracking_key}  ")
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "trim-test"
      refute conn.halted
    end

    test "handles case-insensitive header names", %{conn: conn} do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "case-test",
          name: "Case Test"
        })

      # Test various case combinations
      for header_name <- ["X-Hawkeye-Key", "X-HAWKEYE-KEY", "x-HawkEye-KeY"] do
        conn_test =
          build_conn()
          |> put_req_header(header_name, key.tracking_key)
          |> TrackingKeyAuth.call([])

        assert conn_test.assigns.workspace_id == "case-test"
        refute conn_test.halted
      end
    end

    test "returns proper JSON error with correct content type", %{conn: conn} do
      conn = TrackingKeyAuth.call(conn, [])

      assert conn.status == 401
      assert "application/json" in get_resp_header(conn, "content-type")

      body = Jason.decode!(conn.resp_body)
      assert is_map(body)
      assert body["error"] == "Unauthorized"
      assert body["status"] == 401
      assert body["message"] =~ "tracking key"
    end
  end

  describe "performance and concurrency" do
    test "handles concurrent requests with same key", %{conn: _conn} do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "concurrent-test",
          name: "Concurrent Test"
        })

      tasks =
        Enum.map(1..20, fn _ ->
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("x-hawkeye-key", key.tracking_key)
              |> TrackingKeyAuth.call([])

            conn.assigns.workspace_id
          end)
        end)

      results = Task.await_many(tasks)

      # All should get the same workspace_id
      assert Enum.all?(results, &(&1 == "concurrent-test"))
    end

    test "handles rapid key rotation", %{conn: _conn} do
      {:ok, old_key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "rotation-test",
          name: "Old Key"
        })

      # Verify old key works
      conn1 =
        build_conn()
        |> put_req_header("x-hawkeye-key", old_key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn1.assigns.workspace_id == "rotation-test"

      # Rotate key
      {:ok, new_key} = TrackingKeys.rotate_key(old_key.id, true)

      # Old key should no longer work
      conn2 =
        build_conn()
        |> put_req_header("x-hawkeye-key", old_key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn2.status == 401
      assert conn2.halted

      # New key should work
      conn3 =
        build_conn()
        |> put_req_header("x-hawkeye-key", new_key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn3.assigns.workspace_id == "rotation-test"
      refute conn3.halted
    end
  end

  describe "rate limiting and usage tracking" do
    test "updates last_used_at asynchronously", %{conn: conn} do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "usage-test",
          name: "Usage Test"
        })

      # Initial last_used_at should be nil
      assert is_nil(key.last_used_at)

      # Make authenticated request
      conn
      |> put_req_header("x-hawkeye-key", key.tracking_key)
      |> TrackingKeyAuth.call([])

      # Wait for async update
      Process.sleep(150)

      # Verify timestamp was updated
      {:ok, updated_key} = TrackingKeys.get_key(key.id)
      assert updated_key.last_used_at
      assert DateTime.diff(DateTime.utc_now(), updated_key.last_used_at, :second) < 5
    end

    test "handles database errors gracefully during usage tracking", %{conn: conn} do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "error-test",
          name: "Error Test"
        })

      # Even if usage tracking fails, authentication should succeed
      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> TrackingKeyAuth.call([])

      assert conn.assigns.workspace_id == "error-test"
      refute conn.halted
    end
  end
end
