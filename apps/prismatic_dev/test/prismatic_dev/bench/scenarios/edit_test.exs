defmodule Prismatic.Dev.Bench.Scenarios.EditTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @moduletag :tmp_dir

  defp ctx(root, output) do
    Context.new(
      repo_root: root,
      build_path: Path.join(root, "b"),
      runner: fn _exe, _args, _cwd, _env, _t -> {:ok, output, 0} end,
      timeout_ms: 50
    )
  end

  test "setup applies a marker edit, cleanup restores the exact bytes", %{tmp_dir: tmp} do
    File.mkdir_p!(Path.join(tmp, "lib"))
    file = Path.join(tmp, "lib/x.ex")
    File.write!(file, "defmodule X do\nend\n")

    {:ok, c} = Edit.setup(ctx(tmp, ""), "C", "lib/x.ex")
    assert File.read!(file) != "defmodule X do\nend\n"
    assert :ok = Edit.cleanup(c)
    assert File.read!(file) == "defmodule X do\nend\n"
  end

  test "run_compile runs the verbose compile and assert_compile judges the count", %{tmp_dir: tmp} do
    c = Edit.run_compile(ctx(tmp, "Compiling 1 files (.ex)\nCompiled lib/x.ex\n"))
    assert ["compile" | _] = Edit.compile_args()
    assert :ok = Edit.assert_compile(c.phases, &(&1 == 1), "== 1")
    assert {:violation, msg} = Edit.assert_compile(c.phases, &(&1 == 0), "== 0")
    assert msg =~ "== 0"
  end

  test "cleanup without a fixture is a no-op" do
    assert :ok = Edit.cleanup(Context.new(repo_root: "/r", build_path: "/b"))
  end
end
