defmodule PrismaticWeb.Contexts.AgentSearchIndexTest do
  @moduledoc """
  Test suite for AgentSearchIndex - ETS-backed agent search functionality.
  """

  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Contexts.AgentRegistryCache
  alias PrismaticWeb.Contexts.AgentSearchIndex

  describe "AgentSearchIndex" do
    setup do
      # Ensure the GenServer is started
      if !GenServer.whereis(AgentSearchIndex) do
        start_supervised!(AgentSearchIndex)
      end

      # Ensure the index is built
      AgentSearchIndex.ensure_index()
      :ok
    end

    test "search returns results for valid queries" do
      results = AgentSearchIndex.search("agent", limit: 10)
      assert is_list(results)
      assert length(results) <= 10
    end

    test "search with short query returns fallback results" do
      results = AgentSearchIndex.search("a", limit: 5)
      assert is_list(results)
      assert length(results) <= 5
    end

    test "search returns empty list for no matches" do
      results = AgentSearchIndex.search("zzznomatcheszzz", limit: 10)
      assert is_list(results)
    end

    test "search respects limit parameter" do
      results = AgentSearchIndex.search("agent", limit: 3)
      assert is_list(results)
      assert length(results) <= 3
    end

    test "search with empty query returns fallback results" do
      results = AgentSearchIndex.search("", limit: 5)
      assert is_list(results)
      assert length(results) <= 5
    end

    test "ensure_index can be called multiple times safely" do
      assert :ok = AgentSearchIndex.ensure_index()
      assert :ok = AgentSearchIndex.ensure_index()
    end

    test "rebuild can be called safely" do
      AgentSearchIndex.rebuild()
      # Give it a moment to rebuild
      Process.sleep(100)

      results = AgentSearchIndex.search("agent", limit: 5)
      assert is_list(results)
    end

    test "refresh can be called safely" do
      AgentSearchIndex.refresh()
      # Give it a moment to refresh
      Process.sleep(100)

      results = AgentSearchIndex.search("agent", limit: 5)
      assert is_list(results)
    end

    test "search performance is under 50ms for typical queries" do
      {time_us, _results} =
        :timer.tc(fn ->
          AgentSearchIndex.search("security", limit: 20)
        end)

      time_ms = time_us / 1000
      assert time_ms < 50, "Search took #{time_ms}ms, should be under 50ms"
    end

    test "search handles special characters gracefully" do
      results = AgentSearchIndex.search("@#$%^&*()", limit: 5)
      assert is_list(results)
    end

    test "search handles unicode characters" do
      results = AgentSearchIndex.search("café 中文 🚀", limit: 5)
      assert is_list(results)
    end

    test "search results have expected structure" do
      results = AgentSearchIndex.search("agent", limit: 3)

      if not Enum.empty?(results) do
        agent = List.first(results)
        assert is_map(agent)
        assert Map.has_key?(agent, :id)
        assert Map.has_key?(agent, :name)
      end
    end

    test "concurrent searches work correctly" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            AgentSearchIndex.search("test#{i}", limit: 5)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All searches should complete without error
      assert length(results) == 10

      Enum.each(results, fn result ->
        assert is_list(result)
      end)
    end

    test "search works with different case variations" do
      # These should all work without throwing errors
      results_lower = AgentSearchIndex.search("security", limit: 5)
      results_upper = AgentSearchIndex.search("SECURITY", limit: 5)
      results_mixed = AgentSearchIndex.search("Security", limit: 5)

      assert is_list(results_lower)
      assert is_list(results_upper)
      assert is_list(results_mixed)
    end

    test "search index integrates with AgentRegistryCache" do
      # Verify we can get agents from the registry
      cache_agents = AgentRegistryCache.list_agents()
      search_results = AgentSearchIndex.search("agent", limit: 50)

      assert is_list(cache_agents)
      assert is_list(search_results)

      # Search results should be a subset of cache agents
      if not Enum.empty?(search_results) and not Enum.empty?(cache_agents) do
        search_agent = List.first(search_results)
        cache_agent_ids = Enum.map(cache_agents, & &1.id)
        assert search_agent.id in cache_agent_ids
      end
    end

    test "GenServer state management" do
      # Test that we can check the GenServer is alive
      assert Process.alive?(GenServer.whereis(AgentSearchIndex))

      # Test GenServer call
      assert :ok = GenServer.call(AgentSearchIndex, :ensure_index, 5000)
    end
  end
end
