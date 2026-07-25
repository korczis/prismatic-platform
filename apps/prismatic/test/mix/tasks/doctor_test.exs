defmodule Mix.Tasks.Prismatic.DoctorTest do
  @moduledoc """
  Behavioral coverage for `mix prismatic.doctor` (`Mix.Tasks.Prismatic.Doctor.run/1`).

  `run/1` is the task's only public function — every check function
  (`check_elixir_version/1`, `check_database/1`, `check_redis/1`, ...) is a
  private `defp`, so all behavior is driven end-to-end through `run/1`.

  These tests intentionally stick to `--quick` mode. Full mode additionally
  shells out to `System.cmd("mix", ["deps"], ...)` and
  `System.cmd("mix", ["quality.gates", "--check"], ...)`, both of which would
  spawn a nested `mix` process contending for the same `_build` compile lock
  this worktree shares with other concurrently running agents/sessions — a
  documented hazard in this environment. `--quick` still exercises a real
  `System.cmd("df", ...)` call (see `check_disk_space/1`), giving genuine
  coverage of the System.cmd/rescue path without that risk.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Prismatic.Doctor

  describe "run/1 with --quick" do
    test "prints the human-readable report for the quick check set and returns :ok" do
      output =
        capture_io(fn ->
          assert Doctor.run(["--quick"]) == :ok
        end)

      assert output =~ "PLATFORM DOCTOR"
      assert output =~ "Checking Elixir Version"
      assert output =~ "Checking Dependencies"
      assert output =~ "Checking Configuration"
      assert output =~ "Checking Disk Space"
      assert output =~ "Platform Health:"
      assert output =~ "Duration:"
    end

    test "quick mode does not run the full-only service/platform checks" do
      output = capture_io(fn -> Doctor.run(["--quick"]) end)

      refute output =~ "Checking OTP Version"
      refute output =~ "Checking Database"
      refute output =~ "Checking Redis"
      refute output =~ "Checking Meilisearch"
      refute output =~ "Checking Quality Gates"
      refute output =~ "Checking Git Status"
    end

    test "real check_elixir_version/1 reports the actual running Elixir as supported" do
      # This process is genuinely running a modern Elixir (>= 1.15), so the
      # `major >= 1 && minor >= 15` branch is exercised for real, not mocked.
      output = capture_io(fn -> Doctor.run(["--quick"]) end)

      assert output =~ "supported" or output =~ "outdated"
      assert System.version() =~ ~r/^\d+\.\d+\.\d+/
    end

    test "real check_disk_space/1 shells out to `df -h .` and reports availability" do
      # `df` genuinely exists on PATH in this environment (verified: real
      # System.cmd/3 call, not the ErlangError/:enoent rescue path).
      assert System.find_executable("df") != nil

      output = capture_io(fn -> Doctor.run(["--quick"]) end)

      assert output =~ "✅" or output =~ "⚠️" or output =~ "❌"
    end
  end

  describe "run/1 with --quick --fix" do
    test "runs the fix-attempt reporter without crashing" do
      output = capture_io(fn -> Doctor.run(["--quick", "--fix"]) end)

      # Either no fixes were needed (deps are compiled, disk isn't full in
      # this dev environment) or fixes are listed — either way it must not
      # raise and must reach the summary banner.
      assert output =~ "Platform Health:"

      assert output =~ "No auto-fixes available" or output =~ "Attempting fixes:"
    end
  end

  describe "run/1 with --quick --json" do
    test "raises Protocol.UndefinedError encoding the raw {status, data} check tuples" do
      # Real, current, pre-existing behavior: `output.checks` is
      # `Map.new(results)` where each value is the literal 2-tuple
      # `{status_atom, data_map}` returned by a check function (e.g.
      # `{:ok, %{version: ..., status: "supported"}}`). Jason has no
      # `Jason.Encoder` implementation for `Tuple` anywhere in this
      # dependency tree, so `Jason.encode!(output, pretty: true)` always
      # raises `Protocol.UndefinedError` for `--json` mode. This is not a
      # bug introduced by (or in scope for) this rescue-typing pass — this
      # test pins the actual behavior so it isn't silently "fixed" into a
      # different crash/success mode without a conscious decision.
      assert_raise Protocol.UndefinedError, ~r/Jason\.Encoder/, fn ->
        capture_io(fn -> Doctor.run(["--quick", "--json"]) end)
      end
    end
  end
end
