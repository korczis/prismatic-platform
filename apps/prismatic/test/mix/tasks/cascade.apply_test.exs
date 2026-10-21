defmodule Mix.Tasks.Cascade.ApplyTest do
  @moduledoc """
  `mix cascade.apply` gates phase 6 of its full cycle on `mix compile.strict`
  (#2141). The root compile it used before exited 0 with an umbrella app's
  warning (#2070), so a fix that introduced one passed. These tests drive
  `deploy_compile_check/1` with an injected runner, and run the file fixers on
  files under the system temp directory, never inside the repository.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Cascade.Apply

  defp runner(reply), do: fn _command, _args, _opts -> reply end

  describe "deploy_compile_check/1" do
    test "a clean compile.strict run is :ok" do
      output = "compile.strict: 97 umbrella apps compiled with no warnings\n"
      assert :ok = Apply.deploy_compile_check(runner: runner({output, 0}))
    end

    test "a listed warning stops the cycle with the verdict and the line" do
      output = """
      compile.strict: 1 warnings and 0 errors in 97 umbrella apps. Fix every one listed below.
        warning: unused alias Foo
          apps/a/lib/a.ex:1:3
      """

      assert {:error,
              ["compile.strict: 1 warning(s) and 0 error(s)", "warning: unused alias Foo"]} =
               Apply.deploy_compile_check(runner: runner({output, 1}))
    end

    test "the silent exit 0 of a warm root compile stops the cycle" do
      assert {:error, ["compile.strict: no verdict (" <> _]} =
               Apply.deploy_compile_check(runner: runner({"", 0}))
    end
  end

  describe "file fixers" do
    setup do
      dir =
        Path.join(System.tmp_dir!(), "cascade_apply_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)
      %{dir: dir}
    end

    defp fixture(dir, content) do
      file = Path.join(dir, "#{System.unique_integer([:positive])}.ex")
      File.write!(file, content)
      %{file: file, line: 1}
    end

    test "fix_timer_deprecated rewrites the Erlang timer sleep", %{dir: dir} do
      violation = fixture(dir, ":timer." <> "sleep(10)\n")

      assert :ok = Apply.fix_timer_deprecated(violation, [])
      assert File.read!(violation.file) == "Process.sleep(10)\n"
    end

    test "fix_memory_unsafe rewrites atom creation to the existing-atom form", %{dir: dir} do
      violation = fixture(dir, "String." <> "to_atom(name)\n")

      assert :ok = Apply.fix_memory_unsafe(violation, [])
      assert File.read!(violation.file) == "String.to_existing_atom(name)\n"
    end

    test "fix_datetime_precision truncates a bare utc_now", %{dir: dir} do
      violation = fixture(dir, "DateTime.utc_now()\n")

      assert :ok = Apply.fix_datetime_precision(violation, [])
      assert File.read!(violation.file) == "DateTime.utc_now() |> DateTime.truncate(:second)\n"
    end

    test "a fixer reports a missing file instead of raising", %{dir: dir} do
      missing = %{file: Path.join(dir, "missing.ex"), line: 1}
      assert {:error, :enoent} = Apply.fix_memory_unsafe(missing, [])
    end
  end
end
