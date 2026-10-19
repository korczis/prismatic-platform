defmodule Prismatic.Dev.Bench.ContextTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Context

  defp ctx(root, answer) do
    me = self()

    Context.new(
      repo_root: root,
      build_path: Path.join(root, "b"),
      runner: fn exe, args, cwd, env, timeout ->
        send(me, {:call, exe, args, cwd, env, timeout})
        answer
      end,
      timeout_ms: 99
    )
  end

  test "new/1 fills the default runner and timeout" do
    c = Context.new(repo_root: "/r", build_path: "/b")
    assert is_function(c.runner, 5)
    assert c.timeout_ms == Context.default_timeout_ms()
  end

  test "exec/4 records a phase with modules_compiled, passes env and cwd, keeps output" do
    c = ctx("/repo", {:ok, "Compiling 2 files (.ex)\nCompiled lib/a.ex\nCompiled lib/b.ex\n", 0})
    c = Context.exec(c, "compile", ["compile", "--verbose"])

    assert_receive {:call, "mix", ["compile", "--verbose"], "/repo", env, 99}
    assert env["MIX_BUILD_ROOT"] == "/repo/b"
    # #2077: MIX_BUILD_PATH is unset in the child, never forwarded.
    assert Map.fetch(env, "MIX_BUILD_PATH") == {:ok, nil}
    phase = Context.phase(c, "compile")
    assert phase.exit_status == 0
    assert phase.modules_compiled == 2
    assert is_integer(phase.duration_ms)
    assert c.outputs["compile"] =~ "Compiled lib/a.ex"
  end

  # #2077: the build root holds one tree per env; a dev phase must not count
  # beams a test compile wrote beside it.
  @tag :tmp_dir
  test "exec/4 counts changed beams only in the phase's env tree", %{tmp_dir: tmp} do
    build = Path.join(tmp, "b")

    # The runner writes the beams, so their mtime is never before `since`.
    compile_both_envs = fn _exe, _args, _cwd, _env, _timeout ->
      for env <- ["dev", "test"] do
        ebin = Path.join([build, env, "lib", "app", "ebin"])
        File.mkdir_p!(ebin)
        File.write!(Path.join(ebin, "Elixir.A.beam"), "")
      end

      {:ok, "", 0}
    end

    c =
      [repo_root: tmp, build_path: build, runner: compile_both_envs]
      |> Context.new()
      |> Context.exec("compile", ["compile"])

    assert "phase compile: beams_changed_by_mtime=1" in c.notes
  end

  test "exec/4 records a timeout as a nil exit status" do
    c = ctx("/repo", {:timeout, "partial"}) |> Context.exec("slow", ["test"])
    assert Context.phase(c, "slow").exit_status == nil
  end

  test "note/2 and assign/3 accumulate without touching phases" do
    c = ctx("/repo", {:ok, "", 0}) |> Context.note("hello") |> Context.assign(:k, 1)
    assert c.notes == ["hello"]
    assert c.assigns[:k] == 1
    assert c.phases == []
  end
end
