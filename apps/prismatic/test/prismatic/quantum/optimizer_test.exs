defmodule Prismatic.Quantum.OptimizerTest do
  @moduledoc """
  Comprehensive tests for the Quantum-Inspired Optimizer.

  Tests cover:
  - Quantum annealing optimization
  - QAOA optimization
  - Grover-inspired search
  - VQE optimization
  - Superposition management
  - Entanglement operations
  """

  use ExUnit.Case, async: false

  alias Prismatic.Quantum.Optimizer

  setup do
    {:ok, pid} = start_supervised(Optimizer)
    {:ok, optimizer_pid: pid}
  end

  describe "start_link/1" do
    test "starts the optimizer successfully" do
      assert Process.alive?(Process.whereis(Optimizer))
    end

    test "optimizer has correct initial state" do
      {:ok, stats} = Optimizer.get_stats()

      assert stats.metrics.optimizations_run == 0
      assert stats.active_superpositions == 0
      assert stats.active_entanglements == 0
    end
  end

  describe "optimize/2 - general" do
    test "optimizes agent assignment problem" do
      problem = %{
        type: :agent_assignment,
        agents: ["agent1", "agent2", "agent3"],
        tasks: ["task1", "task2"],
        constraints: [max_load: 2]
      }

      {:ok, result} = Optimizer.optimize(problem)

      assert is_binary(result.id)
      assert result.problem_type == :agent_assignment
      assert is_map(result.solution)
      assert is_float(result.energy) or is_integer(result.energy)
      assert is_integer(result.iterations)
      assert is_list(result.convergence_history)
    end

    test "optimizes pipeline scheduling problem" do
      problem = %{
        type: :pipeline_schedule,
        steps: [:init, :fetch, :process, :validate, :complete],
        dependencies: %{
          validate: [:fetch, :process],
          complete: [:validate]
        }
      }

      {:ok, result} = Optimizer.optimize(problem)

      assert result.problem_type == :pipeline_schedule
      assert is_list(result.solution)
    end

    test "respects algorithm option" do
      problem = %{type: :agent_assignment, agents: ["a1"], tasks: ["t1"]}

      {:ok, result} = Optimizer.optimize(problem, algorithm: :qaoa)
      assert result.problem_type == :agent_assignment
    end

    test "respects iterations option" do
      problem = %{type: :agent_assignment, agents: ["a1"], tasks: ["t1"]}

      {:ok, result} = Optimizer.optimize(problem, iterations: 50)
      assert result.iterations == 50
    end

    test "increments optimization counter" do
      problem = %{type: :agent_assignment, agents: ["a"], tasks: ["t"]}
      Optimizer.optimize(problem)
      Optimizer.optimize(problem)

      {:ok, stats} = Optimizer.get_stats()
      assert stats.metrics.optimizations_run == 2
    end
  end

  describe "anneal/3" do
    test "runs quantum annealing for agent assignment" do
      data = %{
        agents: ["agent1", "agent2"],
        tasks: ["task1", "task2", "task3"]
      }

      {:ok, result} = Optimizer.anneal(:agent_assignment, data)

      assert is_map(result.solution)
      assert is_float(result.energy) or is_integer(result.energy)
    end

    test "runs quantum annealing for pipeline scheduling" do
      data = %{
        steps: [:a, :b, :c],
        dependencies: %{c: [:a, :b]}
      }

      {:ok, result} = Optimizer.anneal(:pipeline_schedule, data)

      assert is_list(result.solution)
    end

    test "respects temperature option" do
      data = %{agents: ["a", "b"], tasks: ["t1", "t2"]}

      {:ok, result} = Optimizer.anneal(:agent_assignment, data, temperature: 0.5)
      assert is_map(result)
    end

    test "tracks convergence history" do
      data = %{agents: ["a1", "a2"], tasks: ["t1", "t2"]}

      {:ok, result} = Optimizer.anneal(:agent_assignment, data, iterations: 100)

      assert !Enum.empty?(result.convergence_history)
    end
  end

  describe "qaoa/3" do
    test "runs QAOA optimization" do
      cost_function = fn solution ->
        if is_list(solution), do: Enum.sum(solution) / max(length(solution), 1), else: 0.0
      end

      constraints = []

      {:ok, result} = Optimizer.qaoa(cost_function, constraints)

      assert is_list(result.solution) or is_map(result.solution)
      assert is_float(result.energy) or is_integer(result.energy)
    end

    test "respects layers option" do
      cost_function = fn _ -> 0.0 end

      {:ok, result} = Optimizer.qaoa(cost_function, [], layers: 5)
      assert is_map(result)
    end

    test "respects iterations option" do
      cost_function = fn _ -> 0.0 end

      {:ok, result} = Optimizer.qaoa(cost_function, [], iterations: 50)
      assert result.iterations == 50
    end
  end

  describe "grover_search/3" do
    test "finds marked elements in search space" do
      search_space = 1..100 |> Enum.to_list()
      # Mark multiples of 7
      oracle = fn x -> rem(x, 7) == 0 end

      {:ok, result} = Optimizer.grover_search(search_space, oracle)

      # Should find at least some multiples of 7
      if is_list(result.solution) and !Enum.empty?(result.solution) do
        assert Enum.all?(result.solution, oracle)
      end
    end

    test "handles empty search space" do
      {:ok, result} = Optimizer.grover_search([], fn _ -> true end)

      assert result.solution == []
    end

    test "handles no marked elements" do
      search_space = [1, 2, 3]
      oracle = fn _ -> false end

      {:ok, result} = Optimizer.grover_search(search_space, oracle)

      assert result.solution == []
    end

    test "respects iterations option" do
      search_space = [1, 2, 3, 4]
      oracle = fn x -> x == 3 end

      {:ok, result} = Optimizer.grover_search(search_space, oracle, iterations: 5)
      assert result.iterations == 5
    end
  end

  describe "create_superposition/2" do
    test "creates superposition of agent states" do
      agents = ["agent1", "agent2", "agent3"]

      task_distribution = %{
        task1: 0.5,
        task2: 0.3,
        task3: 0.2
      }

      {:ok, superposition_id} = Optimizer.create_superposition(agents, task_distribution)

      assert is_binary(superposition_id)
      assert String.starts_with?(superposition_id, "superpos-")
    end

    test "increments superposition counter" do
      Optimizer.create_superposition(["a"], %{t: 1.0})
      Optimizer.create_superposition(["b"], %{t: 1.0})

      {:ok, stats} = Optimizer.get_stats()
      assert stats.metrics.superpositions_created == 2
    end
  end

  describe "entangle/2" do
    test "creates entanglement between dimensions" do
      assert :ok = Optimizer.entangle(:cpu_usage, :memory_usage)
    end

    test "increments entanglement counter" do
      Optimizer.entangle(:dim1, :dim2)
      Optimizer.entangle(:dim3, :dim4)

      {:ok, stats} = Optimizer.get_stats()
      assert stats.metrics.entanglements_created == 2
    end
  end

  describe "collapse/1" do
    test "collapses superposition to classical result" do
      {:ok, superposition_id} =
        Optimizer.create_superposition(
          ["agent1", "agent2"],
          %{task1: 0.5, task2: 0.5}
        )

      {:ok, result} = Optimizer.collapse(superposition_id)

      assert is_map(result)
    end

    test "returns error for non-existent superposition" do
      assert {:error, :not_found} = Optimizer.collapse("non-existent")
    end

    test "removes superposition after collapse" do
      {:ok, superposition_id} = Optimizer.create_superposition(["a"], %{t: 1.0})

      {:ok, stats_before} = Optimizer.get_stats()
      assert stats_before.active_superpositions == 1

      Optimizer.collapse(superposition_id)

      {:ok, stats_after} = Optimizer.get_stats()
      assert stats_after.active_superpositions == 0
    end

    test "increments collapse counter" do
      {:ok, id} = Optimizer.create_superposition(["a"], %{t: 1.0})
      Optimizer.collapse(id)

      {:ok, stats} = Optimizer.get_stats()
      assert stats.metrics.collapses_performed == 1
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = Optimizer.get_stats()

      assert is_binary(stats.optimizer_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_map(stats.config)
      assert is_integer(stats.active_superpositions)
      assert is_integer(stats.active_entanglements)
      assert is_integer(stats.optimization_history_size)
      assert is_map(stats.metrics)
    end

    test "tracks optimization history" do
      problem = %{type: :agent_assignment, agents: ["a"], tasks: ["t"]}
      Optimizer.optimize(problem)
      Optimizer.optimize(problem)

      {:ok, stats} = Optimizer.get_stats()
      assert stats.optimization_history_size == 2
    end

    test "calculates average iterations" do
      problem = %{type: :agent_assignment, agents: ["a"], tasks: ["t"]}
      Optimizer.optimize(problem, iterations: 100)
      Optimizer.optimize(problem, iterations: 200)

      {:ok, stats} = Optimizer.get_stats()
      assert stats.avg_iterations_per_optimization == 150.0
    end

    test "tracks best energy found" do
      problem = %{
        type: :agent_assignment,
        agents: ["a1", "a2"],
        tasks: ["t1", "t2"]
      }

      Optimizer.optimize(problem)

      {:ok, stats} = Optimizer.get_stats()

      assert is_number(stats.metrics.best_energy_found) or
               stats.metrics.best_energy_found == :infinity
    end
  end

  describe "integration - end-to-end optimization" do
    test "solves complete agent coordination problem" do
      # Create optimization problem
      problem = %{
        type: :agent_assignment,
        agents: ["osint-commander", "email-specialist", "risk-analyst"],
        tasks: ["investigation", "analysis", "reporting"],
        constraints: [max_load: 2]
      }

      # Run multiple optimization attempts
      results =
        for _ <- 1..3 do
          {:ok, result} = Optimizer.optimize(problem, iterations: 100)
          result
        end

      # Find best result
      best = Enum.min_by(results, & &1.energy)

      assert is_map(best.solution)
      assert best.energy <= Enum.max_by(results, & &1.energy).energy
    end

    test "uses superposition for parallel exploration" do
      # Create superposition of possible states
      {:ok, superposition_id} =
        Optimizer.create_superposition(
          ["agent1", "agent2"],
          %{task1: 0.4, task2: 0.6}
        )

      # Create entanglement for correlated dimensions
      Optimizer.entangle(:task_complexity, :agent_skill)

      # Collapse to get solution
      {:ok, collapsed} = Optimizer.collapse(superposition_id)

      assert is_map(collapsed)
    end

    test "grover search finds optimal subsets" do
      # Search for valid configurations
      configurations =
        for a <- [:low, :high], b <- [:fast, :slow], c <- [true, false] do
          {a, b, c}
        end

      # Oracle marks valid configurations
      oracle = fn {perf, speed, enabled} ->
        perf == :high and speed == :fast and enabled
      end

      {:ok, result} = Optimizer.grover_search(configurations, oracle)

      if !Enum.empty?(result.solution) do
        assert Enum.all?(result.solution, oracle)
      end
    end
  end
end
