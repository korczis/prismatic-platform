defmodule Prismatic.Dev.UmbrellaFormatGuardAliasTest do
  @moduledoc """
  Regression guard for #2072: the umbrella `check.fast`, `check.common` and
  `check.strict` aliases purge `mix format`'s subdirectory cache before
  `format --check-formatted`, and that purge step actually runs.

  The alias lists are read out of the umbrella `mix.exs` source (see
  `Prismatic.Dev.UmbrellaListenersTest` for why the project is not loaded).
  The guard step is then executed the way Mix executes an alias string:
  `Mix.Task.run_alias` splits it with `OptionParser.split/1`, so this test
  passes the same argv to a child `mix` at the umbrella root, against a
  private `MIX_BUILD_ROOT` with a planted cache.
  """

  use ExUnit.Case, async: false

  @moduletag :tmp_dir
  @moduletag timeout: 300_000

  @repo_root Path.expand("../../../..", __DIR__)
  @aliases [:"check.fast", :"check.common", :"check.strict"]
  @format_step "format --check-formatted"

  test "every check alias runs one guard step before the format check" do
    steps = alias_steps()

    for name <- @aliases do
      list = Map.fetch!(steps, name)
      format_at = Enum.find_index(list, &(&1 == @format_step))
      guard_at = Enum.find_index(list, &guard_step?/1)

      assert format_at, "#{name} no longer runs #{@format_step}"
      assert guard_at, "#{name} runs #{@format_step} without the format cache guard"
      assert guard_at < format_at, "#{name} runs the guard after the format check"
    end

    guards = for {_name, list} <- steps, uniq: true, do: Enum.find(list, &guard_step?/1)
    assert length(guards) == 1, "the aliases run different guard steps: #{inspect(guards)}"
  end

  test "the guard step removes the cache when run as Mix runs an alias", %{tmp_dir: tmp} do
    step = alias_steps() |> Map.fetch!(:"check.common") |> Enum.find(&guard_step?/1)
    cache = Path.join([tmp, "dev", ".mix", "cached_dot_formatter"])
    File.mkdir_p!(Path.dirname(cache))
    File.write!(cache, "written by /other/checkout")

    {out, status} = run_mix(OptionParser.split(step), tmp)

    assert status == 0, out
    refute File.exists?(cache), "the alias step left #{cache} in place:\n#{out}"
  end

  test "a failing command in the same step shape fails the alias (positive control)",
       %{tmp_dir: tmp} do
    # The guard's exit status must reach the alias: `mix cmd` must not mask it.
    {out, status} =
      run_mix(OptionParser.split(~s(do --app prismatic cmd bash -c "cd ../.. && exit 3")), tmp)

    assert status != 0, out
  end

  defp guard_step?(step) when is_binary(step), do: String.contains?(step, "format-cache-guard.sh")
  defp guard_step?(_other), do: false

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

  # %{alias => [string step | non-string step]} for the aliases under test.
  defp alias_steps do
    {_ast, found} =
      @repo_root
      |> Path.join("mix.exs")
      |> File.read!()
      |> Code.string_to_quoted!()
      |> Macro.prewalk(%{}, fn
        {name, list} = node, acc when name in @aliases and is_list(list) ->
          {node, Map.put(acc, name, list)}

        node, acc ->
          {node, acc}
      end)

    assert Map.keys(found) |> Enum.sort() == Enum.sort(@aliases)
    found
  end
end
