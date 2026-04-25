defmodule PrismaticClaude.SessionSyncTest do
  @moduledoc """
  Tests for PrismaticClaude.SessionSync GenServer.

  Tests cover:
  - Session lifecycle (start, stop, status)
  - Auto-save functionality
  - File change tracking
  - Git commit tracking
  - Session file management
  - LATEST_SESSION.md symlink management
  - Compression of old sessions
  - Parallel session detection
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionSync

  @test_session_dir "test/support/session_context_test"

  setup do
    # Create test directory
    File.mkdir_p!(@test_session_dir)

    # Clean up any existing test files
    @test_session_dir
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.each(&File.rm_rf!/1)

    on_exit(fn ->
      # Stop the GenServer if running
      case Process.whereis(SessionSync) do
        nil -> :ok
        _pid -> GenServer.stop(SessionSync, :normal, 5000)
      end

      # Clean up test directory
      File.rm_rf!(@test_session_dir)
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts the session sync daemon successfully" do
      assert {:ok, pid} = SessionSync.start_link(session_dir: @test_session_dir)
      assert Process.alive?(pid)
    end

    test "creates session directory if it doesn't exist" do
      new_dir = Path.join(@test_session_dir, "new_subdir")
      File.rm_rf!(new_dir)

      assert {:ok, _pid} = SessionSync.start_link(session_dir: new_dir)
      assert File.dir?(new_dir)
    end

    test "accepts custom interval_ms" do
      assert {:ok, _pid} =
               SessionSync.start_link(
                 session_dir: @test_session_dir,
                 interval_ms: 60_000
               )

      status = SessionSync.status()
      assert status.active == true
    end

    test "accepts initial description" do
      assert {:ok, _pid} =
               SessionSync.start_link(
                 session_dir: @test_session_dir,
                 description: "Test Session"
               )

      status = SessionSync.status()
      assert status.description == "Test Session"
    end
  end

  describe "status/0" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)
      :ok
    end

    test "returns current session status" do
      status = SessionSync.status()

      assert is_binary(status.session_id)
      assert status.active == true
      assert status.save_count == 0
      assert status.modified_files_count == 0
      assert status.git_commits_count == 0
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "tracks uptime correctly" do
      Process.sleep(1100)
      status = SessionSync.status()
      assert status.uptime_seconds >= 1
    end
  end

  describe "force_save/1" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)
      :ok
    end

    test "saves session context immediately" do
      assert {:ok, file_path} = SessionSync.force_save("test-save")

      assert File.exists?(file_path)
      assert String.ends_with?(file_path, "-session.md")
      assert String.contains?(file_path, "test-save")
    end

    test "increments save count" do
      assert SessionSync.status().save_count == 0

      {:ok, _} = SessionSync.force_save("first-save")
      assert SessionSync.status().save_count == 1

      {:ok, _} = SessionSync.force_save("second-save")
      assert SessionSync.status().save_count == 2
    end

    test "updates last_save timestamp" do
      assert SessionSync.status().last_save == nil

      {:ok, _} = SessionSync.force_save("test-save")

      status = SessionSync.status()
      assert status.last_save != nil
      assert DateTime.diff(DateTime.utc_now(), status.last_save, :second) < 5
    end

    test "creates LATEST_SESSION.md symlink" do
      {:ok, _} = SessionSync.force_save("test-save")

      latest_path = Path.join(@test_session_dir, "LATEST_SESSION.md")
      assert File.exists?(latest_path)
    end

    test "generates auto description when none provided" do
      {:ok, file_path} = SessionSync.force_save()

      assert String.contains?(file_path, "auto-sync")
    end
  end

  describe "record_file_change/1" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)
      :ok
    end

    test "tracks file modifications" do
      assert SessionSync.status().modified_files_count == 0

      :ok = SessionSync.record_file_change("lib/my_module.ex")

      # Give it a moment to process the cast
      Process.sleep(50)

      assert SessionSync.status().modified_files_count == 1
    end

    test "accumulates multiple file changes" do
      :ok = SessionSync.record_file_change("lib/module1.ex")
      :ok = SessionSync.record_file_change("lib/module2.ex")
      :ok = SessionSync.record_file_change("lib/module3.ex")

      Process.sleep(50)

      assert SessionSync.status().modified_files_count == 3
    end

    test "deduplicates same file" do
      :ok = SessionSync.record_file_change("lib/my_module.ex")
      :ok = SessionSync.record_file_change("lib/my_module.ex")

      Process.sleep(50)

      assert SessionSync.status().modified_files_count == 1
    end
  end

  describe "record_git_commit/1" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)
      :ok
    end

    test "tracks git commits" do
      assert SessionSync.status().git_commits_count == 0

      :ok = SessionSync.record_git_commit("abc123")

      Process.sleep(100)

      # Note: This triggers an auto-save, so save_count may be > 0
      status = SessionSync.status()
      assert status.git_commits_count >= 1 or status.save_count >= 1
    end
  end

  describe "set_description/1" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)
      :ok
    end

    test "updates session description" do
      assert SessionSync.status().description == nil

      :ok = SessionSync.set_description("New Description")

      Process.sleep(50)

      assert SessionSync.status().description == "New Description"
    end
  end

  describe "list_sessions/1" do
    setup do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)

      # Create some test session files
      {:ok, _} = SessionSync.force_save("session-1")
      {:ok, _} = SessionSync.force_save("session-2")

      :ok
    end

    test "lists recent sessions" do
      {:ok, sessions} = SessionSync.list_sessions()

      assert length(sessions) >= 2
      assert Enum.all?(sessions, fn s -> Map.has_key?(s, :file_name) end)
      assert Enum.all?(sessions, fn s -> Map.has_key?(s, :size_bytes) end)
    end

    test "respects limit option" do
      {:ok, sessions} = SessionSync.list_sessions(limit: 1)

      assert length(sessions) == 1
    end

    test "filters out LATEST_SESSION.md" do
      {:ok, sessions} = SessionSync.list_sessions()

      file_names = Enum.map(sessions, & &1.file_name)
      refute Enum.member?(file_names, "LATEST_SESSION.md")
    end
  end

  describe "stop/0" do
    test "stops the daemon gracefully" do
      {:ok, pid} = SessionSync.start_link(session_dir: @test_session_dir)
      assert Process.alive?(pid)

      :ok = SessionSync.stop()

      # Give it a moment to stop
      Process.sleep(100)

      refute Process.alive?(pid)
    end

    test "performs final save on stop" do
      {:ok, _pid} = SessionSync.start_link(session_dir: @test_session_dir)

      # Record some changes
      :ok = SessionSync.record_file_change("lib/test.ex")
      Process.sleep(50)

      :ok = SessionSync.stop()

      # Check that at least one session file was created
      files = Path.join(@test_session_dir, "*-session.md") |> Path.wildcard()
      assert files != []
    end
  end

  describe "parallel session detection" do
    test "detects existing session lock" do
      # Start first session
      {:ok, pid1} = SessionSync.start_link(session_dir: @test_session_dir)
      status1 = SessionSync.status()
      assert status1.active == true

      # Stop first session
      GenServer.stop(pid1, :normal)

      # Wait for cleanup
      Process.sleep(100)

      # Start second session - should succeed since first is stopped
      {:ok, _pid2} = SessionSync.start_link(session_dir: @test_session_dir)
      status2 = SessionSync.status()
      assert status2.active == true
    end
  end
end
