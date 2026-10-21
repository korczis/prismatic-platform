defmodule Mix.Tasks.CompileStrictConsumersTest do
  @moduledoc """
  Regression for #2141: no Mix task decides compile cleanliness from a root
  compile's output.

  At the umbrella root, `mix compile --warnings-as-errors` exits 0 while an
  umbrella app prints a warning, and `--force` does not reach the apps either
  (#2070). On a warm build it prints nothing, so a task that counted
  `warning:` lines or trusted the exit status read a tree with warnings as
  clean. These tasks now ask `mix compile.strict` through
  `PrismaticCore.Utils.CompileStrict`.

  The task modules shell out to `mix`, so their verdict paths are not run
  here; `PrismaticCore.Utils.CompileStrictTest`, `GatesFastTest` and
  `Mix.Tasks.Archer.ValidateTest` cover the verdict mapping. This suite scans
  the task sources, so a new or reverted root compile shows up as a failure:

    * no task under `apps/*/lib/mix/tasks` runs a root compile with
      `--warnings-as-errors` in argument-list form (positive control below);
    * each task that used to do so reads `mix compile.strict` instead;
    * every remaining `System.cmd("mix", ["compile" ...` is a listed exception
      with its reason, and no listed exception is stale.
  """

  use ExUnit.Case, async: true

  @umbrella_root Path.expand("../../../../..", __DIR__)

  # Tasks that ran a root compile and judged its output before #2141.
  @consumers [
    "apps/prismatic/lib/mix/tasks/quality/gates_fast.ex",
    "apps/prismatic/lib/mix/tasks/quality/gates.ex",
    "apps/prismatic/lib/mix/tasks/quality/gates_ci.ex",
    "apps/prismatic/lib/mix/tasks/quality/gates_supreme.ex",
    "apps/prismatic/lib/mix/tasks/quality.all.ex",
    "apps/prismatic/lib/mix/tasks/quality.gates_parallel.ex",
    "apps/prismatic/lib/mix/tasks/quality.parallel.ex",
    "apps/prismatic/lib/mix/tasks/dx.quick.ex",
    "apps/prismatic/lib/mix/tasks/feature/verify.ex",
    "apps/prismatic/lib/mix/tasks/feature/report.ex",
    "apps/prismatic/lib/mix/tasks/mission.status.ex",
    "apps/prismatic/lib/mix/tasks/no_mercy.ex",
    "apps/prismatic/lib/mix/tasks/cascade.apply.ex",
    "apps/prismatic/lib/mix/tasks/systematic.integrate.ex",
    "apps/prismatic_tooling/lib/mix/tasks/archer.validate.ex"
  ]

  # Remaining plain root compiles in Mix tasks, each with the reason it is not
  # a compile verdict this issue rewires. Follow-ups are named where one is due.
  @known_plain_compiles %{
    "apps/prismatic/lib/mix/tasks/autoheal.ex" =>
      "collects warning lines as healing input; follow-up to #2141",
    "apps/prismatic/lib/mix/tasks/cascade.apply.ex" =>
      "--nuclear rebuild after deleting _build; only the exit status (a compile error) counts",
    "apps/prismatic/lib/mix/tasks/dx.status.ex" =>
      "status dashboard warning count; follow-up to #2141",
    "apps/prismatic/lib/mix/tasks/evolution.steroids.ex" =>
      "compile-time benchmark; the output is discarded",
    "apps/prismatic/lib/mix/tasks/quality/hbfs.ex" =>
      "build-time measurement; the output is discarded; follow-up to #2141 for its count",
    "apps/prismatic/lib/mix/tasks/ratchet.check.ex" =>
      "ratchet warning count; follow-up to #2141",
    "apps/prismatic_tooling/lib/mix/tasks/archer.scan.ex" =>
      "parses warning text into structured findings; follow-up to #2141"
  }

  defp read!(relative), do: File.read!(Path.join(@umbrella_root, relative))

  defp task_files do
    @umbrella_root
    |> Path.join("apps/*/lib/mix/tasks/**/*.ex")
    |> Path.wildcard()
    |> Enum.map(&Path.relative_to(&1, @umbrella_root))
    |> Enum.sort()
  end

  defp code_lines(source) do
    source
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.reject(fn {line, _number} -> String.match?(line, ~r/^\s*#/) end)
  end

  # A root compile with --warnings-as-errors as an argument list:
  # System.cmd("mix", ["compile", ..., "--warnings-as-errors"]),
  # Mix.Task.run("compile", ["--warnings-as-errors"]) or a task runner's
  # ("compile", ["--warnings-as-errors", ...]).
  defp root_compile_with_flag?(line),
    do: String.match?(line, ~r/"compile"\s*,.*"--warnings-as-errors"/)

  defp plain_root_compile?(line),
    do: String.match?(line, ~r/System\.cmd\(\s*"mix",\s*\["compile"\s*[,\]]/)

  defp sites(file, detector) do
    file
    |> read!()
    |> code_lines()
    |> Enum.filter(fn {line, _number} -> detector.(line) end)
    |> Enum.map(fn {line, number} -> "#{file}:#{number}: #{String.trim(line)}" end)
  end

  test "the scan sees the Mix task tree" do
    files = task_files()

    assert "apps/prismatic/lib/mix/tasks/compile.strict.ex" in files
    assert "apps/prismatic_tooling/lib/mix/tasks/archer.validate.ex" in files
    assert length(files) > 100
  end

  test "the detectors flag every planted root compile and nothing else" do
    planted = [
      ~S|System.cmd("mix", ["compile", "--warnings-as-errors", "--force"], env: env)|,
      ~S|case System.cmd("mix", ["compile", "--force", "--warnings-as-errors"],|,
      ~S|case Mix.Task.run("compile", ["--warnings-as-errors", "--force"]) do|,
      ~S|with {:ok, _} <- run_mix_task("compile", ["--warnings-as-errors", "--force"], 300),|,
      ~S|           ["compile", "--warnings-as-errors", "--force"],|
    ]

    clean = [
      ~S|System.cmd("mix", ["compile.strict"], stderr_to_stdout: true)|,
      ~S|cmd.("mix", ["compile.strict", "--force"],|,
      ~S|Mix.Task.run("compile", ["--no-warnings-as-errors"])|,
      ~S|Mix.shell().info("Run: mix compile --warnings-as-errors")|
    ]

    assert Enum.all?(planted, &root_compile_with_flag?/1)
    refute Enum.any?(clean, &root_compile_with_flag?/1)

    assert plain_root_compile?(~S|System.cmd("mix", ["compile", "--force"], cd: dir)|)
    assert plain_root_compile?(~S|{output, _} = System.cmd("mix", ["compile"], opts)|)
    refute plain_root_compile?(~S|System.cmd("mix", ["compile.strict"], opts)|)
  end

  test "no Mix task runs a root compile with --warnings-as-errors" do
    hits = Enum.flat_map(task_files(), &sites(&1, fn line -> root_compile_with_flag?(line) end))

    assert hits == [],
           "a root `mix compile --warnings-as-errors` exits 0 with an umbrella app's " <>
             "warning (#2070); use PrismaticCore.Utils.CompileStrict instead:\n" <>
             Enum.join(hits, "\n")
  end

  test "each former root-compile consumer reads mix compile.strict" do
    missing =
      Enum.reject(@consumers, fn file ->
        String.contains?(read!(file), "CompileStrict.run(")
      end)

    assert missing == [], "not routed through CompileStrict.run/1: #{inspect(missing)}"
  end

  test "quality.osint runs mix compile.strict for its static layer" do
    source = read!("apps/prismatic_osint_core/lib/mix/tasks/quality.osint.ex")

    assert source =~ ~S|run_mix_task("compile.strict", [], 300, runner)|
    assert source =~ ~S|with {:ok, _} <- compile_check(),|
  end

  test "every remaining plain root compile in a Mix task is a listed exception" do
    found =
      task_files()
      |> Enum.filter(fn file -> sites(file, &plain_root_compile?/1) != [] end)
      |> MapSet.new()

    known = @known_plain_compiles |> Map.keys() |> MapSet.new()

    unlisted = MapSet.difference(found, known)
    stale = MapSet.difference(known, found)

    assert MapSet.size(unlisted) == 0,
           "root `mix compile` whose output may decide a verdict; route it through " <>
             "CompileStrict or list it with a reason: #{inspect(MapSet.to_list(unlisted))}"

    assert MapSet.size(stale) == 0,
           "listed exception no longer runs a root compile, drop it: " <>
             inspect(MapSet.to_list(stale))
  end
end
