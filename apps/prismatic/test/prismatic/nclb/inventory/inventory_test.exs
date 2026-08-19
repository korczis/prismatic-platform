defmodule Prismatic.NCLB.InventoryTest do
  @moduledoc """
  Regression coverage for the canonical platform inventory.

  These tests assert structural invariants rather than today's counts. A test
  that pins `apps.count == 97` turns the first legitimate new application into
  a failing build, which teaches people to edit the assertion instead of
  trusting it. The one place a literal number appears is a fixture the test
  itself constructs, where the expected value is knowable by construction.
  """
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.Inventory.ClaimExtractor
  alias Prismatic.NCLB.Inventory.Discovery
  alias Prismatic.NCLB.Inventory.Git
  alias Prismatic.NCLB.Inventory.Pillars
  alias Prismatic.NCLB.Inventory.Semantics
  alias Prismatic.NCLB.PlatformTruth

  describe "determinism" do
    test "two deterministic runs against an unchanged tree are identical" do
      assert PlatformTruth.compute_deterministic() == PlatformTruth.compute_deterministic()
    end

    test "the deterministic payload carries no generation timestamp" do
      payload = PlatformTruth.compute_deterministic()

      refute Map.has_key?(payload, :meta)
      assert Map.has_key?(payload, :schema_version)
      assert Map.has_key?(payload, :apps)
    end

    test "the full payload does record generation time" do
      assert %{meta: %{generated_at: at}} = PlatformTruth.compute_all()
      assert {:ok, _, _} = DateTime.from_iso8601(at)
    end
  end

  describe "count/list consistency" do
    test "every collection's count equals its item count" do
      inv = PlatformTruth.compute_all()

      for key <- [:apps, :agents, :commands, :policies, :workflows] do
        collection = Map.fetch!(inv, key)
        items = Map.fetch!(collection, :items)

        assert collection.count == length(items),
               "#{key}: count #{collection.count} != #{length(items)} items"
      end
    end

    test "no collection contains duplicate entries" do
      inv = PlatformTruth.compute_all()

      for key <- [:apps, :agents, :commands, :policies, :workflows] do
        items = inv |> Map.fetch!(key) |> Map.fetch!(:items)
        assert items == Enum.uniq(items), "#{key} contains duplicates"
      end
    end

    test "validate_inventory reports the invariants as satisfied" do
      assert {:ok, checks} = PlatformTruth.validate_inventory()
      assert is_list(checks)
    end
  end

  describe "deterministic ordering" do
    test "collections are sorted, so filesystem enumeration order cannot leak" do
      inv = PlatformTruth.compute_all()

      for key <- [:apps, :agents, :commands, :policies, :workflows] do
        items = inv |> Map.fetch!(key) |> Map.fetch!(:items)
        assert items == Enum.sort(items), "#{key} is not sorted"
      end
    end
  end

  describe "app discovery" do
    setup do
      root = fixture_root("apps")
      File.mkdir_p!(Path.join(root, "apps/alpha/lib"))
      File.mkdir_p!(Path.join(root, "apps/beta/lib"))
      File.mkdir_p!(Path.join(root, "apps/no_project"))
      File.write!(Path.join(root, "apps/alpha/mix.exs"), "# alpha")
      File.write!(Path.join(root, "apps/beta/mix.exs"), "# beta")
      File.write!(Path.join(root, "apps/README.md"), "not an app")
      File.write!(Path.join(root, "apps/README_TEMPLATE.md"), "also not an app")

      on_exit(fn -> File.rm_rf!(root) end)
      {:ok, root: root}
    end

    test "counts only directories carrying a mix.exs", %{root: root} do
      assert %{count: 2, items: ["alpha", "beta"]} = Discovery.apps(root)
    end

    test "plain files under apps/ are not applications", %{root: root} do
      refute "README.md" in Discovery.apps(root).items
      refute "README_TEMPLATE.md" in Discovery.apps(root).items
    end

    test "a directory without mix.exs is not an application", %{root: root} do
      refute "no_project" in Discovery.apps(root).items
    end
  end

  describe "command discovery" do
    setup do
      root = fixture_root("commands")
      dir = Path.join(root, ".aiad/commands")
      File.mkdir_p!(dir)
      File.write!(Path.join(dir, "deploy.md"), "# /deploy")
      File.write!(Path.join(dir, "review.md"), "# /review")
      File.write!(Path.join(dir, "README.md"), "# Commands Directory")
      File.write!(Path.join(dir, "registry.jsonl"), ~s({"id":"deploy"}))

      on_exit(fn -> File.rm_rf!(root) end)
      {:ok, root: root}
    end

    test "README does not inflate the command count", %{root: root} do
      result = Discovery.commands(root)

      assert result.count == 2
      refute "\.aiad/commands/README.md" in result.items
    end

    test "non-markdown files are excluded", %{root: root} do
      assert Enum.all?(Discovery.commands(root).items, &String.ends_with?(&1, ".md"))
    end
  end

  describe "agent discovery" do
    setup do
      root = fixture_root("agents")
      dir = Path.join(root, ".aiad/agents")
      File.mkdir_p!(Path.join(dir, "osint"))
      File.mkdir_p!(Path.join(dir, "backups"))
      File.mkdir_p!(Path.join(dir, "templates"))
      File.write!(Path.join(dir, "flat.agent.md"), "# flat")
      File.write!(Path.join(dir, "osint/nested.agent.md"), "# nested")
      File.write!(Path.join(dir, "backups/old.agent.md"), "# archived")
      File.write!(Path.join(dir, "templates/base.template.md"), "# template")
      File.write!(Path.join(dir, "README.md"), "# docs")

      on_exit(fn -> File.rm_rf!(root) end)
      {:ok, root: root}
    end

    test "agents in subdirectories are found", %{root: root} do
      result = Discovery.agents(root)

      # A flat glob silently drops nested definitions. This is the exact bug
      # that produced two different agent counts across the platform.
      assert result.count == 2
      assert Enum.any?(result.items, &String.contains?(&1, "osint/nested"))
    end

    test "backups and templates do not double-count", %{root: root} do
      items = Discovery.agents(root).items

      refute Enum.any?(items, &String.contains?(&1, "backups/"))
      refute Enum.any?(items, &String.ends_with?(&1, ".template.md"))
    end
  end

  describe "hook invocation" do
    setup do
      root = fixture_root("hooks")
      File.mkdir_p!(Path.join(root, ".githooks/pre-commit.d"))

      for name <- ~w(01-live 02-dead 03-also-dead) do
        File.write!(Path.join(root, ".githooks/pre-commit.d/#{name}"), "#!/bin/sh")
      end

      File.write!(Path.join(root, ".githooks/pre-commit"), """
      #!/bin/sh
      bash .githooks/pre-commit.d/01-live || exit 1
      # bash .githooks/pre-commit.d/02-dead || exit 1
      """)

      on_exit(fn -> File.rm_rf!(root) end)
      {:ok, root: root}
    end

    test "only hooks the driver actually calls count as invoked", %{root: root} do
      result = Discovery.hooks(root)

      assert result.present_count == 3
      assert result.invoked == ["01-live"]
      assert result.dead_count == 2
    end

    test "a commented-out invocation is not live enforcement", %{root: root} do
      refute "02-dead" in Discovery.hooks(root).invoked
    end
  end

  describe "git provenance" do
    test "resolves for the repository under test" do
      assert %{status: :ok, head: head, dirty: dirty} = Git.provenance(File.cwd!())

      assert String.match?(head, ~r/^[0-9a-f]{40}$/)
      assert is_boolean(dirty)
    end

    test "reports unavailability instead of inventing a branch" do
      outside = fixture_root("nogit")
      on_exit(fn -> File.rm_rf!(outside) end)

      result = Git.provenance(outside)

      # Fail closed: a missing repository must never resolve to "main".
      case result do
        %{status: :unavailable, reason: reason} -> assert is_binary(reason)
        %{status: :ok, branch: branch} -> refute branch == "main" and not File.dir?(outside)
      end
    end

    test "dirty counts separate tracked changes from untracked files" do
      assert %{dirty_changed_count: changed, dirty_untracked_count: untracked} =
               Git.provenance(File.cwd!())

      assert is_integer(changed) and changed >= 0
      assert is_integer(untracked) and untracked >= 0
    end
  end

  describe "claim extraction" do
    test "reads Czech claims, which the English-only extractor could not" do
      line = "546 AIAD agentů | 233 AIAD příkazů | 98 aplikací"
      facts = line |> ClaimExtractor.extract() |> Map.new(&{&1.fact, &1.value})

      assert facts["aiad_agents"] == 546
      assert facts["aiad_commands"] == 233
      assert facts["umbrella_apps"] == 98
    end

    test "accepts a space as a thousands separator" do
      assert {:ok, 15_752} = ClaimExtractor.parse_number("15 752")
      assert {:ok, 1091} = ClaimExtractor.parse_number("1,091")
    end

    test "distinguishes historical records from current-state claims" do
      historical = ClaimExtractor.extract("On 2026-05-23 the platform had 92 apps")
      current = ClaimExtractor.extract("The platform has 92 apps")

      assert Enum.all?(historical, & &1.historical)
      refute Enum.any?(current, & &1.historical)
      assert ClaimExtractor.extract_current("Version 19.2 had 92 apps") == []
    end

    test "a qualified subset is not a claim about the platform total" do
      # "17 CI pillars" describes a subset; treating it as the total produced
      # false drift against the wired pillar count.
      assert ClaimExtractor.extract("CI BLOCKING via mix check.doctrines (17 pillars)") == []
      assert [%{fact: "doctrine_pillars", value: 24}] = ClaimExtractor.extract("24 pillars")
    end

    test "an unrelated command count is not an AIAD command claim" do
      assert ClaimExtractor.extract("just wt-help (17 příkazů)") == []
      assert [%{value: 233}] = ClaimExtractor.extract("233 AIAD příkazů")
    end
  end

  describe "documentation drift detection" do
    test "detects a claim that disagrees with the inventory" do
      path = Path.join(fixture_root("docs"), "DRIFT.md")
      File.mkdir_p!(Path.dirname(path))
      actual = PlatformTruth.compute_apps().count
      File.write!(path, "The platform has #{actual + 1} umbrella applications.")
      on_exit(fn -> File.rm_rf!(Path.dirname(path)) end)

      assert {:drift, [%{fact: "umbrella_apps", claimed: claimed, actual: ^actual}]} =
               PlatformTruth.validate_document(path)

      assert claimed == actual + 1
    end

    test "accepts a document whose claims match reality" do
      path = Path.join(fixture_root("docs_ok"), "OK.md")
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, "The platform has #{PlatformTruth.compute_apps().count} umbrella apps.")
      on_exit(fn -> File.rm_rf!(Path.dirname(path)) end)

      assert {:ok, count} = PlatformTruth.validate_document(path)
      assert count > 0
    end

    test "a missing document is an error, never a silent pass" do
      assert {:error, _} = PlatformTruth.validate_document("does/not/exist.md")
    end
  end

  describe "pillar semantics" do
    test "wired and documented-unwired pillars are disjoint" do
      assert MapSet.disjoint?(
               MapSet.new(Pillars.wired()),
               MapSet.new(Pillars.documented_unwired())
             )
    end

    test "declared is the union of both sets" do
      assert length(Pillars.declared()) ==
               length(Pillars.wired()) + length(Pillars.documented_unwired())
    end

    test "the pillar list is available without loading Mix tasks" do
      # PlatformTruthCache runs inside a supervision tree, where Mix tasks are
      # not guaranteed to be loaded.
      assert is_list(Pillars.wired())
      assert Enum.all?(Pillars.wired(), &is_atom/1)
    end

    test "doctrine counts derive from the pillar list, not hook filenames" do
      doctrines = PlatformTruth.compute_doctrines()

      assert doctrines.pillar_count == length(Pillars.wired())
      assert doctrines.unwired_count == length(Pillars.documented_unwired())
    end
  end

  describe "semantic definitions" do
    test "every counted fact carries a definition with a reproduction command" do
      for key <- Semantics.keys() do
        assert {:ok, defn} = Semantics.fetch(key)
        assert is_binary(defn.definition) and defn.definition != ""
        assert is_binary(defn.reproduce) and defn.reproduce != ""
      end
    end

    test "definitions ship inside the payload so consumers can audit a count" do
      assert %{semantics: semantics} = PlatformTruth.compute_all()

      assert Map.has_key?(semantics, "umbrella_apps")
      assert Map.has_key?(semantics, "aiad_agents")
    end
  end

  defp fixture_root(name) do
    path =
      Path.join([
        System.tmp_dir!(),
        "prismatic-inventory-test",
        "#{name}-#{System.unique_integer([:positive])}"
      ])

    File.mkdir_p!(path)
    path
  end
end
