defmodule AppIde.AIAD.WatcherTest do
  use ExUnit.Case, async: true

  alias AppIde.AIAD.Watcher

  @fixture_root Path.join([System.tmp_dir!(), "app_ide_watcher_test_#{:rand.uniform(100_000)}"])

  setup do
    # Create fixture directory structure
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/agents"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/commands"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/workflows"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/quality-dna"))

    # Create a sample file
    File.write!(
      Path.join(@fixture_root, ".aiad/agents/watch-agent.agent.md"),
      "# watch-agent\n\nTest agent for watcher.\n"
    )

    File.write!(
      Path.join(@fixture_root, ".claude/quality-dna/current-state.json"),
      Jason.encode!(%{quality_score: 100, enforcement_level: "optimal"})
    )

    # Start anonymous process to avoid conflict with supervised named process
    test_name = :"watcher_test_#{:rand.uniform(100_000)}"
    {:ok, pid} = Watcher.start_link(project_root: @fixture_root, name: test_name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
      File.rm_rf!(@fixture_root)
    end)

    %{pid: pid, test_name: test_name}
  end

  describe "start_link/1" do
    test "starts the watcher process", %{pid: pid} do
      assert Process.alive?(pid)
    end
  end

  describe "status" do
    test "returns watcher status", %{pid: pid} do
      status = GenServer.call(pid, :status, 5_000)

      assert status.project_root == @fixture_root
      assert is_list(status.watched_dirs)
      assert is_integer(status.tracked_files)
      assert status.tracked_files >= 2
      assert is_integer(status.changes_detected)
      assert is_integer(status.poll_interval_ms)
    end
  end

  describe "check_now" do
    test "triggers an immediate check", %{pid: pid} do
      # Add a new file
      File.write!(
        Path.join(@fixture_root, ".aiad/agents/new-agent.agent.md"),
        "# new-agent\n\nNew agent added.\n"
      )

      # Trigger check
      GenServer.cast(pid, :check_now)

      # Wait for processing
      Process.sleep(200)

      status = GenServer.call(pid, :status, 5_000)
      assert status.last_check != nil
    end
  end

  describe "file change detection" do
    test "detects new files", %{pid: pid} do
      initial_status = GenServer.call(pid, :status, 5_000)
      initial_changes = initial_status.changes_detected

      # Add a new file
      File.write!(
        Path.join(@fixture_root, ".aiad/commands/new-cmd.cmd.md"),
        "# /new-cmd\n\nNew command.\n"
      )

      # Force immediate check
      GenServer.cast(pid, :check_now)
      Process.sleep(200)

      status = GenServer.call(pid, :status, 5_000)
      assert status.changes_detected > initial_changes
    end

    test "detects modified files", %{pid: pid} do
      initial_status = GenServer.call(pid, :status, 5_000)
      initial_changes = initial_status.changes_detected

      # Wait a bit to ensure different mtime
      Process.sleep(1100)

      # Modify existing file
      File.write!(
        Path.join(@fixture_root, ".aiad/agents/watch-agent.agent.md"),
        "# watch-agent\n\nUpdated agent content.\n"
      )

      GenServer.cast(pid, :check_now)
      Process.sleep(200)

      status = GenServer.call(pid, :status, 5_000)
      assert status.changes_detected > initial_changes
    end
  end
end
