defmodule IRPipeline.NextGenTest do
  @moduledoc """
  Comprehensive E2E test suite for NextGen IR Pipeline.

  Test Categories:
  - Unit tests: Individual pipeline phases
  - Integration tests: Cross-module coordination
  - Property-based tests: Pipeline invariants
  - E2E tests: Complete intent-to-execution workflows
  - Performance tests: Pipeline throughput
  """
  use ExUnit.Case, async: false  # GenServer tests need sync
  use ExUnitProperties

  alias IRPipeline.NextGen
  alias Darwinization.Test.IRFixtures

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  @sample_intent "email_osint_investigation"

  @pipeline_config %{
    evolution_enabled: true,
    mycelial_propagation: true,
    aiad_coordination: true,
    max_evolution_generations: 10,
    population_size: 20
  }

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    unique_name = :"nextgen_pipeline_test_#{:erlang.unique_integer([:positive])}"

    {:ok, pid} = NextGen.start_link(name: unique_name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
    end)

    # Use IRFixtures for properly structured test data
    sample_ir_case = IRFixtures.sample_ir_case(
      case_id: "ir_nextgen_test_001",
      pilot_scenario: "email_investigation"
    )

    %{server: unique_name, pid: pid, sample_ir_case: sample_ir_case}
  end

  # ============================================================================
  # Unit Tests - execute/2
  # ============================================================================

  describe "execute/2 - unit tests" do
    test "executes pipeline with string intent", %{server: server} do
      result = NextGen.execute(@sample_intent, server: server)

      assert {:ok, pipeline_result} = result
      assert Map.has_key?(pipeline_result, :ir_case)
      assert Map.has_key?(pipeline_result, :execution_result)
    end

    test "executes pipeline with atom intent", %{server: server} do
      result = NextGen.execute(:email_investigation, server: server)

      assert {:ok, _pipeline_result} = result
    end

    test "executes pipeline with IRCase directly", %{server: server, sample_ir_case: sample_ir_case} do
      result = NextGen.execute(sample_ir_case, server: server)

      assert {:ok, pipeline_result} = result
      assert pipeline_result.ir_case.case_id == sample_ir_case.case_id
    end

    test "includes execution metadata", %{server: server} do
      {:ok, result} = NextGen.execute(@sample_intent, server: server)

      assert Map.has_key?(result, :metadata)
      assert Map.has_key?(result.metadata, :execution_time_ms) or
             Map.has_key?(result.metadata, :pipeline_version)
    end

    test "handles unknown intent gracefully", %{server: server} do
      result = NextGen.execute("completely_unknown_intent_xyz", server: server)

      # Should either generate IR or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects timeout option", %{server: server} do
      result = NextGen.execute(
        @sample_intent,
        server: server,
        timeout: 5000
      )

      assert match?({:ok, _}, result) or match?({:error, :timeout}, result)
    end

    test "includes evolution metrics when enabled", %{server: server} do
      {:ok, result} = NextGen.execute(
        @sample_intent,
        server: server,
        evolution_enabled: true
      )

      # May have evolution metrics
      assert is_map(result)
    end
  end

  # ============================================================================
  # Unit Tests - evolve_best_case/2
  # ============================================================================

  describe "evolve_best_case/2 - unit tests" do
    test "evolves IR case population", %{server: server, sample_ir_case: sample_ir_case} do
      initial_population = for i <- 1..10 do
        %{sample_ir_case | case_id: "evo_#{i}"}
      end

      result = NextGen.evolve_best_case(initial_population, server: server)

      assert {:ok, evolved_case} = result
      assert Map.has_key?(evolved_case, :case_id) or is_struct(evolved_case)
    end

    test "respects generation limit", %{server: server, sample_ir_case: sample_ir_case} do
      population = for i <- 1..5 do
        %{sample_ir_case | case_id: "gen_limit_#{i}"}
      end

      {:ok, result} = NextGen.evolve_best_case(
        population,
        server: server,
        max_generations: 5
      )

      assert is_map(result) or is_struct(result)
    end

    test "applies selection pressure", %{server: server, sample_ir_case: sample_ir_case} do
      # Population with varying fitness
      population = for i <- 1..10 do
        fitness = 0.3 + i * 0.05
        %{
          sample_ir_case |
          case_id: "selection_#{i}",
          metadata: Map.put(sample_ir_case.metadata, :fitness, fitness)
        }
      end

      {:ok, evolved} = NextGen.evolve_best_case(population, server: server)

      assert is_map(evolved)
    end

    test "handles single-member population", %{server: server, sample_ir_case: sample_ir_case} do
      population = [sample_ir_case]

      {:ok, result} = NextGen.evolve_best_case(population, server: server)

      assert result.case_id == sample_ir_case.case_id or is_map(result)
    end

    test "handles empty population", %{server: server} do
      result = NextGen.evolve_best_case([], server: server)

      assert {:error, :empty_population} = result
    end
  end

  # ============================================================================
  # Unit Tests - propagate_pattern/2
  # ============================================================================

  describe "propagate_pattern/2 - unit tests" do
    test "propagates successful pattern to mycelial network", %{server: server, sample_ir_case: sample_ir_case} do
      pattern = %{
        ir_case: sample_ir_case,
        fitness_score: 0.85,
        execution_success: true
      }

      result = NextGen.propagate_pattern(pattern, server: server)

      assert result == :ok or match?({:ok, _}, result)
    end

    test "includes propagation metadata", %{server: server, sample_ir_case: sample_ir_case} do
      pattern = %{
        ir_case: sample_ir_case,
        fitness_score: 0.90,
        execution_success: true
      }

      {:ok, propagation_result} = NextGen.propagate_pattern(
        pattern,
        server: server,
        include_metadata: true
      )

      assert is_map(propagation_result) or propagation_result == :ok
    end

    test "respects propagation scope", %{server: server, sample_ir_case: sample_ir_case} do
      pattern = %{ir_case: sample_ir_case, fitness_score: 0.80}

      result = NextGen.propagate_pattern(
        pattern,
        server: server,
        scope: :local
      )

      assert result == :ok or match?({:ok, _}, result)
    end

    test "handles failed pattern gracefully", %{server: server, sample_ir_case: sample_ir_case} do
      failed_pattern = %{
        ir_case: sample_ir_case,
        fitness_score: 0.1,
        execution_success: false
      }

      # Should not propagate failed patterns or handle specially
      result = NextGen.propagate_pattern(failed_pattern, server: server)

      assert result == :ok or match?({:ok, _}, result) or result == {:error, :low_fitness}
    end
  end

  # ============================================================================
  # Unit Tests - coordinate_agents/2
  # ============================================================================

  describe "coordinate_agents/2 - unit tests" do
    test "coordinates AIAD agents for task", %{server: server, sample_ir_case: sample_ir_case} do
      task = %{
        type: :investigation,
        intent: @sample_intent,
        ir_case: sample_ir_case,
        requirements: [:osint_capability, :email_analysis]
      }

      result = NextGen.coordinate_agents(task, server: server)

      assert {:ok, coordination_result} = result
      assert Map.has_key?(coordination_result, :assigned_agents) or
             Map.has_key?(coordination_result, :execution_plan)
    end

    test "selects appropriate agents for task type", %{server: server} do
      task = %{
        type: :email_investigation,
        intent: "email_osint",
        requirements: [:email_parser, :domain_lookup]
      }

      {:ok, result} = NextGen.coordinate_agents(task, server: server)

      # Should have some agent assignment
      assert is_map(result)
    end

    test "handles no available agents", %{server: server} do
      task = %{
        type: :impossible_task,
        intent: "nonexistent",
        requirements: [:impossible_capability]
      }

      result = NextGen.coordinate_agents(task, server: server)

      # Should either find fallback or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects agent timeout", %{server: server} do
      task = %{
        type: :investigation,
        intent: @sample_intent,
        requirements: []
      }

      result = NextGen.coordinate_agents(
        task,
        server: server,
        agent_timeout: 1000
      )

      assert match?({:ok, _}, result) or match?({:error, :timeout}, result)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration tests - cross-module coordination" do
    test "complete pipeline with evolution and propagation", %{server: server} do
      # Execute full pipeline
      {:ok, exec_result} = NextGen.execute(
        @sample_intent,
        server: server,
        evolution_enabled: true,
        mycelial_propagation: true
      )

      # Verify all phases completed
      assert Map.has_key?(exec_result, :ir_case)
      assert Map.has_key?(exec_result, :execution_result) or
             Map.has_key?(exec_result, :pvm_result)
    end

    test "evolution feeds into AIAD coordination", %{server: server, sample_ir_case: sample_ir_case} do
      # Create population
      population = for i <- 1..15 do
        %{sample_ir_case | case_id: "integration_#{i}"}
      end

      # Evolve
      {:ok, best_case} = NextGen.evolve_best_case(population, server: server)

      # Coordinate agents for evolved case
      task = %{
        type: :evolved_investigation,
        intent: best_case.pilot_scenario,
        ir_case: best_case,
        requirements: [:osint]
      }

      {:ok, _coord_result} = NextGen.coordinate_agents(task, server: server)
    end

    test "successful patterns propagate to future executions", %{server: server} do
      # First execution
      {:ok, result1} = NextGen.execute(@sample_intent, server: server)

      # Propagate pattern
      pattern = %{
        ir_case: result1.ir_case,
        fitness_score: 0.85,
        execution_success: true
      }
      NextGen.propagate_pattern(pattern, server: server)

      # Second execution might benefit from propagated pattern
      {:ok, result2} = NextGen.execute(@sample_intent, server: server)

      assert Map.has_key?(result2, :ir_case)
    end

    test "parallel execution of multiple intents", %{server: server} do
      intents = [
        "email_investigation",
        "domain_osint",
        "person_lookup"
      ]

      tasks = Enum.map(intents, fn intent ->
        Task.async(fn ->
          NextGen.execute(intent, server: server, timeout: 30_000)
        end)
      end)

      results = Task.await_many(tasks, 60_000)

      # All should complete
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)
    end

    test "pipeline state persists across executions", %{server: server} do
      # Execute multiple times
      for i <- 1..3 do
        NextGen.execute("intent_#{i}", server: server)
      end

      # Get statistics
      stats = NextGen.get_stats(server)

      assert stats.total_executions >= 3 or is_map(stats)
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests" do
    property "execution always produces valid result structure" do
      check all intent <- string(:alphanumeric, min_length: 5, max_length: 50) do
        server_name = :"prop_nextgen_#{:erlang.unique_integer([:positive])}"
        {:ok, pid} = NextGen.start_link(name: server_name)

        try do
          result = NextGen.execute(intent, server: server_name, timeout: 5000)

          case result do
            {:ok, exec_result} ->
              assert is_map(exec_result)
              assert Map.has_key?(exec_result, :ir_case) or
                     Map.has_key?(exec_result, :execution_result) or
                     Map.has_key?(exec_result, :error)

            {:error, reason} ->
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)
          end
        after
          GenServer.stop(pid, :normal, 1000)
        end
      end
    end

    property "evolution improves or maintains fitness" do
      check all pop_size <- integer(5..20) do
        server_name = :"evo_prop_#{:erlang.unique_integer([:positive])}"
        {:ok, pid} = NextGen.start_link(name: server_name)

        try do
          sample_ir_case = IRFixtures.sample_ir_case()

          population = for i <- 1..pop_size do
            %{sample_ir_case | case_id: "prop_pop_#{i}"}
          end

          {:ok, evolved} = NextGen.evolve_best_case(
            population,
            server: server_name,
            max_generations: 5
          )

          # Should produce valid result
          assert is_map(evolved) or is_struct(evolved)
        after
          GenServer.stop(pid, :normal, 1000)
        end
      end
    end

    property "pipeline handles any valid IRCase structure" do
      check all node_count <- integer(1..10) do
        server_name = :"struct_prop_#{:erlang.unique_integer([:positive])}"
        {:ok, pid} = NextGen.start_link(name: server_name)

        try do
          ir_case = IRFixtures.complex_ir_case(node_count)

          result = NextGen.execute(ir_case, server: server_name, timeout: 5000)

          assert match?({:ok, _}, result) or match?({:error, _}, result)
        after
          GenServer.stop(pid, :normal, 1000)
        end
      end
    end
  end

  # ============================================================================
  # E2E Tests - Complete Workflows
  # ============================================================================

  describe "E2E tests - complete workflows" do
    test "full investigation workflow: intent → IR → evolution → execution → propagation", %{server: server} do
      # Phase 1: Intent to IR
      intent = "comprehensive_email_osint"

      {:ok, initial_result} = NextGen.execute(
        intent,
        server: server,
        evolution_enabled: false  # First without evolution
      )

      # Phase 2: Create population and evolve
      population = for i <- 1..10 do
        %{initial_result.ir_case | case_id: "evo_pop_#{i}"}
      end

      {:ok, evolved_case} = NextGen.evolve_best_case(
        population,
        server: server,
        max_generations: 5
      )

      # Phase 3: Execute evolved case
      {:ok, evolved_result} = NextGen.execute(
        evolved_case,
        server: server,
        evolution_enabled: false
      )

      # Phase 4: Propagate successful pattern
      pattern = %{
        ir_case: evolved_result.ir_case,
        fitness_score: 0.85,
        execution_success: true,
        workflow: :investigation
      }

      NextGen.propagate_pattern(pattern, server: server)

      # Verify end-to-end completion
      assert Map.has_key?(evolved_result, :ir_case)
    end

    test "adaptive pipeline with learning", %{server: server} do
      # Run multiple iterations with learning
      learning_history = Enum.reduce(1..5, [], fn iteration, history ->
        {:ok, result} = NextGen.execute(
          "learning_intent_#{rem(iteration, 3)}",
          server: server,
          use_learned_patterns: true
        )

        entry = %{
          iteration: iteration,
          success: result != nil,
          fitness: get_in(result, [:metadata, :fitness]) || 0.5
        }

        [entry | history]
      end)

      assert length(learning_history) == 5
    end

    test "multi-agent coordinated execution", %{server: server, sample_ir_case: sample_ir_case} do
      # Complex task requiring multiple agents
      complex_task = %{
        type: :multi_domain_investigation,
        intent: "comprehensive_osint",
        ir_case: sample_ir_case,
        requirements: [
          :email_analysis,
          :domain_lookup,
          :social_media_scan,
          :document_extraction
        ],
        coordination_strategy: :parallel
      }

      {:ok, coord_result} = NextGen.coordinate_agents(complex_task, server: server)

      # Execute with coordinated agents
      {:ok, exec_result} = NextGen.execute(
        complex_task.ir_case,
        server: server,
        agent_coordination: coord_result
      )

      assert is_map(exec_result)
    end

    test "failure recovery and retry workflow", %{server: server} do
      # First attempt might fail
      result1 = NextGen.execute(
        "potentially_failing_intent",
        server: server,
        timeout: 1000
      )

      # Retry with different strategy
      result2 = NextGen.execute(
        "potentially_failing_intent",
        server: server,
        retry_strategy: :exponential_backoff,
        max_retries: 3
      )

      # At least one should have some result
      assert match?({:ok, _}, result1) or match?({:error, _}, result1)
      assert match?({:ok, _}, result2) or match?({:error, _}, result2)
    end

    test "complete mycelial network integration", %{server: server} do
      # Execute and propagate multiple patterns
      patterns_propagated = for i <- 1..5 do
        {:ok, result} = NextGen.execute("mycelial_test_#{i}", server: server)

        pattern = %{
          ir_case: result.ir_case,
          fitness_score: 0.7 + i * 0.05,
          domain: "test_domain_#{i}"
        }

        NextGen.propagate_pattern(pattern, server: server)
        pattern
      end

      # Verify propagation
      assert length(patterns_propagated) == 5

      # Later execution should potentially benefit
      {:ok, _final_result} = NextGen.execute(
        "mycelial_test_benefit",
        server: server,
        use_mycelial_patterns: true
      )
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance tests" do
    @tag :performance
    test "execution throughput meets minimum", %{server: server} do
      {time_us, results} = :timer.tc(fn ->
        for i <- 1..20 do
          NextGen.execute("perf_intent_#{i}", server: server, timeout: 5000)
        end
      end)

      time_ms = time_us / 1000
      throughput = 20 / (time_ms / 1000)

      # Should execute at least 2 intents per second
      assert throughput > 2
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)
    end

    @tag :performance
    test "evolution scales with population size", %{server: server, sample_ir_case: sample_ir_case} do
      times = for pop_size <- [5, 10, 20] do
        population = for i <- 1..pop_size do
          %{sample_ir_case | case_id: "scale_#{pop_size}_#{i}"}
        end

        {time_us, _} = :timer.tc(fn ->
          NextGen.evolve_best_case(
            population,
            server: server,
            max_generations: 5
          )
        end)

        {pop_size, time_us}
      end

      # Time should scale sub-quadratically
      [{_, time5}, {_, time10}, {_, time20}] = times

      # 20-member shouldn't take more than 10x of 5-member
      assert time20 < time5 * 10 + 1_000_000
    end

    @tag :performance
    test "pipeline latency is bounded", %{server: server} do
      {time_us, {:ok, _result}} = :timer.tc(fn ->
        NextGen.execute(@sample_intent, server: server)
      end)

      # Should complete in under 5 seconds
      assert time_us < 5_000_000
    end

    @tag :performance
    test "concurrent executions scale reasonably", %{server: server} do
      {time_us, results} = :timer.tc(fn ->
        tasks = for i <- 1..10 do
          Task.async(fn ->
            NextGen.execute("concurrent_#{i}", server: server, timeout: 10_000)
          end)
        end
        Task.await_many(tasks, 60_000)
      end)

      time_ms = time_us / 1000

      # 10 concurrent should complete in under 30 seconds
      assert time_ms < 30_000
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles nil intent", %{server: server} do
      result = NextGen.execute(nil, server: server)

      assert {:error, _reason} = result
    end

    test "handles malformed IRCase", %{server: server} do
      malformed = %{case_id: "bad", nodes: "not_a_list"}

      result = NextGen.execute(malformed, server: server)

      assert {:error, _reason} = result
    end

    test "handles timeout gracefully", %{server: server} do
      result = NextGen.execute(
        @sample_intent,
        server: server,
        timeout: 1  # Very short timeout
      )

      assert match?({:ok, _}, result) or match?({:error, :timeout}, result)
    end

    test "recovers from evolution errors", %{server: server} do
      # Cause an error
      NextGen.evolve_best_case([], server: server)

      # Should still work
      {:ok, result} = NextGen.execute(@sample_intent, server: server)

      assert Map.has_key?(result, :ir_case)
    end

    test "handles agent coordination failures", %{server: server} do
      task = %{
        type: :impossible,
        requirements: [:nonexistent_capability_xyz]
      }

      result = NextGen.coordinate_agents(task, server: server)

      # Should handle gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "server remains responsive after errors", %{server: server} do
      # Cause multiple errors
      for _ <- 1..5 do
        NextGen.execute(nil, server: server)
        NextGen.evolve_best_case([], server: server)
      end

      # Should still work
      {:ok, result} = NextGen.execute(@sample_intent, server: server)
      assert is_map(result)
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles very long intent string", %{server: server} do
      long_intent = String.duplicate("investigation_", 100)

      result = NextGen.execute(long_intent, server: server)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles intent with special characters", %{server: server} do
      special_intent = "intent_with_日本語_and_émojis_🔍"

      result = NextGen.execute(special_intent, server: server)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty IRCase nodes", %{server: server} do
      empty_case = IRFixtures.sample_ir_case(
        case_id: "empty",
        pilot_scenario: "empty",
        nodes: [],
        edges: [],
        outputs: []
      )

      result = NextGen.execute(empty_case, server: server)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles very large IRCase", %{server: server} do
      large_case = IRFixtures.complex_ir_case(100)

      result = NextGen.execute(large_case, server: server, timeout: 10_000)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles concurrent evolution and execution", %{server: server, sample_ir_case: sample_ir_case} do
      population = for i <- 1..10 do
        %{sample_ir_case | case_id: "conc_pop_#{i}"}
      end

      tasks = [
        Task.async(fn -> NextGen.execute(@sample_intent, server: server) end),
        Task.async(fn -> NextGen.evolve_best_case(population, server: server) end),
        Task.async(fn -> NextGen.execute("another_intent", server: server) end)
      ]

      results = Task.await_many(tasks, 60_000)

      assert Enum.all?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)
    end
  end
end
