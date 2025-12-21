defmodule Prismatic.Mycelium.LivingTest do
  @moduledoc """
  Comprehensive tests for the Living Mycelial Intelligence subsystem.

  Tests all core components:
  - Introspection
  - LiveAST
  - SelfEvolution
  - AgentSwarm
  - FormalLayer
  - Supervisor
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Living.Introspection
  alias Prismatic.Mycelium.Living.LiveAST
  alias Prismatic.Mycelium.Living.SelfEvolution
  alias Prismatic.Mycelium.Living.AgentSwarm
  alias Prismatic.Mycelium.Living.FormalLayer

  # ============================================================
  # Introspection Tests
  # ============================================================

  describe "Introspection" do
    setup do
      start_supervised!({Introspection, []})
      :ok
    end

    test "introspect_self returns comprehensive analysis" do
      {:ok, result} = Introspection.introspect_self()

      assert is_map(result)
      assert Map.has_key?(result, :process_info)
      assert Map.has_key?(result, :memory_state)
      assert Map.has_key?(result, :loaded_modules)
      assert Map.has_key?(result, :introspected_at)
    end

    test "metacognitive_analysis returns cognitive state" do
      {:ok, meta} = Introspection.metacognitive_analysis()

      assert is_map(meta)
      assert Map.has_key?(meta, :reasoning_quality)
      assert Map.has_key?(meta, :bias_detection)
      assert Map.has_key?(meta, :improvement_areas)
      assert Map.has_key?(meta, :self_model_accuracy)
    end

    test "record_decision updates decision history" do
      :ok = Introspection.record_decision(:test_decision, %{data: 1}, {:ok, :success})

      state = Introspection.get_state()
      assert length(state.decision_history) > 0
    end

    test "analyze_decision_history returns patterns" do
      # Record some decisions
      for i <- 1..5 do
        Introspection.record_decision(:test_type, %{index: i}, {:ok, :success})
      end

      {:ok, analysis} = Introspection.analyze_decision_history()

      assert is_map(analysis)
      assert Map.has_key?(analysis, :patterns)
      assert Map.has_key?(analysis, :trends)
    end

    test "continuous monitoring can be started and stopped" do
      :ok = Introspection.start_continuous_monitoring(interval: 100)
      state = Introspection.get_state()
      assert state.monitoring_active == true

      :ok = Introspection.stop_continuous_monitoring()
      state = Introspection.get_state()
      assert state.monitoring_active == false
    end
  end

  # ============================================================
  # LiveAST Tests
  # ============================================================

  describe "LiveAST" do
    setup do
      start_supervised!({LiveAST, []})
      :ok
    end

    test "analyze_source parses Elixir code" do
      source = """
      defmodule Test do
        def hello, do: :world
      end
      """

      {:ok, result} = LiveAST.analyze_source(source)

      assert is_map(result)
      assert Map.has_key?(result, :ast)
      assert Map.has_key?(result, :structure)
      assert Map.has_key?(result, :complexity)
    end

    test "calculate_complexity returns metrics" do
      source = """
      def test(x) do
        if x > 0 do
          case x do
            1 -> :one
            2 -> :two
            _ -> :other
          end
        else
          :negative
        end
      end
      """

      {:ok, complexity} = LiveAST.calculate_complexity(source)

      assert is_map(complexity)
      assert Map.has_key?(complexity, :cyclomatic)
      assert Map.has_key?(complexity, :depth)
      assert Map.has_key?(complexity, :nodes)
      assert complexity.decision_points > 0
    end

    test "generate_code creates valid code from pattern" do
      pattern = %{
        type: :pipe,
        steps: [
          quote(do: data),
          quote(do: Enum.map(&(&1 * 2))),
          quote(do: Enum.filter(&(&1 > 5)))
        ]
      }

      {:ok, result} = LiveAST.generate_code(pattern, %{})

      assert is_map(result)
      assert Map.has_key?(result, :code)
      assert is_binary(result.code)
    end

    test "learn_pattern stores patterns" do
      pattern = %{type: :function, name: :test}
      :ok = LiveAST.learn_pattern(pattern, %{source: :test})

      patterns = LiveAST.get_learned_patterns()
      assert length(patterns) > 0
    end

    test "get_stats returns engine statistics" do
      stats = LiveAST.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :analyses_performed)
      assert Map.has_key?(stats, :patterns_learned)
    end
  end

  # ============================================================
  # SelfEvolution Tests
  # ============================================================

  describe "SelfEvolution" do
    setup do
      start_supervised!({SelfEvolution, []})
      :ok
    end

    test "get_evolution_status returns current state" do
      status = SelfEvolution.get_evolution_status()

      assert is_map(status)
      assert Map.has_key?(status, :generation)
      assert Map.has_key?(status, :evolution_mode)
      assert Map.has_key?(status, :capabilities_count)
    end

    test "evaluate_fitness returns multi-dimensional fitness" do
      {:ok, fitness} = SelfEvolution.evaluate_fitness()

      assert is_map(fitness)
      assert Map.has_key?(fitness, :performance)
      assert Map.has_key?(fitness, :quality)
      assert Map.has_key?(fitness, :innovation)
      assert Map.has_key?(fitness, :adaptability)
      assert Map.has_key?(fitness, :intelligence)
    end

    test "get_capabilities returns initial capabilities" do
      capabilities = SelfEvolution.get_capabilities()

      assert is_list(capabilities)
      assert length(capabilities) >= 3

      cap = hd(capabilities)
      assert Map.has_key?(cap, :name)
      assert Map.has_key?(cap, :fitness)
    end

    test "record_experience updates knowledge base" do
      :ok = SelfEvolution.record_experience(:test_exp, %{data: 1}, {:ok, :success})

      summary = SelfEvolution.get_knowledge_summary()
      assert summary.experiences_count > 0
    end

    test "evolve_now runs evolution cycle" do
      {:ok, result} = SelfEvolution.evolve_now()

      assert is_map(result)
      assert Map.has_key?(result, :generation)
      assert Map.has_key?(result, :fitness_before)
      assert Map.has_key?(result, :fitness_after)
      assert Map.has_key?(result, :improvements_applied)
    end

    test "evolution mode can be changed" do
      :ok = SelfEvolution.pause_evolution()
      status = SelfEvolution.get_evolution_status()
      assert status.evolution_mode == :paused

      :ok = SelfEvolution.resume_evolution()
      status = SelfEvolution.get_evolution_status()
      assert status.evolution_mode == :manual
    end
  end

  # ============================================================
  # AgentSwarm Tests
  # ============================================================

  describe "AgentSwarm" do
    setup do
      start_supervised!({AgentSwarm, []})
      :ok
    end

    test "coordinate_swarm executes task with agents" do
      {:ok, result} =
        AgentSwarm.coordinate_swarm("test task",
          agents: [:agent1, :agent2],
          coordination_mode: :parallel
        )

      assert is_map(result)
      assert Map.has_key?(result, :swarm_id)
      assert Map.has_key?(result, :individual_results)
      assert Map.has_key?(result, :confidence)
    end

    test "form_swarm creates persistent swarm" do
      {:ok, swarm} =
        AgentSwarm.form_swarm(%{
          agents: [:analyst, :validator],
          coordination_mode: :sequential,
          consensus_threshold: 0.8
        })

      assert is_map(swarm)
      assert Map.has_key?(swarm, :id)
      assert swarm.status == :active
    end

    test "list_swarms returns all swarms" do
      {:ok, _} = AgentSwarm.form_swarm(%{agents: [:a1], coordination_mode: :parallel})
      {:ok, _} = AgentSwarm.form_swarm(%{agents: [:a2], coordination_mode: :parallel})

      swarms = AgentSwarm.list_swarms()
      assert length(swarms) >= 2
    end

    test "get_swarm_status returns swarm details" do
      {:ok, swarm} = AgentSwarm.form_swarm(%{agents: [:test], coordination_mode: :parallel})

      {:ok, status} = AgentSwarm.get_swarm_status(swarm.id)

      assert status.id == swarm.id
      assert status.status == :active
    end

    test "swarm_learning records experience" do
      {:ok, swarm} = AgentSwarm.form_swarm(%{agents: [:test], coordination_mode: :parallel})

      :ok = AgentSwarm.swarm_learning(swarm.id, %{type: :test, data: 1})

      {:ok, status} = AgentSwarm.get_swarm_status(swarm.id)
      assert status.learning_experiences > 0
    end

    test "detect_emergence identifies emergent behaviors" do
      {:ok, swarm} =
        AgentSwarm.form_swarm(%{
          agents: [:a1, :a2, :a3, :a4],
          coordination_mode: :emergent
        })

      # Add some task execution history
      for _ <- 1..6 do
        AgentSwarm.deploy_to_swarm(swarm.id, "test task")
      end

      {:ok, behaviors} = AgentSwarm.detect_emergence(swarm.id)

      assert is_list(behaviors)
    end

    test "dissolve_swarm removes swarm" do
      {:ok, swarm} = AgentSwarm.form_swarm(%{agents: [:test], coordination_mode: :parallel})

      :ok = AgentSwarm.dissolve_swarm(swarm.id)

      # Give it a moment to process
      Process.sleep(10)

      {:error, :not_found} = AgentSwarm.get_swarm_status(swarm.id)
    end

    test "get_stats returns coordinator statistics" do
      stats = AgentSwarm.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :swarms_formed)
      assert Map.has_key?(stats, :tasks_coordinated)
      assert Map.has_key?(stats, :active_swarms)
    end
  end

  # ============================================================
  # FormalLayer Tests
  # ============================================================

  describe "FormalLayer" do
    setup do
      start_supervised!({FormalLayer, []})
      :ok
    end

    test "lean4_verify returns proof (simulated)" do
      before = %{value: 1, generation: 0}
      after_state = %{value: 2, generation: 1}
      transformation = %{type: :increment}

      {:ok, proof} = FormalLayer.lean4_verify(before, after_state, transformation)

      assert is_map(proof)
      assert Map.has_key?(proof, :theorem)
      assert Map.has_key?(proof, :status)
      assert proof.status in [:proven, :unproven, :counterexample]
    end

    test "prolog_reason performs logical inference (simulated)" do
      query = %{predicate: :ancestor, args: [:x, :y]}
      knowledge_base = %{facts: [:parent, :grandparent]}

      {:ok, result} = FormalLayer.prolog_reason(query, knowledge_base)

      assert is_map(result)
      assert Map.has_key?(result, :query)
      assert Map.has_key?(result, :result)
      assert result.result in [:true, :false, :unknown]
    end

    test "generate_specification extracts formal spec" do
      subject = %{
        generation: 1,
        fitness: 0.8,
        capabilities: [:a, :b]
      }

      {:ok, spec} = FormalLayer.generate_specification(subject)

      assert is_map(spec)
      assert Map.has_key?(spec, :properties)
      assert Map.has_key?(spec, :invariants)
      assert Map.has_key?(spec, :constraints)
    end

    test "verify_property checks property holds" do
      state = %{generation: 5, fitness: 0.9}

      {:ok, result} = FormalLayer.verify_property(:has_generation, state)
      assert result == :holds

      {:ok, result} = FormalLayer.verify_property(:positive_fitness, state)
      assert result == :holds
    end

    test "formal_analysis combines Lean4 and Prolog" do
      state = %{
        value: 10,
        status: :active,
        metadata: %{}
      }

      {:ok, analysis} = FormalLayer.formal_analysis(state)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :specification)
      assert Map.has_key?(analysis, :property_verification)
      assert Map.has_key?(analysis, :overall_status)
      assert analysis.overall_status in [:verified, :partially_verified]
    end

    test "get_stats returns layer statistics" do
      stats = FormalLayer.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :lean4_verifications)
      assert Map.has_key?(stats, :prolog_queries)
      assert Map.has_key?(stats, :lean4_available)
    end
  end

  # ============================================================
  # Integration Tests
  # ============================================================

  describe "Integration" do
    setup do
      # Start all required components
      start_supervised!({Introspection, []})
      start_supervised!({LiveAST, []})
      start_supervised!({SelfEvolution, []})
      start_supervised!({AgentSwarm, []})
      start_supervised!({FormalLayer, []})
      :ok
    end

    test "introspection informs evolution" do
      # Perform introspection
      {:ok, introspection} = Introspection.introspect_self()

      # Record as experience for evolution
      :ok =
        SelfEvolution.record_experience(
          :introspection,
          introspection,
          {:ok, :analyzed}
        )

      # Verify knowledge was updated
      summary = SelfEvolution.get_knowledge_summary()
      assert summary.experiences_count > 0
    end

    test "evolution uses formal verification" do
      # Run evolution
      {:ok, evolution_result} = SelfEvolution.evolve_now()

      # Verify the evolution step
      {:ok, proof} =
        FormalLayer.lean4_verify(
          evolution_result.fitness_before,
          evolution_result.fitness_after,
          %{type: :evolution_step}
        )

      assert proof.status in [:proven, :unproven]
    end

    test "swarm coordination with evolution feedback" do
      # Coordinate a swarm task
      {:ok, swarm_result} =
        AgentSwarm.coordinate_swarm("analyze code",
          agents: [:analyzer, :reviewer],
          coordination_mode: :consensus
        )

      # Feed result to evolution
      :ok =
        SelfEvolution.record_experience(
          :swarm_task,
          swarm_result,
          {:ok, swarm_result.consensus}
        )

      # Evolution should learn from this
      summary = SelfEvolution.get_knowledge_summary()
      assert summary.experiences_count > 0
    end

    test "AST analysis feeds introspection" do
      # Analyze some code
      source = "def test, do: :ok"
      {:ok, ast_analysis} = LiveAST.analyze_source(source)

      # Record as decision for introspection
      :ok =
        Introspection.record_decision(
          :code_analysis,
          ast_analysis,
          {:ok, :analyzed}
        )

      # Check decision was recorded
      {:ok, decision_analysis} = Introspection.analyze_decision_history()
      assert length(decision_analysis.patterns) > 0
    end
  end
end
