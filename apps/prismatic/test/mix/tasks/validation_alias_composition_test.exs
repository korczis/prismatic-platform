defmodule Mix.Tasks.ValidationAliasCompositionTest do
  @moduledoc """
  Guards the composition of the validation profiles in the umbrella root mix.exs.

  `check.precommit` and `check.ci` once carried eleven copy-pasted steps between
  them. They drifted while copied: both ran `check.doctrines`, one over eight
  pillars and changed files, the other over seventeen and the whole tree, while
  presenting as the same operation.

  These tests fail if the shared steps are ever inlined back into a profile, or
  if a profile silently loses a step it used to run.
  """
  use ExUnit.Case, async: true

  @mix_exs Path.join([__DIR__, "..", "..", "..", "..", "..", "mix.exs"]) |> Path.expand()

  setup_all do
    source = File.read!(@mix_exs)
    {:ok, aliases: extract_aliases(source)}
  end

  describe "profile composition" do
    test "both profiles compose check.common rather than inlining it", %{aliases: aliases} do
      assert "check.common" in aliases["check.precommit"],
             "check.precommit must compose check.common, not repeat its steps"

      assert "check.common" in aliases["check.ci"],
             "check.ci must compose check.common, not repeat its steps"
    end

    test "check.common exists and is non-empty", %{aliases: aliases} do
      assert Map.has_key?(aliases, "check.common")
      refute Enum.empty?(aliases["check.common"])
    end

    test "no shared step is duplicated across the two profiles", %{aliases: aliases} do
      pre = expand(aliases, "check.precommit")
      ci = expand(aliases, "check.ci")

      # A step may legitimately appear in both only via check.common. Anything
      # listed directly in both profiles is the copy-paste this refactor removed.
      direct_pre = aliases["check.precommit"] -- ["check.common"]
      direct_ci = aliases["check.ci"] -- ["check.common"]

      duplicated = for s <- direct_pre, s in direct_ci, do: s

      assert duplicated == [],
             "steps listed directly in both profiles: #{inspect(duplicated)}"

      # Sanity: expansion still yields the union.
      assert Enum.all?(aliases["check.common"], &(&1 in pre and &1 in ci))
    end
  end

  describe "step coverage" do
    test "check.precommit still runs its profile-specific gates", %{aliases: aliases} do
      steps = expand(aliases, "check.precommit")

      assert Enum.any?(steps, &String.starts_with?(&1, "check.doctrines --changed"))
      assert Enum.any?(steps, &String.starts_with?(&1, "dd.cases.validate"))
      assert "truth.validate" in steps
    end

    test "check.ci still runs its profile-specific gates", %{aliases: aliases} do
      steps = expand(aliases, "check.ci")

      assert "truth.validate --strict" in steps
      assert "prismatic.stats.validate" in steps
      assert "check.consistency" in steps
      assert Enum.any?(steps, &String.starts_with?(&1, "health.score"))
      assert Enum.any?(steps, &String.starts_with?(&1, "credo"))
    end

    test "the shared validators run in both profiles", %{aliases: aliases} do
      pre = expand(aliases, "check.precommit")
      ci = expand(aliases, "check.ci")

      for validator <- ~w(
            validate-promo-broken-refs
            validate-fllm-fouc
            validate-zero-bare-rescue
            validate-tach-missing-tests
            validate-set-e-arithmetic
          ) do
        assert Enum.any?(pre, &String.contains?(&1, validator)),
               "check.precommit lost #{validator}"

        assert Enum.any?(ci, &String.contains?(&1, validator)),
               "check.ci lost #{validator}"
      end
    end
  end

  describe "benchmark exclusion" do
    test "check.ci excludes benchmark-tagged tests", %{aliases: aliases} do
      test_step =
        aliases["check.ci"]
        |> Enum.find(&String.starts_with?(&1, "test "))

      assert test_step, "check.ci must run tests"

      # 42 test files invoke Benchee under the :benchmark tag. Without this
      # exclusion a single gate run executed 307 Benchee suites.
      assert String.contains?(test_step, "--exclude benchmark"),
             "check.ci must exclude :benchmark; measurement is not validation"
    end
  end

  describe "doctrine scope per profile" do
    # The two profiles must invoke check.doctrines with DIFFERENT scope, and the
    # difference is the whole point: pre-commit stays fast by scanning only what
    # changed, while CI scans the whole tree. "No shared step is duplicated"
    # inspects alias membership, not arguments, so a future edit could swap or
    # merge these two invocations and every other test here would still pass.
    test "check.precommit scans only changed files", %{aliases: aliases} do
      step = doctrines_step(aliases, "check.precommit")

      assert String.contains?(step, "--changed"),
             "check.precommit must pass --changed; a whole-tree scan at every " <>
               "commit is the slow path this profile exists to avoid. Got: #{step}"
    end

    test "check.ci scans the whole tree", %{aliases: aliases} do
      step = doctrines_step(aliases, "check.ci")

      refute String.contains?(step, "--changed"),
             "check.ci must NOT pass --changed; CI validates the merged result, " <>
               "and a changed-files scan would miss pre-existing violations. " <>
               "Got: #{step}"
    end

    test "each profile invokes check.doctrines exactly once", %{aliases: aliases} do
      # check.common deliberately does not run check.doctrines: each profile adds
      # its own invocation with its own scope. If a doctrines line were ever moved
      # into check.common, the profiles would run it twice with conflicting scope.
      refute Enum.any?(expand(aliases, "check.common"), &doctrines?/1),
             "check.common must not run check.doctrines — scope is per-profile"

      for profile <- ~w(check.precommit check.ci) do
        count = aliases |> expand(profile) |> Enum.count(&doctrines?/1)

        assert count == 1,
               "#{profile} must invoke check.doctrines exactly once, got #{count}"
      end
    end

    defp doctrines?(step), do: String.starts_with?(step, "check.doctrines")

    defp doctrines_step(aliases, profile) do
      step = aliases |> expand(profile) |> Enum.find(&doctrines?/1)
      assert step, "#{profile} must run check.doctrines"
      step
    end
  end

  # Parse the `defp aliases do [...] end` block into %{name => [steps]}.
  defp extract_aliases(source) do
    # A bare `[_, block] =` would raise MatchError here, which says nothing about
    # why. Name the cause instead: the parser has drifted from the file's shape.
    block =
      case Regex.run(~r/defp aliases do\n(.*?)\n  end\n/s, source) do
        [_, block] ->
          block

        nil ->
          flunk(
            "could not locate the `defp aliases do ... end` block in #{@mix_exs}. " <>
              "The parser below depends on that exact shape, so these tests would " <>
              "assert nothing against a reformatted file."
          )
      end

    # The regexes below depend on the exact shape of that block, so formatting
    # drift (extra blank lines, changed indentation) could silently yield an
    # empty map — and every assertion in this file would then pass vacuously
    # against nothing. Fail loudly here instead.
    parsed = parse_alias_entries(block)

    for required <- ~w(check.common check.precommit check.ci) do
      assert Map.has_key?(parsed, required),
             "alias #{required} was not parsed out of mix.exs — the parser has " <>
               "drifted from the file's shape, so these tests would assert nothing"
    end

    parsed
  end

  defp parse_alias_entries(block) do
    Regex.scan(~r/"([a-z_.]+)":\s*\[(.*?)\n\s*\],/s, block)
    |> Map.new(fn [_, name, body] ->
      steps =
        Regex.scan(~r/"((?:[^"\\]|\\.)*)"/, body)
        |> Enum.map(fn [_, s] -> s end)

      {name, steps}
    end)
  end

  # Replace any nested alias reference with that alias's own steps.
  defp expand(aliases, name) do
    aliases
    |> Map.fetch!(name)
    |> Enum.flat_map(fn step ->
      case Map.get(aliases, step) do
        nil -> [step]
        nested -> nested
      end
    end)
  end
end
