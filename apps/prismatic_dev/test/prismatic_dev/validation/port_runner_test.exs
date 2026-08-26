defmodule Prismatic.Dev.Validation.PortRunnerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.PortRunner

  describe "run/6 — exit codes and output" do
    test "captures stdout and a zero exit" do
      assert {:ok, out, 0} = PortRunner.run("sh", ["-c", "printf hello"], ".", %{}, 5_000)
      assert out =~ "hello"
    end

    test "propagates a non-zero exit code" do
      assert {:ok, _out, 1} = PortRunner.run("false", [], ".", %{}, 5_000)
    end

    test "reports a missing executable as exit 127 without raising" do
      assert {:ok, out, 127} =
               PortRunner.run("definitely-not-a-real-binary-42", [], ".", %{}, 5_000)

      assert out =~ "not found"
    end

    test "passes environment variables and scrubs the git leak class" do
      script = ~s(echo "VAL=$PROBE_VAR GIT=${GIT_DIR:-unset}")

      assert {:ok, out, 0} =
               PortRunner.run("sh", ["-c", script], ".", %{"PROBE_VAR" => "42"}, 5_000)

      assert out =~ "VAL=42"
      assert out =~ "GIT=unset"
    end

    test "caps output at the configured tail size" do
      script = "yes x | head -c 100000"

      assert {:ok, out, 0} =
               PortRunner.run("sh", ["-c", script], ".", %{}, 10_000, max_output_bytes: 1_000)

      assert byte_size(out) <= 1_000
    end
  end

  describe "run/6 — deadline" do
    test "timeout kills the whole process group, not only the direct child" do
      marker = "prismatic-dev-pg-#{System.unique_integer([:positive])}"
      # The child forks a grandchild that sleeps under a recognisable argv[0]
      # (perl can rename itself; `sleep 30 <marker>` would die on usage).
      script = "perl -e '$0 = q(#{marker}); sleep 30' & echo forked; sleep 30"

      assert {:timeout, out} = PortRunner.run("sh", ["-c", script], ".", %{}, 1_000)
      assert out =~ "forked"

      # Give the KILL a moment to be delivered, then look for survivors.
      Process.sleep(300)
      {ps, 0} = System.cmd("ps", ["-axo", "command"])

      refute ps =~ marker,
             "grandchild survived the deadline: process-group kill did not reach it"
    end

    test "kills the process on timeout and returns partial output" do
      started = System.monotonic_time(:millisecond)

      assert {:timeout, out} =
               PortRunner.run("sh", ["-c", "echo started; sleep 30"], ".", %{}, 1_000)

      elapsed = System.monotonic_time(:millisecond) - started
      assert elapsed < 10_000, "timeout must not wait for the sleep to finish"
      assert out =~ "started"
    end
  end
end
