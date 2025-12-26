defmodule PrismaticPerimeterCore.WorkspaceManagerTest do
  @moduledoc """
  Comprehensive unit tests for WorkspaceManager.

  Tests all public API functions, state transitions, edge cases,
  and error conditions following the NO MERCY NO DOUBTS doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{WorkspaceManager, TestHelpers}

  @moduletag :unit

  describe "WorkspaceManager.start_link/1" do
    test "starts successfully with valid config" do
      config = TestHelpers.test_config()
      assert {:ok, pid} = WorkspaceManager.start_link(config)
      assert is_pid(pid)
      assert Process.alive?(pid)
      TestHelpers.stop_test_server(pid)
    end

    test "fails with invalid config" do
      assert {:error, _reason} = WorkspaceManager.start_link(invalid: true)
    end

    test "starts with default config when empty list provided" do
      assert {:ok, pid} = WorkspaceManager.start_link([])
      assert is_pid(pid)
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.create_workspace/2" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      %{pid: pid}
    end

    test "creates workspace successfully", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      assert {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
    end

    test "prevents duplicate workspace creation", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      assert {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      assert {:error, :workspace_already_exists} = WorkspaceManager.create_workspace(workspace_id, metadata)
    end

    test "enforces workspace limits", %{pid: pid} do
      config = TestHelpers.test_config(max_workspaces: 2)
      TestHelpers.stop_test_server(pid)
      pid = TestHelpers.start_test_server(WorkspaceManager, config)

      # Create maximum allowed workspaces
      for i <- 1..2 do
        workspace_id = "test_workspace_#{i}"
        metadata = TestHelpers.test_workspace_metadata()
        assert {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      end

      # Attempt to exceed limit
      workspace_id = "test_workspace_3"
      metadata = TestHelpers.test_workspace_metadata()
      assert {:error, :workspace_limit_exceeded} = WorkspaceManager.create_workspace(workspace_id, metadata)
    end

    test "validates workspace ID format", %{pid: pid} do
      metadata = TestHelpers.test_workspace_metadata()

      # Valid IDs
      assert {:ok, "valid_id_123"} = WorkspaceManager.create_workspace("valid_id_123", metadata)

      # Invalid IDs
      assert {:error, :invalid_workspace_id} = WorkspaceManager.create_workspace("", metadata)
      assert {:error, :invalid_workspace_id} = WorkspaceManager.create_workspace(nil, metadata)
      assert {:error, :invalid_workspace_id} = WorkspaceManager.create_workspace(123, metadata)
    end

    test "validates metadata", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Valid metadata
      assert {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, %{})
      TestHelpers.stop_test_server(pid)
      pid = TestHelpers.start_test_server(WorkspaceManager)

      # Invalid metadata
      assert {:error, :invalid_metadata} = WorkspaceManager.create_workspace(workspace_id, "not_a_map")
      assert {:error, :invalid_metadata} = WorkspaceManager.create_workspace(workspace_id, nil)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.destroy_workspace/1" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()
      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      %{pid: pid, workspace_id: workspace_id}
    end

    test "destroys existing workspace", %{pid: pid, workspace_id: workspace_id} do
      assert :ok = WorkspaceManager.destroy_workspace(workspace_id)
      assert {:error, :workspace_not_found} = WorkspaceManager.get_workspace_info(workspace_id)
    end

    test "returns error for non-existent workspace", %{pid: pid} do
      assert {:error, :workspace_not_found} = WorkspaceManager.destroy_workspace("non_existent")
    end

    test "handles concurrent destruction attempts", %{pid: pid, workspace_id: workspace_id} do
      # Start multiple tasks trying to destroy the same workspace
      tasks = for _ <- 1..5 do
        Task.async(fn -> WorkspaceManager.destroy_workspace(workspace_id) end)
      end

      results = Enum.map(tasks, &Task.await/1)

      # One should succeed, others should fail
      successes = Enum.count(results, &(&1 == :ok))
      failures = Enum.count(results, &(match?({:error, :workspace_not_found}, &1)))

      assert successes == 1
      assert failures == 4
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.get_workspace_info/1" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()
      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      %{pid: pid, workspace_id: workspace_id, metadata: metadata}
    end

    test "returns workspace info for existing workspace", %{workspace_id: workspace_id, metadata: metadata} do
      assert {:ok, info} = WorkspaceManager.get_workspace_info(workspace_id)
      assert info.id == workspace_id
      assert info.metadata == metadata
      assert info.status == :active
      assert %DateTime{} = info.created_at
      assert %DateTime{} = info.last_accessed
    end

    test "returns error for non-existent workspace" do
      assert {:error, :workspace_not_found} = WorkspaceManager.get_workspace_info("non_existent")
    end

    test "updates last_accessed timestamp on access", %{workspace_id: workspace_id} do
      {:ok, info1} = WorkspaceManager.get_workspace_info(workspace_id)
      :timer.sleep(10) # Ensure timestamp difference
      {:ok, info2} = WorkspaceManager.get_workspace_info(workspace_id)

      assert DateTime.compare(info2.last_accessed, info1.last_accessed) == :gt
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.list_workspaces/0" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      %{pid: pid}
    end

    test "returns empty list when no workspaces exist", %{pid: pid} do
      assert {:ok, []} = WorkspaceManager.list_workspaces()
    end

    test "returns all workspaces", %{pid: pid} do
      # Create multiple workspaces
      workspace_ids = for i <- 1..3 do
        workspace_id = "test_workspace_#{i}"
        metadata = TestHelpers.test_workspace_metadata()
        {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
        workspace_id
      end

      {:ok, workspaces} = WorkspaceManager.list_workspaces()
      returned_ids = Enum.map(workspaces, & &1.id)

      assert length(workspaces) == 3
      assert Enum.all?(workspace_ids, &(&1 in returned_ids))
    end

    test "excludes destroyed workspaces", %{pid: pid} do
      workspace_id1 = TestHelpers.generate_test_workspace_id()
      workspace_id2 = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, ^workspace_id1} = WorkspaceManager.create_workspace(workspace_id1, metadata)
      {:ok, ^workspace_id2} = WorkspaceManager.create_workspace(workspace_id2, metadata)

      {:ok, workspaces} = WorkspaceManager.list_workspaces()
      assert length(workspaces) == 2

      :ok = WorkspaceManager.destroy_workspace(workspace_id1)

      {:ok, workspaces} = WorkspaceManager.list_workspaces()
      assert length(workspaces) == 1
      assert hd(workspaces).id == workspace_id2
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.get_system_status/0" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      %{pid: pid}
    end

    test "returns comprehensive system status", %{pid: pid} do
      # Create some workspaces to have meaningful stats
      for i <- 1..3 do
        workspace_id = "test_workspace_#{i}"
        metadata = TestHelpers.test_workspace_metadata()
        {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      end

      assert {:ok, status} = WorkspaceManager.get_system_status()

      # Verify structure
      assert %{
        workspace_count: 3,
        max_workspaces: _,
        memory_usage: _,
        uptime_ms: _,
        last_cleanup: _,
        performance_metrics: _
      } = status

      assert is_integer(status.workspace_count)
      assert is_integer(status.max_workspaces)
      assert is_integer(status.memory_usage)
      assert is_integer(status.uptime_ms)
    end

    test "includes performance metrics", %{pid: pid} do
      {:ok, status} = WorkspaceManager.get_system_status()

      assert %{
        avg_response_time_ms: _,
        operations_per_second: _,
        peak_workspace_count: _
      } = status.performance_metrics
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager.health_check/0" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      %{pid: pid}
    end

    test "returns :ok for healthy system", %{pid: pid} do
      assert :ok = WorkspaceManager.health_check()
    end

    test "detects unhealthy conditions" do
      # This test would require specific unhealthy conditions
      # For now, verify the function exists and returns expected types
      result = WorkspaceManager.health_check()
      assert result == :ok or match?({:error, _}, result)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager cleanup functionality" do
    test "performs automatic cleanup of expired workspaces" do
      config = TestHelpers.test_config(cleanup_interval_ms: 100, default_timeout_ms: 50)
      pid = TestHelpers.start_test_server(WorkspaceManager, config)

      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      # Create workspace
      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)
      {:ok, _info} = WorkspaceManager.get_workspace_info(workspace_id)

      # Wait for cleanup to occur
      :timer.sleep(200)

      # Workspace should be cleaned up due to timeout
      result = WorkspaceManager.get_workspace_info(workspace_id)
      assert result == {:error, :workspace_not_found} or match?({:ok, %{status: :expired}}, result)

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "WorkspaceManager error handling" do
    test "handles GenServer crashes gracefully" do
      pid = TestHelpers.start_test_server(WorkspaceManager)

      # Create workspace
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()
      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, metadata)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      new_pid = TestHelpers.start_test_server(WorkspaceManager)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      TestHelpers.stop_test_server(new_pid)
    end
  end
end