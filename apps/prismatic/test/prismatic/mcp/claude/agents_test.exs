defmodule Prismatic.Mcp.Claude.AgentsTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Claude.Agents

  describe "list/1" do
    test "returns ok tuple with agents list" do
      assert {:ok, %{agents: agents, total: total}} = Agents.list()
      assert is_list(agents)
      assert is_integer(total)
      assert total >= 0
    end

    test "accepts filter parameters" do
      assert {:ok, %{agents: agents}} = Agents.list(%{classification: "supreme"})
      assert is_list(agents)
    end
  end

  describe "get/1" do
    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Agents.get("nonexistent_agent_id_12345")
    end
  end

  describe "discover/1" do
    test "returns ok tuple with matched agents" do
      params = %{task_description: "analyze security threats", max_agents: 3}
      assert {:ok, %{agents: agents}} = Agents.discover(params)
      assert is_list(agents)
    end
  end

  describe "module structure" do
    test "exports expected public functions" do
      assert function_exported?(Agents, :list, 0)
      assert function_exported?(Agents, :list, 1)
      assert function_exported?(Agents, :get, 1)
      assert function_exported?(Agents, :discover, 1)
    end
  end

  describe "get_stats/0 — dynamic agent-count regression (issue #1986)" do
    # Context: refactor(dx) "agent catalog to 14 specialists" (#1909) curates
    # .claude/agents/ down from ~184 files to a canonical set of specialist
    # agents. That consolidation is not yet merged to main (main currently
    # carries 185 agent files), but get_stats/0, scripts/agents-list.sh, and
    # MCP.Manifest all derive their agent count from the .claude/agents
    # directory contents at call time — never a hardcoded literal. Nothing
    # asserted that this stays true across the consolidation, so a future
    # merge (or any other edit that adds/removes/duplicates agent files)
    # could silently drift the reported count with no test catching it.
    #
    # This suite pins that invariant dynamically: it re-derives the expected
    # agent count at run time through the same public API call that
    # Agents.scan_agent_files/0 uses for its fast path —
    # `PrismaticCore.GitTrees.list_files(".claude/agents", extension: ".md")`
    # — rather than reimplementing the directory walk or asserting a fixed
    # magic number. This exercises the real repo-root-anchored git ls-tree
    # lookup (not a Path.wildcard reimplementation), so it can't drift from
    # what production actually does.
    #
    # One intentional gap: this count does not subtract broken symlinks
    # (agent files in .claude/agents/ pointing at removed .aiad/agents/*.md
    # sources). scan_agent_files/0 silently drops those per-file in
    # extract_agent_metadata/1's rescue clause. Whenever the repo has no
    # broken agent symlinks (the common case, and true as of this test),
    # GitTrees' file count and get_stats/0's total_agents are identical.

    test "total_agents matches a live GitTrees scan of .claude/agents/**/*.md" do
      assert {:ok, files} = PrismaticCore.GitTrees.list_files(".claude/agents", extension: ".md")
      expected_count = length(files)

      assert %{total_agents: total_agents} = Agents.get_stats()
      assert is_integer(total_agents)
      assert total_agents > 0
      assert total_agents == expected_count
    end

    test "total_agents equals the sum of the by_classification breakdown" do
      assert %{total_agents: total_agents, by_classification: by_classification} =
               Agents.get_stats()

      assert is_map(by_classification)
      assert total_agents == Enum.sum(Map.values(by_classification))
    end

    test "agent ids returned by list/1 are unique (no duplicates survive consolidation)" do
      %{total_agents: total_agents} = Agents.get_stats()

      assert {:ok, %{agents: agents, total: total}} = Agents.list(%{limit: total_agents + 50})
      assert total == total_agents

      ids = Enum.map(agents, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end

    test "total_agents never regresses to a pre-consolidation stale literal" do
      # These are not the expected value (that would defeat the point of a
      # dynamic test) — they document specific historical values this count
      # must never silently fall back to: the @doc's old hardcoded example
      # (180) and the pre-#1909 unconsolidated catalog size (184).
      assert %{total_agents: total_agents} = Agents.get_stats()
      refute total_agents == 180
      refute total_agents == 184
    end
  end
end
