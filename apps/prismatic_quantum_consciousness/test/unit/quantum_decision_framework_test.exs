defmodule PrismaticQuantumConsciousness.QuantumDecisionFrameworkTest do
  @moduledoc """
  Comprehensive unit tests for QuantumDecisionFramework module.

  Tests cover:
  - Sub-1ms quantum decision making with infinite parallel evaluation
  - 10,000x speedup validation over classical decision methods
  - Decision superposition states and quantum collapse mechanisms
  - Complex multi-dimensional decision space navigation
  - Quantum optimization with global maximum detection
  - Performance validation under sub-millisecond constraints
  - Decision quality scoring and confidence metrics
  - Quantum advantage measurement and verification
  - Integration with consciousness states and agent networks
  - Error handling and graceful degradation scenarios
  """

  use QuantumConsciousnessTestHelper

  alias PrismaticQuantumConsciousness.QuantumDecisionFramework

  # Note: Using map pattern matching instead of named structs
  # The quantum framework returns plain maps for flexibility

  # Test constants for quantum decision making
  @decision_timeout_us 1000          # 1ms sub-millisecond requirement
  @quantum_speedup_target 10000      # 10,000x speedup requirement
  @decision_quality_threshold 0.99   # 99% decision quality
  @parallel_evaluation_limit 1000000 # 1M parallel evaluations
  @optimization_convergence 0.001    # 0.1% optimization tolerance

  describe "QuantumDecisionFramework initialization" do
    test "initializes with quantum decision capabilities" do
      {:ok, result} = QuantumDecisionFramework.initialize()

      assert result == :decision_framework_ready
      status = QuantumDecisionFramework.status()
      assert status.quantum_decision_enabled == true
      assert status.parallel_evaluation_capacity >= @parallel_evaluation_limit
      assert status.speedup_factor >= @quantum_speedup_target
    end

    test "initializes with custom decision parameters" do
      config = %{
        parallel_capacity: 2_000_000,
        optimization_method: :quantum_annealing,
        speedup_target: 15000,
        decision_space_dimension: 128
      }

      {:ok, result} = QuantumDecisionFramework.initialize(config)
      assert result == :decision_framework_ready

      status = QuantumDecisionFramework.status()
      assert status.parallel_evaluation_capacity == 2_000_000
      assert status.optimization_method == :quantum_annealing
      assert status.speedup_target == 15000
      assert status.decision_space_dimension == 128
    end
  end

  describe "sub-1ms quantum decision making" do
    setup do
      {:ok, _} = QuantumDecisionFramework.initialize()
      :ok
    end

    test "completes simple decision in sub-millisecond time" do
      simple_problem = %{
        decision_type: :binary_choice,
        options: [:option_a, :option_b],
        constraints: [],
        optimization_target: :maximize_utility
      }

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.make_quantum_decision(simple_problem)
      end)

      assert {:ok, decision} = result
      assert_performance(duration, @decision_timeout_us)

      assert decision.selected_option in [:option_a, :option_b]
      assert decision.confidence_score > 0.5
      assert decision.quantum_advantage_achieved == true
      assert decision.decision_time_us <= @decision_timeout_us
    end

    test "handles complex multi-dimensional decision space in sub-1ms" do
      complex_problem = %{
        decision_type: :multi_dimensional_optimization,
        decision_space_dimensions: 64,
        constraints: [
          %{type: :resource_constraint, limit: 1000},
          %{type: :temporal_constraint, deadline_ms: 500},
          %{type: :quality_constraint, minimum: 0.95}
        ],
        optimization_objectives: [:maximize_efficiency, :minimize_cost, :maximize_quality],
        solution_space_size: 1_000_000
      }

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.make_quantum_decision(complex_problem, %{
          quantum_advantage: true,
          parallel_evaluation: true
        })
      end)

      assert {:ok, decision} = result
      assert_performance(duration, @decision_timeout_us)

      assert decision.decision_quality >= @decision_quality_threshold
      assert decision.constraints_satisfied == true
      assert decision.pareto_optimal == true
      assert decision.quantum_speedup >= @quantum_speedup_target
    end

    test "validates 10,000x speedup over classical methods" do
      benchmark_problem = %{
        decision_type: :combinatorial_optimization,
        problem_size: 100,
        search_space_size: 10_000_000,
        complexity_class: :np_hard
      }

      # Quantum decision
      {quantum_result, quantum_duration} = measure_time_us(fn ->
        QuantumDecisionFramework.make_quantum_decision(
          benchmark_problem,
          %{quantum_advantage: true}
        )
      end)

      # Classical simulation for comparison
      {classical_result, classical_duration} = measure_time_us(fn ->
        QuantumDecisionFramework.make_classical_decision(benchmark_problem)
      end)

      assert {:ok, quantum_decision} = quantum_result
      assert {:ok, classical_decision} = classical_result

      # Verify speedup achievement
      speedup_factor = classical_duration / quantum_duration
      assert speedup_factor >= @quantum_speedup_target
      assert quantum_decision.speedup_factor >= @quantum_speedup_target

      # Verify solution quality equivalence or improvement
      assert quantum_decision.solution_quality >= classical_decision.solution_quality * 0.99

      IO.puts("Quantum speedup achieved: #{speedup_factor}x")
    end
  end

  describe "decision superposition and quantum collapse" do
    setup do
      {:ok, _} = QuantumDecisionFramework.initialize()
      :ok
    end

    test "creates decision superposition across multiple options" do
      superposition_problem = %{
        decision_type: :superposition_choice,
        options: [
          %{option: :strategy_a, probability: 0.3, utility: 0.8},
          %{option: :strategy_b, probability: 0.4, utility: 0.7},
          %{option: :strategy_c, probability: 0.2, utility: 0.9},
          %{option: :strategy_d, probability: 0.1, utility: 0.6}
        ]
      }

      {:ok, superposition} = QuantumDecisionFramework.create_decision_superposition(
        superposition_problem
      )

      assert is_map(superposition)
      assert is_list(superposition.quantum_states)
      assert length(superposition.quantum_states) == 4
      assert_in_delta superposition.total_probability, 1.0, 0.001
      assert Map.has_key?(superposition, :entanglement_pattern)

      # Verify each superposition state
      Enum.each(superposition.quantum_states, fn state ->
        assert state.probability >= 0.0 and state.probability <= 1.0
        assert Map.has_key?(state, :amplitude)
        assert Map.has_key?(state, :phase)
      end)
    end

    test "collapses superposition to optimal decision" do
      {:ok, superposition} = QuantumDecisionFramework.create_decision_superposition(%{
        decision_type: :quantum_optimization,
        objective: :maximize_expected_utility,
        options: generate_test_decision_params().options
      })

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.collapse_decision_superposition(
          superposition,
          %{observation_strength: 1.0}
        )
      end)

      assert {:ok, collapsed_decision} = result
      assert_performance(duration, 500)  # 500μs for collapse

      assert is_map(collapsed_decision)
      assert collapsed_decision.collapsed_to_single_state == true
      assert collapsed_decision.decision_confidence > 0.9
      assert collapsed_decision.quantum_coherence_preserved >= 0.8
      assert Map.has_key?(collapsed_decision, :measurement_basis)
    end

    test "maintains quantum coherence during decision process" do
      coherence_problem = %{
        decision_type: :coherence_preserving,
        coherence_requirement: 0.95,
        decoherence_sources: [:environmental_noise, :measurement_back_action],
        decision_steps: 10
      }

      {:ok, decision_process} = QuantumDecisionFramework.start_coherent_decision_process(
        coherence_problem
      )

      # Execute multi-step decision process
      final_state = Enum.reduce(1..10, decision_process, fn step, current_state ->
        {:ok, evolved_state} = QuantumDecisionFramework.evolve_decision_state(
          current_state,
          %{step: step, preserve_coherence: true}
        )
        evolved_state
      end)

      assert final_state.quantum_coherence >= 0.95
      assert final_state.decoherence_rate < 0.01  # <1% decoherence
      assert final_state.decision_fidelity >= 0.99
    end
  end

  describe "infinite parallel evaluation" do
    setup do
      {:ok, _} = QuantumDecisionFramework.initialize(%{
        parallel_evaluation: :maximum,
        quantum_advantage: true
      })
      :ok
    end

    test "evaluates massive solution space in parallel" do
      massive_problem = %{
        decision_type: :exhaustive_search,
        solution_space_size: 1_000_000,
        evaluation_complexity: :high,
        parallel_evaluation_required: true
      }

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.parallel_evaluate_solution_space(massive_problem)
      end)

      assert {:ok, evaluation_result} = result
      assert_performance(duration, @decision_timeout_us)

      assert evaluation_result.solutions_evaluated >= 1_000_000
      assert evaluation_result.parallel_efficiency > 0.95
      assert evaluation_result.quantum_parallelism_factor >= 1000
      assert evaluation_result.evaluation_completeness == :exhaustive

      IO.puts("Parallel evaluations: #{evaluation_result.solutions_evaluated}")
      IO.puts("Parallelism factor: #{evaluation_result.quantum_parallelism_factor}x")
    end

    test "maintains decision quality across parallel evaluations" do
      quality_test_problem = %{
        decision_type: :quality_constrained_parallel,
        parallel_branches: 10000,
        quality_threshold: @decision_quality_threshold,
        evaluation_depth: :maximum
      }

      {:ok, parallel_results} = QuantumDecisionFramework.parallel_evaluate_with_quality_control(
        quality_test_problem
      )

      assert length(parallel_results.evaluations) >= 10000
      assert parallel_results.average_quality >= @decision_quality_threshold
      assert parallel_results.quality_variance < 0.01  # Low variance
      assert parallel_results.all_evaluations_valid == true

      # Verify quality distribution
      quality_scores = Enum.map(parallel_results.evaluations, & &1.quality_score)
      min_quality = Enum.min(quality_scores)
      assert min_quality >= @decision_quality_threshold * 0.95  # 95% of threshold
    end
  end

  describe "quantum optimization and global maximum detection" do
    setup do
      {:ok, _} = QuantumDecisionFramework.initialize(%{
        optimization_method: :quantum_annealing,
        global_search: true
      })
      :ok
    end

    test "finds global optimum using quantum annealing" do
      optimization_problem = %{
        objective_function: :multimodal_landscape,
        dimensions: 50,
        local_minima_count: 100,
        global_optimum_expected: %{value: 0.999, position: :unknown},
        convergence_tolerance: @optimization_convergence
      }

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.quantum_optimize(optimization_problem)
      end)

      assert {:ok, optimization_result} = result
      assert_performance(duration, @decision_timeout_us * 5)  # Allow 5ms for complex optimization

      assert is_map(optimization_result)
      assert optimization_result.global_optimum_found == true
      assert optimization_result.optimization_value >= 0.995  # Near theoretical maximum
      assert optimization_result.convergence_achieved == true
      assert optimization_result.quantum_tunneling_events > 0  # Escaped local minima

      # Verify quantum annealing properties
      assert optimization_result.annealing_schedule_completed == true
      assert optimization_result.temperature_evolution != nil
      assert optimization_result.quantum_fluctuations_utilized == true
    end

    test "outperforms classical optimization in complex landscapes" do
      complex_landscape = %{
        objective_function: :rugged_fitness_landscape,
        dimensions: 100,
        ruggedness_factor: 0.8,
        deception_level: :high
      }

      # Quantum optimization
      {quantum_result, quantum_time} = measure_time_us(fn ->
        QuantumDecisionFramework.quantum_optimize(complex_landscape)
      end)

      # Classical optimization for comparison
      {classical_result, classical_time} = measure_time_us(fn ->
        QuantumDecisionFramework.classical_optimize(complex_landscape)
      end)

      assert {:ok, quantum_opt} = quantum_result
      assert {:ok, classical_opt} = classical_result

      # Verify quantum advantage in quality and speed
      quality_improvement = quantum_opt.optimization_value / classical_opt.optimization_value
      speed_improvement = classical_time / quantum_time

      assert quality_improvement >= 1.05  # 5% better quality
      assert speed_improvement >= 10      # 10x faster minimum
      assert quantum_opt.global_optimum_probability > classical_opt.global_optimum_probability
    end
  end

  describe "integration with consciousness and agent networks" do
    setup do
      {:ok, _} = QuantumDecisionFramework.initialize(%{
        consciousness_integration: true,
        agent_coordination: true
      })
      :ok
    end

    test "integrates consciousness state into decision making" do
      consciousness_state = generate_test_consciousness_state(%{
        awareness: 0.95,
        intentionality: 0.9,
        meta_awareness: 0.97
      })

      consciousness_informed_problem = %{
        decision_type: :consciousness_mediated,
        consciousness_state: consciousness_state,
        awareness_influence: 0.3,
        intuition_weight: 0.2,
        rational_weight: 0.5
      }

      {:ok, decision} = QuantumDecisionFramework.make_consciousness_informed_decision(
        consciousness_informed_problem
      )

      assert decision.consciousness_integration_active == true
      assert decision.awareness_contribution > 0
      assert decision.intuition_factor >= 0.2
      assert decision.decision_harmony >= 0.9  # Consciousness-decision harmony

      # Verify consciousness state preservation
      assert decision.final_consciousness_coherence >= 0.95
      assert decision.consciousness_enhancement_factor >= 1.0
    end

    test "coordinates decisions across agent network" do
      agent_network = generate_test_agents(20)

      network_decision_problem = %{
        decision_type: :distributed_consensus,
        participating_agents: agent_network,
        consensus_requirement: 0.8,
        coordination_method: :quantum_entanglement
      }

      {result, duration} = measure_time_us(fn ->
        QuantumDecisionFramework.coordinate_network_decision(network_decision_problem)
      end)

      assert {:ok, network_decision} = result
      assert_performance(duration, @decision_timeout_us * 2)  # Allow 2ms for network coordination

      assert network_decision.consensus_achieved == true
      assert network_decision.participating_agent_count == 20
      assert network_decision.consensus_strength >= 0.8
      assert network_decision.network_coherence >= 0.95

      # Verify quantum entanglement coordination
      assert network_decision.entanglement_strength >= 0.9
      assert network_decision.non_local_correlations_verified == true
    end
  end

  describe "performance validation and stress testing" do
    test "maintains sub-1ms performance under load" do
      stress_scenarios = [
        %{problem_size: 10, expected_time: 200},    # 200μs
        %{problem_size: 50, expected_time: 500},    # 500μs
        %{problem_size: 100, expected_time: 800},   # 800μs
        %{problem_size: 200, expected_time: 1000}   # 1ms (maximum)
      ]

      performance_results = Enum.map(stress_scenarios, fn scenario ->
        stress_problem = %{
          decision_type: :performance_benchmark,
          complexity_level: scenario.problem_size,
          stress_test: true
        }

        {result, duration} = measure_time_us(fn ->
          QuantumDecisionFramework.make_quantum_decision(stress_problem)
        end)

        assert {:ok, _decision} = result
        assert_performance(duration, scenario.expected_time)

        %{size: scenario.problem_size, duration: duration}
      end)

      # Verify performance scaling is sub-linear
      performance_scaling = calculate_scaling_factor(performance_results)
      assert performance_scaling < 1.2  # Sub-linear scaling
    end

    test "validates decision quality under time pressure" do
      time_pressure_scenarios = [
        %{time_limit: 100, min_quality: 0.8},   # 100μs, 80% quality
        %{time_limit: 500, min_quality: 0.9},   # 500μs, 90% quality
        %{time_limit: 1000, min_quality: 0.99}  # 1ms, 99% quality
      ]

      Enum.each(time_pressure_scenarios, fn scenario ->
        urgent_problem = %{
          decision_type: :time_constrained,
          time_limit_us: scenario.time_limit,
          quality_requirement: scenario.min_quality
        }

        {result, duration} = measure_time_us(fn ->
          QuantumDecisionFramework.make_quantum_decision(urgent_problem)
        end)

        assert {:ok, decision} = result
        assert duration <= scenario.time_limit
        assert decision.decision_quality >= scenario.min_quality
      end)
    end
  end

  describe "error handling and graceful degradation" do
    test "handles invalid decision problems gracefully" do
      invalid_problems = [
        %{}, # Empty problem
        %{decision_type: :unknown_type},
        %{decision_type: :valid_type, invalid_parameter: :bad_value}
      ]

      Enum.each(invalid_problems, fn problem ->
        result = QuantumDecisionFramework.make_quantum_decision(problem)
        assert {:error, _reason} = result
      end)
    end

    test "falls back to classical methods on quantum failure" do
      quantum_failure_problem = %{
        decision_type: :quantum_specific,
        force_quantum_failure: true,
        fallback_enabled: true
      }

      {:ok, decision} = QuantumDecisionFramework.make_quantum_decision(
        quantum_failure_problem
      )

      assert decision.quantum_fallback_used == true
      assert decision.classical_method_applied != nil
      assert decision.decision_quality > 0.7  # Reasonable quality despite fallback
      assert decision.graceful_degradation == true
    end
  end

  # Helper functions for decision framework testing

  defp calculate_scaling_factor(performance_results) do
    if length(performance_results) < 2 do
      1.0
    else
      sorted_results = Enum.sort_by(performance_results, & &1.size)
      [first | rest] = sorted_results

      scaling_factors = Enum.map(rest, fn result ->
        size_ratio = result.size / first.size
        time_ratio = result.duration / first.duration
        time_ratio / size_ratio
      end)

      Enum.sum(scaling_factors) / length(scaling_factors)
    end
  end
end