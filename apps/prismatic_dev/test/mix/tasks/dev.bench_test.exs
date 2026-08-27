defmodule Mix.Tasks.DevBenchTest do
  # async: false — Mix tasks write to the shared Mix shell / stdout.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.Dev.Bench.Scenario
  alias Prismatic.Dev.GitFixture

  # The umbrella root: the only place the scenarios' fixture files live.
  defp umbrella_root do
    GitFixture.git!(File.cwd!(), ["rev-parse", "--show-toplevel"])
  end

  describe "mix dev.bench --dry-run" do
    test "names every scenario's fixture and executes nothing" do
      out = capture_io(fn -> Mix.Tasks.Dev.Bench.run(["all", "--dry-run"]) end)

      assert out =~ "dry run — nothing executed"

      for mod <- Scenario.all() do
        assert out =~ "scenario #{mod.name()} — #{mod.description()}"
        assert out =~ "expectation: #{mod.expectation()}"

        case mod.fixture_path() do
          nil -> assert out =~ "fixture:     (none)"
          rel -> assert out =~ "fixture:     #{rel}"
        end
      end
    end

    test "every declared fixture file exists in the repository" do
      root = umbrella_root()

      for mod <- Scenario.all(), rel = mod.fixture_path(), rel != nil do
        assert File.regular?(Path.join(root, rel)),
               "scenario #{mod.name()} names a missing fixture: #{rel}"
      end
    end

    test "--format json emits the plan" do
      out = capture_io(fn -> Mix.Tasks.Dev.Bench.run(["C", "--dry-run", "--format", "json"]) end)
      assert {:ok, %{"dry_run" => true, "repeat" => 1, "plan" => [row]}} = JSON.decode(out)
      assert row["scenario"] == "C"
      assert row["fixture_path"] == "apps/prismatic_resilience/lib/prismatic_resilience.ex"
    end

    test "--repeat is echoed in the plan header" do
      out = capture_io(fn -> Mix.Tasks.Dev.Bench.run(["B", "--dry-run", "--repeat", "3"]) end)
      assert out =~ "(repeat=3)"
    end
  end

  describe "mix dev.bench list" do
    test "prints one row per scenario" do
      out = capture_io(fn -> Mix.Tasks.Dev.Bench.run(["list"]) end)

      for mod <- Scenario.all() do
        assert out =~ ~r/^#{mod.name()}\s+/m
        assert out =~ mod.expectation()
      end
    end
  end

  describe "usage errors" do
    test "unknown scenario exits 2" do
      assert catch_exit(capture_io(:stderr, fn -> Mix.Tasks.Dev.Bench.run(["Q"]) end)) ==
               {:shutdown, 2}
    end

    test "missing scenario exits 2" do
      assert catch_exit(capture_io(:stderr, fn -> Mix.Tasks.Dev.Bench.run([]) end)) ==
               {:shutdown, 2}
    end

    test "bad option exits 2" do
      assert catch_exit(capture_io(:stderr, fn -> Mix.Tasks.Dev.Bench.run(["C", "--bogus"]) end)) ==
               {:shutdown, 2}
    end

    test "unknown cache state exits 2 before executing" do
      assert catch_exit(
               capture_io(:stderr, fn ->
                 Mix.Tasks.Dev.Bench.run(["C", "--cache-state", "lukewarm"])
               end)
             ) == {:shutdown, 2}
    end
  end
end
