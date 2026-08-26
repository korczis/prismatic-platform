defmodule Prismatic.Dev.Bench.Scenarios.RuntimeConfigTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.RuntimeConfig, as: Scenario

  @moduletag :tmp_dir
  @repo_root Path.expand("../../../../../..", __DIR__)

  defp ctx(root, output) do
    Context.new(
      repo_root: root,
      build_path: Path.join(root, "b"),
      runner: fn _exe, _args, _cwd, _env, _t -> {:ok, output, 0} end,
      timeout_ms: 50
    )
  end

  defp compiled(n) do
    lines = for i <- 1..n//1, do: "Compiled lib/m#{i}.ex\n"
    IO.iodata_to_binary(["Compiling #{n} files (.ex)\n", lines])
  end

  test "identity: name, description, expectation and fixture are declared" do
    assert Scenario.name() == "J"
    assert is_binary(Scenario.description()) and Scenario.description() != ""
    assert is_binary(Scenario.expectation())

    case Scenario.fixture_path() do
      nil -> :ok
      rel -> assert File.exists?(Path.join(@repo_root, rel)), "fixture missing in repo: #{rel}"
    end
  end

  test "setup/run/assert/cleanup round-trip leaves the tree untouched", %{tmp_dir: tmp} do
    rel = Scenario.fixture_path()

    before =
      if rel do
        path = Path.join(tmp, rel)
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "original\n")
        "original\n"
      end

    {:ok, c} = Scenario.setup(ctx(tmp, compiled(1)))
    c = Scenario.run(c)
    assert c.phases != []
    result = Scenario.assert(c, c.phases)
    assert result == :ok or match?({:violation, _}, result)
    assert :ok = Scenario.cleanup(c)
    if rel, do: assert(File.read!(Path.join(tmp, rel)) == before)
  end
end
