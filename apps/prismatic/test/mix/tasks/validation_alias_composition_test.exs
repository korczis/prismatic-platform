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

  # Parse the `defp aliases do [...] end` block into %{name => [steps]}.
  defp extract_aliases(source) do
    [_, block] = Regex.run(~r/defp aliases do\n(.*?)\n  end\n/s, source)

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
