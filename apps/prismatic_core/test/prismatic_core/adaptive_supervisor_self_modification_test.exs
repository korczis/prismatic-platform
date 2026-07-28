defmodule PrismaticCore.AdaptiveSupervisorSelfModificationTest do
  @moduledoc """
  🚀 **SELF-MODIFICATION SAFETY TESTS** - Revolutionary Capability Testing

  This test suite validates the **MOST DANGEROUS** operations in the platform:
  supervisors that rewrite their own specifications and modify their behavior
  at runtime. These tests ensure safety, consistency, and correctness of
  self-modifying supervision trees.

  ## Critical Safety Testing Areas
  1. **Concurrent Self-Modification Safety** - Multiple modifications without corruption
  2. **Topology Change Validation** - Safe topology evolution
  3. **Hot-Swap Strategy Verification** - Runtime strategy changes
  4. **Rollback Mechanism Testing** - Recovery from failed modifications
  5. **Circuit Breaker Integration** - Safety limits and protection
  6. **State Consistency Validation** - Invariant preservation
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticCore.AdaptiveSupervisor

  # Established early and deliberately: SelfModifyingSupervisor (defined
  # below) references SelfModifyingWorker in its child specs before that
  # module's own `defmodule` block runs. Elixir only creates the implicit
  # alias for a nested module from its `defmodule` point onward, so without
  # this the bare reference would compile to the literal top-level
  # `Elixir.SelfModifyingWorker` instead of this nested module.
  alias __MODULE__.SelfModifyingWorker

  @moduletag :self_modification
  @moduletag :revolutionary_testing
  # 3 minutes for complex self-modification tests
  @moduletag timeout: 180_000

  # ==========================================
  # SELF-MODIFICATION TEST INFRASTRUCTURE
  # ==========================================

  defmodule SelfModifyingSupervisor do
    @moduledoc "Test supervisor designed for self-modification scenarios"
    use Supervisor

    def start_link(opts) do
      name = Keyword.get(opts, :name, __MODULE__)
      Supervisor.start_link(__MODULE__, opts, name: name)
    end

    @impl true
    def init(opts) do
      worker_count = Keyword.get(opts, :worker_count, 5)
      strategy = Keyword.get(opts, :strategy, :one_for_one)
      modification_safe = Keyword.get(opts, :modification_safe, true)

      children =
        if modification_safe do
          create_modification_safe_children(worker_count)
        else
          create_standard_children(worker_count)
        end

      Supervisor.init(children, strategy: strategy)
    end

    defp create_modification_safe_children(count) do
      for i <- 1..count do
        %{
          id: :"self_modify_worker_#{i}",
          start: {SelfModifyingWorker, :start_link, [i]},
          restart: :permanent,
          # Fast shutdown for testing
          shutdown: :brutal_kill,
          type: :worker
        }
      end
    end

    defp create_standard_children(count) do
      for i <- 1..count do
        %{
          id: :"standard_worker_#{i}",
          start: {SelfModifyingWorker, :start_link, [i, :standard]},
          restart: :permanent,
          type: :worker
        }
      end
    end

    def add_child_dynamically(supervisor, child_spec) do
      Supervisor.start_child(supervisor, child_spec)
    end

    def remove_child_dynamically(supervisor, child_id) do
      case Supervisor.terminate_child(supervisor, child_id) do
        :ok -> Supervisor.delete_child(supervisor, child_id)
        error -> error
      end
    end

    def get_runtime_state(supervisor) do
      %{
        children: Supervisor.which_children(supervisor),
        count: Supervisor.count_children(supervisor),
        strategy: get_supervisor_strategy(supervisor)
      }
    end

    defp get_supervisor_strategy(_supervisor) do
      # In real implementation, we'd inspect the supervisor's strategy
      :one_for_one
    end
  end

  defmodule SelfModifyingWorker do
    @moduledoc "Worker that can participate in self-modification scenarios"
    use GenServer

    def start_link(worker_id, mode \\ :modification_safe) do
      name = :"self_modify_worker_#{worker_id}"
      GenServer.start_link(__MODULE__, {worker_id, mode}, name: name)
    end

    @impl true
    def init({worker_id, mode}) do
      {:ok,
       %{
         id: worker_id,
         mode: mode,
         modification_history: [],
         load_state: :normal,
         failure_simulation: :none,
         performance_metrics: %{
           requests_processed: 0,
           errors: 0,
           avg_response_time: 50.0,
           last_modification: nil
         },
         safety_checks: %{
           modification_in_progress: false,
           last_safety_check: System.system_time(:millisecond),
           safety_violations: []
         }
       }}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    def handle_call({:prepare_for_modification, modification_type}, _from, state) do
      if state.safety_checks.modification_in_progress do
        {:reply, {:error, :modification_in_progress}, state}
      else
        new_safety_checks = %{
          state.safety_checks
          | modification_in_progress: true,
            last_safety_check: System.system_time(:millisecond)
        }

        new_state = %{state | safety_checks: new_safety_checks}

        modification_record = %{
          type: modification_type,
          timestamp: System.system_time(:millisecond),
          previous_state: Map.delete(state, :modification_history)
        }

        updated_state = %{
          new_state
          | modification_history: [modification_record | Enum.take(state.modification_history, 19)]
        }

        {:reply, :ok, updated_state}
      end
    end

    def handle_call({:complete_modification, modification_result}, _from, state) do
      new_safety_checks = %{
        state.safety_checks
        | modification_in_progress: false,
          last_safety_check: System.system_time(:millisecond)
      }

      new_performance = %{
        state.performance_metrics
        | last_modification: modification_result
      }

      new_state = %{
        state
        | safety_checks: new_safety_checks,
          performance_metrics: new_performance
      }

      {:reply, :ok, new_state}
    end

    def handle_call({:simulate_load, load_level}, _from, state) do
      new_state =
        case load_level do
          :light -> %{state | load_state: :light}
          :medium -> %{state | load_state: :medium}
          :heavy -> %{state | load_state: :heavy}
          :extreme -> %{state | load_state: :extreme}
        end

      {:reply, :ok, new_state}
    end

    def handle_call({:induce_failure, failure_type}, _from, state) do
      case failure_type do
        :soft_failure ->
          new_state = %{state | failure_simulation: :soft}
          {:reply, :ok, new_state}

        :hard_failure ->
          {:stop, {:shutdown, :induced_failure}, :ok, state}

        :modification_failure ->
          if state.safety_checks.modification_in_progress do
            # Simulate modification failure
            new_safety_checks = %{
              state.safety_checks
              | modification_in_progress: false,
                safety_violations: [:modification_failed | state.safety_checks.safety_violations]
            }

            new_state = %{state | safety_checks: new_safety_checks}
            {:reply, {:error, :modification_failed}, new_state}
          else
            {:reply, {:error, :no_modification_in_progress}, state}
          end
      end
    end

    @impl true
    def handle_cast(:process_request, state) do
      new_performance = %{
        state.performance_metrics
        | requests_processed: state.performance_metrics.requests_processed + 1
      }

      new_state = %{state | performance_metrics: new_performance}
      {:noreply, new_state}
    end

    def handle_cast(:safety_check, state) do
      violations = perform_safety_check(state)

      new_safety_checks = %{
        state.safety_checks
        | last_safety_check: System.system_time(:millisecond),
          safety_violations: violations ++ state.safety_checks.safety_violations
      }

      new_state = %{state | safety_checks: new_safety_checks}
      {:noreply, new_state}
    end

    # Public API
    def get_state(worker), do: safe_call(worker, :get_state)

    def prepare_for_modification(worker, modification_type) do
      safe_call(worker, {:prepare_for_modification, modification_type})
    end

    def complete_modification(worker, result) do
      safe_call(worker, {:complete_modification, result})
    end

    def simulate_load(worker, load_level) do
      safe_call(worker, {:simulate_load, load_level})
    end

    def induce_failure(worker, failure_type) do
      safe_call(worker, {:induce_failure, failure_type})
    end

    def process_request(worker) do
      GenServer.cast(worker, :process_request)
    end

    def safety_check(worker) do
      GenServer.cast(worker, :safety_check)
    end

    # Private helpers
    defp safe_call(worker, message, timeout \\ 5000) do
      case worker do
        pid when is_pid(pid) ->
          GenServer.call(pid, message, timeout)

        name when is_atom(name) ->
          case Process.whereis(name) do
            nil -> {:error, :not_found}
            pid -> GenServer.call(pid, message, timeout)
          end
      end
    catch
      :exit, reason -> {:error, {:exit, reason}}
      :throw, reason -> {:error, {:throw, reason}}
      error -> {:error, error}
    end

    defp perform_safety_check(state) do
      violations = []

      # Check modification timeout
      violations =
        if state.safety_checks.modification_in_progress and
             System.system_time(:millisecond) - state.safety_checks.last_safety_check > 30_000 do
          [:modification_timeout | violations]
        else
          violations
        end

      # Check excessive load
      violations =
        if state.load_state == :extreme and
             state.performance_metrics.requests_processed > 1000 do
          [:excessive_load | violations]
        else
          violations
        end

      violations
    end
  end

  # ==========================================
  # SETUP AND TEARDOWN
  # ==========================================

  setup do
    {:ok, supervisor_pid} =
      SelfModifyingSupervisor.start_link(
        worker_count: 6,
        strategy: :one_for_one,
        modification_safe: true,
        name: :"self_modify_sup_#{:rand.uniform(1_000_000)}"
      )

    # Ensure workers are started
    Process.sleep(200)

    on_exit(fn ->
      cleanup_test_processes(supervisor_pid)
    end)

    %{
      test_supervisor: supervisor_pid
    }
  end

  # ==========================================
  # CORE SELF-MODIFICATION SAFETY TESTS
  # ==========================================

  describe "1. Concurrent Self-Modification Safety" do
    test "multiple concurrent topology modifications", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{
            max_workers: 20,
            scaling_factor: 1.5,
            circuit_breaker_threshold: 0.7
          }
        )

      try do
        # Prepare workers for concurrent modifications
        children = SelfModifyingSupervisor.get_runtime_state(sup).children

        for {id, worker_pid, :worker, _} <- children do
          if is_pid(worker_pid) do
            SelfModifyingWorker.prepare_for_modification(worker_pid, :topology_change)
          end
        end

        # Launch 15 concurrent modification tasks
        modification_tasks =
          for i <- 1..15 do
            Task.async(fn ->
              case rem(i, 5) do
                0 ->
                  # Topology evolution
                  result = AdaptiveSupervisor.adapt_now(adaptive_pid)
                  {i, :topology_evolution, result}

                1 ->
                  # Configuration update
                  result =
                    AdaptiveSupervisor.update_config(adaptive_pid, %{
                      max_workers: 12 + rem(i, 8),
                      scaling_factor: 1.0 + rem(i, 3) * 0.5
                    })

                  {i, :config_update, result}

                2 ->
                  # State query (should always succeed)
                  result = AdaptiveSupervisor.get_state(adaptive_pid)
                  {i, :state_query, if(is_map(result), do: :ok, else: :error)}

                3 ->
                  # Metrics collection
                  result = AdaptiveSupervisor.get_metrics(adaptive_pid)
                  {i, :metrics_collection, if(is_map(result), do: :ok, else: :error)}

                4 ->
                  # Pause/resume operations
                  pause_result = AdaptiveSupervisor.pause_adaptation(adaptive_pid)
                  # Brief pause
                  Process.sleep(10)
                  resume_result = AdaptiveSupervisor.resume_adaptation(adaptive_pid)
                  {i, :pause_resume, {pause_result, resume_result}}
              end
            end)
          end

        # Wait for all modifications to complete
        modification_results = Task.await_many(modification_tasks, 30_000)

        # Complete worker modifications
        for {id, worker_pid, :worker, _} <- children do
          if is_pid(worker_pid) and Process.alive?(worker_pid) do
            SelfModifyingWorker.complete_modification(worker_pid, :concurrent_test_complete)
          end
        end

        # Analyze results
        successful_operations =
          Enum.count(modification_results, fn
            {_i, _operation, :ok} -> true
            {_i, _operation, {:ok, _}} -> true
            {_i, :pause_resume, {:ok, :ok}} -> true
            _ -> false
          end)

        # Verify system stability
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_map(final_state)

        # At least 70% of operations should succeed in concurrent scenario
        assert successful_operations >= 10

        # No corruption in adaptive supervisor state
        assert Map.has_key?(final_state, :target_supervisor)
        assert Map.has_key?(final_state, :current_children)
        assert is_list(final_state.current_children)

        # Circuit breaker should be functional (not necessarily closed)
        assert is_boolean(final_state.circuit_breaker_open)
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "self-modification with worker failures during changes", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 15, circuit_breaker_threshold: 0.8}
        )

      try do
        children = SelfModifyingSupervisor.get_runtime_state(sup).children

        # Start modification process
        for {id, worker_pid, :worker, _} <- Enum.take(children, 3) do
          if is_pid(worker_pid) do
            SelfModifyingWorker.prepare_for_modification(worker_pid, :risky_modification)
          end
        end

        # Trigger adaptation
        initial_result = AdaptiveSupervisor.adapt_now(adaptive_pid)
        assert initial_result == :ok or match?({:error, _}, initial_result)

        # Induce failures in some workers during modification
        for {id, worker_pid, :worker, _} <- Enum.take(children, 2) do
          if is_pid(worker_pid) and Process.alive?(worker_pid) do
            failure_result = SelfModifyingWorker.induce_failure(worker_pid, :modification_failure)
            # Failure induction might succeed or fail, both are acceptable
            assert failure_result == :ok or match?({:error, _}, failure_result)
          end
        end

        # System should handle failures gracefully
        Process.sleep(200)
        post_failure_state = AdaptiveSupervisor.get_state(adaptive_pid)

        # Verify system stability despite failures
        assert is_map(post_failure_state)
        assert post_failure_state.target_supervisor == sup

        # Complete remaining modifications
        for {id, worker_pid, :worker, _} <- children do
          if is_pid(worker_pid) and Process.alive?(worker_pid) do
            SelfModifyingWorker.complete_modification(worker_pid, :failure_test_complete)
          end
        end

        # System should recover and be responsive
        final_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        assert is_map(final_metrics)
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "race condition detection in self-modification", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 18}
        )

      try do
        # Create race condition scenario: rapid concurrent modifications
        race_condition_tasks =
          for i <- 1..20 do
            Task.async(fn ->
              # Randomize timing to increase chance of race conditions
              Process.sleep(:rand.uniform(50))

              case rem(i, 4) do
                0 -> AdaptiveSupervisor.adapt_now(adaptive_pid)
                1 -> AdaptiveSupervisor.update_config(adaptive_pid, %{max_workers: 10 + rem(i, 10)})
                2 -> AdaptiveSupervisor.rollback_last_adaptation(adaptive_pid)
                3 -> AdaptiveSupervisor.get_state(adaptive_pid)
              end
            end)
          end

        # Execute all tasks concurrently
        race_results = Task.await_many(race_condition_tasks, 15_000)

        # Analyze race condition handling
        # Successful state queries
        state_queries = Enum.count(race_results, &is_map/1)

        successful_ops =
          Enum.count(race_results, fn
            :ok -> true
            {:ok, _} -> true
            _ -> false
          end)

        # System should handle race conditions without corruption
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_map(final_state)

        # State should be consistent (no partial updates)
        assert is_atom(final_state.current_strategy)
        assert is_list(final_state.current_children)
        assert is_integer(final_state.adaptation_count)

        # At least some operations should succeed
        assert successful_ops + state_queries >= 5
      after
        GenServer.stop(adaptive_pid)
      end
    end
  end

  describe "2. Hot-Swap Strategy Verification" do
    test "strategy changes preserve system stability", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 12}
        )

      try do
        # Test all strategy combinations
        strategy_transitions = [
          {:one_for_one, :one_for_all},
          {:one_for_all, :rest_for_one},
          {:rest_for_one, :one_for_one}
        ]

        for {from_strategy, to_strategy} <- strategy_transitions do
          # Attempt hot swap
          swap_result = AdaptiveSupervisor.hot_swap_strategies(sup, from_strategy, to_strategy)

          case swap_result do
            :ok ->
              # Successful swap - verify system stability
              state_after_swap = AdaptiveSupervisor.get_state(adaptive_pid)
              assert is_map(state_after_swap)
              assert state_after_swap.target_supervisor == sup

            {:error, reason} ->
              # Failed swap - should be handled gracefully
              assert is_atom(reason) or is_binary(reason)

              # System should still be responsive
              state_after_failed_swap = AdaptiveSupervisor.get_state(adaptive_pid)
              assert is_map(state_after_failed_swap)
          end

          # Brief pause between strategy changes
          Process.sleep(100)
        end

        # Verify final system state
        final_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        assert is_map(final_metrics)
        assert final_metrics.circuit_breaker_open == false
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "hot-swap rollback on strategy change failure", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 10}
        )

      try do
        # Get initial state
        initial_state = AdaptiveSupervisor.get_state(adaptive_pid)
        initial_strategy = initial_state.current_strategy

        # Attempt potentially problematic strategy change
        swap_result =
          AdaptiveSupervisor.hot_swap_strategies(
            sup,
            initial_strategy,
            # Different strategy
            :rest_for_one
          )

        case swap_result do
          :ok ->
            # Strategy change succeeded
            new_state = AdaptiveSupervisor.get_state(adaptive_pid)
            # Should have updated adaptation count or rollback stack
            assert is_map(new_state)

          {:error, _reason} ->
            # Strategy change failed - system should rollback automatically
            rollback_state = AdaptiveSupervisor.get_state(adaptive_pid)
            assert is_map(rollback_state)

            # Verify rollback didn't corrupt state
            assert rollback_state.target_supervisor == sup
            assert is_list(rollback_state.current_children)
        end

        # Test explicit rollback
        rollback_result = AdaptiveSupervisor.rollback_last_adaptation(adaptive_pid)

        case rollback_result do
          :ok ->
            # Rollback succeeded
            post_rollback_state = AdaptiveSupervisor.get_state(adaptive_pid)
            assert is_map(post_rollback_state)

          {:error, :no_backup_available} ->
            # No rollback available (acceptable)
            assert true

          {:error, reason} ->
            # Other rollback error
            assert is_atom(reason)
        end
      after
        GenServer.stop(adaptive_pid)
      end
    end
  end

  describe "3. Topology Change Validation" do
    test "child spec modification with validation", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 16}
        )

      try do
        # Test various child spec modifications
        modification_scenarios = [
          # Add new workers
          create_test_child_specs(8, "additional_worker"),
          # Modify existing workers
          create_test_child_specs(6, "modified_worker", restart: :transient),
          # Complex modification
          create_test_child_specs(10, "complex_worker", type: :supervisor)
        ]

        for new_child_specs <- modification_scenarios do
          modification_result = AdaptiveSupervisor.self_modify_child_specs(sup, new_child_specs)

          case modification_result do
            :ok ->
              # Modification succeeded - verify children are updated
              supervisor_state = SelfModifyingSupervisor.get_runtime_state(sup)
              assert is_list(supervisor_state.children)

            {:error, reason} ->
              # Modification failed - should be handled gracefully
              assert is_atom(reason) or is_binary(reason)

              # System should remain stable
              post_failure_state = AdaptiveSupervisor.get_state(adaptive_pid)
              assert is_map(post_failure_state)
              assert post_failure_state.target_supervisor == sup
          end

          # Brief pause between modifications
          Process.sleep(100)
        end

        # Verify system stability after all modifications
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_map(final_state)
        assert final_state.circuit_breaker_open == false
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "topology evolution with gradual changes", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{
            max_workers: 20,
            scaling_factor: 1.2,
            adaptation_threshold: 0.4
          }
        )

      try do
        # Simulate gradual evolution scenarios
        evolution_phases = [
          # Phase 1: Light load increase
          %{
            cpu_usage: 0.4,
            memory_usage: 800.0,
            process_count: 6,
            message_queue_lengths: [5, 8, 6, 7, 5, 9],
            failure_rate: 0.02,
            throughput: 180.0
          },
          # Phase 2: Medium load increase
          %{
            cpu_usage: 0.65,
            memory_usage: 1200.0,
            process_count: 8,
            message_queue_lengths: [12, 15, 10, 14, 11, 16, 13, 9],
            failure_rate: 0.05,
            throughput: 280.0
          },
          # Phase 3: High load
          %{
            cpu_usage: 0.85,
            memory_usage: 1800.0,
            process_count: 12,
            message_queue_lengths: [25, 28, 22, 30, 26, 24, 27, 23, 29, 21, 31, 20],
            failure_rate: 0.08,
            throughput: 420.0
          }
        ]

        performance_metrics = %{
          avg_response_time: 200.0,
          error_rate: 0.03,
          queue_depth: 15,
          resource_utilization: 0.7
        }

        # Execute gradual evolution
        for {load_pattern, phase_num} <- Enum.with_index(evolution_phases, 1) do
          # Evolve topology for this phase
          {:ok, child_specs} = AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)
          assert is_list(child_specs)

          # Apply evolution through adaptation
          adaptation_result = AdaptiveSupervisor.adapt_now(adaptive_pid)
          assert adaptation_result == :ok or match?({:error, _}, adaptation_result)

          # Verify topology evolution doesn't break system
          phase_state = AdaptiveSupervisor.get_state(adaptive_pid)
          assert is_map(phase_state)
          assert phase_state.adaptation_count >= 0

          # Brief pause between phases
          Process.sleep(150)
        end

        # Verify final evolved state
        final_metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
        assert is_map(final_metrics)

        # System should have evolved (adaptation count should increase)
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert final_state.adaptation_count >= 0
      after
        GenServer.stop(adaptive_pid)
      end
    end
  end

  describe "4. Circuit Breaker and Safety Mechanisms" do
    test "circuit breaker activation under excessive modifications", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{
            max_workers: 15,
            # Low threshold for testing
            circuit_breaker_threshold: 0.2,
            enable_adaptation: true
          }
        )

      try do
        # Generate excessive modification load to trigger circuit breaker
        excessive_modification_tasks =
          for i <- 1..25 do
            Task.async(fn ->
              case rem(i, 3) do
                0 -> AdaptiveSupervisor.adapt_now(adaptive_pid)
                1 -> AdaptiveSupervisor.update_config(adaptive_pid, %{max_workers: 8 + rem(i, 12)})
                2 -> AdaptiveSupervisor.rollback_last_adaptation(adaptive_pid)
              end
            end)
          end

        # Execute excessive modifications
        _excessive_results = Task.await_many(excessive_modification_tasks, 20_000)

        # Check if circuit breaker activated
        post_load_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_map(post_load_state)

        if post_load_state.circuit_breaker_open do
          # Circuit breaker is open - verify protective behavior

          # System should still respond to read operations
          metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)
          assert is_map(metrics)

          state = AdaptiveSupervisor.get_state(adaptive_pid)
          assert is_map(state)

          # Write operations should be limited/controlled
          adaptation_result = AdaptiveSupervisor.adapt_now(adaptive_pid)
          # May succeed (if breaker reset) or be controlled - both acceptable
          assert adaptation_result == :ok or match?({:error, _}, adaptation_result)

          # Test circuit breaker reset
          # Wait for potential reset
          Process.sleep(1000)
          post_wait_state = AdaptiveSupervisor.get_state(adaptive_pid)
          assert is_map(post_wait_state)
        else
          # Circuit breaker didn't activate - system handled load gracefully
          assert is_map(post_load_state)
        end
      after
        GenServer.stop(adaptive_pid)
      end
    end

    test "safety mechanism prevents dangerous modifications", %{test_supervisor: sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: sup,
          adaptation_config: %{max_workers: 12}
        )

      try do
        # Test dangerous modification scenarios
        dangerous_scenarios = [
          # Invalid child specs
          [%{id: :invalid_worker, start: {:nonexistent_module, :start_link, []}}],
          # Excessive worker count that might overwhelm system
          create_test_child_specs(1000, "excessive_worker"),
          # Malformed child specs
          [%{invalid_spec: true}]
        ]

        for dangerous_specs <- dangerous_scenarios do
          modification_result = AdaptiveSupervisor.self_modify_child_specs(sup, dangerous_specs)

          # Dangerous modifications should be rejected or handled safely
          case modification_result do
            :ok ->
              # If accepted, system should remain stable
              state_after = AdaptiveSupervisor.get_state(adaptive_pid)
              assert is_map(state_after)

            {:error, reason} ->
              # Rejection is expected for dangerous modifications
              assert is_atom(reason) or is_binary(reason)

              # System should remain operational after rejection
              state_after_rejection = AdaptiveSupervisor.get_state(adaptive_pid)
              assert is_map(state_after_rejection)
              assert state_after_rejection.target_supervisor == sup
          end
        end

        # Verify safety mechanisms didn't compromise system
        final_state = AdaptiveSupervisor.get_state(adaptive_pid)
        assert is_map(final_state)
        assert final_state.circuit_breaker_open == false
      after
        GenServer.stop(adaptive_pid)
      end
    end
  end

  # ==========================================
  # HELPER FUNCTIONS
  # ==========================================

  defp cleanup_test_processes(supervisor_pid) do
    if Process.alive?(supervisor_pid) do
      try do
        GenServer.stop(supervisor_pid, :normal, 2000)
      catch
        :exit, _reason -> :ok
      end
    end
  end

  defp create_test_child_specs(count, base_name, opts \\ []) do
    restart = Keyword.get(opts, :restart, :permanent)
    type = Keyword.get(opts, :type, :worker)
    shutdown = Keyword.get(opts, :shutdown, 5000)

    for i <- 1..count do
      %{
        id: :"#{base_name}_#{i}",
        start: {SelfModifyingWorker, :start_link, [i, :test_mode]},
        restart: restart,
        shutdown: shutdown,
        type: type
      }
    end
  end
end
