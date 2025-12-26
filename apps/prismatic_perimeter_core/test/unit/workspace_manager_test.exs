defmodule PrismaticPerimeterCore.WorkspaceManagerTest do
  @moduledoc """
  Comprehensive unit tests for WorkspaceManager.

  Tests all public API functions, state transitions, edge cases,
  and error conditions following the NO MERCY NO DOUBTS doctrine.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterCore.{WorkspaceManager, AuditTrail, Telemetry}

  @moduletag :unit

  setup do
    # Stop any existing services if running
    for module <- [WorkspaceManager, AuditTrail, Telemetry] do
      case GenServer.whereis(module) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 5_000)
      end
    end

    # Give time for cleanup
    Process.sleep(50)

    # Start required services (WorkspaceManager depends on Telemetry and AuditTrail)
    {:ok, _telemetry_pid} = Telemetry.start_link([])
    {:ok, _audit_pid} = AuditTrail.start_link([])
    {:ok, pid} = WorkspaceManager.start_link([
      max_workspaces: 10,
      default_timeout_ms: 5_000,
      resource_cleanup_interval_ms: 60_000
    ])

    on_exit(fn ->
      for module <- [WorkspaceManager, AuditTrail, Telemetry] do
        case GenServer.whereis(module) do
          nil -> :ok
          process_pid when is_pid(process_pid) ->
            if Process.alive?(process_pid) do
              GenServer.stop(process_pid, :normal, 5_000)
            end
        end
      end
    end)

    %{pid: pid}
  end

  defp valid_workspace_config do
    %{
      type: :investigation,
      security_level: :high,
      resource_limits: %{memory_mb: 512, cpu_percent: 50},
      trust_level: :semi_trusted,
      metadata: %{test: true}
    }
  end

  describe "WorkspaceManager.start_link/1" do
    test "starts successfully with valid config" do
      # Manager already started in setup
      assert is_pid(GenServer.whereis(WorkspaceManager))
    end

    test "initializes with empty workspaces" do
      {:ok, status} = WorkspaceManager.get_system_status()
      assert status.total_workspaces == 0
      assert status.active_workspaces == 0
    end
  end

  describe "WorkspaceManager.create/1" do
    test "creates workspace successfully with valid config" do
      config = valid_workspace_config()
      assert {:ok, workspace_id} = WorkspaceManager.create(config)
      assert is_binary(workspace_id)
      assert String.starts_with?(workspace_id, "ws_")
    end

    test "prevents creation when max capacity reached", %{pid: pid} do
      # Stop existing WorkspaceManager and restart with max_workspaces: 2
      GenServer.stop(pid, :normal, 5_000)
      Process.sleep(50)

      {:ok, _new_pid} = WorkspaceManager.start_link(max_workspaces: 2)
      config = valid_workspace_config()

      # Create up to limit
      assert {:ok, _} = WorkspaceManager.create(config)
      assert {:ok, _} = WorkspaceManager.create(config)

      # Should fail at capacity
      assert {:error, :max_workspaces_reached} = WorkspaceManager.create(config)
    end

    test "validates workspace config - missing fields" do
      # Missing required fields
      assert {:error, {:invalid_config, {:missing_required_fields, _}}} =
               WorkspaceManager.create(%{})
    end

    test "returns unique IDs for each workspace" do
      config = valid_workspace_config()

      {:ok, id1} = WorkspaceManager.create(config)
      {:ok, id2} = WorkspaceManager.create(config)
      {:ok, id3} = WorkspaceManager.create(config)

      assert id1 != id2
      assert id2 != id3
      assert id1 != id3
    end
  end

  describe "WorkspaceManager.get_status/1" do
    test "returns workspace status for existing workspace" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      # Wait for workspace activation
      Process.sleep(150)

      assert {:ok, status} = WorkspaceManager.get_status(workspace_id)
      assert status.id == workspace_id
      assert status.config.type == :investigation
      assert status.status in [:creating, :active]
      assert %DateTime{} = status.created_at
    end

    test "returns error for non-existent workspace" do
      assert {:error, :not_found} = WorkspaceManager.get_status("non_existent_ws")
    end

    test "includes resource usage" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)
      Process.sleep(150)

      {:ok, status} = WorkspaceManager.get_status(workspace_id)
      assert is_map(status.resource_usage)
      assert Map.has_key?(status.resource_usage, :memory_mb)
      assert Map.has_key?(status.resource_usage, :cpu_percent)
    end
  end

  describe "WorkspaceManager.destroy/1" do
    test "destroys existing workspace" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      assert :ok = WorkspaceManager.destroy(workspace_id)
      assert {:error, :not_found} = WorkspaceManager.get_status(workspace_id)
    end

    test "returns error for non-existent workspace" do
      assert {:error, :not_found} = WorkspaceManager.destroy("non_existent")
    end

    test "handles concurrent destruction attempts" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      # Start multiple tasks trying to destroy the same workspace
      tasks = for _ <- 1..5 do
        Task.async(fn -> WorkspaceManager.destroy(workspace_id) end)
      end

      results = Enum.map(tasks, &Task.await/1)

      # One should succeed, others should fail
      successes = Enum.count(results, &(&1 == :ok))
      failures = Enum.count(results, &(match?({:error, :not_found}, &1)))

      assert successes == 1
      assert failures == 4
    end
  end

  describe "WorkspaceManager.list_active/0" do
    test "returns empty list when no workspaces exist" do
      assert {:ok, []} = WorkspaceManager.list_active()
    end

    test "returns all active workspaces" do
      config = valid_workspace_config()

      # Create multiple workspaces
      {:ok, id1} = WorkspaceManager.create(config)
      {:ok, id2} = WorkspaceManager.create(config)
      {:ok, id3} = WorkspaceManager.create(config)

      # Wait for activation
      Process.sleep(150)

      {:ok, workspaces} = WorkspaceManager.list_active()
      returned_ids = Enum.map(workspaces, & &1.id)

      assert length(workspaces) == 3
      assert id1 in returned_ids
      assert id2 in returned_ids
      assert id3 in returned_ids
    end

    test "excludes destroyed workspaces" do
      config = valid_workspace_config()

      {:ok, id1} = WorkspaceManager.create(config)
      {:ok, id2} = WorkspaceManager.create(config)
      Process.sleep(150)

      {:ok, workspaces_before} = WorkspaceManager.list_active()
      assert length(workspaces_before) == 2

      :ok = WorkspaceManager.destroy(id1)

      {:ok, workspaces_after} = WorkspaceManager.list_active()
      assert length(workspaces_after) == 1
      assert hd(workspaces_after).id == id2
    end
  end

  describe "WorkspaceManager.suspend/1 and resume/1" do
    test "suspends active workspace" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)
      Process.sleep(150)

      assert :ok = WorkspaceManager.suspend(workspace_id)

      {:ok, status} = WorkspaceManager.get_status(workspace_id)
      assert status.status == :suspended
    end

    test "resumes suspended workspace" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)
      Process.sleep(150)

      :ok = WorkspaceManager.suspend(workspace_id)
      assert :ok = WorkspaceManager.resume(workspace_id)

      {:ok, status} = WorkspaceManager.get_status(workspace_id)
      assert status.status == :active
    end

    test "returns error when suspending non-existent workspace" do
      assert {:error, :not_found} = WorkspaceManager.suspend("non_existent")
    end

    test "returns error when resuming non-suspended workspace" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)
      Process.sleep(150)

      # Try to resume an active workspace
      assert {:error, :not_suspended} = WorkspaceManager.resume(workspace_id)
    end
  end

  describe "WorkspaceManager.get_system_status/0" do
    test "returns comprehensive system status" do
      config = valid_workspace_config()

      # Create some workspaces for meaningful stats
      for _ <- 1..3 do
        WorkspaceManager.create(config)
      end

      Process.sleep(150)

      assert {:ok, status} = WorkspaceManager.get_system_status()

      assert status.total_workspaces == 3
      assert status.active_workspaces == 3
      assert is_map(status.stats)
      assert is_map(status.resource_usage)
      assert is_map(status.config)
    end

    test "includes performance metrics" do
      {:ok, status} = WorkspaceManager.get_system_status()

      assert Map.has_key?(status, :stats)
      assert Map.has_key?(status.stats, :total_created)
      assert Map.has_key?(status.stats, :total_destroyed)
      assert Map.has_key?(status.stats, :current_active)
    end
  end

  describe "WorkspaceManager.health_check/0" do
    test "returns :ok for healthy system" do
      assert :ok = WorkspaceManager.health_check()
    end

    test "detects capacity issues", %{pid: pid} do
      # Restart WorkspaceManager with max_workspaces: 1
      GenServer.stop(pid, :normal, 5_000)
      Process.sleep(50)

      {:ok, _new_pid} = WorkspaceManager.start_link(max_workspaces: 1)
      config = valid_workspace_config()

      # Fill to capacity
      {:ok, _} = WorkspaceManager.create(config)

      # Health check should detect capacity reached
      result = WorkspaceManager.health_check()
      assert result == {:error, :max_capacity_reached}
    end
  end

  describe "WorkspaceManager replay functionality" do
    test "starts replay recording" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      assert {:ok, replay_id} = WorkspaceManager.start_replay_recording(workspace_id)
      assert is_binary(replay_id)
      assert String.starts_with?(replay_id, "replay_")
    end

    test "stops replay recording" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      {:ok, _replay_id} = WorkspaceManager.start_replay_recording(workspace_id)
      assert {:ok, replay_log} = WorkspaceManager.stop_replay_recording(workspace_id)

      assert replay_log.workspace_id == workspace_id
      assert %DateTime{} = replay_log.stopped_at
    end

    test "returns error for non-existent workspace" do
      assert {:error, :workspace_not_found} = WorkspaceManager.start_replay_recording("non_existent")
    end
  end

  describe "WorkspaceManager error handling" do
    test "handles GenServer crashes gracefully" do
      config = valid_workspace_config()
      {:ok, workspace_id} = WorkspaceManager.create(config)

      # Get current pid
      pid = GenServer.whereis(WorkspaceManager)

      # Trap exits so we don't crash when killing the process
      Process.flag(:trap_exit, true)

      # Unlink before killing to prevent cascading to test process
      Process.unlink(pid)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      Process.sleep(100)

      # We need Telemetry and AuditTrail for WorkspaceManager
      # Stop any existing instances first
      for module <- [AuditTrail, Telemetry] do
        case GenServer.whereis(module) do
          nil -> :ok
          p when is_pid(p) ->
            if Process.alive?(p), do: GenServer.stop(p, :normal, 1_000)
        end
      end

      Process.sleep(50)
      {:ok, _telemetry} = Telemetry.start_link([])
      {:ok, _audit} = AuditTrail.start_link([])

      {:ok, new_pid} = WorkspaceManager.start_link([])
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      # Old workspace should be gone (not persisted)
      assert {:error, :not_found} = WorkspaceManager.get_status(workspace_id)
    end
  end
end
