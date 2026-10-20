defmodule Prismatic.Autoevolve.GateCommandTest do
  @moduledoc """
  Regression tests for #2088: a gate command must have a real deadline, and the deadline (or
  the caller's death) must kill the whole OS process tree, not only the port's own process.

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
    test "keeps only the last :max_output_bytes of output" do
      script = ~S(head -c 300000 /dev/zero | tr '\0' a; printf END)

      assert {:ok, output, 0} = GateCommand.run(["sh", "-c", script], max_output_bytes: 1_000)
      assert output == String.duplicate("a", 997) <> "END"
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

  describe "kill_tree/2" do
    test "returns :ok for a PID that does not exist" do
      assert :ok = GateCommand.kill_tree(2_147_483_000, grace_ms: 0)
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
