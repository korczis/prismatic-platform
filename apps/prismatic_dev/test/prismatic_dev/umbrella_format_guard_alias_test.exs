defmodule Prismatic.Dev.UmbrellaFormatGuardAliasTest do
  @moduledoc """
  Regression guard for #2072 and #2131: the umbrella `check.fast`,
  `check.common` and `check.strict` aliases run their format check through
  `check.format`, which purges `mix format`'s subdirectory cache before
  `format --check-formatted` and again afterwards, also when the check fails.

  #2072: a cache another checkout wrote made the check judge that checkout's
  files. #2131: the cache the check itself wrote stayed in a build directory
  another checkout shares (the merge-result gate runs these aliases in a
  temporary worktree for 15-25 minutes). A purge listed as a separate alias
  step after the format check does not run when the check fails, because the
  failing task raises and stops the alias list, so the failing path is
  exercised here, not just the order of the steps.

  The alias lists are read out of the umbrella `mix.exs` source (see
  `Prismatic.Dev.UmbrellaListenersTest` for why the project is not loaded).
  `check.format` itself is run in a child `mix` at the umbrella root against a
  private `MIX_BUILD_ROOT`, with a dot-formatter (no plugins, so nothing is
  compiled) whose evaluation writes the cache the way `mix format` does: after
  the pre-check purge and before any file is checked.
  """

  use ExUnit.Case, async: false

  @moduletag :tmp_dir
  @moduletag timeout: 300_000

  @repo_root Path.expand("../../../..", __DIR__)
  @aliases [:"check.fast", :"check.common", :"check.strict"]
  @parsed [:"check.format" | @aliases]
  @check_failed "mix format failed due to --check-formatted"

  test "every check alias formats through check.format, never a bare format step" do
    steps = alias_steps()

    for name <- @aliases do
      list = Map.fetch!(steps, name)

      assert "check.format" in list, "#{name} no longer runs check.format"

      bare = Enum.filter(list, &(is_binary(&1) and String.starts_with?(&1, "format")))
      assert bare == [], "#{name} runs mix format outside check.format: #{inspect(bare)}"
    end

    assert [{:&, _, _}] = Map.fetch!(steps, :"check.format"),
           "check.format must be the single format_check_purged/1 step"
  end

  test "a failing check leaves no cache behind", %{tmp_dir: tmp} do
    %{build: build, cache: cache, seen: seen} = fixture(tmp)
    File.mkdir_p!(Path.dirname(cache))
    File.write!(cache, "written by /other/checkout")

    {out, status} = run_mix(["check.format" | format_args(tmp, "bad.ex")], build)

    assert status != 0, out
    assert out =~ @check_failed, out
    assert File.read!(seen) == "false", "the cache was not purged before the check:\n#{out}"
    refute File.exists?(cache), "check.format left the cache its failing check wrote:\n#{out}"
  end

  test "a passing check leaves no cache behind", %{tmp_dir: tmp} do
    %{build: build, cache: cache} = fixture(tmp)

    {out, status} = run_mix(["check.format" | format_args(tmp, "good.ex")], build)

    assert status == 0, out
    refute File.exists?(cache), "check.format left the cache its check wrote:\n#{out}"
  end

  test "a bare failing format check leaves the cache (positive control)", %{tmp_dir: tmp} do
    # Without check.format's purge the cache written during the check
    # survives, so the two tests above can see a missing purge.
    %{build: build, cache: cache} = fixture(tmp)

    {out, status} =
      run_mix(["format", "--check-formatted" | format_args(tmp, "bad.ex")], build)

    assert status != 0, out
    assert out =~ @check_failed, out
    assert File.exists?(cache), "the fixture did not write the cache:\n#{out}"
  end

  # A dot-formatter that records whether the cache existed when it was
  # evaluated, then writes it, plus one unformatted and one formatted file.
  defp fixture(tmp) do
    build = Path.join(tmp, "build")
    cache = Path.join([build, "dev", ".mix", "cached_dot_formatter"])
    seen = Path.join(tmp, "cache_seen")

    File.write!(Path.join(tmp, ".formatter.exs"), """
    File.write!(#{inspect(seen)}, to_string(File.exists?(#{inspect(cache)})))
    File.mkdir_p!(#{inspect(Path.dirname(cache))})
    File.write!(#{inspect(cache)}, "written during the check")
    []
    """)

    File.write!(Path.join(tmp, "bad.ex"), "defmodule   Bad do\nend\n")
    File.write!(Path.join(tmp, "good.ex"), "defmodule Good do\nend\n")
    %{build: build, cache: cache, seen: seen}
  end

  defp format_args(tmp, file) do
    ["--dot-formatter", Path.join(tmp, ".formatter.exs"), Path.join(tmp, file)]
  end

  defp run_mix(argv, build_root) do
    System.cmd("mix", argv,
      cd: @repo_root,
      env: [
        {"MIX_BUILD_ROOT", build_root},
        {"MIX_BUILD_PATH", nil},
        {"MIX_ENV", "dev"},
        {"GIT_DIR", nil},
        {"GIT_WORK_TREE", nil},
        {"GIT_INDEX_FILE", nil}
      ],
      stderr_to_stdout: true
    )
  end

  # %{alias => [step]} for the aliases under test and check.format.
  defp alias_steps do
    {_ast, found} =
      @repo_root
      |> Path.join("mix.exs")
      |> File.read!()
      |> Code.string_to_quoted!()
      |> Macro.prewalk(%{}, fn
        {name, list} = node, acc when name in @parsed and is_list(list) ->
          {node, Map.put(acc, name, list)}

        node, acc ->
          {node, acc}
      end)

    assert Map.keys(found) |> Enum.sort() == Enum.sort(@parsed)
    found
  end
end
