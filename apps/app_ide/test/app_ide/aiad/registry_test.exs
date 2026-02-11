defmodule AppIde.AIAD.RegistryTest do
  use ExUnit.Case, async: true

  alias AppIde.AIAD.Registry

  @fixture_root Path.join([System.tmp_dir!(), "app_ide_registry_test_#{:rand.uniform(100_000)}"])

  setup do
    # Create unique table names to avoid conflicts with supervised process
    suffix = :rand.uniform(100_000)
    registry_table = :"test_aiad_registry_#{suffix}"
    search_table = :"test_aiad_search_#{suffix}"
    stats_table = :"test_aiad_stats_#{suffix}"
    test_name = :"registry_test_#{suffix}"

    # Create fixture directory structure with sample files
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/agents"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/commands"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/policies"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/workflows"))

    File.write!(
      Path.join(@fixture_root, ".aiad/agents/alpha-agent.agent.md"),
      """
      # alpha-agent

      **Agent ID**: `alpha-agent` **Version**: 1.0.0 **Status**: active

      ## Purpose

      Alpha agent for registry testing.

      ## Agent Specification

      `agent-spec yaml agent-spec: id: "alpha-agent" version: "1.0.0" tier: specialist model: "sonnet" tools: [Read, Write]`
      """
    )

    File.write!(
      Path.join(@fixture_root, ".aiad/agents/beta-agent.agent.md"),
      """
      # beta-agent

      **Agent ID**: `beta-agent` **Version**: 2.0.0 **Status**: active

      ## Purpose

      Beta agent for registry testing.
      """
    )

    File.write!(
      Path.join(@fixture_root, ".aiad/commands/deploy.cmd.md"),
      """
      # /deploy

      **Command**: `/deploy` **Category**: deployment

      ## Description

      Deploy command for testing.
      """
    )

    File.write!(
      Path.join(@fixture_root, ".aiad/policies/safety.policy.md"),
      """
      # Safety Policy

      **Version**: 1.0.0

      ## Purpose

      Safety policy for testing.
      """
    )

    File.write!(
      Path.join(@fixture_root, ".claude/workflows/feature-dev.md"),
      """
      # Feature Development Workflow

      ## Description

      Feature development workflow for testing.
      """
    )

    # Start the registry with unique name and isolated ETS tables
    {:ok, pid} =
      Registry.start_link(
        project_root: @fixture_root,
        name: test_name,
        registry_table: registry_table,
        search_table: search_table,
        stats_table: stats_table
      )

    # Wait for initial scan to complete
    Process.sleep(200)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)

      for table <- [registry_table, search_table, stats_table] do
        try do
          :ets.delete(table)
        rescue
          ArgumentError -> :ok
        end
      end

      File.rm_rf!(@fixture_root)
    end)

    %{
      pid: pid,
      registry_table: registry_table,
      search_table: search_table,
      stats_table: stats_table
    }
  end

  describe "list/1" do
    test "lists agents", ctx do
      agents = Registry.list(:agent, ctx.registry_table)
      assert length(agents) == 2

      ids = Enum.map(agents, & &1.id) |> Enum.sort()
      assert ids == ["alpha-agent", "beta-agent"]
    end

    test "lists commands", ctx do
      commands = Registry.list(:command, ctx.registry_table)
      assert length(commands) == 1
      assert hd(commands).id == "deploy"
    end

    test "lists policies", ctx do
      policies = Registry.list(:policy, ctx.registry_table)
      assert length(policies) == 1
    end

    test "lists workflows", ctx do
      workflows = Registry.list(:workflow, ctx.registry_table)
      assert length(workflows) == 1
      assert hd(workflows).id == "feature-dev"
    end

    test "returns empty list for types with no resources", ctx do
      patterns = Registry.list(:pattern, ctx.registry_table)
      assert patterns == []
    end
  end

  describe "list_all/1" do
    test "returns all resources", ctx do
      resources = Registry.list_all(registry_table: ctx.registry_table)
      assert length(resources) >= 5
    end

    test "filters by type", ctx do
      agents = Registry.list_all(type: :agent, registry_table: ctx.registry_table)
      assert length(agents) == 2
      assert Enum.all?(agents, &(&1.type == :agent))
    end

    test "supports pagination", ctx do
      all = Registry.list_all(registry_table: ctx.registry_table)
      paginated = Registry.list_all(limit: 2, offset: 0, registry_table: ctx.registry_table)

      assert length(paginated) <= 2
      assert length(paginated) <= length(all)
    end
  end

  describe "get/2" do
    test "returns existing resource", ctx do
      assert {:ok, agent} = Registry.get(:agent, "alpha-agent", ctx.registry_table)
      assert agent.id == "alpha-agent"
      assert agent.type == :agent
      assert agent.name == "alpha-agent"
    end

    test "returns error for non-existent resource", ctx do
      assert {:error, :not_found} = Registry.get(:agent, "non-existent", ctx.registry_table)
    end

    test "distinguishes between types with same id", ctx do
      assert {:ok, _agent} = Registry.get(:agent, "alpha-agent", ctx.registry_table)
      assert {:error, :not_found} = Registry.get(:command, "alpha-agent", ctx.registry_table)
    end
  end

  describe "search/2" do
    test "finds resources by name", ctx do
      results = Registry.search("alpha", search_table: ctx.search_table)
      assert length(results) >= 1
      assert Enum.any?(results, &(&1.id == "alpha-agent"))
    end

    test "finds resources by id", ctx do
      results = Registry.search("deploy", search_table: ctx.search_table)
      assert length(results) >= 1
      assert Enum.any?(results, &(&1.id == "deploy"))
    end

    test "case-insensitive search", ctx do
      results_lower = Registry.search("alpha", search_table: ctx.search_table)
      results_upper = Registry.search("Alpha", search_table: ctx.search_table)
      results_mixed = Registry.search("ALPHA", search_table: ctx.search_table)

      assert length(results_lower) == length(results_upper)
      assert length(results_lower) == length(results_mixed)
    end

    test "returns empty list for no matches", ctx do
      results = Registry.search("zzz_nonexistent_xyz", search_table: ctx.search_table)
      assert results == []
    end

    test "supports limit option", ctx do
      results = Registry.search("agent", limit: 1, search_table: ctx.search_table)
      assert length(results) <= 1
    end
  end

  describe "stats/0" do
    test "returns registry statistics", ctx do
      stats = Registry.stats(ctx.stats_table)

      assert is_integer(stats.total)
      assert stats.total >= 5
      assert is_map(stats.by_type)
      assert Map.get(stats.by_type, :agent) == 2
      assert Map.get(stats.by_type, :command) == 1
      assert %DateTime{} = stats.last_scan
      assert is_integer(stats.scan_duration_ms)
      assert stats.project_root == @fixture_root
    end
  end

  describe "count/1" do
    test "returns count of resources by type", ctx do
      assert Registry.count(:agent, ctx.registry_table) == 2
      assert Registry.count(:command, ctx.registry_table) == 1
      assert Registry.count(:pattern, ctx.registry_table) == 0
    end
  end

  describe "rescan/0" do
    test "triggers a full rescan", ctx do
      # Add a new file
      File.write!(
        Path.join(@fixture_root, ".aiad/agents/gamma-agent.agent.md"),
        """
        # gamma-agent

        **Status**: active

        ## Purpose

        Gamma agent added after initial scan.
        """
      )

      # Trigger rescan via direct GenServer cast
      GenServer.cast(ctx.pid, :rescan)

      # Wait for rescan to complete
      Process.sleep(300)

      agents = Registry.list(:agent, ctx.registry_table)
      assert length(agents) == 3
      assert Enum.any?(agents, &(&1.id == "gamma-agent"))
    end
  end

  describe "rescan_file/1" do
    test "updates a single file in the registry", ctx do
      # Modify existing file
      File.write!(
        Path.join(@fixture_root, ".aiad/agents/alpha-agent.agent.md"),
        """
        # alpha-agent-updated

        **Version**: 2.0.0 **Status**: active

        ## Purpose

        Updated alpha agent.
        """
      )

      GenServer.cast(
        ctx.pid,
        {:rescan_file, Path.join(@fixture_root, ".aiad/agents/alpha-agent.agent.md")}
      )

      Process.sleep(200)

      {:ok, agent} = Registry.get(:agent, "alpha-agent", ctx.registry_table)
      assert agent.name == "alpha-agent-updated"
    end
  end

  describe "categories/1" do
    test "returns unique categories for a type", ctx do
      categories = Registry.categories(:command, ctx.registry_table)
      assert is_list(categories)
    end
  end
end
