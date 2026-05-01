defmodule Prismatic.Readme.SourceHierarchyTest do
  use ExUnit.Case, async: true

  alias Prismatic.Readme.SourceHierarchy

  describe "enforcement_thresholds/0" do
    test "returns {strict_max, advisory_max} tuple" do
      assert {strict, advisory} = SourceHierarchy.enforcement_thresholds()
      assert is_integer(strict)
      assert is_integer(advisory)
      assert strict <= advisory
    end

    test "current values are L3 strict, L4 advisory (post v1.3 promotion)" do
      assert {3, 4} = SourceHierarchy.enforcement_thresholds()
    end
  end

  describe "app_dirs/0" do
    test "returns list of apps/* directories with mix.exs" do
      dirs = SourceHierarchy.app_dirs()

      assert is_list(dirs)
      assert Enum.all?(dirs, fn d -> String.contains?(d, "/apps/") end)
      assert Enum.all?(dirs, fn d -> File.exists?(Path.join(d, "mix.exs")) end)
    end

    test "results are sorted" do
      dirs = SourceHierarchy.app_dirs()
      assert dirs == Enum.sort(dirs)
    end
  end

  describe "scan/1" do
    test "returns dir_entry maps with required fields" do
      entries = SourceHierarchy.scan(apps: ["prismatic"], trees: [:lib], max_depth: 2)

      assert is_list(entries)
      refute entries == []

      first = hd(entries)
      assert is_binary(first.path)
      assert is_binary(first.app)
      assert is_integer(first.level)
      assert first.tree in [:lib, :test, :priv, :config]
      assert is_boolean(first.has_readme)
      assert is_binary(first.readme_path)
      assert is_integer(first.source_files)
    end

    test "respects apps filter" do
      entries = SourceHierarchy.scan(apps: ["prismatic"], trees: [:lib], max_depth: 2)
      assert Enum.all?(entries, &(&1.app == "prismatic"))
    end

    test "respects max_depth" do
      shallow = SourceHierarchy.scan(apps: ["prismatic"], trees: [:lib], max_depth: 1)
      deep = SourceHierarchy.scan(apps: ["prismatic"], trees: [:lib], max_depth: 3)

      assert length(deep) >= length(shallow)
      assert Enum.all?(shallow, &(&1.level <= 1))
    end

    test "skips empty apps list returns nothing" do
      entries = SourceHierarchy.scan(apps: [], trees: [:lib], max_depth: 2)
      assert entries == []
    end
  end

  describe "coverage_table/1" do
    test "groups entries by {level, tree}" do
      table = SourceHierarchy.coverage_table(apps: ["prismatic"], trees: [:lib], max_depth: 2)

      assert is_list(table)
      refute table == []

      first = hd(table)
      assert is_integer(first.level)
      assert first.tree in [:lib, :test, :priv, :config]
      assert is_integer(first.total)
      assert is_integer(first.with_readme)
      assert is_float(first.coverage_pct)
      assert first.coverage_pct >= 0.0 and first.coverage_pct <= 100.0
    end
  end

  describe "missing_readmes/1" do
    test "filters to dirs without README.md" do
      missing = SourceHierarchy.missing_readmes(apps: ["prismatic"], trees: [:lib], max_depth: 3)

      assert Enum.all?(missing, &(not &1.has_readme))
    end
  end

  describe "missing_readmes_for_app/2" do
    test "scopes to single app via basename of path" do
      app_dir = Enum.find(SourceHierarchy.app_dirs(), &(Path.basename(&1) == "prismatic"))
      assert app_dir, "prismatic umbrella app must exist"

      missing =
        SourceHierarchy.missing_readmes_for_app(app_dir, trees: [:lib], max_depth: 2)

      assert Enum.all?(missing, &(&1.app == "prismatic"))
    end
  end

  describe "audit_apps/1" do
    test "returns summary with required fields" do
      {:ok, summary} =
        SourceHierarchy.audit_apps(apps: ["prismatic"], trees: [:lib], max_depth: 2)

      assert is_binary(summary.generated_at)
      assert is_integer(summary.apps_scanned)
      assert is_integer(summary.dirs_total)
      assert is_integer(summary.dirs_with_readme)
      assert is_float(summary.coverage_pct)
      assert is_list(summary.by_level)
      assert is_list(summary.by_app)
      assert is_list(summary.worst_apps)
    end

    test "worst_apps is sorted by missing count desc" do
      {:ok, summary} = SourceHierarchy.audit_apps(trees: [:lib], max_depth: 3)

      missing_counts = Enum.map(summary.worst_apps, & &1.missing)
      assert missing_counts == Enum.sort(missing_counts, :desc)
    end

    test "coverage_pct sums match by_level totals" do
      {:ok, summary} =
        SourceHierarchy.audit_apps(apps: ["prismatic"], trees: [:lib], max_depth: 2)

      total_from_levels = Enum.sum(Enum.map(summary.by_level, & &1.total))
      assert total_from_levels == summary.dirs_total
    end
  end

  describe "generate_template/2" do
    test "produces non-empty markdown with title" do
      entry = %{
        path: "apps/prismatic/lib/prismatic/agents",
        app: "prismatic",
        level: 3,
        tree: :lib,
        has_readme: false,
        readme_path: "apps/prismatic/lib/prismatic/agents/README.md",
        source_files: 5
      }

      template = SourceHierarchy.generate_template(entry)

      assert is_binary(template)
      assert String.contains?(template, "# Agents")
      assert String.contains?(template, "## Navigation")
      assert String.contains?(template, "**Parent**")
      assert String.contains?(template, "mix readme.scaffold")
    end

    test "lib tree includes Modules section" do
      entry = %{
        path: "apps/prismatic/lib/prismatic",
        app: "prismatic",
        level: 2,
        tree: :lib,
        has_readme: false,
        readme_path: "apps/prismatic/lib/prismatic/README.md",
        source_files: 10
      }

      template = SourceHierarchy.generate_template(entry)
      assert String.contains?(template, "## Modules")
    end

    test "test tree includes Test Categories section" do
      entry = %{
        path: "apps/prismatic/test/prismatic",
        app: "prismatic",
        level: 2,
        tree: :test,
        has_readme: false,
        readme_path: "apps/prismatic/test/prismatic/README.md",
        source_files: 5
      }

      template = SourceHierarchy.generate_template(entry)
      assert String.contains?(template, "## Test Categories")
    end

    test "title is derived from path basename" do
      entry = %{
        path: "apps/foo/lib/foo/agent_coordination",
        app: "foo",
        level: 3,
        tree: :lib,
        has_readme: false,
        readme_path: "apps/foo/lib/foo/agent_coordination/README.md",
        source_files: 1
      }

      template = SourceHierarchy.generate_template(entry)
      assert String.contains?(template, "# Agent Coordination")
    end
  end
end
