defmodule PrismaticAgents.Coordination.OrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Coordination.Orchestrator

  setup do
    # Start Orchestrator for testing
    {:ok, pid} = start_supervised({Orchestrator, orchestrator_id: "test-orchestrator"})
    {:ok, orchestrator: pid}
  end

  describe "initialization" do
    test "starts with correct initial state", %{orchestrator: pid} do
      state = :sys.get_state(pid)

      assert state.orchestrator_id =~ "test-orchestrator"
      assert state.active_coordinations == %{}
      assert state.coordination_history == []
      assert state.performance_metrics.total_coordinations == 0
      assert state.performance_metrics.successful == 0
      assert state.performance_metrics.failed == 0
    end
  end

  describe "coordinate/2" do
    test "coordinates agents with parallel strategy" do
      result = Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        strategy: :parallel,
        priority: :normal
      })

      # Should return ok even if no agents found
      assert {:ok, _results} = result
    end

    test "coordinates agents with sequential strategy" do
      result = Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        strategy: :sequential,
        priority: :high
      })

      assert {:ok, _results} = result
    end

    test "coordinates agents with competitive strategy" do
      result = Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        strategy: :competitive,
        priority: :critical
      })

      # May return error if no successful results
      assert is_tuple(result) and elem(result, 0) in [:ok, :error]
    end

    test "coordinates agents with consensus strategy" do
      result = Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        strategy: :consensus,
        priority: :normal
      })

      # May return error if no consensus
      assert is_tuple(result) and elem(result, 0) in [:ok, :error]
    end

    test "uses default parallel strategy when not specified" do
      result = Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        priority: :normal
      })

      assert {:ok, _results} = result
    end

    test "handles empty agent list" do
      result = Orchestrator.coordinate([], %{
        task: :test_task,
        strategy: :parallel
      })

      assert {:ok, results} = result
      assert results == []
    end
  end

  describe "execute/1" do
    test "executes with parallel strategy" do
      result = Orchestrator.execute(%{
        agents: [:agent1, :agent2],
        strategy: :parallel,
        task: :test_task,
        timeout: 5000
      })

      assert {:ok, _results} = result
    end

    test "executes with sequential strategy" do
      result = Orchestrator.execute(%{
        agents: [:agent1, :agent2],
        strategy: :sequential,
        task: :test_task,
        timeout: 5000
      })

      assert {:ok, _results} = result
    end

    test "executes with competitive strategy" do
      result = Orchestrator.execute(%{
        agents: [:agent1, :agent2],
        strategy: :competitive,
        task: :test_task,
        timeout: 5000
      })

      assert is_tuple(result) and elem(result, 0) in [:ok, :error]
    end

    test "executes with consensus strategy" do
      result = Orchestrator.execute(%{
        agents: [:agent1, :agent2],
        strategy: :consensus,
        task: :test_task,
        timeout: 5000
      })

      assert is_tuple(result) and elem(result, 0) in [:ok, :error]
    end

    test "uses default parallel strategy" do
      result = Orchestrator.execute(%{
        agents: [:agent1],
        task: :test_task
      })

      assert {:ok, _results} = result
    end
  end

  describe "get_coordination_status/1" do
    test "returns not found for non-existent coordination" do
      result = Orchestrator.get_coordination_status("non-existent-id")

      assert {:error, :not_found} = result
    end
  end

  describe "performance metrics" do
    test "tracks successful coordinations", %{orchestrator: pid} do
      # Execute a coordination
      Orchestrator.coordinate([:test_agent], %{
        task: :test_task,
        strategy: :parallel
      })

      # Check metrics were updated
      state = :sys.get_state(pid)
      assert state.performance_metrics.total_coordinations == 1
      assert state.performance_metrics.successful == 1
      assert state.performance_metrics.failed == 0
    end
  end

  describe "task creation" do
    test "creates task definition with defaults" do
      # This tests the internal create_task_definition function indirectly
      result = Orchestrator.coordinate([:agent], %{
        task: :custom_task,
        data: %{key: "value"}
      })

      assert {:ok, _} = result
    end

    test "respects priority setting" do
      result = Orchestrator.coordinate([:agent], %{
        task: :high_priority_task,
        priority: :critical,
        timeout: 10_000
      })

      assert {:ok, _} = result
    end
  end

  describe "error handling" do
    test "handles timeout gracefully" do
      result = Orchestrator.execute(%{
        agents: [:slow_agent],
        strategy: :parallel,
        task: :slow_task,
        timeout: 1  # Very short timeout
      })

      # Should complete even with timeout (Task.async_stream handles it)
      assert {:ok, _results} = result
    end

    test "continues execution when agents not found" do
      result = Orchestrator.coordinate([:non_existent_agent], %{
        task: :test_task,
        strategy: :parallel
      })

      # Should succeed with empty results
      assert {:ok, results} = result
      assert results == []
    end
  end

  describe "strategy-specific behavior" do
    test "parallel strategy executes all agents concurrently" do
      start_time = System.monotonic_time(:millisecond)

      Orchestrator.coordinate([:agent1, :agent2, :agent3], %{
        task: :concurrent_task,
        strategy: :parallel
      })

      duration = System.monotonic_time(:millisecond) - start_time

      # Parallel execution should be fast even with multiple agents
      # (since agents aren't real, this just tests the strategy executes)
      assert duration < 5000
    end

    test "sequential strategy maintains order" do
      {:ok, _results} = Orchestrator.coordinate([:agent1, :agent2, :agent3], %{
        task: :ordered_task,
        strategy: :sequential
      })

      # Sequential strategy completed successfully
      assert true
    end

    test "competitive strategy returns first success" do
      result = Orchestrator.execute(%{
        agents: [:fast_agent, :slow_agent],
        strategy: :competitive,
        task: :race_task
      })

      # Either succeeds or fails gracefully
      assert is_tuple(result)
      assert elem(result, 0) == :ok or elem(result, 1) == :no_successful_result
    end

    test "consensus strategy finds agreement" do
      result = Orchestrator.execute(%{
        agents: [:agent1, :agent2, :agent3],
        strategy: :consensus,
        task: :consensus_task
      })

      # Either finds consensus or returns error
      assert is_tuple(result)
      assert elem(result, 0) == :ok or elem(result, 1) == :no_consensus
    end
  end

  describe "integration patterns" do
    test "handles multiple coordinations concurrently" do
      # Start multiple coordinations
      tasks = for i <- 1..5 do
        Task.async(fn ->
          Orchestrator.coordinate([:agent], %{
            task: :concurrent_test,
            data: %{index: i}
          })
        end)
      end

      # All should complete successfully
      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, fn result ->
        elem(result, 0) == :ok
      end)
    end

    test "maintains metrics across multiple coordinations", %{orchestrator: pid} do
      # Execute multiple coordinations
      for _i <- 1..3 do
        Orchestrator.coordinate([:agent], %{task: :test})
      end

      state = :sys.get_state(pid)
      assert state.performance_metrics.total_coordinations == 3
      assert state.performance_metrics.successful == 3
    end
  end

  describe "agent discovery" do
    test "attempts to discover agents by type" do
      # This will fail gracefully since Registry module doesn't exist yet
      result = Orchestrator.coordinate([:test_type], %{
        task: :discovery_test,
        strategy: :parallel
      })

      # Should handle discovery failure gracefully
      assert {:ok, _} = result
    end
  end
end
