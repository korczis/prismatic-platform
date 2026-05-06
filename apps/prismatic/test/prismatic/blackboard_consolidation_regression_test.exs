defmodule Prismatic.BlackboardConsolidationRegressionTest do
  @moduledoc """
  Regression test for the duplicate `Prismatic.Blackboard` module consolidation.

  Background: prior to this fix, `Prismatic.Blackboard` was defined in TWO files
  across the umbrella:

    * `apps/prismatic_core/lib/prismatic_core/blackboard.ex` (legacy delegate)
    * `apps/prismatic/lib/prismatic/blackboard.ex` (event-sourced facade)

  The second redefined the first at compile time, producing a `redefining
  module` warning and dropping ~10 legacy functions (`write_frame/2`,
  `register_ks/1`, `list_frames/1`, etc.) that ~20 callers depended on.

  This test asserts the consolidated state via source-code inspection (rather
  than runtime checks) so that:

    1. The duplicate file in `prismatic_core` cannot reappear without
       breaking this test.
    2. The legacy compat shim section on the facade preserves every function
       name that previously caused `undefined function` warnings.

  Pattern follows `realtime_intelligence_generator_regression_test.exs` and
  `navigation_xcloak_regression_test.exs`.
  """

  use ExUnit.Case, async: true

  @repo_root Path.expand("../../../..", __DIR__)
  @facade_path Path.join(@repo_root, "apps/prismatic/lib/prismatic/blackboard.ex")
  @legacy_duplicate Path.join(@repo_root, "apps/prismatic_core/lib/prismatic_core/blackboard.ex")

  describe "module consolidation" do
    test "duplicate Prismatic.Blackboard in prismatic_core no longer exists" do
      refute File.exists?(@legacy_duplicate),
             "apps/prismatic_core/lib/prismatic_core/blackboard.ex must remain deleted — " <>
               "redefining `Prismatic.Blackboard` in two umbrella apps causes the compiler " <>
               "`redefining module` warning and silently drops the legacy compat surface."
    end

    test "exactly one defmodule Prismatic.Blackboard exists in lib/" do
      lib_files =
        Path.wildcard(Path.join(@repo_root, "apps/*/lib/**/*.ex"))
        |> Enum.reject(&String.contains?(&1, "/_build/"))

      definitions =
        Enum.filter(lib_files, fn path ->
          File.read!(path) =~ ~r/^defmodule\s+Prismatic\.Blackboard\s+do/m
        end)

      assert definitions == [@facade_path],
             "Expected exactly one `defmodule Prismatic.Blackboard do` in lib/, found:\n  " <>
               Enum.join(definitions, "\n  ")
    end
  end

  describe "legacy compatibility shims on the facade" do
    setup do
      {:ok, source: File.read!(@facade_path)}
    end

    test "shim section header is present (anti-removal marker)", %{source: source} do
      assert source =~ "Legacy compatibility shims",
             "The `# Legacy compatibility shims` section header guards against accidental " <>
               "deletion of the legacy delegate functions. Restore the header before removing it."
    end

    test "delegate_call/2 private helper is defined", %{source: source} do
      assert source =~ ~r/defp\s+delegate_call\(function_name,\s*args\)/,
             "delegate_call/2 forwards legacy calls to Prismatic.MCP.Blackboard at runtime " <>
               "and is the load-bearing mechanism behind every shim. Removing it breaks all " <>
               "legacy callers (post_frame, write_frame, register_ks, ...)."
    end

    test "@production_module points at Prismatic.MCP.Blackboard", %{source: source} do
      assert source =~ ~r/@production_module\s+Prismatic\.MCP\.Blackboard/,
             "Legacy callers expect runtime delegation to Prismatic.MCP.Blackboard. " <>
               "Changing this attribute silently breaks the entire frame-store contract."
    end

    # Every function name listed here corresponds to a caller that previously
    # produced a `function is undefined or private` warning before the
    # consolidation. Removing any def below resurrects those warnings.
    @required_shims [
      {"start_link", 1},
      {"child_spec", 1},
      {"ping", 0},
      {"write_frame", 2},
      {"read_frame", 1},
      {"post_frame", 1},
      {"update_frame", 2},
      {"get_frame", 1},
      {"get_all_frames", 0},
      {"list_frames", 0},
      {"list_frames", 1},
      {"list_frames_detailed", 0},
      {"list_frames_detailed", 1},
      {"get_frames_by_type", 1},
      {"search_frames", 1},
      {"get_stats", 0},
      {"add_dependency", 2},
      {"register_ks", 1},
      {"unregister_ks", 1},
      {"get", 2},
      {"put", 3}
    ]

    for {name, arity} <- @required_shims do
      test "shim `#{name}/#{arity}` is defined", %{source: source} do
        assert Prismatic.BlackboardConsolidationRegressionTest.has_def?(
                 source,
                 unquote(name),
                 unquote(arity)
               ),
               "Expected `def #{unquote(name)}/#{unquote(arity)}` on the facade — removing it " <>
                 "would break a documented legacy caller (see prior compile warnings)."
      end
    end
  end

  @doc false
  def has_def?(source, name, arity) do
    # Match `def NAME(` followed by exactly `arity` comma-separated parameter
    # tokens. Allows default args (`\\\\`) so e.g. `def list_frames(opts \\ [])`
    # registers as both /0 and /1.
    pattern =
      case arity do
        0 ->
          ~r/^\s*def\s+#{Regex.escape(name)}(?:\(\s*\)|\b(?!\())/m

        n ->
          # Accept any def with the given name where the arg list contains at
          # least (arity - default_arg_count) commas. Simplest robust check:
          # reuse a runtime regex-free scan via Code.string_to_quoted/1 would
          # be ideal but heavy; instead allow arity match either as direct
          # parameter count OR via default-arg expansion.
          ~r/^\s*def\s+#{Regex.escape(name)}\s*\((?:[^()]*+(?:\([^()]*+\)[^()]*+)*+)?\)/m
          |> then(fn rx -> {rx, n} end)
      end

    case pattern do
      %Regex{} = rx ->
        Regex.match?(rx, source)

      {rx, n} ->
        source
        |> then(&Regex.scan(rx, &1, return: :index))
        |> Enum.any?(fn [{start, len}] ->
          slice = binary_part(source, start, len)
          arg_count = count_args(slice)
          # A clause that takes more args via defaults still satisfies a
          # smaller arity request, so accept arg_count >= n where the diff is
          # absorbed by `\\` defaults. Conservative check: exact match first.
          arg_count == n or
            (arg_count > n and slice =~ ~r/\\\\/)
        end)
    end
  end

  defp count_args(def_slice) do
    inside =
      Regex.run(~r/\(([\s\S]*)\)\s*$/m, def_slice, capture: :all_but_first)
      |> List.wrap()
      |> List.first()
      |> Kernel.||("")
      |> String.trim()

    case inside do
      "" ->
        0

      _ ->
        # Count top-level commas (ignore commas inside nested parens, brackets, braces).
        {count, _depth} =
          inside
          |> String.graphemes()
          |> Enum.reduce({1, 0}, fn
            "(", {acc, d} -> {acc, d + 1}
            ")", {acc, d} -> {acc, d - 1}
            "[", {acc, d} -> {acc, d + 1}
            "]", {acc, d} -> {acc, d - 1}
            "{", {acc, d} -> {acc, d + 1}
            "}", {acc, d} -> {acc, d - 1}
            ",", {acc, 0} -> {acc + 1, 0}
            _, acc -> acc
          end)

        count
    end
  end
end
