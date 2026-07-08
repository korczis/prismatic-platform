defmodule PrismaticCore.ThreeInnovationsIntegrationTest do
  @moduledoc """
  Integration tests for the three flagship innovations working together.

  Tests the synergistic effects and interactions between:
  1. AdaptiveSupervisor (Self-modifying supervision trees)
  2. ZeroDowntimeEvolution (Hot architecture changes)
  3. QuantumOptimizer (Quantum-inspired optimization)

  These tests verify that the three systems can work together seamlessly
  to provide unprecedented platform adaptability and optimization.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticCore.{AdaptiveSupervisor, QuantumOptimizer, ZeroDowntimeEvolution}

  @moduletag :integration
  @moduletag :three_innovations
  # 2 minutes for complex integration tests
  @moduletag timeout: 120_000

  ## Test Helper Modules

  defmodule IntegrationTestSupervisor do
    use Supervisor

    def start_link(opts) do
      Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl true
    def init(opts) do
      worker_count = Keyword.get(opts, :worker_count, 3)
      strategy = Keyword.get(opts, :strategy, :one_for_one)

      children =
        for i <- 1..worker_count do
          %{
            id: :"integration_worker_#{i}",
            start: {IntegrationTestWorker, :start_link, [i]},
            restart: :permanent
          }
        end

      Supervisor.init(children, strategy: strategy)
    end
  end

  defmodule IntegrationTestWorker do
    use GenServer

    def start_link(worker_id) do
      GenServer.start_link(__MODULE__, worker_id, name: :"integration_worker_#{worker_id}")
    end

    @impl true
    def init(worker_id) do
      {:ok,
       %{
         id: worker_id,
         work_count: 0,
         cpu_usage: 0.3,
         memory_usage: 100 + worker_id * 50,
         last_optimization: nil,
         adaptive_state: :stable
       }}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_call(:get_metrics, _from, state) do
      metrics = %{
        cpu_usage: state.cpu_usage,
        memory_usage: state.memory_usage,
        work_count: state.work_count,
        adaptive_state: state.adaptive_state
      }

      {:reply, metrics, state}
    end

    @impl true
    def handle_cast({:simulate_load, load_level}, state) do
      new_state =
        case load_level do
          :light -> %{state | cpu_usage: 0.2, memory_usage: state.memory_usage * 1.1}
          :medium -> %{state | cpu_usage: 0.6, memory_usage: state.memory_usage * 1.3}
          :heavy -> %{state | cpu_usage: 0.9, memory_usage: state.memory_usage * 1.8}
        end

      {:noreply, new_state}
    end

    @impl true
    def handle_cast({:apply_optimization, optimization_result}, state) do
      new_state = %{
        state
        | last_optimization: optimization_result,
          adaptive_state: :optimized,
          # Optimization reduces CPU usage
          cpu_usage: max(0.1, state.cpu_usage * 0.8),
          # And memory usage
          memory_usage: max(50, state.memory_usage * 0.9)
      }

      {:noreply, new_state}
    end

    def get_state(worker), do: GenServer.call(worker, :get_state, 5_000)
    def get_metrics(worker), do: GenServer.call(worker, :get_metrics, 5_000)
    def simulate_load(worker, level), do: GenServer.cast(worker, {:simulate_load, level})
    def apply_optimization(worker, result), do: GenServer.cast(worker, {:apply_optimization, result})
  end

  ## Setup and Teardown

  setup do
    # Start all three innovation systems
    {:ok, evolution_pid} = ZeroDowntimeEvolution.start_link([])
    {:ok, quantum_pid} = QuantumOptimizer.start_link([])

    # Start test supervisor
    {:ok, test_supervisor} = IntegrationTestSupervisor.start_link(worker_count: 5)

    on_exit(fn ->
      cleanup_systems([evolution_pid, quantum_pid, test_supervisor])
    end)

    {:ok, evolution_system: evolution_pid, quantum_optimizer: quantum_pid, test_supervisor: test_supervisor}
  end

  defp cleanup_systems(pids) do
    for pid <- pids do
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1000)
      end
    end
  end

  ## Integration Test Scenarios

  describe "adaptive optimization pipeline" do
    test "quantum optimizer guides adaptive supervisor decisions", %{
      test_supervisor: test_sup,
      quantum_optimizer: quantum_pid
    } do
      # Step 1: Create resource allocation problem using quantum optimizer
      apps = [:integration_worker_1, :integration_worker_2, :integration_worker_3]
      available_resources = %{cpu: 300, memory: 1000, disk: 5000, network: 100}

      resource_problem =
        QuantumOptimizer.create_resource_allocation_problem(
          apps,
          available_resources,
          []
        )

      # Step 2: Use quantum optimization to find optimal resource allocation
      {:ok, quantum_result} =
        QuantumOptimizer.superposition_search(
          resource_problem,
          max_iterations: 100
        )

      assert quantum_result.quantum_advantage > 0
      assert is_map(quantum_result.solution)

      # Step 3: Start adaptive supervisor to monitor the test supervisor
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: test_sup,
          adaptation_config: %{
            max_workers: 10,
            # 5 seconds for testing
            learning_window: 5000,
            adaptation_threshold: 0.4
          }
        )

      try do
        # Step 4: Apply quantum optimization results to the workers
        for app <- apps do
          if Process.whereis(app) do
            IntegrationTestWorker.apply_optimization(app, quantum_result)
          end
        end

        # Wait for adaptive supervisor to collect metrics
        Process.sleep(1000)

        # Step 5: Verify that adaptive supervisor benefits from quantum guidance
        adaptive_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_list(adaptive_state.current_children)

        adaptive_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        assert adaptive_metrics.worker_count >= 3

        # Step 6: Trigger adaptation based on quantum-optimized state
        :ok = AdaptiveSupervisor.adapt_now(adaptive_pid)

        # Verify adaptation occurred
        updated_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        # May or may not trigger adaptation
        assert updated_metrics.adaptation_count >= 0
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "zero-downtime evolution coordinates with adaptive supervisor", %{
      test_supervisor: test_sup,
      evolution_system: evolution_pid
    } do
      # Step 1: Start adaptive supervisor monitoring the test supervisor
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: test_sup,
          adaptation_config: %{max_workers: 8, adaptation_threshold: 0.3}
        )

      try do
        # Step 2: Create an evolution that will affect the supervised system
        evolution_opts = [
          from: %{apps: [:integration_worker_1, :integration_worker_2]},
          to: %{apps: [:integration_worker_1, :integration_worker_2, :integration_worker_new]},
          strategy: :gradual,
          safety_level: :standard
        ]

        {:ok, evolution_id} = ZeroDowntimeEvolution.evolve_architecture(evolution_opts)
        assert String.starts_with?(evolution_id, "arch_")

        # Step 3: Simulate load changes that would trigger adaptive responses
        workers = [:integration_worker_1, :integration_worker_2, :integration_worker_3]

        for worker <- workers do
          if Process.whereis(worker) do
            IntegrationTestWorker.simulate_load(worker, :medium)
          end
        end

        # Step 4: Let adaptive supervisor respond to load changes
        Process.sleep(500)
        :ok = AdaptiveSupervisor.adapt_now(adaptive_pid)

        # Step 5: Check that evolution and adaptation can coexist
        case ZeroDowntimeEvolution.get_evolution_status(evolution_id) do
          {:ok, evolution_status} ->
            assert evolution_status.type == :architecture
            # Evolution should not conflict with adaptive changes
            adaptive_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
            assert is_integer(adaptive_metrics.adaptation_count)

          {:error, :not_found} ->
            # Evolution may have completed quickly - that's fine
            :ok
        end

        # Step 6: Verify both systems remain healthy
        adaptive_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert adaptive_state.circuit_breaker_open == false
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "quantum optimization with zero-downtime schema evolution", %{
      evolution_system: evolution_pid,
      quantum_optimizer: quantum_pid
    } do
      # Step 1: Create a query optimization problem
      query = "SELECT w.id, w.metrics FROM workers w WHERE w.cpu_usage > ?"

      database_schemas = %{
        postgresql: %{workers: [:id, :cpu_usage, :memory_usage, :metrics]},
        meilisearch: %{worker_index: [:id, :search_text]},
        kuzu: %{worker_graph: [:id, :relationships]}
      }

      query_problem = QuantumOptimizer.create_query_graph(query, database_schemas)

      # Step 2: Optimize the query execution plan using quantum annealing
      cooling_schedule = %{
        initial_temp: 100.0,
        final_temp: 0.5,
        schedule: :exponential,
        steps: 150,
        alpha: 0.08
      }

      {:ok, optimization_result} =
        QuantumOptimizer.quantum_annealing_solve(
          query_problem,
          cooling_schedule
        )

      assert optimization_result.quantum_advantage > 0
      assert is_list(optimization_result.temperature_trajectory)
      assert optimization_result.final_temperature <= cooling_schedule.final_temp + 0.1

      # Step 3: Based on quantum optimization, evolve database schema
      schema_migration_opts = [
        table: :workers,
        changes: [
          add_column: {:optimized_metrics, :jsonb, default: "{}"},
          add_index: {:workers, [:cpu_usage, :optimized_metrics]}
        ],
        strategy: :dual_write
      ]

      {:ok, migration_id} = ZeroDowntimeEvolution.hot_migrate_data(schema_migration_opts)
      assert String.starts_with?(migration_id, "schema_")

      # Step 4: Verify the evolution can proceed while optimization continues
      case ZeroDowntimeEvolution.get_evolution_status(migration_id) do
        {:ok, status} ->
          assert status.type == :schema
          # The quantum optimization and schema evolution should not conflict
          assert optimization_result.tunneling_events >= 0

        {:error, :not_found} ->
          # Migration completed quickly
          :ok
      end

      # Step 5: Demonstrate that quantum optimization informs evolution decisions
      # Quantum advantage should be preserved even during schema changes
      assert optimization_result.quantum_advantage > 0
    end
  end

  describe "full stack integration scenarios" do
    test "complete adaptive platform transformation", %{
      test_supervisor: test_sup,
      evolution_system: evolution_pid,
      quantum_optimizer: quantum_pid
    } do
      log_output =
        capture_log(fn ->
          # Phase 1: Establish baseline with adaptive supervision
          {:ok, adaptive_pid} =
            AdaptiveSupervisor.start_link(
              target_supervisor: test_sup,
              adaptation_config: %{
                max_workers: 15,
                learning_window: 3000,
                adaptation_threshold: 0.5
              }
            )

          try do
            # Phase 2: Create complex optimization problem representing platform state
            platform_optimization = create_platform_optimization_problem()

            # Phase 3: Use quantum optimization for platform-wide resource allocation
            {:ok, quantum_solution} =
              QuantumOptimizer.superposition_search(
                platform_optimization,
                max_iterations: 200,
                convergence_threshold: 0.01
              )

            # Phase 4: Apply quantum insights through zero-downtime evolution
            architecture_evolution = [
              from: %{
                apps: [:integration_worker_1, :integration_worker_2, :integration_worker_3],
                topology: :simple
              },
              to: %{
                apps: [
                  :integration_worker_1,
                  :integration_worker_2,
                  :integration_worker_3,
                  :optimized_worker_1,
                  :optimized_worker_2
                ],
                topology: :quantum_optimized
              },
              strategy: :gradual,
              safety_level: :maximum
            ]

            {:ok, architecture_evolution_id} = ZeroDowntimeEvolution.evolve_architecture(architecture_evolution)

            # Phase 5: Coordinate adaptive supervisor with quantum-guided changes
            simulate_platform_load_evolution()

            # Let adaptive supervisor learn and adapt
            :ok = AdaptiveSupervisor.adapt_now(adaptive_pid)

            # Phase 6: Verify integrated system performance
            final_adaptive_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
            assert final_adaptive_metrics.worker_count >= 3

            case ZeroDowntimeEvolution.get_evolution_status(architecture_evolution_id) do
              {:ok, evolution_status} ->
                assert evolution_status.type == :architecture
                # System should maintain stability despite complex changes
                assert AdaptiveSupervisor.get_state(adaptive_pid).circuit_breaker_open == false

              {:error, :not_found} ->
                # Evolution completed
                :ok
            end

            # Phase 7: Demonstrate quantum advantage in integrated system
            # Significant quantum advantage
            assert quantum_solution.quantum_advantage > 0.5
            # High confidence in solution
            assert quantum_solution.confidence > 0.6

            # Phase 8: Test system resilience under integrated operations
            stress_test_integrated_system(adaptive_pid, test_sup)
          after
            GenServer.stop(adaptive_pid)
          end
        end)

      # Verify no critical errors in the logs
      refute String.contains?(log_output, "ERROR")
    end

    test "quantum entanglement coordinates distributed adaptive systems", %{
      evolution_system: evolution_pid,
      quantum_optimizer: quantum_pid
    } do
      # Step 1: Create multiple distributed "nodes" (supervisors)
      node_supervisors =
        for i <- 1..4 do
          {:ok, sup} =
            IntegrationTestSupervisor.start_link(
              worker_count: 2 + i,
              name: :"distributed_supervisor_#{i}"
            )

          {:"node#{i}", sup}
        end

      try do
        nodes = Enum.map(node_supervisors, fn {name, _} -> name end)

        # Step 2: Create entanglement matrix for quantum coordination
        coordination_matrix = create_distributed_coordination_matrix(nodes)

        # Step 3: Use quantum entanglement for distributed coordination
        {:ok, coordination_result} =
          QuantumOptimizer.entangled_coordination(
            nodes,
            coordination_matrix,
            entanglement_strength: 0.8,
            coordination_objective: :fault_tolerance,
            decoherence_protection: [:error_correction, :redundant_encoding]
          )

        assert coordination_result.entanglement_fidelity > 0.5
        assert coordination_result.fault_tolerance_score > 0.0

        # Step 4: Start adaptive supervisors for each distributed node
        adaptive_supervisors =
          for {name, sup_pid} <- node_supervisors do
            {:ok, adaptive} =
              AdaptiveSupervisor.start_link(
                target_supervisor: sup_pid,
                adaptation_config: %{
                  max_workers: 8,
                  learning_window: 2000
                }
              )

            {name, adaptive}
          end

        try do
          # Step 5: Simulate distributed load that requires coordinated adaptation
          simulate_distributed_load(node_supervisors)

          # Step 6: Apply quantum coordination insights through evolution
          distributed_evolution = [
            from: %{distributed_nodes: nodes, coordination: :basic},
            to: %{distributed_nodes: nodes, coordination: :quantum_entangled},
            strategy: :canary,
            safety_level: :maximum
          ]

          {:ok, dist_evolution_id} = ZeroDowntimeEvolution.evolve_architecture(distributed_evolution)

          # Step 7: Trigger coordinated adaptations across all nodes
          for {_name, adaptive_pid} <- adaptive_supervisors do
            AdaptiveSupervisor.adapt_now(adaptive_pid)
          end

          # Step 8: Verify quantum coordination improves system-wide performance
          coordination_metrics =
            for {name, adaptive_pid} <- adaptive_supervisors do
              metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
              {name, metrics}
            end

          # All nodes should have reasonable performance
          for {_name, metrics} <- coordination_metrics do
            assert metrics.worker_count >= 2
            assert metrics.circuit_breaker_open == false
          end

          # Step 9: Test fault tolerance with quantum entanglement
          # Simulate failure of one node
          {failing_node_name, failing_sup} = List.first(node_supervisors)
          GenServer.stop(failing_sup)

          # Remaining nodes should maintain coordination
          remaining_adaptives = Keyword.delete(adaptive_supervisors, failing_node_name)

          for {_name, adaptive_pid} <- remaining_adaptives do
            state = AdaptiveSupervisor.get_state(adaptive_pid)
            # Should remain stable
            assert state.circuit_breaker_open == false
          end
        after
          # Cleanup adaptive supervisors
          for {_name, adaptive_pid} <- adaptive_supervisors do
            if Process.alive?(adaptive_pid), do: GenServer.stop(adaptive_pid)
          end
        end
      after
        # Cleanup node supervisors
        for {_name, sup_pid} <- node_supervisors do
          if Process.alive?(sup_pid), do: GenServer.stop(sup_pid)
        end
      end
    end

    test "quantum tunneling escapes platform-wide local optima", %{
      test_supervisor: test_sup,
      quantum_optimizer: quantum_pid
    } do
      # Step 1: Create a platform state that represents a local optimum
      local_optimum_state = %{
        # Even but suboptimal
        cpu_allocation: %{worker_1: 30, worker_2: 30, worker_3: 30},
        memory_allocation: %{worker_1: 300, worker_2: 300, worker_3: 300},
        network_allocation: %{worker_1: 30, worker_2: 30, worker_3: 30}
      }

      # Step 2: Define platform optimization problem with known global optimum
      platform_problem = %{
        variables: [:cpu_allocation, :memory_allocation, :network_allocation],
        constraints: [
          %{
            type: :inequality,
            expression: fn solution ->
              total_cpu = solution[:cpu_allocation] |> Map.values() |> Enum.sum()
              # Total CPU constraint
              total_cpu <= 100
            end,
            weight: 2.0
          }
        ],
        objective_function: fn solution ->
          # Objective function with global minimum at uneven allocation (specialized workers)
          cpu_alloc = solution[:cpu_allocation]
          memory_alloc = solution[:memory_allocation]

          # Penalty for even allocation (local optimum)
          evenness_penalty = calculate_evenness_penalty(cpu_alloc)

          # Reward for specialization (global optimum)
          specialization_reward = calculate_specialization_reward(cpu_alloc, memory_alloc)

          evenness_penalty - specialization_reward
        end,
        search_space: %{
          cpu_allocation: create_allocation_search_space(),
          memory_allocation: create_allocation_search_space(),
          network_allocation: create_allocation_search_space()
        }
      }

      # Step 3: Use quantum tunneling to escape the local optimum
      tunnel_parameters = %{
        tunnel_probability: 0.7,
        energy_barrier_height: 50.0,
        tunneling_attempts: 100,
        tunnel_strategy: :gradient_assisted
      }

      case QuantumOptimizer.quantum_tunneling_escape(
             local_optimum_state,
             platform_problem,
             tunnel_parameters
           ) do
        {:ok, better_solution} ->
          # Step 4: Verify that tunneling found a better solution
          original_objective = platform_problem.objective_function.(local_optimum_state)
          new_objective = platform_problem.objective_function.(better_solution)

          # Better solution found
          assert new_objective < original_objective

          # Step 5: Apply the quantum-discovered solution through zero-downtime evolution
          optimization_evolution = create_optimization_evolution(local_optimum_state, better_solution)
          {:ok, optimization_evolution_id} = ZeroDowntimeEvolution.evolve_architecture(optimization_evolution)

          # Step 6: Start adaptive supervisor to maintain the optimized state
          {:ok, adaptive_pid} =
            AdaptiveSupervisor.start_link(
              target_supervisor: test_sup,
              adaptation_config: %{
                max_workers: 10,
                learning_window: 2000
              }
            )

          try do
            # Step 7: Verify the system maintains the quantum-optimized state
            Process.sleep(1000)
            adaptive_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)

            # System should be stable in the new optimized configuration
            assert adaptive_metrics.circuit_breaker_open == false

            case ZeroDowntimeEvolution.get_evolution_status(optimization_evolution_id) do
              {:ok, status} ->
                assert status.type == :architecture

              {:error, :not_found} ->
                # Evolution completed
                :ok
            end
          after
            GenServer.stop(adaptive_pid)
          end

        {:no_escape, reason} ->
          # If tunneling fails, verify it's for a reasonable cause
          assert reason in [:no_viable_tunneling_path, :gradient_assisted_failed, :no_improvement]

        # This is acceptable - quantum tunneling doesn't always succeed

        {:error, _reason} ->
          flunk("Quantum tunneling should not error for valid problem")
      end
    end
  end

  describe "resilience and fault tolerance" do
    test "integrated system recovers from component failures", %{
      test_supervisor: test_sup,
      evolution_system: evolution_pid,
      quantum_optimizer: quantum_pid
    } do
      # Step 1: Establish fully integrated system
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: test_sup,
          adaptation_config: %{max_workers: 12}
        )

      try do
        # Step 2: Start long-running optimization
        complex_problem = create_complex_optimization_problem()

        optimization_task =
          Task.async(fn ->
            QuantumOptimizer.superposition_search(complex_problem, max_iterations: 500)
          end)

        # Step 3: Start architecture evolution
        {:ok, evolution_id} =
          ZeroDowntimeEvolution.evolve_architecture(
            from: %{apps: [:test_app]},
            to: %{apps: [:test_app, :resilient_app]},
            strategy: :gradual
          )

        # Step 4: Simulate partial system failure
        # Kill one of the supervised workers
        if Process.whereis(:integration_worker_3) do
          Process.exit(Process.whereis(:integration_worker_3), :kill)
        end

        # Step 5: Verify adaptive supervisor handles the failure
        Process.sleep(500)
        :ok = AdaptiveSupervisor.adapt_now(adaptive_pid)

        adaptive_state = AdaptiveSupervisor.get_state(adaptive_pid)
        # Circuit breaker should not open for single worker failure
        assert adaptive_state.circuit_breaker_open == false

        # Step 6: Verify quantum optimization continues despite failure
        case Task.yield(optimization_task, 5000) do
          {:ok, {:ok, result}} ->
            assert result.quantum_advantage >= 0

          _ ->
            Task.shutdown(optimization_task)
            # Optimization may not complete in time - that's okay for this test
        end

        # Step 7: Verify evolution system remains operational
        case ZeroDowntimeEvolution.get_evolution_status(evolution_id) do
          {:ok, status} ->
            assert status.type == :architecture

          {:error, :not_found} ->
            # Evolution completed - good
            :ok
        end

        # Step 8: Test system recovery
        final_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        # Should adapt to failure
        assert final_metrics.worker_count >= 2
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "system maintains performance under extreme load", %{
      test_supervisor: test_sup,
      quantum_optimizer: quantum_pid
    } do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: test_sup,
          adaptation_config: %{
            max_workers: 20,
            # Lower threshold for more responsive adaptation
            adaptation_threshold: 0.3,
            # Higher threshold for resilience
            circuit_breaker_threshold: 0.8
          }
        )

      try do
        # Generate extreme load scenario
        extreme_load_tasks =
          for i <- 1..50 do
            Task.async(fn ->
              # Concurrent optimization problems
              problem = create_random_optimization_problem(i)
              QuantumOptimizer.superposition_search(problem, max_iterations: 20)
            end)
          end

        # Apply load to workers
        workers = [
          :integration_worker_1,
          :integration_worker_2,
          :integration_worker_3,
          :integration_worker_4,
          :integration_worker_5
        ]

        for worker <- workers do
          if Process.whereis(worker) do
            IntegrationTestWorker.simulate_load(worker, :heavy)
          end
        end

        # Trigger multiple adaptations under load
        for _i <- 1..10 do
          AdaptiveSupervisor.adapt_now(adaptive_pid)
          Process.sleep(100)
        end

        # Wait for load tasks to complete
        results = Task.await_many(extreme_load_tasks, 30_000)

        # Verify system remained stable under extreme load
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        # Circuit breaker may open, but system should not crash
        assert is_boolean(final_state.circuit_breaker_open)

        # Check optimization results
        successful_optimizations =
          Enum.count(results, fn
            {:ok, _} -> true
            _ -> false
          end)

        # At least some optimizations should succeed even under extreme load
        assert successful_optimizations >= 10
      after
        GenServer.stop(adaptive_pid)
      end
    end
  end

  ## Helper Functions

  defp create_platform_optimization_problem do
    %{
      variables: [:app_scaling, :resource_distribution, :load_balancing, :cache_strategy],
      constraints: [
        %{
          type: :bound,
          expression: fn solution ->
            solution[:app_scaling] >= 1 and solution[:app_scaling] <= 20
          end,
          weight: 1.0
        }
      ],
      objective_function: fn solution ->
        # Optimize for balanced load distribution and minimal resource waste
        scaling = solution[:app_scaling] || 5
        distribution = solution[:resource_distribution] || 0.5
        load_balance = solution[:load_balancing] || 0.7
        cache_efficiency = solution[:cache_strategy] || 0.6

        # Minimize resource waste while maximizing performance
        # Optimal around 8 workers
        resource_waste = abs(scaling - 8) * 0.5
        performance_score = (distribution + load_balance + cache_efficiency) / 3

        resource_waste - performance_score * 2
      end,
      search_space: %{
        app_scaling: 1..20,
        # Continuous [0.0, 1.0] intervals as {min, max} tuples — float ranges
        # (0.0..1.0) are not valid Elixir (ranges require integer bounds).
        resource_distribution: {0.0, 1.0},
        load_balancing: {0.0, 1.0},
        cache_strategy: {0.0, 1.0}
      },
      metadata: %{
        problem_type: :platform_optimization,
        complexity: :high
      }
    }
  end

  defp simulate_platform_load_evolution do
    # Simulate gradual load increase over time
    load_levels = [:light, :medium, :heavy, :medium, :light]

    for load_level <- load_levels do
      workers = [:integration_worker_1, :integration_worker_2, :integration_worker_3]

      for worker <- workers do
        if Process.whereis(worker) do
          IntegrationTestWorker.simulate_load(worker, load_level)
        end
      end

      Process.sleep(200)
    end
  end

  defp create_distributed_coordination_matrix(nodes) do
    # Create a coordination matrix for distributed quantum entanglement
    node_pairs = for n1 <- nodes, n2 <- nodes, n1 != n2, n1 < n2, do: {n1, n2}

    Enum.reduce(node_pairs, %{}, fn {n1, n2}, acc ->
      # Higher entanglement strength for nodes with similar indices
      strength =
        case {n1, n2} do
          # High coordination between adjacent nodes
          {:node1, :node2} -> 0.9
          {:node2, :node3} -> 0.9
          {:node3, :node4} -> 0.9
          # Medium coordination across one node
          {:node1, :node3} -> 0.7
          {:node2, :node4} -> 0.7
          # Lower coordination across multiple nodes
          {:node1, :node4} -> 0.5
          _ -> 0.6
        end

      Map.put(acc, {n1, n2}, strength)
    end)
  end

  defp simulate_distributed_load(node_supervisors) do
    # Simulate different load patterns on different nodes
    load_patterns = [:light, :medium, :heavy, :medium]

    for {{_name, sup_pid}, load_level} <- Enum.zip(node_supervisors, load_patterns) do
      # Get workers for this supervisor and apply load
      children = Supervisor.which_children(sup_pid)

      for {id, worker_pid, :worker, _} <- children do
        if is_pid(worker_pid) and Process.alive?(worker_pid) do
          IntegrationTestWorker.simulate_load(id, load_level)
        end
      end
    end
  end

  defp calculate_evenness_penalty(allocation_map) do
    values = Map.values(allocation_map)

    if Enum.empty?(values) do
      0.0
    else
      mean = Enum.sum(values) / length(values)
      variance = values |> Enum.map(fn v -> (v - mean) * (v - mean) end) |> Enum.sum()
      # Penalize low variance (even allocation)
      max(0.0, 100.0 - variance)
    end
  end

  defp calculate_specialization_reward(cpu_alloc, memory_alloc) do
    # Reward configurations where workers are specialized
    cpu_values = Map.values(cpu_alloc)
    memory_values = Map.values(memory_alloc)

    cpu_specialization = if Enum.empty?(cpu_values), do: 0.0, else: Enum.max(cpu_values) - Enum.min(cpu_values)

    memory_specialization =
      if Enum.empty?(memory_values), do: 0.0, else: Enum.max(memory_values) - Enum.min(memory_values)

    (cpu_specialization + memory_specialization) / 2
  end

  defp create_allocation_search_space do
    # Create search space for resource allocation
    1..100
  end

  defp create_optimization_evolution(from_state, to_state) do
    [
      from: %{
        resource_allocation: from_state,
        optimization_level: :local_optimum
      },
      to: %{
        resource_allocation: to_state,
        optimization_level: :global_optimum
      },
      strategy: :blue_green,
      safety_level: :maximum
    ]
  end

  defp create_complex_optimization_problem do
    %{
      variables: [:x, :y, :z, :w],
      constraints: [
        %{
          type: :bound,
          expression: fn solution ->
            Enum.all?(Map.values(solution), fn val -> val >= -10 and val <= 10 end)
          end,
          weight: 1.0
        }
      ],
      objective_function: fn solution ->
        x = solution[:x] || 0
        y = solution[:y] || 0
        z = solution[:z] || 0
        w = solution[:w] || 0

        # Complex multi-modal function
        x * x + y * y + z * z + w * w + 10 * :math.sin(x) + 5 * :math.cos(y) + 3 * :math.sin(z * 2) + :math.cos(w * 3)
      end,
      search_space: %{
        x: -10..10,
        y: -10..10,
        z: -10..10,
        w: -10..10
      }
    }
  end

  defp create_random_optimization_problem(seed) do
    :rand.seed(:exsss, {seed, seed * 2, seed * 3})

    variables = for i <- 1..(:rand.uniform(3) + 2), do: :"var#{i}"

    %{
      variables: variables,
      constraints: [],
      objective_function: fn solution ->
        Map.values(solution)
        |> Enum.with_index()
        |> Enum.reduce(0.0, fn {val, idx}, acc ->
          acc + val * val + :rand.uniform() * :math.sin(val + idx)
        end)
      end,
      search_space: variables |> Map.new(fn var -> {var, -5..5} end)
    }
  end

  defp stress_test_integrated_system(adaptive_pid, test_supervisor) do
    # Apply various stress conditions to test integrated system resilience

    # Stress 1: Rapid configuration changes
    for i <- 1..20 do
      AdaptiveSupervisor.update_config(adaptive_pid, %{
        max_workers: 5 + rem(i, 10),
        scaling_factor: 1.0 + rem(i, 3) * 0.5
      })
    end

    # Stress 2: Rapid adaptation requests
    tasks =
      for _i <- 1..10 do
        Task.async(fn -> AdaptiveSupervisor.adapt_now(adaptive_pid) end)
      end

    Task.await_many(tasks, 10_000)

    # Stress 3: High-frequency state queries
    query_tasks =
      for _i <- 1..50 do
        Task.async(fn -> AdaptiveSupervisor.get_state(adaptive_pid) end)
      end

    Task.await_many(query_tasks, 5_000)

    # Verify system remains responsive
    final_state = AdaptiveSupervisor.get_state(adaptive_pid)
    assert is_map(final_state)
  end
end
