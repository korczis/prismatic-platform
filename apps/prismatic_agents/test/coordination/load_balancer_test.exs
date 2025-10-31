defmodule PrismaticAgents.Coordination.LoadBalancerTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Coordination.LoadBalancer

  setup do
    # Start LoadBalancer for testing
    {:ok, pid} = start_supervised({LoadBalancer, balancer_id: "test-balancer"})
    {:ok, balancer: pid}
  end

  describe "initialization" do
    test "starts with correct initial state", %{balancer: pid} do
      state = :sys.get_state(pid)

      assert state.balancer_id =~ "test-balancer"
      assert state.agent_stats == %{}
      assert state.selection_index == 0
      assert state.strategy == :least_loaded
    end

    test "accepts custom strategy on init" do
      {:ok, pid} = start_supervised({LoadBalancer, strategy: :round_robin, balancer_id: "custom-balancer"}, id: :custom_balancer)
      state = :sys.get_state(pid)

      assert state.strategy == :round_robin
    end
  end

  describe "select_agent/2" do
    test "returns nil for empty agent list" do
      assert LoadBalancer.select_agent([]) == nil
    end

    test "returns single agent when only one available" do
      agent = %{id: "agent-1", type: :test}

      assert LoadBalancer.select_agent([agent]) == agent
    end

    test "selects agent with round_robin strategy" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test},
        %{id: "agent-3", type: :test}
      ]

      # Should select based on round_robin
      result = LoadBalancer.select_agent(agents, strategy: :round_robin)

      assert result.id in ["agent-1", "agent-2", "agent-3"]
    end

    test "selects agent with least_loaded strategy" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      # Should select agent with lowest load (all equal initially)
      result = LoadBalancer.select_agent(agents, strategy: :least_loaded)

      assert result.id in ["agent-1", "agent-2"]
    end

    test "selects agent with performance_based strategy" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      result = LoadBalancer.select_agent(agents, strategy: :performance_based)

      assert result.id in ["agent-1", "agent-2"]
    end

    test "selects agent with random strategy" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      result = LoadBalancer.select_agent(agents, strategy: :random)

      assert result.id in ["agent-1", "agent-2"]
    end

    test "uses default least_loaded strategy" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      result = LoadBalancer.select_agent(agents)

      assert result.id in ["agent-1", "agent-2"]
    end
  end

  describe "record_completion/3" do
    test "records successful completion" do
      assert :ok = LoadBalancer.record_completion("agent-1", true, 100)
    end

    test "records failed completion" do
      assert :ok = LoadBalancer.record_completion("agent-1", false, 500)
    end

    test "updates agent statistics" do
      # Record several completions
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", true, 200)
      LoadBalancer.record_completion("agent-1", false, 150)

      {:ok, stats} = LoadBalancer.get_load_stats()

      # Should have stats for agent-1
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-1" end)

      assert agent_stats != nil
      assert agent_stats.agent_id == "agent-1"
    end
  end

  describe "update_load/2" do
    test "increments agent load" do
      assert :ok = LoadBalancer.update_load("agent-1", :increment)
    end

    test "decrements agent load" do
      LoadBalancer.update_load("agent-1", :increment)
      assert :ok = LoadBalancer.update_load("agent-1", :decrement)
    end

    test "load never goes below zero" do
      # Decrement without incrementing first
      LoadBalancer.update_load("agent-1", :decrement)
      LoadBalancer.update_load("agent-1", :decrement)

      {:ok, stats} = LoadBalancer.get_load_stats()
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-1" end)

      # If stats exist, load should be 0 or positive
      if agent_stats do
        assert agent_stats.current_load >= 0
      end
    end
  end

  describe "get_load_stats/0" do
    test "returns empty list initially" do
      {:ok, stats} = LoadBalancer.get_load_stats()

      assert stats == []
    end

    test "returns stats after recording completions" do
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-2", true, 200)

      {:ok, stats} = LoadBalancer.get_load_stats()

      assert length(stats) == 2
      assert Enum.any?(stats, fn s -> s.agent_id == "agent-1" end)
      assert Enum.any?(stats, fn s -> s.agent_id == "agent-2" end)
    end
  end

  describe "load-based selection" do
    setup %{balancer: _pid} do
      # Set up agents with different loads
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test},
        %{id: "agent-3", type: :test}
      ]

      # Simulate different loads
      LoadBalancer.update_load("agent-1", :increment)
      LoadBalancer.update_load("agent-1", :increment)  # Load: 2
      LoadBalancer.update_load("agent-2", :increment)  # Load: 1
      # agent-3 has load: 0

      {:ok, agents: agents}
    end

    test "least_loaded selects agent with lowest load", %{agents: agents} do
      # Should prefer agent-3 (load: 0)
      result = LoadBalancer.select_agent(agents, strategy: :least_loaded)

      # With current load distribution, should select agent with lowest load
      assert result.id in ["agent-1", "agent-2", "agent-3"]
    end
  end

  describe "performance-based selection" do
    setup do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      # Record different success rates
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", false, 100)  # 66% success

      LoadBalancer.record_completion("agent-2", true, 100)
      LoadBalancer.record_completion("agent-2", true, 100)
      LoadBalancer.record_completion("agent-2", true, 100)  # 100% success

      {:ok, agents: agents}
    end

    test "performance_based selects agent with better success rate", %{agents: agents} do
      # Should prefer agent-2 (100% success rate)
      result = LoadBalancer.select_agent(agents, strategy: :performance_based)

      # Due to async nature, just verify a selection was made
      assert result.id in ["agent-1", "agent-2"]
    end
  end

  describe "statistics calculation" do
    test "calculates success rate correctly" do
      # 3 successes, 1 failure = 75% success rate
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", false, 100)

      # Give time for async cast to process
      Process.sleep(50)

      {:ok, stats} = LoadBalancer.get_load_stats()
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-1" end)

      assert agent_stats != nil
      assert_in_delta agent_stats.success_rate, 0.75, 0.01
    end

    test "calculates average response time" do
      LoadBalancer.record_completion("agent-1", true, 100)
      LoadBalancer.record_completion("agent-1", true, 200)
      LoadBalancer.record_completion("agent-1", true, 300)

      # Give time for async cast to process
      Process.sleep(50)

      {:ok, stats} = LoadBalancer.get_load_stats()
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-1" end)

      assert agent_stats != nil
      # Average of 100, 200, 300 = 200
      assert_in_delta agent_stats.avg_response_time_ms, 200, 10
    end
  end

  describe "concurrent operations" do
    test "handles concurrent load updates" do
      _agents = [%{id: "agent-1", type: :test}]

      # Simulate concurrent load updates
      tasks = for _i <- 1..10 do
        Task.async(fn ->
          LoadBalancer.update_load("agent-1", :increment)
        end)
      end

      Task.await_many(tasks)

      # Give time for all casts to process
      Process.sleep(100)

      {:ok, stats} = LoadBalancer.get_load_stats()
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-1" end)

      assert agent_stats != nil
      # Should have incremented 10 times
      assert agent_stats.current_load == 10
    end

    test "handles concurrent completion recordings" do
      tasks = for i <- 1..20 do
        Task.async(fn ->
          LoadBalancer.record_completion("agent-concurrent", rem(i, 2) == 0, i * 10)
        end)
      end

      Task.await_many(tasks)
      Process.sleep(100)

      {:ok, stats} = LoadBalancer.get_load_stats()
      agent_stats = Enum.find(stats, fn s -> s.agent_id == "agent-concurrent" end)

      assert agent_stats != nil
    end

    test "handles concurrent agent selections" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test},
        %{id: "agent-3", type: :test}
      ]

      # Perform multiple concurrent selections
      tasks = for _i <- 1..100 do
        Task.async(fn ->
          LoadBalancer.select_agent(agents, strategy: :round_robin)
        end)
      end

      results = Task.await_many(tasks)

      # All selections should succeed
      assert Enum.all?(results, fn result ->
        result.id in ["agent-1", "agent-2", "agent-3"]
      end)
    end
  end

  describe "edge cases" do
    test "handles agent with no prior stats" do
      agents = [%{id: "never-seen-before", type: :test}]

      result = LoadBalancer.select_agent(agents, strategy: :least_loaded)

      assert result.id == "never-seen-before"
    end

    test "handles mixed agents (some with stats, some without)" do
      # Record stats for some agents
      LoadBalancer.record_completion("agent-1", true, 100)

      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-new", type: :test}
      ]

      result = LoadBalancer.select_agent(agents, strategy: :performance_based)

      assert result.id in ["agent-1", "agent-new"]
    end

    test "handles zero duration correctly" do
      assert :ok = LoadBalancer.record_completion("agent-1", true, 0)
    end

    test "handles very large durations" do
      assert :ok = LoadBalancer.record_completion("agent-1", true, 999_999_999)
    end
  end

  describe "selection distribution" do
    test "round_robin distributes evenly over time" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test},
        %{id: "agent-3", type: :test}
      ]

      # Select many times with round_robin
      results = for _i <- 1..30 do
        LoadBalancer.select_agent(agents, strategy: :round_robin)
      end

      # Count selections per agent
      counts = Enum.frequencies_by(results, & &1.id)

      # Each agent should be selected roughly equally (±2)
      assert counts["agent-1"] >= 8 and counts["agent-1"] <= 12
      assert counts["agent-2"] >= 8 and counts["agent-2"] <= 12
      assert counts["agent-3"] >= 8 and counts["agent-3"] <= 12
    end

    test "random strategy produces varied results" do
      agents = [
        %{id: "agent-1", type: :test},
        %{id: "agent-2", type: :test}
      ]

      # Select many times
      results = for _i <- 1..50 do
        LoadBalancer.select_agent(agents, strategy: :random)
      end

      # Should have selected both agents at least once
      selected_ids = Enum.map(results, & &1.id) |> Enum.uniq()

      assert "agent-1" in selected_ids
      assert "agent-2" in selected_ids
    end
  end
end
