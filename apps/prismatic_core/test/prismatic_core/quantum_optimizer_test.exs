# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Quantum optimizer benchmark variables via bounded `Enum.map(1..size, ...)`.
defmodule PrismaticCore.QuantumOptimizerTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.QuantumOptimizer
  alias PrismaticCore.QuantumOptimizer.EntangledCoordination
  alias PrismaticCore.QuantumOptimizer.QuantumAnnealing
  alias PrismaticCore.QuantumOptimizer.QuantumState
  alias PrismaticCore.QuantumOptimizer.QuantumTunneling
  alias PrismaticCore.QuantumOptimizer.SuperpositionSearch

  # doctest-generated tests aren't nested in any describe block by default;
  # wrapping the doctest call in its own describe block scopes this setup
  # (start the named GenServer) to just those tests, leaving "start_link/1"
  # below free to test starting from a clean slate.
  describe "doctests" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    doctest QuantumOptimizer
  end

  describe "start_link/1" do
    test "starts the QuantumOptimizer GenServer" do
      assert {:ok, pid} = QuantumOptimizer.start_link()
      assert Process.alive?(pid)
    end

    test "starts with custom configuration" do
      opts = [max_iterations: 5000, convergence_threshold: 1.0e-5]
      assert {:ok, pid} = QuantumOptimizer.start_link(opts)
      assert Process.alive?(pid)
    end
  end

  describe "superposition_search/2" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "solves simple optimization problem" do
      # Simple quadratic optimization problem: minimize x² + y²
      problem = %{
        variables: [:x, :y],
        constraints: [
          %{type: :bound, expression: fn %{x: x} -> x >= -10 and x <= 10 end, weight: 1.0},
          %{type: :bound, expression: fn %{y: y} -> y >= -10 and y <= 10 end, weight: 1.0}
        ],
        objective_function: fn %{x: x, y: y} -> x * x + y * y end,
        search_space: %{
          x: -10..10,
          y: -10..10
        },
        metadata: %{
          problem_type: :quadratic_optimization
        }
      }

      assert {:ok, result} = QuantumOptimizer.superposition_search(problem, max_iterations: 100)

      # Check result structure
      assert is_map(result.solution)
      assert Map.has_key?(result.solution, :x)
      assert Map.has_key?(result.solution, :y)
      assert is_float(result.objective_value)
      assert is_integer(result.iterations)
      assert is_integer(result.convergence_time)
      assert is_float(result.confidence)
      assert is_float(result.quantum_advantage)

      # Solution should be close to origin (global minimum)
      assert abs(result.solution.x) < 5.0
      assert abs(result.solution.y) < 5.0
      # Objective should be non-negative
      assert result.objective_value >= 0.0
      assert result.quantum_advantage > 0.0
    end

    test "handles resource allocation problem" do
      apps = [:app1, :app2, :app3]
      available_resources = %{cpu: 100, memory: 1000, disk: 2000, network: 500}
      constraints = []

      problem = QuantumOptimizer.create_resource_allocation_problem(apps, available_resources, constraints)

      assert {:ok, result} = QuantumOptimizer.superposition_search(problem, max_iterations: 50)

      # Check that we have allocations for all apps
      assert is_map(result.solution)
      # 3 apps × 4 resources
      assert result.solution |> Map.keys() |> length() == 12
      assert result.metadata.problem_type == :resource_allocation
    end

    test "handles invalid problem gracefully" do
      invalid_problem = %{
        # No variables
        variables: [],
        constraints: [],
        objective_function: fn _ -> 0.0 end,
        search_space: %{}
      }

      # Should either error gracefully or handle empty problem
      result = QuantumOptimizer.superposition_search(invalid_problem, max_iterations: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "quantum_annealing_solve/2" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "solves optimization using quantum annealing" do
      # Traveling salesman-like problem
      problem = %{
        variables: [:route],
        constraints: [],
        objective_function: fn %{route: route} ->
          # Simple distance calculation (minimize total distance).
          # This library minimizes objective_function (see e.g.
          # PrismaticCore.QuantumOptimizer.SuperpositionSearch's moduledoc
          # and every other problem in this suite: x*x, (x-1)*(x-1), etc).
          # -abs(route - 5.0) is MAXIMIZED (= 0) at route = 5 and minimized
          # at the search space's extremes, i.e. the opposite of the
          # comment's stated intent — abs(...) is minimized at route = 5.
          abs(route - 5.0)
        end,
        search_space: %{
          route: 0..10
        }
      }

      cooling_schedule = %{
        initial_temp: 50.0,
        final_temp: 0.1,
        schedule: :exponential,
        steps: 100,
        alpha: 0.05
      }

      assert {:ok, result} = QuantumOptimizer.quantum_annealing_solve(problem, cooling_schedule)

      # Check annealing-specific results
      assert is_map(result.solution)
      assert Map.has_key?(result.solution, :route)
      assert is_float(result.objective_value)
      assert is_integer(result.annealing_time)
      assert is_list(result.temperature_trajectory)
      assert is_list(result.energy_trajectory)
      assert is_integer(result.tunneling_events)
      assert result.final_temperature == cooling_schedule.final_temp
      assert is_float(result.quantum_advantage)

      # Route should be close to optimal value (5.0)
      assert abs(result.solution.route - 5.0) < 3.0
    end

    test "handles different cooling schedules" do
      simple_problem = %{
        variables: [:x],
        constraints: [],
        # Minimize at x = 2
        objective_function: fn %{x: x} -> (x - 2.0) * (x - 2.0) end,
        search_space: %{x: 0..10}
      }

      schedules = [
        %{initial_temp: 10.0, final_temp: 0.1, schedule: :linear, steps: 50},
        %{initial_temp: 10.0, final_temp: 0.1, schedule: :exponential, steps: 50, alpha: 0.1},
        %{initial_temp: 10.0, final_temp: 0.1, schedule: :logarithmic, steps: 50}
      ]

      for schedule <- schedules do
        assert {:ok, result} = QuantumOptimizer.quantum_annealing_solve(simple_problem, schedule)
        assert is_map(result.solution)
        assert Map.has_key?(result.solution, :x)
      end
    end
  end

  describe "entangled_coordination/3" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "coordinates distributed nodes using entanglement" do
      nodes = [:web1, :web2, :db1, :db2, :cache1]

      coordination_matrix = %{
        {:web1, :db1} => 0.8,
        {:web1, :cache1} => 0.6,
        {:web2, :db2} => 0.8,
        {:web2, :cache1} => 0.6,
        {:db1, :db2} => 0.9,
        {:db1, :cache1} => 0.4,
        {:db2, :cache1} => 0.4
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction]
      ]

      assert {:ok, result} = QuantumOptimizer.entangled_coordination(nodes, coordination_matrix, opts)

      # Check coordination result structure
      assert is_map(result.node_assignments)
      assert map_size(result.node_assignments) == length(nodes)
      assert is_float(result.entanglement_fidelity)
      assert is_float(result.coordination_efficiency)
      assert is_float(result.decoherence_rate)
      assert is_float(result.fault_tolerance_score)
      assert is_map(result.performance_metrics)

      # Each node should have assignments
      for node <- nodes do
        assert Map.has_key?(result.node_assignments, node)
        assignment = result.node_assignments[node]
        assert is_map(assignment)
        assert Map.has_key?(assignment, :cpu_allocation)
        assert Map.has_key?(assignment, :memory_allocation)
      end

      # Metrics should be in valid ranges
      assert result.entanglement_fidelity >= 0.0 and result.entanglement_fidelity <= 1.0
      assert result.coordination_efficiency >= 0.0 and result.coordination_efficiency <= 1.0
      assert result.decoherence_rate >= 0.0 and result.decoherence_rate <= 1.0
      assert result.fault_tolerance_score >= 0.0
    end

    test "handles different coordination objectives" do
      nodes = [:node1, :node2, :node3]

      coordination_matrix = %{
        {:node1, :node2} => 0.7,
        {:node2, :node3} => 0.6,
        {:node1, :node3} => 0.5
      }

      objectives = [:load_balance, :minimize_latency, :maximize_throughput, :fault_tolerance]

      for objective <- objectives do
        opts = [coordination_objective: objective]
        assert {:ok, result} = QuantumOptimizer.entangled_coordination(nodes, coordination_matrix, opts)
        assert is_map(result.node_assignments)
        assert map_size(result.node_assignments) == length(nodes)
      end
    end

    test "handles empty coordination matrix" do
      nodes = [:single_node]
      coordination_matrix = %{}

      assert {:ok, result} = QuantumOptimizer.entangled_coordination(nodes, coordination_matrix)
      assert map_size(result.node_assignments) == 1
      assert Map.has_key?(result.node_assignments, :single_node)
    end
  end

  describe "quantum_tunneling_escape/3" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "escapes local optimum using quantum tunneling" do
      # Problem with local minimum at x=0, global minimum at x=5
      problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} ->
          # Function with local minimum at 0, global minimum at 5
          if x < 2.5 do
            # Local minimum at x=0
            x * x
          else
            # Global minimum at x=5
            (x - 5.0) * (x - 5.0) - 10.0
          end
        end,
        search_space: %{x: -2..10}
      }

      # Start at local minimum
      current_solution = %{x: 0.0}

      tunnel_params = %{
        tunnel_probability: 0.8,
        energy_barrier_height: 15.0,
        tunneling_attempts: 50,
        tunnel_strategy: :gradient_assisted
      }

      result = QuantumOptimizer.quantum_tunneling_escape(current_solution, problem, tunnel_params)

      case result do
        {:ok, better_solution} ->
          # Should find a better solution
          current_energy = problem.objective_function.(current_solution)
          new_energy = problem.objective_function.(better_solution)
          assert new_energy < current_energy
          assert Map.has_key?(better_solution, :x)
          assert is_number(better_solution.x)

        {:no_escape, reason} ->
          # Acceptable if tunneling doesn't find escape
          assert reason in [
                   :random_walk_failed,
                   :gradient_assisted_failed,
                   :no_viable_tunneling_path,
                   :adiabatic_passage_failed,
                   :no_improvement
                 ]

        {:error, _} ->
          # Should not error in normal cases
          flunk("Quantum tunneling should not error for valid problem")
      end
    end

    test "handles different tunneling strategies" do
      simple_problem = %{
        variables: [:x],
        constraints: [],
        objective_function: fn %{x: x} -> x * x end,
        search_space: %{x: -5..5}
      }

      # Local solution
      current_solution = %{x: 2.0}

      strategies = [:random_walk, :gradient_assisted, :quantum_monte_carlo, :adiabatic_passage]

      for strategy <- strategies do
        tunnel_params = %{
          tunnel_probability: 0.5,
          energy_barrier_height: 10.0,
          tunneling_attempts: 20,
          tunnel_strategy: strategy
        }

        result = QuantumOptimizer.quantum_tunneling_escape(current_solution, simple_problem, tunnel_params)
        # All strategies should return valid result format.
        # WHY match?/2: `assert {:ok,_} = result or ...` makes `assert` treat the
        # whole expression as a single match pattern, and `or` is not allowed in a
        # match. match?/2 yields plain booleans that `or` can combine.
        assert match?({:ok, _}, result) or match?({:no_escape, _}, result)
      end
    end
  end

  describe "quantum state operations" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "creates quantum state from problem" do
      problem = %{
        variables: [:x, :y],
        constraints: [],
        objective_function: fn %{x: x, y: y} -> x + y end,
        search_space: %{x: 0..2, y: 0..2},
        metadata: %{}
      }

      assert {:ok, state} = QuantumOptimizer.create_quantum_state(problem)

      # Check quantum state structure
      assert %QuantumState{} = state
      assert is_map(state.amplitudes)
      assert is_map(state.phases)
      assert is_map(state.entanglements)
      assert is_integer(state.coherence_time)
      assert state.measurement_count == 0
      assert is_integer(state.creation_time)
      assert is_integer(state.dimension)
      assert is_float(state.normalization)

      # State should have appropriate dimension
      assert state.dimension > 0
      assert map_size(state.amplitudes) == state.dimension
      assert map_size(state.phases) == state.dimension
    end

    test "evolves quantum state with Hamiltonian" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..3},
        objective_function: fn %{x: x} -> x end
      }

      assert {:ok, initial_state} = QuantumOptimizer.create_quantum_state(problem)

      hamiltonian = %{
        objective_function: problem.objective_function,
        default_energy: 1.0
      }

      time_step = 0.1

      assert {:ok, evolved_state} = QuantumOptimizer.evolve_quantum_state(initial_state, hamiltonian, time_step)

      # Evolved state should maintain quantum properties
      assert %QuantumState{} = evolved_state
      assert is_map(evolved_state.amplitudes)
      assert is_map(evolved_state.phases)
      assert evolved_state.dimension == initial_state.dimension
    end

    test "measures quantum state" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..2},
        objective_function: fn %{x: x} -> x end
      }

      assert {:ok, state} = QuantumOptimizer.create_quantum_state(problem)

      assert {:ok, {measured_solution, probability}} = QuantumOptimizer.measure_quantum_state(state, :objective)

      # Measurement should return valid solution and probability
      assert is_map(measured_solution)
      assert Map.has_key?(measured_solution, :x)
      assert is_float(probability)
      assert probability >= 0.0 and probability <= 1.0
    end

    test "collapses quantum state to classical solution" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..2},
        objective_function: fn %{x: x} -> x end
      }

      assert {:ok, state} = QuantumOptimizer.create_quantum_state(problem)

      assert {:ok, solution_result} = QuantumOptimizer.collapse_to_classical_solution(state)

      # Check classical solution structure
      assert is_map(solution_result.solution)
      assert Map.has_key?(solution_result.solution, :x)
      assert is_float(solution_result.probability)
      assert is_float(solution_result.confidence)
      assert solution_result.measurement_count >= 0
      assert is_float(solution_result.coherence_remaining)
      assert is_float(solution_result.quantum_advantage)

      # Values should be in valid ranges
      assert solution_result.probability >= 0.0 and solution_result.probability <= 1.0
      assert solution_result.confidence >= 0.0 and solution_result.confidence <= 1.0
      assert solution_result.coherence_remaining >= 0.0 and solution_result.coherence_remaining <= 1.0
    end
  end

  describe "convenience functions" do
    test "creates resource allocation problem" do
      apps = [:web_app, :api_app, :background_processor]
      available_resources = %{cpu: 800, memory: 16_000, disk: 100_000, network: 1000}
      constraints = []

      problem = QuantumOptimizer.create_resource_allocation_problem(apps, available_resources, constraints)

      # Check problem structure
      assert is_list(problem.variables)
      # 3 apps × 4 resources
      assert length(problem.variables) == 12
      assert is_list(problem.constraints)
      assert is_function(problem.objective_function)
      assert is_map(problem.search_space)
      assert problem.metadata.problem_type == :resource_allocation
      assert problem.metadata.app_count == 3

      # Test objective function
      sample_solution =
        Map.new(apps, fn app ->
          {app, %{cpu: 100, memory: 2000, disk: 10_000, network: 100}}
        end)

      objective_value = problem.objective_function.(sample_solution)
      assert is_number(objective_value)
    end

    test "creates query optimization problem" do
      query = "SELECT * FROM users JOIN orders ON users.id = orders.user_id"

      database_schemas = %{
        postgresql: %{users: [:id, :name], orders: [:id, :user_id, :total]},
        meilisearch: %{},
        kuzu: %{}
      }

      problem = QuantumOptimizer.create_query_graph(query, database_schemas)

      # Check problem structure
      assert is_list(problem.variables)
      # Expected query variables
      assert length(problem.variables) == 6
      assert is_list(problem.constraints)
      assert is_function(problem.objective_function)
      assert is_map(problem.search_space)
      assert problem.metadata.problem_type == :query_optimization

      # Test objective function with dummy solution
      sample_solution = %{
        join_order: [:users, :orders],
        index_selection: [:users_id, :orders_user_id],
        database_assignment: %{users: :postgresql, orders: :postgresql},
        aggregation_strategy: :push_down,
        parallelization: :none,
        caching_strategy: :result_cache
      }

      objective_value = problem.objective_function.(sample_solution)
      assert is_number(objective_value)
    end
  end

  describe "error handling" do
    setup do
      {:ok, _pid} = start_supervised(QuantumOptimizer)
      :ok
    end

    test "handles malformed problems gracefully" do
      malformed_problem = %{
        # Missing required fields
        variables: nil,
        objective_function: "not a function"
      }

      result = QuantumOptimizer.superposition_search(malformed_problem)
      assert {:error, _} = result
    end

    test "handles process crashes gracefully" do
      # This test ensures the quantum optimizer can handle internal errors
      problem_causing_error = %{
        variables: [:x],
        constraints: [],
        objective_function: fn _ -> raise "Simulated error" end,
        search_space: %{x: 0..1}
      }

      result = QuantumOptimizer.superposition_search(problem_causing_error, max_iterations: 5)
      assert {:error, _} = result
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "demonstrates quantum advantage over classical methods" do
      # Large search space problem where quantum methods should excel
      problem = %{
        variables: Enum.map(1..20, &String.to_atom("var#{&1}")),
        constraints: [],
        objective_function: fn solution ->
          # Multi-modal function with many local minima
          solution
          |> Map.values()
          |> Enum.with_index()
          |> Enum.reduce(0.0, fn {value, index}, acc ->
            acc + :math.sin(value * index) * :math.cos(value / 2.0)
          end)
        end,
        search_space:
          Map.new(1..20, fn i ->
            var = String.to_atom("var#{i}")
            {var, 0..100}
          end)
      }

      start_time = System.system_time(:millisecond)

      {:ok, pid} = start_supervised(QuantumOptimizer)
      assert {:ok, result} = QuantumOptimizer.superposition_search(problem, max_iterations: 500)

      end_time = System.system_time(:millisecond)
      execution_time = end_time - start_time

      # Should complete in reasonable time
      # Less than 30 seconds
      assert execution_time < 30_000

      # Should demonstrate quantum advantage
      assert result.quantum_advantage > 1.0

      # Should find reasonable solution
      assert is_map(result.solution)
      assert map_size(result.solution) == 20
    end

    @tag :performance
    test "scales with problem size" do
      problem_sizes = [5, 10, 15]

      execution_times =
        Enum.map(problem_sizes, fn size ->
          variables = Enum.map(1..size, &String.to_atom("x#{&1}"))

          problem = %{
            variables: variables,
            constraints: [],
            objective_function: fn solution ->
              solution
              |> Map.values()
              |> Enum.reduce(0.0, &(&1 * &1 + &2))
            end,
            search_space: Map.new(variables, fn var -> {var, 0..10} end)
          }

          {:ok, _pid} = start_supervised({QuantumOptimizer, []})

          start_time = System.system_time(:millisecond)
          {:ok, _result} = QuantumOptimizer.superposition_search(problem, max_iterations: 100)
          end_time = System.system_time(:millisecond)

          end_time - start_time
        end)

      # Execution time should scale reasonably (not exponentially)
      [time1, time2, time3] = execution_times

      # Each increase shouldn't be more than 3x the previous
      assert time2 <= time1 * 3
      assert time3 <= time2 * 3
    end
  end
end
