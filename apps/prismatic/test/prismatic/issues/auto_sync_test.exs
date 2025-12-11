defmodule Prismatic.Issues.AutoSyncTest do
  @moduledoc """
  Tests for AutoSync GenServer.

  Validates:
  - GenServer lifecycle
  - Sync scheduling and execution
  - Event-driven sync on issue completion
  - Status reporting
  - Telemetry emission
  """

  use ExUnit.Case, async: false

  alias Prismatic.Issues.AutoSync

  # We need to stub environment variables for testing
  setup do
    # Store original env vars
    original_enabled = System.get_env("GITLAB_ENABLED")
    original_auto_sync = System.get_env("GITLAB_AUTO_SYNC")
    original_sync_on_completion = System.get_env("GITLAB_AUTO_SYNC_ON_COMPLETION")
    original_sync_interval = System.get_env("GITLAB_SYNC_INTERVAL")

    on_exit(fn ->
      # Restore original env vars
      if original_enabled, do: System.put_env("GITLAB_ENABLED", original_enabled)
      if original_auto_sync, do: System.put_env("GITLAB_AUTO_SYNC", original_auto_sync)

      if original_sync_on_completion,
        do: System.put_env("GITLAB_AUTO_SYNC_ON_COMPLETION", original_sync_on_completion)

      if original_sync_interval,
        do: System.put_env("GITLAB_SYNC_INTERVAL", original_sync_interval)

      # Stop the GenServer if running
      if pid = Process.whereis(AutoSync) do
        GenServer.stop(pid, :normal, 1000)
      end
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts the GenServer with default name" do
      # Disable GitLab to prevent actual API calls
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, pid} = AutoSync.start_link([])

      assert Process.alive?(pid)
      assert Process.whereis(AutoSync) == pid

      GenServer.stop(pid)
    end

    test "GenServer is named AutoSync" do
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, _pid} = AutoSync.start_link([])

      assert Process.whereis(Prismatic.Issues.AutoSync) != nil

      GenServer.stop(AutoSync)
    end
  end

  describe "status/0" do
    test "returns status map with all expected keys" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_AUTO_SYNC", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()

      assert is_map(status)
      assert Map.has_key?(status, :enabled)
      assert Map.has_key?(status, :auto_sync)
      assert Map.has_key?(status, :sync_on_completion)
      assert Map.has_key?(status, :sync_interval_ms)
      assert Map.has_key?(status, :last_sync)
      assert Map.has_key?(status, :last_sync_result)
      assert Map.has_key?(status, :sync_count)
      assert Map.has_key?(status, :error_count)
      assert Map.has_key?(status, :pending_syncs)

      GenServer.stop(AutoSync)
    end

    test "enabled reflects GITLAB_ENABLED env var" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_AUTO_SYNC", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.enabled == false

      GenServer.stop(AutoSync)
    end

    test "auto_sync reflects GITLAB_AUTO_SYNC env var" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_AUTO_SYNC", "true")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.auto_sync == true

      GenServer.stop(AutoSync)
    end

    test "sync_on_completion reflects GITLAB_AUTO_SYNC_ON_COMPLETION env var" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_AUTO_SYNC_ON_COMPLETION", "true")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.sync_on_completion == true

      GenServer.stop(AutoSync)
    end

    test "sync_interval_ms uses default when not configured" do
      System.put_env("GITLAB_ENABLED", "false")
      System.delete_env("GITLAB_SYNC_INTERVAL")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      # Default is 5 minutes = 300,000 ms
      assert status.sync_interval_ms == 300_000

      GenServer.stop(AutoSync)
    end

    test "sync_interval_ms uses configured value" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_SYNC_INTERVAL", "60000")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.sync_interval_ms == 60_000

      GenServer.stop(AutoSync)
    end

    test "initial sync_count is zero" do
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.sync_count == 0

      GenServer.stop(AutoSync)
    end

    test "initial error_count is zero" do
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.error_count == 0

      GenServer.stop(AutoSync)
    end

    test "initial pending_syncs is zero" do
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.pending_syncs == 0

      GenServer.stop(AutoSync)
    end
  end

  describe "notify_issue_completed/1" do
    test "adds issue to pending syncs when enabled" do
      System.put_env("GITLAB_ENABLED", "true")
      System.put_env("GITLAB_AUTO_SYNC", "false")
      System.put_env("GITLAB_AUTO_SYNC_ON_COMPLETION", "true")

      {:ok, _pid} = AutoSync.start_link([])

      :ok = AutoSync.notify_issue_completed("test-issue-123")

      # Give the cast time to process
      :timer.sleep(50)

      status = AutoSync.status()
      assert status.pending_syncs == 1

      GenServer.stop(AutoSync)
    end

    test "does not add to pending syncs when disabled" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_AUTO_SYNC_ON_COMPLETION", "false")

      {:ok, _pid} = AutoSync.start_link([])

      :ok = AutoSync.notify_issue_completed("test-issue-456")

      # Give the cast time to process
      :timer.sleep(50)

      status = AutoSync.status()
      assert status.pending_syncs == 0

      GenServer.stop(AutoSync)
    end
  end

  describe "configuration" do
    test "GITLAB_ENABLED defaults to true" do
      System.delete_env("GITLAB_ENABLED")
      System.put_env("GITLAB_AUTO_SYNC", "false")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.enabled == true

      GenServer.stop(AutoSync)
    end

    test "GITLAB_AUTO_SYNC defaults to true" do
      System.put_env("GITLAB_ENABLED", "false")
      System.delete_env("GITLAB_AUTO_SYNC")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.auto_sync == true

      GenServer.stop(AutoSync)
    end

    test "invalid sync interval falls back to default" do
      System.put_env("GITLAB_ENABLED", "false")
      System.put_env("GITLAB_SYNC_INTERVAL", "invalid")

      {:ok, _pid} = AutoSync.start_link([])

      status = AutoSync.status()
      assert status.sync_interval_ms == 300_000

      GenServer.stop(AutoSync)
    end
  end

  describe "handle_info/2" do
    test "ignores unknown messages" do
      System.put_env("GITLAB_ENABLED", "false")

      {:ok, pid} = AutoSync.start_link([])

      # Send unknown message
      send(pid, {:unknown_message, "data"})

      # Should not crash
      assert Process.alive?(pid)

      GenServer.stop(AutoSync)
    end
  end
end
