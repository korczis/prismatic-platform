defmodule Prismatic.MCP.ParentWatchdogTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.ParentWatchdog

  describe "current_ppid/0" do
    test "returns a positive integer for the running BEAM" do
      assert {:ok, ppid} = ParentWatchdog.current_ppid()
      assert is_integer(ppid)
      assert ppid > 0
    end
  end

  describe "read_ppid/1" do
    test "returns parent of self via ps" do
      self_pid = :os.getpid() |> List.to_integer()
      assert {:ok, ppid} = ParentWatchdog.read_ppid(self_pid)
      assert is_integer(ppid)
      assert ppid > 0
    end

    test "returns error tuple for nonexistent pid" do
      # 999999 is far above typical pid_max on macOS/Linux
      assert {:error, _} = ParentWatchdog.read_ppid(999_999)
    end
  end

  describe "alive?/1" do
    test "returns true for the current pid (we are obviously alive)" do
      self_pid = :os.getpid() |> List.to_integer()
      assert ParentWatchdog.alive?(self_pid) == true
    end

    test "returns false for a clearly dead pid" do
      assert ParentWatchdog.alive?(999_999) == false
    end
  end

  describe "start/0" do
    test "honors MCP_DISABLE_PARENT_WATCHDOG=1 (returns :disabled, does not spawn)" do
      System.put_env("MCP_DISABLE_PARENT_WATCHDOG", "1")
      on_exit(fn -> System.delete_env("MCP_DISABLE_PARENT_WATCHDOG") end)

      assert ParentWatchdog.start() == :disabled
    end

    test "spawns an unlinked watcher process when enabled" do
      System.delete_env("MCP_DISABLE_PARENT_WATCHDOG")

      assert {:ok, pid} = ParentWatchdog.start()
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Must be unlinked — verify by killing it without trapping exits.
      # If it were linked, our test process would die.
      Process.exit(pid, :kill)
      refute Process.alive?(pid)
    end
  end
end
