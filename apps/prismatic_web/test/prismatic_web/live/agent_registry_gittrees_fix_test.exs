defmodule PrismaticWeb.AgentRegistryGitTreesFixTest do
  @moduledoc """
  Regression tests for Agent Registry GitTrees fix.

  Verifies:
  - load_agents_recursively handles {:error, reason} from GitTrees
  - Bare rescue eliminated in LiveView mount (ZERO doctrine)
  - Agent data loads successfully from file system

  TACH: Unit + Regression
  """

  use ExUnit.Case, async: true

  describe "AgentRegistry.load_agents_recursively/2 handles GitTrees errors" do
    test "agent registry context handles {:error, _} from GitTrees without crash" do
      source =
        File.read!(
          "lib/prismatic_web/contexts/agent_registry.ex"
        )

      # Should NOT have bare pattern match that crashes on error
      refute source =~ ~s|{:ok, files} = PrismaticCore.GitTrees.list_files|

      # Should use case expression to handle both success and error
      assert source =~ "case PrismaticCore.GitTrees.list_files"
      assert source =~ "{:ok, found_files}"
      assert source =~ "{:error, reason}"

      # Should have fallback to Path.wildcard on error
      assert source =~ "Path.wildcard"

      # Should log the error
      assert source =~ "Logger.warning"
    end
  end

  describe "AgentRegistryLive mount error handling (ZERO doctrine)" do
    test "mount does not use bare rescue" do
      source =
        File.read!(
          "lib/prismatic_web/live/agent_registry_live.ex"
        )

      # Should NOT have bare rescue _ -> pattern
      refute source =~ ~r/rescue\s+_ ->/

      # Should log errors with Logger
      assert source =~ "Logger.error"

      # Should catch specific exception types
      assert source =~ "MatchError"
    end

    test "performance data loading does not use bare rescue" do
      source =
        File.read!(
          "lib/prismatic_web/live/agent_registry_live.ex"
        )

      # Should log warning for performance errors
      assert source =~ ~s|"[AgentRegistry] Error loading performance data:|
    end
  end

  describe "AgentRegistry can load agents from file system" do
    test "list_agents returns a non-empty list" do
      agents = PrismaticWeb.Contexts.AgentRegistry.list_agents()

      assert is_list(agents)
      # In test environment, should find agents in .aiad/agents/ or .claude/agents/
      assert length(agents) > 0,
             "Agent registry should find agents on disk, got 0. Check .aiad/agents/ directory."
    end

    test "get_agent_stats returns valid stats map" do
      stats = PrismaticWeb.Contexts.AgentRegistry.get_agent_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total)
      assert stats.total > 0
    end
  end
end
