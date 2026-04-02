defmodule Prismatic.SEADF.FileWatcherTest do
  @moduledoc """
  Tests for Prismatic.SEADF.FileWatcher GenServer.

  Tests initialization, pause/resume, change reporting,
  and status reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.FileWatcher

  describe "struct" do
    test "creates struct with default nil values" do
      watcher = %FileWatcher{}

      assert watcher.watching == nil
      assert watcher.paused == nil
      assert watcher.pending_changes == nil
      assert watcher.last_trigger == nil
      assert watcher.change_counts == nil
      assert watcher.config == nil
      assert watcher.debounce_timer == nil
    end
  end

  describe "start_link/1" do
    test "starts file watcher with default options" do
      assert {:ok, pid} = FileWatcher.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "starts with custom paths" do
      assert {:ok, pid} = FileWatcher.start_link(paths: ["apps/prismatic/lib/"])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_status/0" do
    test "returns status when running" do
      {:ok, _pid} = FileWatcher.start_link([])

      result = FileWatcher.get_status()

      assert match?({:ok, _}, result) or is_map(result)
    after
      safe_stop(FileWatcher)
    end
  end

  describe "pause/0 and resume/0" do
    test "pause returns :ok" do
      {:ok, _pid} = FileWatcher.start_link([])

      assert :ok = FileWatcher.pause()
    after
      safe_stop(FileWatcher)
    end

    test "resume returns :ok" do
      {:ok, _pid} = FileWatcher.start_link([])

      FileWatcher.pause()
      assert :ok = FileWatcher.resume()
    after
      safe_stop(FileWatcher)
    end
  end

  describe "report_change/2" do
    test "accepts manual change report" do
      {:ok, _pid} = FileWatcher.start_link([])

      result =
        FileWatcher.report_change("apps/prismatic/lib/prismatic/seadf/scanner.ex", :modified)

      assert result == :ok or match?({:ok, _}, result)
    after
      safe_stop(FileWatcher)
    end
  end

  describe "get_change_history/1" do
    test "returns history" do
      {:ok, _pid} = FileWatcher.start_link([])

      result = FileWatcher.get_change_history()

      assert is_list(result) or match?({:ok, _}, result)
    after
      safe_stop(FileWatcher)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
