defmodule Prismatic.Evolution.PatternEvolutionEngineWriteTest do
  @moduledoc """
  Regression coverage for issue #2021.

  `apply_patterns/1` wrote regex-substituted source straight to disk with no
  syntax check, no post-write verification and no revert, so a substitution that
  produced invalid Elixir left broken source behind. A sibling module,
  `AutonomousPatternApplicator`, already did this correctly; the engine now
  delegates the write to it.

  The delegation sits on the client function rather than inside the GenServer
  callback on purpose: the applicator calls `get_best_patterns/1` back into this
  same process, so delegating from `handle_call/3` would deadlock until timeout.

  Because the write moved out of the callback, the pattern statistics the
  callback used to update had to move with it. They did — to `apply_patterns/1`,
  which credits only the patterns the applicator reports as actually kept. These
  tests hold that line: without the credit, evolution fitness tracking would go
  silently dead on the application path.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Evolution.PatternEvolutionEngine

  @broken_source """
  defmodule PatternEvolutionEngineWriteFixture do
    def foo(x) do
      if is_list(x) do
        :ok
      end
    end
  end
  """

  # Contains `Enum.count(list) == 0`, which the highest-fitness seed pattern
  # rewrites to `Enum.empty?(list)` — a substitution that parses, so the
  # applicator keeps it and reports the pattern as applied.
  @applicable_source """
  defmodule PatternEvolutionEngineStatsFixture do
    def empty?(list) do
      if Enum.count(list) == 0 do
        :empty
      else
        :not_empty
      end
    end
  end
  """

  setup do
    case Process.whereis(PatternEvolutionEngine) do
      nil -> start_supervised!(PatternEvolutionEngine)
      _pid -> :ok
    end

    # Temp dir only: a test that writes into apps/ dirties tracked files.
    write = fn source ->
      path =
        Path.join(
          System.tmp_dir!(),
          "pee_write_#{System.unique_integer([:positive])}.ex"
        )

      File.write!(path, source)
      on_exit(fn -> File.rm(path) end)
      path
    end

    {:ok, path: write.(@broken_source), applicable_path: write.(@applicable_source)}
  end

  describe "applying patterns to a file" do
    test "never leaves source on disk that does not parse", %{path: path} do
      _result = PatternEvolutionEngine.apply_patterns(path)

      contents = File.read!(path)

      assert {:ok, _ast} = Code.string_to_quoted(contents),
             "a pattern substitution must not leave unparseable source behind; " <>
               "the pre-fix write had no syntax check and no revert"
    end
  end

  describe "pattern statistics on the application path" do
    test "credits exactly the patterns the applicator kept", %{applicable_path: path} do
      {:ok, before_population} = PatternEvolutionEngine.get_evolved_patterns()

      assert Enum.all?(before_population, &(&1.applications == 0)),
             "a fresh population has applied nothing yet"

      assert {:ok, result} = PatternEvolutionEngine.apply_patterns(path)

      assert result.patterns_applied > 0,
             "the fixture is built to match a seed pattern; if nothing applied " <>
               "the rest of this test proves nothing"

      # get_evolved_patterns/0 is a call and the credit is a cast from this same
      # process, so the call cannot overtake it.
      {:ok, after_population} = PatternEvolutionEngine.get_evolved_patterns()

      credited =
        after_population
        |> Enum.filter(&(&1.applications > 0))
        |> MapSet.new(& &1.id)

      kept = MapSet.new(result.optimizations, & &1.pattern_id)

      assert credited == kept,
             "only the patterns the applicator actually kept may be credited: " <>
               "the callback this replaced credited the entire population on every write"

      assert Enum.all?(after_population, &(&1.applications <= 1)),
             "one file, one application per pattern"
    end

    test "raises the fitness of the patterns that were applied", %{applicable_path: path} do
      {:ok, before_population} = PatternEvolutionEngine.get_evolved_patterns()
      before_fitness = Map.new(before_population, &{&1.id, &1.fitness})

      assert {:ok, result} = PatternEvolutionEngine.apply_patterns(path)
      assert result.patterns_applied > 0

      {:ok, after_population} = PatternEvolutionEngine.get_evolved_patterns()
      kept = MapSet.new(result.optimizations, & &1.pattern_id)

      for pattern <- after_population do
        expected =
          if MapSet.member?(kept, pattern.id) do
            min(before_fitness[pattern.id] * 1.01, 1.0)
          else
            before_fitness[pattern.id]
          end

        assert_in_delta pattern.fitness,
                        expected,
                        1.0e-9,
                        "fitness must move for an applied pattern and stay put for the rest"
      end

      assert Enum.any?(kept, fn id -> before_fitness[id] < 1.0 end),
             "at least one applied pattern was below the cap, so the boost is observable"
    end

    test "reports the credit through get_stats/0", %{applicable_path: path} do
      assert PatternEvolutionEngine.get_stats().total_applications == 0

      assert {:ok, result} = PatternEvolutionEngine.apply_patterns(path)

      assert PatternEvolutionEngine.get_stats().total_applications ==
               result.patterns_applied,
             "the counter was write-only before this: incremented, never read"
    end

    test "a file that matches nothing credits nothing", %{path: path} do
      # The broken fixture's one match produces invalid Elixir, so the
      # applicator discards the substitution and keeps no pattern.
      assert {:ok, result} = PatternEvolutionEngine.apply_patterns(path)
      assert result.patterns_applied == 0

      assert PatternEvolutionEngine.get_stats().total_applications == 0,
             "a rejected substitution is not an application"
    end
  end

  describe "source-level guarantee" do
    @engine_source "lib/prismatic/evolution/pattern_evolution_engine.ex"
    @external_resource @engine_source

    @source @engine_source
            |> File.read!()
            |> String.replace(~r/@moduledoc\s+"""\n.*?\n\s*"""/s, "")
            |> String.split("\n")
            |> Enum.reject(&String.starts_with?(String.trim_leading(&1), "#"))
            |> Enum.join("\n")

    # Kept as source text on purpose. The behavioural tests above prove the one
    # write path that exists is guarded; they cannot prove that a second,
    # unguarded one does not exist, because the absence of a code path is not
    # observable from outside. This is the only assertion here that greps.
    test "the engine does not write source files itself" do
      refute @source =~ "File.write(file_path, new_content)",
             "the unguarded write is what issue #2021 is about"
    end
  end
end
