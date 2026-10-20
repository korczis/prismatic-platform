defmodule Prismatic.Autoevolve.GateCommandTest do
  @moduledoc """
  Regression tests for #2088: a gate command must have a real deadline, and the deadline (or
  the caller's death) must kill the whole OS process tree, not only the port's own process.
  #2126: truncated output says so, and the kill waits for the child's exit status instead of
  polling `ps`.

  Every command here is a short `sh` invocation; nothing spawns `mix`. The sleep durations
  carry a unique fractional part so `ps` can find exactly this test's processes.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Autoevolve.GateCommand

  @moduletag timeout: 60_000

  describe "run/2" do
    test "returns the output and exit status of a command that finishes" do
      assert {:ok, "hi\n", 3} = GateCommand.run(["sh", "-c", "echo hi; exit 3"])
    end

    test "returns a typed error for a missing executable" do
      assert {:error, {:executable_not_found, "prismatic-no-such-gate-binary-2088"}} =
               GateCommand.run(["prismatic-no-such-gate-binary-2088"])
    end

    # Regression (#2088 review): output used to accumulate without a bound.
    # Regression (#2126): the tail was returned with no sign that anything had been dropped.
    test "keeps only the last :max_output_bytes of output and says that it truncated" do
      script = ~S(head -c 300000 /dev/zero | tr '\0' a; printf END)

      assert {:ok, output, 0} = GateCommand.run(["sh", "-c", script], max_output_bytes: 1_000)

      assert output ==
               "[gate output truncated, kept the last 1000 of 300003 bytes]\n" <>
                 String.duplicate("a", 997) <> "END"

      assert GateCommand.truncated?(output)

      # Gate parsers count lines with a colon, "warning:", "failed" or a .ex suffix.
      [notice | _kept] = String.split(output, "\n", parts: 2)
      refute notice =~ ~r/:|failed|\.exs?$/
    end

    test "output within :max_output_bytes is returned whole, with no notice" do
      assert {:ok, "abc", 0} = GateCommand.run(["sh", "-c", "printf abc"], max_output_bytes: 3)
      refute GateCommand.truncated?("abc")
    end

    test "a timed-out command's partial output also carries the notice when it was cut" do
      script = ~S(head -c 5000 /dev/zero | tr '\0' b; exec sleep 30)

      assert {:timeout, partial} =
               GateCommand.run(["sh", "-c", script],
                 timeout_ms: 1_000,
                 grace_ms: 500,
                 max_output_bytes: 100
               )

      assert partial ==
               "[gate output truncated, kept the last 100 of 5000 bytes]\n" <>
                 String.duplicate("b", 100)
    end

    test "marks every child with the nested-gate environment variable" do
      assert {:ok, "1", 0} =
               GateCommand.run(["sh", "-c", ~s(printf %s "$PRISMATIC_QUALITY_GATE_CHILD")])
    end

    test "kills the grandchild, not only the shell, when the deadline passes" do
      marker = unique_sleep_marker()
      # `; :` stops sh from exec-ing sleep, so sleep is a grandchild of the BEAM port.
      argv = ["sh", "-c", "sleep #{marker}; :"]

      task = Task.async(fn -> GateCommand.run(argv, timeout_ms: 1_000, grace_ms: 500) end)

      # Positive control: the grandchild really exists while the command runs.
      assert eventually(fn -> sleep_pids(marker) != [] end, 5_000)

      started = System.monotonic_time(:millisecond)
      assert {:timeout, _partial} = Task.await(task, 10_000)
      assert System.monotonic_time(:millisecond) - started < 5_000

      assert eventually(fn -> sleep_pids(marker) == [] end, 5_000),
             "grandchild `sleep #{marker}` survived the timeout"
    end

    test "kills the process tree when the calling process dies first" do
      marker = unique_sleep_marker()
      argv = ["sh", "-c", "sleep #{marker}; :"]

      owner = spawn(fn -> GateCommand.run(argv, timeout_ms: 60_000, grace_ms: 500) end)

      assert eventually(fn -> sleep_pids(marker) != [] end, 5_000)

      Process.exit(owner, :kill)

      assert eventually(fn -> sleep_pids(marker) == [] end, 5_000),
             "`sleep #{marker}` outlived the process that started it"
    end
  end

  # Regression (#2126): kill_tree/2 polled `ps` every 50 ms per PID until the tree died. The
  # watcher now waits for the port's exit status, which erts sends once the child has exited,
  # and reads the process table exactly twice: once before TERM, once to find survivors.
  describe "killing the tree on timeout" do
    test "waits for the child's exit status, reading the process table only twice" do
      test_pid = self()
      marker = unique_sleep_marker()

      counting_table = fn ->
        send(test_pid, :process_table_read)
        GateCommand.process_table()
      end

      # The shell exits 0.3 s after TERM; its background sleep dies on TERM at once.
      script = "trap 'sleep 0.3; exit 0' TERM; sleep #{marker} & wait"
      started = System.monotonic_time(:millisecond)

      assert {:timeout, _partial} =
               GateCommand.run(["sh", "-c", script],
                 timeout_ms: 1_000,
                 grace_ms: 20_000,
                 process_table: counting_table
               )

      # Answered on the exit status (0.3 s after TERM), far inside the 20 s grace period.
      assert System.monotonic_time(:millisecond) - started < 5_000

      assert_received :process_table_read
      assert_received :process_table_read
      refute_received :process_table_read

      assert eventually(fn -> sleep_pids(marker) == [] end, 5_000),
             "`sleep #{marker}` survived the TERM round"
    end

    test "a tree that ignores TERM is killed once the grace period ends" do
      marker = unique_sleep_marker()
      # An ignored signal stays ignored across exec, so the sleep ignores TERM too.
      argv = ["sh", "-c", "trap '' TERM; sleep #{marker}; :"]

      task = Task.async(fn -> GateCommand.run(argv, timeout_ms: 1_000, grace_ms: 300) end)
      assert eventually(fn -> sleep_pids(marker) != [] end, 5_000)

      assert {:timeout, _partial} = Task.await(task, 15_000)

      assert eventually(fn -> sleep_pids(marker) == [] end, 5_000),
             "`sleep #{marker}` ignored TERM and was never KILLed"
    end

    test "a process table that cannot be read still KILLs a command that ignores TERM" do
      marker = unique_sleep_marker()
      # exec: the shell becomes the sleep, so the port's own process is the whole tree, and
      # it ignores TERM. With no table to check, the missing exit status alone decides.
      argv = ["sh", "-c", "trap '' TERM; exec sleep #{marker}"]
      unreadable = fn -> {:error, :injected_ps_failure} end

      assert {:timeout, _partial} =
               GateCommand.run(argv, timeout_ms: 500, grace_ms: 300, process_table: unreadable)

      assert eventually(fn -> sleep_pids(marker) == [] end, 5_000)
    end
  end

  describe "the caller" do
    test "owns no port, so a caller that traps exits gets no stray :EXIT" do
      parent = self()

      spawn_link(fn ->
        Process.flag(:trap_exit, true)
        result = GateCommand.run(["sh", "-c", "echo ok"])

        stray =
          receive do
            {:EXIT, from, _reason} when is_port(from) -> {:stray, from}
          after
            200 -> :none
          end

        send(parent, {:done, result, stray})
      end)

      assert_receive {:done, {:ok, "ok\n", 0}, :none}, 10_000
    end

    # The watcher is monitored, not linked: its crash reaches the caller as a typed error,
    # never as an exit signal. A process table that raises crashes it inside the kill round.
    @tag :capture_log
    test "gets {:error, {:watcher_down, reason}} when the watcher crashes" do
      raising_table = fn -> raise RuntimeError, "injected process table crash" end

      assert {:error, {:watcher_down, {%RuntimeError{message: message}, _stack}}} =
               GateCommand.run(["sh", "-c", "exec sleep 1"],
                 timeout_ms: 100,
                 process_table: raising_table
               )

      assert message == "injected process table crash"
    end
  end

  describe "process_table/0" do
    test "lists this VM's own OS process as live" do
      assert {:ok, table} = GateCommand.process_table()
      os_pid = String.to_integer(System.pid())
      assert Enum.any?(table, &match?({^os_pid, _ppid, _stat}, &1))
      assert GateCommand.alive?(os_pid)
      refute GateCommand.alive?(2_147_483_000)
    end
  end

  defp unique_sleep_marker do
    suffix = :erlang.unique_integer([:positive]) |> rem(1_000_000) |> Integer.to_string()
    "29." <> String.pad_leading(suffix, 6, "0") <> "1"
  end

  # PIDs of live (non-zombie) `sleep <marker>` processes. The `sh -c` parent's own command
  # line also contains the marker, so only rows whose command *is* sleep count.
  defp sleep_pids(marker) do
    {output, 0} = System.cmd("ps", ["-A", "-o", "pid=", "-o", "stat=", "-o", "args="])

    output
    |> String.split("\n", trim: true)
    |> Enum.flat_map(fn line ->
      case line |> String.trim_leading() |> String.split(~r/\s+/, parts: 3) do
        [pid, stat, "sleep " <> ^marker] -> if String.starts_with?(stat, "Z"), do: [], else: [pid]
        _ -> []
      end
    end)
  end

  defp eventually(fun, timeout_ms) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms
    do_eventually(fun, deadline)
  end

  defp do_eventually(fun, deadline) do
    cond do
      fun.() ->
        true

      System.monotonic_time(:millisecond) >= deadline ->
        false

      true ->
        Process.sleep(50)
        do_eventually(fun, deadline)
    end
  end
end
