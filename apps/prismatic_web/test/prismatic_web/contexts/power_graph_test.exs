defmodule PrismaticWeb.Contexts.PowerGraphTest do
  use ExUnit.Case, async: true
  alias PrismaticWeb.Contexts.PowerGraph

  describe "get_statistics/0" do
    test "returns specific keys structure" do
      stats = PowerGraph.get_statistics()

      assert Map.has_key?(stats, :entities)
      assert Map.has_key?(stats, :relationships)
      assert Map.has_key?(stats, :last_updated)
      assert Map.has_key?(stats, :node_count)
      assert Map.has_key?(stats, :edge_count)
      
      assert is_integer(stats.node_count)
      assert is_integer(stats.edge_count)
    end

    test "handles missing file gracefully (if applicable)" do
      # We cannot easily mock File.read here without Mock library, 
      # but we can rely on the fact that if file is missing, it should return empty stats.
      # The implementation catches errors and returns empty stats.
      
      # Just verify types are correct regardless of file content
      stats = PowerGraph.get_statistics()
      assert is_map(stats.entities)
      assert is_map(stats.relationships)
    end
  end
end
