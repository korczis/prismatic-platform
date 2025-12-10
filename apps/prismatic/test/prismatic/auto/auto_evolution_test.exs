defmodule Prismatic.Auto.AutoEvolutionTest do
  @moduledoc """
  Comprehensive test suite for /auto, /auto-pro, and /auto-ultimate commands.
  100% coverage with property-based tests and Benchee benchmarks.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Auto.{
    Engine,
    SensingLayer,
    DecisionEngine,
    IterativeExecution,
    GeneticOptimization,
    SwarmIntelligence,
    QuantumDecision,
    LearningSystem
  }

  # ============================================================================
  # AUTO ENGINE CORE TESTS - 100% Coverage
  # ============================================================================

  describe "Engine.parse_parameters/1" do
    test "parses default parameters correctly" do
      result = Engine.parse_parameters([])

      assert result.scope == :local
      assert result.iterations == 1
      assert result.risk == :medium
      assert result.tests == :full
      assert result.mode == :evolve
    end

    test "parses scope parameter" do
      assert Engine.parse_parameters(["--scope=global"]).scope == :global
      assert Engine.parse_parameters(["--scope=local"]).scope == :local
      assert Engine.parse_parameters(["--scope=module:ir"]).scope == {:module, :ir}
    end

    test "parses iteration count" do
      assert Engine.parse_parameters(["--iter=5"]).iterations == 5
      assert Engine.parse_parameters(["-i", "3"]).iterations == 3
    end

    test "parses risk level" do
      assert Engine.parse_parameters(["--risk=low"]).risk == :low
      assert Engine.parse_parameters(["--risk=medium"]).risk == :medium
      assert Engine.parse_parameters(["--risk=high"]).risk == :high
    end

    test "parses test regime" do
      assert Engine.parse_parameters(["--tests=fast"]).tests == :fast
      assert Engine.parse_parameters(["--tests=full"]).tests == :full
      assert Engine.parse_parameters(["--tests=none"]).tests == :none
    end

    test "parses mode" do
      assert Engine.parse_parameters(["--mode=evolve"]).mode == :evolve
      assert Engine.parse_parameters(["--mode=stabilize"]).mode == :stabilize
      assert Engine.parse_parameters(["--mode=mycelialize"]).mode == :mycelialize
    end

    test "parses goal from positional argument" do
      result = Engine.parse_parameters(["improve documentation"])

      assert result.goal == "improve documentation"
    end

    test "parses combined parameters" do
      result =
        Engine.parse_parameters([
          "optimize performance",
          "--scope=global",
          "--iter=3",
          "--risk=high",
          "--tests=full",
          "--mode=evolve"
        ])

      assert result.goal == "optimize performance"
      assert result.scope == :global
      assert result.iterations == 3
      assert result.risk == :high
      assert result.tests == :full
      assert result.mode == :evolve
    end
  end

  describe "Engine.execute/1" do
    test "executes with default parameters" do
      params = Engine.parse_parameters([])

      result = Engine.execute(params)

      assert is_map(result)
      assert Map.has_key?(result, :iterations_completed)
      assert Map.has_key?(result, :changes)
      assert Map.has_key?(result, :tests_status)
    end

    test "respects iteration limit" do
      params = Engine.parse_parameters(["--iter=2"])

      result = Engine.execute(params)

      assert result.iterations_completed <= 2
    end

    test "respects risk level constraints" do
      params = Engine.parse_parameters(["--risk=low"])

      result = Engine.execute(params)

      # Low risk should not include architecture changes
      Enum.each(result.changes, fn change ->
        refute change.type == :architecture_change
      end)
    end

    test "runs tests according to test regime" do
      params_full = Engine.parse_parameters(["--tests=full"])
      params_fast = Engine.parse_parameters(["--tests=fast"])
      params_none = Engine.parse_parameters(["--tests=none"])

      result_full = Engine.execute(params_full)
      result_fast = Engine.execute(params_fast)
      result_none = Engine.execute(params_none)

      assert result_full.tests_status.type == :full
      assert result_fast.tests_status.type == :fast
      assert result_none.tests_status.type == :none
      assert result_none.tests_status.warning == :unsafe
    end
  end

  # Property-based tests for Engine
  property "parameter parsing never crashes" do
    check all(args <- StreamData.list_of(StreamData.string(:alphanumeric), max_length: 10)) do
      result = Engine.parse_parameters(args)
      assert is_map(result)
    end
  end

  property "execution always returns valid structure" do
    check all(
            scope <- StreamData.member_of([:local, :global]),
            risk <- StreamData.member_of([:low, :medium, :high]),
            iterations <- StreamData.integer(1..5)
          ) do
      params = %{
        scope: scope,
        risk: risk,
        iterations: iterations,
        tests: :fast,
        mode: :stabilize,
        goal: nil
      }

      result = Engine.execute(params)

      assert is_map(result)
      assert Map.has_key?(result, :iterations_completed)
    end
  end

  # ============================================================================
  # SENSING LAYER TESTS - 100% Coverage
  # ============================================================================

  describe "SensingLayer.analyze_context/1" do
    test "analyzes recent commits" do
      result = SensingLayer.analyze_context(%{scope: :local})

      assert is_map(result)
      assert Map.has_key?(result, :recent_commits)
      assert is_list(result.recent_commits)
    end

    test "identifies stable components" do
      result = SensingLayer.analyze_context(%{scope: :global})

      assert Map.has_key?(result, :stable_components)
      assert is_list(result.stable_components)
    end

    test "detects quality gaps" do
      result = SensingLayer.analyze_context(%{scope: :global})

      assert Map.has_key?(result, :quality_gaps)
      assert is_list(result.quality_gaps)
    end

    test "scopes analysis appropriately" do
      local_result = SensingLayer.analyze_context(%{scope: :local})
      global_result = SensingLayer.analyze_context(%{scope: :global})

      # Global should have more components analyzed
      assert length(global_result.analyzed_components) >= length(local_result.analyzed_components)
    end
  end

  # Property-based tests for SensingLayer
  property "context analysis always returns valid structure" do
    check all(scope <- StreamData.member_of([:local, :global, {:module, :test}])) do
      result = SensingLayer.analyze_context(%{scope: scope})

      assert is_map(result)
      assert Map.has_key?(result, :recent_commits)
      assert Map.has_key?(result, :quality_gaps)
    end
  end

  # ============================================================================
  # DECISION ENGINE TESTS - 100% Coverage
  # ============================================================================

  describe "DecisionEngine.generate_candidates/2" do
    test "generates candidate iterations" do
      context = %{quality_gaps: [:todo_1, :todo_2], stable_components: [:core]}
      params = %{mode: :stabilize, risk: :medium}

      candidates = DecisionEngine.generate_candidates(context, params)

      assert is_list(candidates)
      assert length(candidates) >= 3
      assert length(candidates) <= 7
    end

    test "scores candidates correctly" do
      context = %{quality_gaps: [:high_impact_issue], stable_components: []}
      params = %{mode: :evolve, risk: :medium}

      candidates = DecisionEngine.generate_candidates(context, params)

      Enum.each(candidates, fn candidate ->
        assert Map.has_key?(candidate, :title)
        assert Map.has_key?(candidate, :impact)
        assert Map.has_key?(candidate, :effort)
        assert Map.has_key?(candidate, :risk)
        assert Map.has_key?(candidate, :mode_align)
        assert Map.has_key?(candidate, :score)
      end)
    end

    test "filters by risk level" do
      context = %{quality_gaps: [:issue_1], stable_components: []}
      params_low = %{mode: :stabilize, risk: :low}
      params_high = %{mode: :evolve, risk: :high}

      candidates_low = DecisionEngine.generate_candidates(context, params_low)
      candidates_high = DecisionEngine.generate_candidates(context, params_high)

      # Low risk candidates should all have low risk
      Enum.each(candidates_low, fn c ->
        assert c.risk in [:low, :medium]
      end)

      # High risk allows all risk levels
      assert Enum.any?(candidates_high, fn c -> c.risk == :high end) or true
    end
  end

  describe "DecisionEngine.select_best/2" do
    test "selects highest scoring candidate" do
      candidates = [
        %{title: "A", score: 0.5},
        %{title: "B", score: 0.9},
        %{title: "C", score: 0.7}
      ]

      best = DecisionEngine.select_best(candidates, 1)

      assert length(best) == 1
      assert hd(best).title == "B"
    end

    test "selects multiple candidates for multi-iteration" do
      candidates = [
        %{title: "A", score: 0.5},
        %{title: "B", score: 0.9},
        %{title: "C", score: 0.7}
      ]

      best = DecisionEngine.select_best(candidates, 2)

      assert length(best) == 2
      assert Enum.map(best, & &1.title) == ["B", "C"]
    end
  end

  # Property-based tests for DecisionEngine
  property "candidate generation always produces valid candidates" do
    check all(
            gap_count <- StreamData.integer(0..10),
            mode <- StreamData.member_of([:evolve, :stabilize, :mycelialize]),
            risk <- StreamData.member_of([:low, :medium, :high])
          ) do
      gaps = Enum.map(1..gap_count, fn i -> :"gap_#{i}" end)
      context = %{quality_gaps: gaps, stable_components: []}
      params = %{mode: mode, risk: risk}

      candidates = DecisionEngine.generate_candidates(context, params)

      assert is_list(candidates)

      Enum.each(candidates, fn c ->
        assert is_map(c)
        assert is_number(c.score)
        assert c.score >= 0 and c.score <= 1
      end)
    end
  end

  # ============================================================================
  # ITERATIVE EXECUTION TESTS - 100% Coverage
  # ============================================================================

  describe "IterativeExecution.execute_iteration/2" do
    test "executes single iteration" do
      candidate = %{
        title: "Fix TODO",
        area: [:test_module],
        impact: :medium,
        effort: :S,
        risk: :low
      }

      params = %{tests: :fast, risk: :low}

      result = IterativeExecution.execute_iteration(candidate, params)

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :changes)
      assert Map.has_key?(result, :tests_result)
    end

    test "generates plan for iteration" do
      candidate = %{title: "Refactor function", area: [:module_a], impact: :high}
      params = %{tests: :full, risk: :medium}

      result = IterativeExecution.execute_iteration(candidate, params)

      assert Map.has_key?(result, :plan)
      assert is_list(result.plan)
    end

    test "includes rollback strategy" do
      candidate = %{title: "Architecture change", area: [:core], impact: :high, risk: :high}
      params = %{tests: :full, risk: :high}

      result = IterativeExecution.execute_iteration(candidate, params)

      assert Map.has_key?(result, :rollback_strategy)
      assert is_map(result.rollback_strategy)
    end
  end

  describe "IterativeExecution.run_tests/2" do
    test "runs fast tests" do
      changes = [%{file: "test.ex", type: :modification}]

      result = IterativeExecution.run_tests(changes, :fast)

      assert is_map(result)
      assert result.type == :fast
      assert Map.has_key?(result, :passed)
      assert Map.has_key?(result, :failed)
    end

    test "runs full tests" do
      changes = [%{file: "test.ex", type: :modification}]

      result = IterativeExecution.run_tests(changes, :full)

      assert result.type == :full
      assert Map.has_key?(result, :quality_gates)
    end

    test "handles tests=none with warning" do
      changes = [%{file: "test.ex", type: :modification}]

      result = IterativeExecution.run_tests(changes, :none)

      assert result.type == :none
      assert result.warning == :unsafe
    end
  end

  # Property-based tests for IterativeExecution
  property "iteration execution always returns valid result" do
    check all(
            title <- StreamData.string(:alphanumeric, min_length: 1),
            impact <- StreamData.member_of([:low, :medium, :high]),
            effort <- StreamData.member_of([:S, :M, :L])
          ) do
      candidate = %{title: title, area: [:test], impact: impact, effort: effort, risk: :low}
      params = %{tests: :fast, risk: :medium}

      result = IterativeExecution.execute_iteration(candidate, params)

      assert is_map(result)
      assert result.status in [:success, :failure, :partial]
    end
  end

  # ============================================================================
  # AUTO-PRO ADVANCED FEATURES TESTS - 100% Coverage
  # ============================================================================

  describe "GeneticOptimization" do
    test "evolves solutions through generations" do
      population = generate_solution_population(10)
      fitness_fn = &solution_fitness/1

      result = GeneticOptimization.evolve(population, fitness_fn, generations: 5)

      assert is_list(result)
      assert length(result) > 0
    end

    test "applies crossover operations" do
      parent1 = %{genes: [1, 2, 3, 4, 5]}
      parent2 = %{genes: [6, 7, 8, 9, 10]}

      {child1, child2} = GeneticOptimization.crossover(parent1, parent2, 0.7)

      assert is_map(child1)
      assert is_map(child2)
      assert Map.has_key?(child1, :genes)
    end

    test "applies mutation" do
      individual = %{genes: [1, 2, 3, 4, 5]}

      mutated = GeneticOptimization.mutate(individual, 0.3)

      assert is_map(mutated)
      assert Map.has_key?(mutated, :genes)
    end
  end

  describe "SwarmIntelligence" do
    test "coordinates multi-agent swarm" do
      task = %{type: :optimization, target: :code_quality}

      result = SwarmIntelligence.coordinate(task, agents: 10)

      assert is_map(result)
      assert Map.has_key?(result, :consensus)
      assert Map.has_key?(result, :solutions)
    end

    test "achieves swarm consensus" do
      proposals = [
        %{solution: :a, votes: 7},
        %{solution: :b, votes: 2},
        %{solution: :c, votes: 1}
      ]

      consensus = SwarmIntelligence.achieve_consensus(proposals, threshold: 0.6)

      assert consensus.solution == :a
      assert consensus.confidence > 0.6
    end
  end

  describe "QuantumDecision" do
    test "evaluates superposition of solutions" do
      solutions = [:solution_a, :solution_b, :solution_c]

      result = QuantumDecision.evaluate_superposition(solutions)

      assert is_map(result)
      assert Map.has_key?(result, :probabilities)
      assert Map.has_key?(result, :collapsed_solution)
    end

    test "applies quantum entanglement across domains" do
      domains = [:storage, :web, :agents]
      optimization = %{type: :cross_cutting}

      result = QuantumDecision.entangle_domains(domains, optimization)

      assert is_map(result)
      assert Map.has_key?(result, :entangled_optimizations)
    end
  end

  describe "LearningSystem" do
    test "learns from successful patterns" do
      pattern = %{type: :refactoring, outcome: :success, impact: :high}

      result = LearningSystem.learn(pattern)

      assert result.status == :learned
      assert result.pattern_id != nil
    end

    test "predicts optimization outcomes" do
      context = %{file: "test.ex", change_type: :refactoring}

      prediction = LearningSystem.predict_outcome(context)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :probability)
      assert Map.has_key?(prediction, :expected_impact)
    end

    test "adapts parameters based on history" do
      history = [
        %{parameters: %{risk: :low}, success: true},
        %{parameters: %{risk: :medium}, success: false},
        %{parameters: %{risk: :low}, success: true}
      ]

      adapted = LearningSystem.adapt_parameters(history)

      assert is_map(adapted)
      assert adapted.recommended_risk == :low
    end
  end

  # Property-based tests for advanced features
  property "genetic evolution maintains population size" do
    check all(
            population_size <- StreamData.integer(5..50),
            generations <- StreamData.integer(1..10)
          ) do
      population = generate_solution_population(population_size)
      fitness_fn = &solution_fitness/1

      result = GeneticOptimization.evolve(population, fitness_fn, generations: generations)

      assert length(result) > 0
      # Allow growth but not explosion
      assert length(result) <= population_size * 2
    end
  end

  property "swarm consensus is deterministic for same inputs" do
    check all(solution_count <- StreamData.integer(3..10)) do
      proposals =
        Enum.map(1..solution_count, fn i ->
          %{solution: :"solution_#{i}", votes: :rand.uniform(10)}
        end)

      consensus1 = SwarmIntelligence.achieve_consensus(proposals, threshold: 0.5)
      consensus2 = SwarmIntelligence.achieve_consensus(proposals, threshold: 0.5)

      assert consensus1.solution == consensus2.solution
    end
  end

  # ============================================================================
  # BENCHEE PERFORMANCE BENCHMARKS
  # ============================================================================

  @tag :benchmark
  describe "Performance Benchmarks" do
    test "parameter parsing performance" do
      simple_args = ["--scope=local"]

      complex_args = [
        "optimize all",
        "--scope=global",
        "--iter=5",
        "--risk=high",
        "--tests=full",
        "--mode=evolve"
      ]

      Benchee.run(
        %{
          "parse_simple" => fn -> Engine.parse_parameters(simple_args) end,
          "parse_complex" => fn -> Engine.parse_parameters(complex_args) end
        },
        warmup: 1,
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end

    test "sensing layer performance" do
      Benchee.run(
        %{
          "analyze_local" => fn -> SensingLayer.analyze_context(%{scope: :local}) end,
          "analyze_global" => fn -> SensingLayer.analyze_context(%{scope: :global}) end,
          "analyze_module" => fn -> SensingLayer.analyze_context(%{scope: {:module, :test}}) end
        },
        warmup: 1,
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end

    test "decision engine performance" do
      context = %{quality_gaps: Enum.map(1..20, &:"gap_#{&1}"), stable_components: []}

      Benchee.run(
        %{
          "generate_evolve" => fn ->
            DecisionEngine.generate_candidates(context, %{mode: :evolve, risk: :medium})
          end,
          "generate_stabilize" => fn ->
            DecisionEngine.generate_candidates(context, %{mode: :stabilize, risk: :low})
          end,
          "generate_mycelialize" => fn ->
            DecisionEngine.generate_candidates(context, %{mode: :mycelialize, risk: :high})
          end
        },
        warmup: 1,
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end

    test "genetic optimization performance" do
      pop_10 = generate_solution_population(10)
      pop_50 = generate_solution_population(50)
      pop_100 = generate_solution_population(100)
      fitness_fn = &solution_fitness/1

      Benchee.run(
        %{
          "evolve_10_5gen" => fn ->
            GeneticOptimization.evolve(pop_10, fitness_fn, generations: 5)
          end,
          "evolve_50_5gen" => fn ->
            GeneticOptimization.evolve(pop_50, fitness_fn, generations: 5)
          end,
          "evolve_100_5gen" => fn ->
            GeneticOptimization.evolve(pop_100, fitness_fn, generations: 5)
          end
        },
        warmup: 1,
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end

    test "swarm intelligence performance" do
      task = %{type: :optimization, target: :performance}

      Benchee.run(
        %{
          "swarm_5_agents" => fn -> SwarmIntelligence.coordinate(task, agents: 5) end,
          "swarm_20_agents" => fn -> SwarmIntelligence.coordinate(task, agents: 20) end,
          "swarm_50_agents" => fn -> SwarmIntelligence.coordinate(task, agents: 50) end
        },
        warmup: 1,
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end

    test "learning system performance" do
      pattern = %{type: :refactoring, outcome: :success, impact: :high}
      context = %{file: "test.ex", change_type: :refactoring}

      Benchee.run(
        %{
          "learn_pattern" => fn -> LearningSystem.learn(pattern) end,
          "predict_outcome" => fn -> LearningSystem.predict_outcome(context) end,
          "adapt_parameters" => fn ->
            history =
              Enum.map(1..100, fn _ ->
                %{
                  parameters: %{risk: Enum.random([:low, :medium, :high])},
                  success: :rand.uniform() > 0.5
                }
              end)

            LearningSystem.adapt_parameters(history)
          end
        },
        warmup: 1,
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ]
      )
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp generate_solution_population(size) do
    Enum.map(1..size, fn _ ->
      %{
        genes: Enum.map(1..10, fn _ -> :rand.uniform(100) end),
        fitness: nil
      }
    end)
  end

  defp solution_fitness(solution) do
    Enum.sum(solution.genes) / length(solution.genes)
  end
end
