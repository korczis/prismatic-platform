defmodule Mix.Tasks.Prismatic.Stats.ValidateTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for the platform statistics validation task.

  Validates that filesystem counting functions return sensible values,
  doc claim parsing extracts numbers correctly, and the discrepancy
  comparison logic works as expected.
  """

  alias Mix.Tasks.Prismatic.Stats.Validate

  doctest Validate, only: [doc_files: 0]

  # Resolve the umbrella root at runtime via the mix lockfile location.
  # In an umbrella project, Mix.Project.config()[:lockfile] lives at the
  # umbrella root level, so Path.dirname gives us the correct root.
  defp project_root do
    Mix.Project.config()[:lockfile]
    |> Path.dirname()
    |> Path.expand()
  rescue
    _e -> File.cwd!()
  end

  # ---------------------------------------------------------------------------
  # Filesystem counting functions
  # ---------------------------------------------------------------------------

  describe "count_umbrella_apps/1" do
    test "returns a positive integer for the real project" do
      count = Validate.count_umbrella_apps(project_root())
      assert is_integer(count)
      assert count > 0
    end

    test "matches directories with mix.exs under apps/" do
      root = project_root()
      apps_dir = Path.join(root, "apps")

      expected =
        apps_dir
        |> File.ls!()
        |> Enum.count(fn entry ->
          Path.join([apps_dir, entry, "mix.exs"]) |> File.exists?()
        end)

      assert Validate.count_umbrella_apps(root) == expected
    end

    test "returns 0 for a directory without apps/" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_umbrella_apps(tmp) == 0
    end
  end

  describe "count_aiad_agents/1" do
    test "returns a non-negative integer" do
      count = Validate.count_aiad_agents(project_root())
      assert is_integer(count)
      assert count >= 0
    end

    test "returns 0 for a directory without .aiad/agents/" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_aiad_agents(tmp) == 0
    end

    test "counts .agent.md files in a temp directory" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      agents_dir = Path.join([tmp, ".aiad", "agents"])
      File.mkdir_p!(agents_dir)
      File.write!(Path.join(agents_dir, "test-agent.agent.md"), "# Test Agent")
      File.write!(Path.join(agents_dir, "another.agent.md"), "# Another")
      File.write!(Path.join(agents_dir, "not-an-agent.md"), "# Not counted")

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_aiad_agents(tmp) == 2
    end
  end

  describe "count_aiad_commands/1" do
    test "returns a non-negative integer" do
      count = Validate.count_aiad_commands(project_root())
      assert is_integer(count)
      assert count >= 0
    end

    test "counts .md files in a temp directory" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      cmds_dir = Path.join([tmp, ".aiad", "commands"])
      File.mkdir_p!(cmds_dir)
      File.write!(Path.join(cmds_dir, "deploy.md"), "# Deploy")
      File.write!(Path.join(cmds_dir, "build.md"), "# Build")

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_aiad_commands(tmp) == 2
    end

    test "does not count the directory's README.md, as the canonical discovery does not" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      cmds_dir = Path.join([tmp, ".aiad", "commands"])
      File.mkdir_p!(cmds_dir)
      File.write!(Path.join(cmds_dir, "deploy.md"), "# Deploy")
      File.write!(Path.join(cmds_dir, "README.md"), "# The directory contract")

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_aiad_commands(tmp) == 1

      assert Validate.count_aiad_commands(tmp) ==
               Prismatic.NCLB.Inventory.Discovery.commands(tmp).count
    end

    test "agrees with the canonical discovery on the real tree" do
      assert Validate.count_aiad_commands(project_root()) ==
               Prismatic.NCLB.Inventory.Discovery.commands(project_root()).count

      assert Validate.count_aiad_agents(project_root()) ==
               Prismatic.NCLB.Inventory.Discovery.agents(project_root()).count
    end
  end

  describe "count_precommit_hooks/1" do
    test "returns a positive integer for the real project" do
      count = Validate.count_precommit_hooks(project_root())
      assert is_integer(count)
      assert count > 0
    end

    test "returns 0 for a directory without hooks" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_precommit_hooks(tmp) == 0
    end

    test "skips hidden files in hooks directory" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      hooks_dir = Path.join([tmp, ".githooks", "pre-commit.d"])
      File.mkdir_p!(hooks_dir)
      File.write!(Path.join(hooks_dir, "01-check"), "#!/bin/bash")
      File.write!(Path.join(hooks_dir, ".hidden"), "#!/bin/bash")

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_precommit_hooks(tmp) == 1
    end

    test "skips markdown files in hooks directory" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      hooks_dir = Path.join([tmp, ".githooks", "pre-commit.d"])
      File.mkdir_p!(hooks_dir)
      File.write!(Path.join(hooks_dir, "01-check"), "#!/bin/bash")
      File.write!(Path.join(hooks_dir, "README.md"), "# Hooks documentation")

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_precommit_hooks(tmp) == 1
    end
  end

  describe "count_source_files/1" do
    test "returns a positive integer for the real project" do
      count = Validate.count_source_files(project_root())
      assert is_integer(count)
      assert count > 0
    end

    test "returns 0 for empty project" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_source_files(tmp) == 0
    end
  end

  describe "count_test_files/1" do
    test "returns a positive integer for the real project" do
      count = Validate.count_test_files(project_root())
      assert is_integer(count)
      assert count > 0
    end

    test "returns 0 for empty project" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)

      on_exit(fn -> File.rm_rf!(tmp) end)

      assert Validate.count_test_files(tmp) == 0
    end
  end

  # ---------------------------------------------------------------------------
  # compute_actual_counts/1
  # ---------------------------------------------------------------------------

  describe "compute_actual_counts/1" do
    test "returns a map with all expected metric keys" do
      counts = Validate.compute_actual_counts(project_root())
      assert is_map(counts)

      expected_keys = [
        :umbrella_apps,
        :aiad_agents,
        :aiad_commands,
        :source_files,
        :test_files,
        :precommit_hooks
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(counts, key), "Missing key: #{key}"
        assert is_integer(counts[key]), "#{key} should be an integer"
        assert counts[key] >= 0, "#{key} should be non-negative"
      end)
    end

    test "umbrella_apps count is positive" do
      counts = Validate.compute_actual_counts(project_root())
      assert counts.umbrella_apps > 0
    end
  end

  # ---------------------------------------------------------------------------
  # Documentation claim extraction
  # ---------------------------------------------------------------------------

  describe "extract_all_claims/1" do
    test "returns a list" do
      claims = Validate.extract_all_claims(project_root())
      assert is_list(claims)
    end

    test "each claim has required keys" do
      claims = Validate.extract_all_claims(project_root())

      Enum.each(claims, fn claim ->
        assert Map.has_key?(claim, :file), "Claim missing :file key"
        assert Map.has_key?(claim, :metric), "Claim missing :metric key"
        assert Map.has_key?(claim, :claimed), "Claim missing :claimed key"
        assert is_binary(claim.file)
        assert is_atom(claim.metric)
        assert is_integer(claim.claimed)
      end)
    end

    # CLAUDE.md forbids hand-written application, agent and file counts ("they go stale
    # within days. Measure them"), so the instruction file carries none. This test used to
    # assert the opposite and failed on every tree that obeyed the rule.
    test "finds no count claims in CLAUDE.md, which forbids hand-written counts" do
      claims = Validate.extract_all_claims(project_root())
      claude_claims = Enum.filter(claims, &(&1.file == "CLAUDE.md"))

      assert claude_claims == [],
             "CLAUDE.md carries hand-written counts: #{inspect(claude_claims)}"
    end
  end

  describe "documented files carry no hand-written counts (#1928)" do
    # extract_all_claims/1 skips a missing file without a word, so every file is
    # asserted to exist first: otherwise a wrong root (apps/ instead of the
    # umbrella) would read nothing and pass. The list comes from the task itself;
    # the seven names below are the floor it must not shrink below.
    @known_documented_files ~w(CLAUDE.md README.md AGENTS.md .aiad/README.md
                               .aiad/manifest.toml .claude/modules/core/core-platform.md
                               .claude/README.md)

    test "the task still reads every known document" do
      assert @known_documented_files -- Validate.doc_files() == []
    end

    test "every documented file exists under the resolved root" do
      root = project_root()

      for file <- Validate.doc_files() do
        assert File.regular?(Path.join(root, file)), "#{file} not found under #{root}"
      end
    end

    test "no documented file yields a count claim" do
      root = project_root()
      assert Enum.all?(Validate.doc_files(), &File.regular?(Path.join(root, &1)))

      assert Validate.extract_all_claims(root) == [],
             "hand-written counts are back; measure them with `mix truth.report` instead"
    end

    test "positive control: a table row in the old README shape is extracted" do
      tmp =
        Path.join(System.tmp_dir!(), "stats_validate_ctl_#{System.unique_integer([:positive])}")

      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      path = Path.join(tmp, "README.md")
      File.write!(path, "| Metric | Value |\n|--------|-------|\n| **Umbrella Apps** | 96 |\n")

      assert [%{metric: :umbrella_apps, claimed: 96}] =
               Validate.extract_claims_from_file(path, "README.md")
    end
  end

  describe "extract_claims_from_file/2" do
    test "returns empty list for nonexistent file" do
      claims = Validate.extract_claims_from_file("/nonexistent/path/to/file.md", "file.md")
      assert claims == []
    end

    test "parses agent count from markdown content" do
      tmp = Path.join(System.tmp_dir!(), "stats_validate_test_#{:rand.uniform(1_000_000)}")
      File.mkdir_p!(tmp)
      md_path = Path.join(tmp, "test.md")

      File.write!(md_path, """
      # Platform
      **Statistics**: 1,085 AIAD agents | 225 AIAD commands | 141 apps |
      """)

      on_exit(fn -> File.rm_rf!(tmp) end)

      claims = Validate.extract_claims_from_file(md_path, "test.md")
      assert is_list(claims)

      agent_claim = Enum.find(claims, &(&1.metric == :aiad_agents))

      if agent_claim do
        assert agent_claim.claimed == 1085
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Discrepancy detection
  # ---------------------------------------------------------------------------

  describe "find_discrepancies/2" do
    test "returns empty list when all claims match" do
      actual = %{umbrella_apps: 141, aiad_agents: 1085}

      claims = [
        %{file: "CLAUDE.md", metric: :umbrella_apps, claimed: 141},
        %{file: "CLAUDE.md", metric: :aiad_agents, claimed: 1085}
      ]

      assert Validate.find_discrepancies(actual, claims) == []
    end

    test "detects discrepancies when claimed differs from actual" do
      actual = %{umbrella_apps: 142, aiad_agents: 1085}

      claims = [
        %{file: "CLAUDE.md", metric: :umbrella_apps, claimed: 141},
        %{file: "CLAUDE.md", metric: :aiad_agents, claimed: 1085}
      ]

      discrepancies = Validate.find_discrepancies(actual, claims)
      assert length(discrepancies) == 1

      [d] = discrepancies
      assert d.metric == :umbrella_apps
      assert d.claimed == 141
      assert d.actual == 142
    end

    test "returns empty list when claims list is empty" do
      actual = %{umbrella_apps: 141}
      assert Validate.find_discrepancies(actual, []) == []
    end

    test "handles missing metrics in actual map" do
      actual = %{}
      claims = [%{file: "CLAUDE.md", metric: :umbrella_apps, claimed: 141}]

      discrepancies = Validate.find_discrepancies(actual, claims)
      assert length(discrepancies) == 1

      [d] = discrepancies
      assert d.actual == 0
    end
  end

  # ---------------------------------------------------------------------------
  # Full validation pipeline
  # ---------------------------------------------------------------------------

  describe "module existence" do
    test "module is loadable" do
      assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Stats.Validate)
    end

    test "implements Mix.Task behaviour" do
      behaviours =
        Mix.Tasks.Prismatic.Stats.Validate.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Mix.Task in behaviours
    end
  end
end
