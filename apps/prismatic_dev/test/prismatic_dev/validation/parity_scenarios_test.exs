defmodule Prismatic.Dev.Validation.ParityScenariosTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.{Graph, Scope}

  @moduledoc """
  The EPIC 1 §10 parity scenarios, kept as executable assertions.

  The OLD side (what the legacy surfaces ran per scenario) is documented in
  `docs/development/tooling-consolidation/parity-old-baseline.md`; this test
  pins the NEW side — the canonical plan per representative change scenario —
  so future registry edits that would silently change scenario behaviour fail
  here first.
  """

  defp fixture!(tmp) do
    for app <- ["prismatic_flatzone", "prismatic_web", "prismatic"] do
      dir = Path.join([tmp, "apps", app])
      File.mkdir_p!(dir)

      File.write!(Path.join(dir, "mix.exs"), """
      defmodule Fixture do
        def project, do: [app: :#{app}, deps: []]
      end
      """)
    end

    tmp
  end

  defp plan_ids(tmp, profile, changed, opts \\ []) do
    {:ok, scope} = Scope.resolve(fixture!(tmp), changed_files: changed)
    {:ok, entries} = Graph.plan(profile, scope, opts)

    %{
      selected: for({n, :selected, _} <- entries, do: n.id),
      skipped: for({n, :skipped, _} <- entries, do: n.id)
    }
  end

  describe "STANDARD plan per scenario" do
    @tag :tmp_dir
    test "S2 docs-only: no tests, no promo, no OSINT — but core gates stay", %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :standard, ["docs/foo.md"])

      assert :format_check in plan.selected
      assert :compile_affected in plan.selected
      assert :doctrines_changed in plan.selected
      assert :truth_validate in plan.selected

      assert :tests_affected in plan.skipped, "docs-only must not run tests"
      assert :promo_links in plan.skipped
      assert :osint_pipeline_tests in plan.skipped
      assert :dd_cases_validate in plan.skipped
    end

    @tag :tmp_dir
    test "S3 one lib file: affected tests run", %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :standard, ["apps/prismatic_flatzone/lib/x.ex"])
      assert :tests_affected in plan.selected
      assert :promo_links in plan.skipped
    end

    @tag :tmp_dir
    test "S5/S6 root mix.exs / mix.lock: conservative expansion selects everything scoped",
         %{tmp_dir: tmp} do
      for changed <- [["mix.exs"], ["mix.lock"]] do
        plan = plan_ids(tmp, :standard, changed)
        assert :tests_affected in plan.selected, "#{inspect(changed)} must run tests"
        assert :promo_links in plan.selected, "root invalidation expands path-scoped gates"
      end
    end

    @tag :tmp_dir
    test "S9 promo content change: promo gates selected, OSINT still skipped", %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :standard, ["apps/prismatic_web/priv/content/glossary/a.md"])
      assert :promo_links in plan.selected
      assert :ratchet_promo_broken_refs in plan.selected
      assert :osint_pipeline_tests in plan.skipped
    end

    @tag :tmp_dir
    test "OSINT-path change triggers the OSINT pipeline tests (Layer 3 parity)", %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :standard, ["apps/prismatic/lib/prismatic/osint/x.ex"])
      assert :osint_pipeline_tests in plan.selected
    end

    @tag :tmp_dir
    test "S6 mix.lock additionally arms the deps gate at MERGE (closes the audited DEPS gap)",
         %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :merge, ["mix.lock"])
      assert :deps_unused in plan.selected
    end
  end

  describe "documented intentional differences vs legacy (never silent)" do
    @tag :tmp_dir
    test "D1: no forced compile below FULL; FULL forces and supersedes", %{tmp_dir: tmp} do
      standard = plan_ids(tmp, :standard, ["docs/foo.md"])
      refute :compile_forced in standard.selected

      full = plan_ids(tmp, :full, ["docs/foo.md"])
      assert :compile_forced in full.selected
      assert :compile_affected in full.skipped
    end

    @tag :tmp_dir
    test "SKIP_TESTS compatibility path skips every test node", %{tmp_dir: tmp} do
      plan = plan_ids(tmp, :full, ["apps/prismatic/lib/a.ex"], skip_tests: true)
      refute :test_full in plan.selected
      refute :tests_affected in plan.selected
      assert :doctrines_all in plan.selected
    end
  end
end
