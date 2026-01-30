defmodule PrismaticBlackboard.PersistenceTest do
  use ExUnit.Case, async: true

  alias PrismaticBlackboard.{Persistence, Memory}

  @moduletag :persistence

  setup do
    # Create temp directory for test files
    test_dir =
      Path.join(
        System.tmp_dir!(),
        "blackboard_persistence_test_#{System.unique_integer([:positive])}"
      )

    File.mkdir_p!(test_dir)

    # Start a memory instance
    {:ok, memory_pid} =
      Memory.start_link(name: :"test_memory_persist_#{System.unique_integer([:positive])}")

    on_exit(fn ->
      if Process.alive?(memory_pid), do: GenServer.stop(memory_pid)
      File.rm_rf!(test_dir)
    end)

    %{memory: memory_pid, test_dir: test_dir}
  end

  defp make_frame(id, opts \\ []) do
    %{
      id: id,
      type: Keyword.get(opts, :type, :task),
      data: Keyword.get(opts, :data, %{value: id}),
      created_at: Keyword.get(opts, :created_at, DateTime.utc_now() |> DateTime.truncate(:second))
    }
  end

  describe "save_snapshot/3 and load_snapshot/1" do
    test "saves and loads snapshot successfully", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "test.snapshot")

      # Store some frames
      :ok = Memory.put(memory, make_frame("snap-1"))
      :ok = Memory.put(memory, make_frame("snap-2"))
      :ok = Memory.put(memory, make_frame("snap-3"))

      # Save snapshot
      assert :ok = Persistence.save_snapshot(memory, path)

      # Verify file exists
      assert File.exists?(path)

      # Load snapshot
      {:ok, snapshot} = Persistence.load_snapshot(path)

      assert snapshot.version == 1
      assert snapshot.frame_count == 3
      assert length(snapshot.frames) == 3
      assert is_map(snapshot.stats)
      assert %DateTime{} = snapshot.created_at

      frame_ids = Enum.map(snapshot.frames, & &1.id) |> Enum.sort()
      assert frame_ids == ["snap-1", "snap-2", "snap-3"]
    end

    test "handles empty blackboard", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "empty.snapshot")

      assert :ok = Persistence.save_snapshot(memory, path)

      {:ok, snapshot} = Persistence.load_snapshot(path)
      assert snapshot.frame_count == 0
      assert snapshot.frames == []
    end

    test "load_snapshot returns error for non-existent file" do
      assert {:error, :file_not_found} = Persistence.load_snapshot("/nonexistent/path.snapshot")
    end

    test "load_snapshot returns error for invalid format", %{test_dir: dir} do
      path = Path.join(dir, "invalid.snapshot")
      File.write!(path, "not a valid snapshot")

      assert {:error, :invalid_snapshot_format} = Persistence.load_snapshot(path)
    end

    test "snapshot includes node information", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "node.snapshot")
      :ok = Memory.put(memory, make_frame("node-1"))

      :ok = Persistence.save_snapshot(memory, path)
      {:ok, snapshot} = Persistence.load_snapshot(path)

      assert snapshot.node == node()
    end

    test "creates parent directories automatically", %{memory: memory, test_dir: dir} do
      path = Path.join([dir, "nested", "deep", "dir", "test.snapshot"])
      :ok = Memory.put(memory, make_frame("nested-1"))

      assert :ok = Persistence.save_snapshot(memory, path)
      assert File.exists?(path)
    end

    test "supports specific tier selection", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "tier.snapshot")
      :ok = Memory.put(memory, make_frame("tier-1"))

      assert :ok = Persistence.save_snapshot(memory, path, include_tiers: [:hot])

      {:ok, snapshot} = Persistence.load_snapshot(path)
      assert snapshot.tiers == [:hot]
    end
  end

  describe "restore_snapshot/3" do
    test "restores frames into blackboard", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "restore.snapshot")

      # Store frames
      :ok = Memory.put(memory, make_frame("restore-1"))
      :ok = Memory.put(memory, make_frame("restore-2"))

      # Save snapshot
      :ok = Persistence.save_snapshot(memory, path)

      # Clear blackboard
      Memory.clear_all(memory)
      stats = Memory.get_statistics(memory)
      assert stats.hot_count == 0

      # Restore
      {:ok, restored} = Persistence.restore_snapshot(memory, path)
      assert restored == 2

      # Verify frames are back
      {:ok, frame} = Memory.get(memory, "restore-1")
      assert frame.id == "restore-1"
    end

    test "clears existing data by default before restore", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "clear_restore.snapshot")

      :ok = Memory.put(memory, make_frame("old-data"))
      :ok = Persistence.save_snapshot(memory, path)

      # Add additional data
      :ok = Memory.put(memory, make_frame("new-data"))

      # Restore (should clear new-data)
      {:ok, 1} = Persistence.restore_snapshot(memory, path)

      assert {:error, :not_found} = Memory.get(memory, "new-data")
      assert {:ok, _} = Memory.get(memory, "old-data")
    end

    test "preserves existing data when clear_first is false", %{memory: memory, test_dir: dir} do
      path = Path.join(dir, "no_clear.snapshot")

      :ok = Memory.put(memory, make_frame("keep-me"))
      :ok = Persistence.save_snapshot(memory, path)

      :ok = Memory.put(memory, make_frame("also-keep"))

      {:ok, _} = Persistence.restore_snapshot(memory, path, clear_first: false)

      assert {:ok, _} = Memory.get(memory, "keep-me")
      assert {:ok, _} = Memory.get(memory, "also-keep")
    end
  end

  describe "append_log/2 and replay_log/1" do
    test "appends and replays single operation", %{test_dir: dir} do
      log_path = Path.join(dir, "test.aol")
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      frame = make_frame("log-1", created_at: now)

      assert :ok = Persistence.append_log(log_path, {:put, frame})

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 1

      [entry] = entries
      assert {:put, logged_frame} = entry.operation
      assert logged_frame.id == "log-1"
      assert %DateTime{} = entry.timestamp
      assert is_integer(entry.sequence)
    end

    test "appends multiple operations in order", %{test_dir: dir} do
      log_path = Path.join(dir, "multi.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("log-a")})
      :ok = Persistence.append_log(log_path, {:put, make_frame("log-b")})
      :ok = Persistence.append_log(log_path, {:delete, "log-a"})
      :ok = Persistence.append_log(log_path, {:put, make_frame("log-c")})

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 4

      operations = Enum.map(entries, & &1.operation)
      assert [{:put, _}, {:put, _}, {:delete, "log-a"}, {:put, _}] = operations
    end

    test "replay returns empty list for non-existent log", %{test_dir: dir} do
      log_path = Path.join(dir, "nonexistent.aol")
      {:ok, entries} = Persistence.replay_log(log_path)
      assert entries == []
    end

    test "replay with since filter", %{test_dir: dir} do
      log_path = Path.join(dir, "since.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("early")})
      # Small delay to ensure different timestamps
      Process.sleep(10)
      cutoff = DateTime.utc_now() |> DateTime.truncate(:second)
      Process.sleep(10)
      :ok = Persistence.append_log(log_path, {:put, make_frame("late")})

      {:ok, all_entries} = Persistence.replay_log(log_path)
      assert length(all_entries) == 2

      {:ok, recent_entries} = Persistence.replay_log(log_path, since: cutoff)
      assert length(recent_entries) >= 1
    end

    test "replay with limit", %{test_dir: dir} do
      log_path = Path.join(dir, "limited.aol")

      for i <- 1..10 do
        :ok = Persistence.append_log(log_path, {:put, make_frame("limit-#{i}")})
      end

      {:ok, entries} = Persistence.replay_log(log_path, limit: 3)
      assert length(entries) == 3
    end

    test "creates parent directories automatically", %{test_dir: dir} do
      log_path = Path.join([dir, "nested", "log", "test.aol"])

      assert :ok = Persistence.append_log(log_path, {:put, make_frame("nested-log")})
      assert File.exists?(log_path)
    end

    test "handles delete operations", %{test_dir: dir} do
      log_path = Path.join(dir, "delete.aol")

      :ok = Persistence.append_log(log_path, {:delete, "frame-to-delete"})

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 1
      assert {:delete, "frame-to-delete"} = hd(entries).operation
    end

    test "handles clear operations", %{test_dir: dir} do
      log_path = Path.join(dir, "clear.aol")

      :ok = Persistence.append_log(log_path, {:clear, :hot})

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 1
      assert {:clear, :hot} = hd(entries).operation
    end
  end

  describe "replay_log_into/3" do
    test "replays log into blackboard", %{memory: memory, test_dir: dir} do
      log_path = Path.join(dir, "replay_into.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("replay-1")})
      :ok = Persistence.append_log(log_path, {:put, make_frame("replay-2")})

      {:ok, applied} = Persistence.replay_log_into(memory, log_path)
      assert applied == 2

      assert {:ok, frame} = Memory.get(memory, "replay-1")
      assert frame.id == "replay-1"
    end

    test "applies deletes during replay", %{memory: memory, test_dir: dir} do
      log_path = Path.join(dir, "replay_delete.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("temp")})
      :ok = Persistence.append_log(log_path, {:delete, "temp"})

      {:ok, applied} = Persistence.replay_log_into(memory, log_path)
      assert applied == 2

      assert {:error, :not_found} = Memory.get(memory, "temp")
    end
  end

  describe "compact_log/2" do
    test "compacts log by resolving operations", %{test_dir: dir} do
      log_path = Path.join(dir, "compact.aol")

      # Multiple updates to same frame
      :ok = Persistence.append_log(log_path, {:put, make_frame("item", data: %{v: 1})})
      :ok = Persistence.append_log(log_path, {:put, make_frame("item", data: %{v: 2})})
      :ok = Persistence.append_log(log_path, {:put, make_frame("item", data: %{v: 3})})
      :ok = Persistence.append_log(log_path, {:put, make_frame("other", data: %{v: "x"})})

      # Before compaction: 4 entries
      {:ok, before} = Persistence.replay_log(log_path)
      assert length(before) == 4

      # Compact
      assert :ok = Persistence.compact_log(log_path)

      # After compaction: 2 entries (one per unique ID)
      {:ok, after_entries} = Persistence.replay_log(log_path)
      assert length(after_entries) == 2
    end

    test "removes deleted frames during compaction", %{test_dir: dir} do
      log_path = Path.join(dir, "compact_delete.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("keep")})
      :ok = Persistence.append_log(log_path, {:put, make_frame("remove")})
      :ok = Persistence.append_log(log_path, {:delete, "remove"})

      :ok = Persistence.compact_log(log_path)

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 1

      {:put, frame} = hd(entries).operation
      assert frame.id == "keep"
    end

    test "creates backup by default", %{test_dir: dir} do
      log_path = Path.join(dir, "backup.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("backup-test")})
      :ok = Persistence.compact_log(log_path)

      # Check backup file exists
      backup_files =
        File.ls!(dir)
        |> Enum.filter(&String.starts_with?(&1, "backup.aol.bak"))

      assert length(backup_files) == 1
    end

    test "skips backup when disabled", %{test_dir: dir} do
      log_path = Path.join(dir, "nobackup.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("no-backup")})
      :ok = Persistence.compact_log(log_path, backup: false)

      backup_files =
        File.ls!(dir)
        |> Enum.filter(&String.starts_with?(&1, "nobackup.aol.bak"))

      assert length(backup_files) == 0
    end

    test "handles clear operations during compaction", %{test_dir: dir} do
      log_path = Path.join(dir, "compact_clear.aol")

      :ok = Persistence.append_log(log_path, {:put, make_frame("before-clear")})
      :ok = Persistence.append_log(log_path, {:clear, :all})
      :ok = Persistence.append_log(log_path, {:put, make_frame("after-clear")})

      :ok = Persistence.compact_log(log_path)

      {:ok, entries} = Persistence.replay_log(log_path)
      assert length(entries) == 1

      {:put, frame} = hd(entries).operation
      assert frame.id == "after-clear"
    end

    test "handles empty log", %{test_dir: dir} do
      log_path = Path.join(dir, "empty_compact.aol")
      File.write!(log_path, "")

      assert :ok = Persistence.compact_log(log_path)
    end
  end

  describe "round-trip: save + load + restore" do
    test "complete persistence cycle", %{memory: memory, test_dir: dir} do
      snapshot_path = Path.join(dir, "cycle.snapshot")
      log_path = Path.join(dir, "cycle.aol")

      # Step 1: Store data
      for i <- 1..5 do
        :ok = Memory.put(memory, make_frame("cycle-#{i}", data: %{index: i}))
      end

      # Step 2: Save snapshot
      :ok = Persistence.save_snapshot(memory, snapshot_path)

      # Step 3: Log additional operations
      :ok = Persistence.append_log(log_path, {:put, make_frame("cycle-6", data: %{index: 6})})
      :ok = Persistence.append_log(log_path, {:delete, "cycle-2"})

      # Step 4: Clear and restore from snapshot
      Memory.clear_all(memory)
      {:ok, 5} = Persistence.restore_snapshot(memory, snapshot_path)

      # Step 5: Replay log for additional changes
      {:ok, 2} = Persistence.replay_log_into(memory, log_path)

      # Step 6: Verify final state
      assert {:ok, _} = Memory.get(memory, "cycle-1")
      assert {:error, :not_found} = Memory.get(memory, "cycle-2")
      assert {:ok, _} = Memory.get(memory, "cycle-3")
      assert {:ok, _} = Memory.get(memory, "cycle-6")
    end
  end
end
