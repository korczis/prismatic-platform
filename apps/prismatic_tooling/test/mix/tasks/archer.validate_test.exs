defmodule Mix.Tasks.Archer.ValidateTest do
  @moduledoc """
  Regression tests for the compilation gate of `mix archer.validate` (#2070).

  The gate ran a root `mix compile --warnings-as-errors --force` and passed on
  exit 0. At the umbrella root that compile exits 0 while a child app prints a
  warning, so the gate reported "Compilation succeeded" on a tree with
  warnings. It now runs `mix compile.strict --force`. The command runner is
  injected, so no compile runs here; the task's `run/1` entry point is not
  exercised, because it compiles and tests the whole umbrella.
  """

  # Mix.shell/1 is global, so these tests do not run concurrently.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Archer.Validate

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
    :ok
  end

  defp recording_cmd(output, status) do
    test_pid = self()

    fn command, args, opts ->
      send(test_pid, {:cmd, command, args, opts})
      {output, status}
    end
  end

  describe "validate_compilation/2" do
    test "runs mix compile.strict --force in the requested env" do
      assert {:passed, "Compilation succeeded"} =
               Validate.validate_compilation("test", recording_cmd("", 0))

      assert_received {:cmd, "mix", ["compile.strict", "--force"], opts}
      assert {"MIX_ENV", "test"} in Keyword.fetch!(opts, :env)
      assert Keyword.fetch!(opts, :stderr_to_stdout)
    end

    test "never runs a root compile --warnings-as-errors" do
      Validate.validate_compilation("dev", recording_cmd("", 0))

      assert_received {:cmd, "mix", args, _opts}
      refute "--warnings-as-errors" in args
      refute "compile" in args
    end

    test "a warning reported by compile.strict fails the gate and is listed" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps.
        warning: function probe/1 is unused
          apps/prismatic_lean/lib/prismatic_lean.ex:18:8
      """

      assert {:failed, "Compilation failed", %{exit_code: 1, errors: errors}} =
               Validate.validate_compilation("dev", recording_cmd(output, 1))

      assert Enum.any?(errors, &(&1 =~ "warning: function probe/1 is unused"))
    end
  end

  describe "current_warning_count/1 (#2141)" do
    test "counts what mix compile.strict reports, in the dev env" do
      output = """
      compile.strict: 2 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: function probe/1 is unused
          apps/prismatic_lean/lib/prismatic_lean.ex:18:8
        warning: unused alias Foo
          apps/prismatic_lean/lib/prismatic_lean.ex:2:3
      """

      assert {:ok, 2} = Validate.current_warning_count(recording_cmd(output, 1))
      assert_received {:cmd, "mix", ["compile.strict"], opts}
      assert {"MIX_ENV", "dev"} in Keyword.fetch!(opts, :env)
    end

    test "a clean compile.strict run is 0" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"
      assert {:ok, 0} = Validate.current_warning_count(recording_cmd(output, 0))
    end

    test "the empty output of a warm root compile is not 0 warnings" do
      # The count used to come from `mix compile --force` at the root, which
      # prints nothing on a warm build and so always counted 0.
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               Validate.current_warning_count(recording_cmd("", 0))
    end

    test "a compile error is not a count" do
      output = "** (CompileError) lib/x.ex: cannot compile module X\n"

      assert {:error, "mix compile.strict exited 1: ** (CompileError)" <> _} =
               Validate.current_warning_count(recording_cmd(output, 1))
    end
  end

  describe "validate_warning_count/3" do
    test "an unread current count fails the gate" do
      assert {:failed, "Warning count could not be read", %{reason: "boom"}} =
               Validate.validate_warning_count({:ok, 3}, 0, {:error, "boom"})
    end

    test "an unread baseline fails the gate" do
      assert {:failed, "Baseline warning count could not be read", %{reason: "bad"}} =
               Validate.validate_warning_count({:error, "bad"}, 0, {:ok, 3})
    end

    test "an increase over the threshold fails, a reduction passes" do
      assert {:failed, "Warning count increased", %{increase: 2}} =
               Validate.validate_warning_count({:ok, 1}, 0, {:ok, 3})

      assert {:passed, "Warnings reduced", %{reduction: 2}} =
               Validate.validate_warning_count({:ok, 3}, 0, {:ok, 1})

      assert {:passed, "Warning count unchanged", _} =
               Validate.validate_warning_count({:ok, 3}, 0, {:ok, 3})
    end
  end

  describe "baseline_from_json/1" do
    test "reads total_warnings" do
      assert {:ok, 12} = Validate.baseline_from_json(%{"total_warnings" => 12})
    end

    test "a baseline without total_warnings is an error, not 0" do
      assert {:error, ".archer/warnings.json has no non-negative integer total_warnings"} =
               Validate.baseline_from_json(%{"files" => []})

      assert {:error, _} = Validate.baseline_from_json(%{"total_warnings" => "12"})
      assert {:error, _} = Validate.baseline_from_json(%{"total_warnings" => -1})
    end
  end

  describe "read_baseline/2" do
    setup do
      dir = Path.join(System.tmp_dir!(), "archer_validate_test_#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)
      %{path: Path.join(dir, "warnings.json")}
    end

    test "no baseline file falls back to the current count", %{path: path} do
      assert {:ok, 4} = Validate.read_baseline(path, {:ok, 4})
      assert {:error, "unread"} = Validate.read_baseline(path, {:error, "unread"})
    end

    test "a recorded total_warnings is the baseline", %{path: path} do
      File.write!(path, ~s({"total_warnings": 7}))
      assert {:ok, 7} = Validate.read_baseline(path, {:ok, 4})
    end

    test "a file that is not JSON is an error, not a raise", %{path: path} do
      File.write!(path, "{not json")
      assert {:error, message} = Validate.read_baseline(path, {:ok, 4})
      assert String.starts_with?(message, path <> ": ")
    end

    test "a file that cannot be read is an error, not a raise", %{path: path} do
      File.mkdir_p!(path)
      assert {:error, message} = Validate.read_baseline(path, {:ok, 4})
      assert message =~ path
    end
  end
end
