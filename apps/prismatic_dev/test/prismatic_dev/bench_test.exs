defmodule Prismatic.Dev.BenchTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench
  alias Prismatic.Dev.Bench.Scenarios
  alias Prismatic.Dev.GitFixture

  defp fake_cmd(_, _), do: {"", 127}

  defp runner(output) do
    fn "mix", _args, _cwd, _env, _timeout -> {:ok, output, 0} end
  end

  # Throw-away git repo holding the fixture files of C and J.
  defp repo!(tmp) do
    GitFixture.init_main!(Path.join(tmp, "repo"), %{
      "mix.exs" => "defmodule Root do\nend\n",
      "mix.lock" => "%{}\n",
      "config/config.exs" => "import Config\n",
      "config/runtime.exs" => "import Config\n",
      "apps/prismatic_resilience/lib/prismatic_resilience.ex" => "defmodule R do\nend\n"
    })
  end

  describe "select/1" do
    test "all, letters, short names, duplicates and unknowns" do
      assert Bench.select(["all"]) == {:ok, Scenarios |> scenarios()}
      assert Bench.select(["c", "J", "leaf"]) == {:ok, [Scenarios.Leaf, Scenarios.RuntimeConfig]}
      assert Bench.select(["Q", "C", "zz"]) == {:error, "unknown scenario(s): Q, zz"}
      assert {:error, _} = Bench.select([])
    end
  end

  test "plan/1 rows name the fixture and expectation" do
    assert [
             %{
               scenario: "C",
               fixture_path: "apps/prismatic_resilience/lib/prismatic_resilience.ex"
             }
           ] =
             Bench.plan([Scenarios.Leaf])
  end

  describe "run/2" do
    @tag :tmp_dir
    test "produces one record per repeat, writes them, and restores the tree", %{tmp_dir: tmp} do
      root = repo!(tmp)
      dir = Path.join(tmp, "records")

      assert {:ok, results} =
               Bench.run([Scenarios.Leaf, Scenarios.RuntimeConfig],
                 cwd: root,
                 repeat: 2,
                 runner: runner("Compiling 1 file (.ex)\nCompiled lib/r.ex\n"),
                 dir: dir,
                 cmd: &fake_cmd/2,
                 cache_state: :hit
               )

      assert length(results) == 4
      assert Enum.map(results, & &1.record.scenario) == ~w(C C J J)

      [c1, c2, j1, _j2] = results
      assert c1.record.assertion.pass
      assert c2.record.assertion.pass
      refute j1.record.assertion.pass
      assert j1.record.assertion.message == "modules_compiled=1, expected == 0"
      refute Bench.all_passed?(results)

      assert c1.record.repo_sha == GitFixture.git!(root, ["rev-parse", "HEAD"])
      assert c1.record.cache_state == :hit
      assert is_binary(c1.record.fingerprint_key)
      assert "repeat 1/2" in c1.record.notes
      assert "repeat 2/2" in c2.record.notes
      assert Enum.any?(c1.record.notes, &String.starts_with?(&1, "fixture applied:"))

      paths = Enum.map(results, & &1.path)
      assert Enum.all?(paths, &File.regular?/1)
      assert Enum.all?(paths, &(Path.dirname(&1) == dir))

      assert GitFixture.git!(root, ["status", "--porcelain"]) == "",
             "bench must leave the tree clean"
    end

    @tag :tmp_dir
    test "write: false keeps records in memory only", %{tmp_dir: tmp} do
      root = repo!(tmp)

      assert {:ok, [result]} =
               Bench.run([Scenarios.RuntimeConfig],
                 cwd: root,
                 runner: runner(""),
                 write: false,
                 fingerprint: false,
                 cmd: &fake_cmd/2
               )

      assert result.path == nil
      assert result.record.fingerprint_key == nil
      assert result.record.assertion.pass
      refute File.dir?(Path.join([root, "tmp", "bench"]))
    end
  end

  defp scenarios(Scenarios) do
    [
      Scenarios.WarmNoop,
      Scenarios.Leaf,
      Scenarios.Core,
      Scenarios.TestOnly,
      Scenarios.Heex,
      Scenarios.RuntimeConfig
    ]
  end
end
