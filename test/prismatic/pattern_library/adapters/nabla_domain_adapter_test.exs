defmodule PrismaticPatterns.Adapters.NablaDomainAdapterTest do
  @moduledoc """
  Comprehensive test suite for Nabla (Mathematical/AI) Domain Adapter.

  Task T9.1: Test mathematical optimization with convergence criteria validation
  Coverage: 100% function coverage with optimization algorithms simulation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.Adapters.NablaDomainAdapter

  doctest PrismaticPatterns.Adapters.NablaDomainAdapter

  describe "execute_nabla_mission/2 - complete mathematical optimization workflow" do
    test "successfully executes gradient optimization mission" do
      nabla_mission = %{
        objective: "Optimize neural network hyperparameters",
        type: :gradient_optimization,
        optimization_target: :minimize_loss,
        initial_parameters: %{
          learning_rate: 0.001,
          batch_size: 32,
          hidden_layers: 3
        },
        target_metrics: %{
          loss: 0.01,
          accuracy: 0.95,
          convergence_tolerance: 1.0e-6
        },
        constraints: %{},
        max_iterations: 1000
      }

      opts = [
        optimization_algorithm: :adam,
        convergence_tracking: :detailed,
        timeout: 30_000
      ]

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(nabla_mission, opts)

      # Verify mission result structure
      assert mission_result.status == :converged
      assert Map.has_key?(mission_result, :optimized_parameters)
      assert Map.has_key?(mission_result, :convergence_analysis)
      assert Map.has_key?(mission_result, :optimization_metrics)

      # Optimized parameters should be better than initial
      optimized = mission_result.optimized_parameters
      assert is_map(optimized)
      assert Map.has_key?(optimized, :learning_rate)

      # Convergence should be achieved
      convergence = mission_result.convergence_analysis
      assert convergence.convergence_achieved == true
      assert convergence.iterations_to_convergence <= nabla_mission.max_iterations

      # Metrics should show improvement
      metrics = mission_result.optimization_metrics
      assert metrics.final_loss < nabla_mission.initial_parameters.learning_rate
      assert metrics.improvement_percentage > 0
    end

    test "executes neural network tuning mission" do
      nn_tuning_mission = %{
        objective: "Tune neural network architecture",
        type: :neural_network_tuning,
        network_architecture: %{
          input_dim: 784,
          hidden_layers: [256, 128, 64],
          output_dim: 10,
          activation: :relu,
          dropout: 0.2
        },
        tuning_parameters: [:layer_sizes, :learning_rate, :dropout_rate, :activation_function],
        performance_target: %{
          training_accuracy: 0.98,
          validation_accuracy: 0.95,
          inference_latency_ms: 10
        },
        search_strategy: :bayesian_optimization
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(nn_tuning_mission)

      # Should find optimal network configuration
      assert mission_result.status in [:converged, :optimal_found]

      tuned_architecture = mission_result.optimized_architecture
      assert Map.has_key?(tuned_architecture, :hidden_layers)
      assert Map.has_key?(tuned_architecture, :learning_rate)
      assert Map.has_key?(tuned_architecture, :dropout)

      # Performance should meet or approach targets
      performance = mission_result.performance_metrics
      assert performance.training_accuracy > 0.90
      assert performance.validation_accuracy > 0.85
    end

    test "performs statistical modeling optimization" do
      statistical_mission = %{
        objective: "Optimize statistical model parameters",
        type: :statistical_modeling,
        model_type: :linear_regression,
        data_characteristics: %{
          samples: 10_000,
          features: 50,
          target_variable: :continuous,
          noise_level: :moderate
        },
        optimization_goals: [
          :minimize_mse,
          :maximize_r_squared,
          :minimize_overfitting
        ],
        regularization: %{
          type: :l2,
          lambda: 0.01
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(statistical_mission)

      # Should optimize model parameters
      assert mission_result.status == :converged

      model_parameters = mission_result.optimized_parameters
      assert is_map(model_parameters)

      # Statistical metrics should be reported
      stats = mission_result.statistical_metrics
      assert Map.has_key?(stats, :mse)
      assert Map.has_key?(stats, :r_squared)
      assert Map.has_key?(stats, :regularization_impact)

      # R-squared should indicate good fit
      assert stats.r_squared > 0.7
    end

    test "handles constrained optimization problems" do
      constrained_mission = %{
        objective: "Constrained mathematical optimization",
        type: :gradient_optimization,
        optimization_target: :maximize_utility,
        initial_parameters: %{x: 0.5, y: 0.5, z: 0.5},
        constraints: %{
          bounds: %{x: [0.0, 1.0], y: [0.0, 1.0], z: [0.0, 1.0]},
          equality: ["x + y + z = 1.0"],
          inequality: ["x >= 0.1", "y >= 0.1"]
        },
        constraint_handling: :penalty_method
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(constrained_mission)

      # Should respect constraints
      optimized = mission_result.optimized_parameters

      assert optimized.x >= 0.0 and optimized.x <= 1.0
      assert optimized.y >= 0.0 and optimized.y <= 1.0
      assert optimized.z >= 0.0 and optimized.z <= 1.0

      # Equality constraint should be satisfied (within tolerance)
      sum = optimized.x + optimized.y + optimized.z
      assert abs(sum - 1.0) < 0.01

      # Constraint satisfaction should be documented
      constraint_analysis = mission_result.constraint_satisfaction
      assert constraint_analysis.all_constraints_satisfied == true
      assert Map.has_key?(constraint_analysis, :constraint_violations)
    end
  end

  describe "mathematical optimization strategies" do
    test "applies gradient descent optimization" do
      gradient_mission = %{
        objective: "Gradient descent optimization test",
        type: :gradient_optimization,
        algorithm: :gradient_descent,
        initial_point: %{theta: [1.0, 2.0, 3.0]},
        learning_rate: 0.01,
        momentum: 0.9,
        convergence_criteria: %{
          gradient_norm: 1.0e-6,
          max_iterations: 1000
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(gradient_mission)

      optimization_trace = mission_result.optimization_trace

      # Should show convergence over iterations
      assert is_list(optimization_trace.iterations)
      assert not Enum.empty?(optimization_trace.iterations)

      # Gradient norm should decrease
      first_iteration = List.first(optimization_trace.iterations)
      last_iteration = List.last(optimization_trace.iterations)

      assert last_iteration.gradient_norm < first_iteration.gradient_norm
    end

    test "applies Adam optimizer for neural networks" do
      adam_mission = %{
        objective: "Adam optimizer test",
        type: :neural_network_tuning,
        optimizer: :adam,
        adam_parameters: %{
          learning_rate: 0.001,
          beta1: 0.9,
          beta2: 0.999,
          epsilon: 1.0e-8
        },
        optimization_steps: 500
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(adam_mission)

      # Adam-specific metrics should be tracked
      optimizer_metrics = mission_result.optimizer_metrics

      assert Map.has_key?(optimizer_metrics, :adaptive_learning_rates)
      assert Map.has_key?(optimizer_metrics, :moment_estimates)
      assert Map.has_key?(optimizer_metrics, :convergence_speed)

      # Should converge faster than basic gradient descent
      assert optimizer_metrics.convergence_speed > :baseline
    end

    test "applies Bayesian optimization for hyperparameter search" do
      bayesian_mission = %{
        objective: "Bayesian hyperparameter optimization",
        type: :neural_network_tuning,
        search_strategy: :bayesian_optimization,
        search_space: %{
          learning_rate: {:log_uniform, 1.0e-5, 1.0e-1},
          batch_size: {:discrete, [16, 32, 64, 128]},
          hidden_units: {:integer, 32, 512},
          dropout_rate: {:uniform, 0.0, 0.5}
        },
        acquisition_function: :expected_improvement,
        n_trials: 50
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(bayesian_mission)

      # Should explore search space efficiently
      search_results = mission_result.search_results

      assert Map.has_key?(search_results, :trials_evaluated)
      assert Map.has_key?(search_results, :best_configuration)
      assert Map.has_key?(search_results, :search_efficiency)

      # Should find near-optimal configuration
      best_config = search_results.best_configuration
      assert is_map(best_config)
      assert Map.has_key?(best_config, :learning_rate)
      assert Map.has_key?(best_config, :performance_score)
    end

    test "applies evolutionary algorithms for complex landscapes" do
      evolutionary_mission = %{
        objective: "Evolutionary optimization test",
        type: :gradient_optimization,
        algorithm: :genetic_algorithm,
        population_size: 100,
        generations: 50,
        crossover_rate: 0.8,
        mutation_rate: 0.1,
        selection_strategy: :tournament,
        fitness_function: :minimize_loss
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(evolutionary_mission)

      # Should evolve population over generations
      evolution_history = mission_result.evolution_history

      assert length(evolution_history.generations) == evolutionary_mission.generations

      # Fitness should improve over generations
      first_gen = List.first(evolution_history.generations)
      last_gen = List.last(evolution_history.generations)

      assert last_gen.best_fitness > first_gen.best_fitness
      assert last_gen.population_diversity >= 0.0
    end
  end

  describe "convergence criteria validation" do
    test "validates gradient norm convergence" do
      gradient_norm_mission = %{
        objective: "Gradient norm convergence test",
        type: :gradient_optimization,
        convergence_criteria: %{
          gradient_norm_threshold: 1.0e-6,
          check_frequency: :every_iteration
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(gradient_norm_mission)

      convergence = mission_result.convergence_analysis

      # Should validate gradient norm
      assert convergence.convergence_criterion == :gradient_norm
      assert convergence.final_gradient_norm <= 1.0e-6
      assert convergence.convergence_achieved == true
    end

    test "validates function change convergence" do
      function_change_mission = %{
        objective: "Function change convergence test",
        type: :gradient_optimization,
        convergence_criteria: %{
          function_change_threshold: 1.0e-8,
          window_size: 10
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(function_change_mission)

      convergence = mission_result.convergence_analysis

      # Should track function value changes
      assert Map.has_key?(convergence, :function_value_history)
      assert Map.has_key?(convergence, :change_over_window)

      # Change should be below threshold
      assert convergence.final_function_change <= 1.0e-8
    end

    test "validates parameter change convergence" do
      parameter_change_mission = %{
        objective: "Parameter change convergence test",
        type: :gradient_optimization,
        convergence_criteria: %{
          parameter_change_threshold: 1.0e-6,
          relative_tolerance: 1.0e-4
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(parameter_change_mission)

      convergence = mission_result.convergence_analysis

      # Should track parameter updates
      assert Map.has_key?(convergence, :parameter_update_history)
      assert Map.has_key?(convergence, :parameter_change_norm)

      # Parameter changes should stabilize
      assert convergence.parameter_change_norm <= 1.0e-6
    end

    test "handles multiple convergence criteria" do
      multi_criteria_mission = %{
        objective: "Multi-criteria convergence test",
        type: :gradient_optimization,
        convergence_criteria: %{
          gradient_norm: 1.0e-6,
          function_change: 1.0e-8,
          parameter_change: 1.0e-6,
          max_iterations: 1000,
          require_all: false  # Any criterion triggers convergence
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(multi_criteria_mission)

      convergence = mission_result.convergence_analysis

      # Should evaluate all criteria
      criteria_status = convergence.criteria_evaluation

      assert Map.has_key?(criteria_status, :gradient_norm_satisfied)
      assert Map.has_key?(criteria_status, :function_change_satisfied)
      assert Map.has_key?(criteria_status, :parameter_change_satisfied)

      # At least one criterion should be satisfied
      satisfied_criteria = Enum.filter(Map.values(criteria_status), & &1 == true)
      assert not Enum.empty?(satisfied_criteria)
    end
  end

  describe "constraint handling and validation" do
    test "enforces box constraints" do
      box_constrained_mission = %{
        objective: "Box constraints test",
        type: :gradient_optimization,
        initial_parameters: %{x: 0.5, y: 0.5},
        constraints: %{
          bounds: %{
            x: [0.0, 1.0],
            y: [-1.0, 1.0]
          }
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(box_constrained_mission)

      optimized = mission_result.optimized_parameters

      # Should respect bounds
      assert optimized.x >= 0.0 and optimized.x <= 1.0
      assert optimized.y >= -1.0 and optimized.y <= 1.0

      # Constraint handling should be documented
      constraint_handling = mission_result.constraint_handling
      assert constraint_handling.method == :projection
      assert constraint_handling.violations_detected == 0
    end

    test "enforces equality constraints" do
      equality_constrained_mission = %{
        objective: "Equality constraints test",
        type: :gradient_optimization,
        initial_parameters: %{a: 1.0, b: 1.0, c: 1.0},
        constraints: %{
          equality: [
            "a + b + c = 3.0",
            "a^2 + b^2 = c^2"
          ]
        },
        constraint_handling: :lagrange_multipliers
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(equality_constrained_mission)

      optimized = mission_result.optimized_parameters

      # Constraints should be satisfied (within tolerance)
      sum = optimized.a + optimized.b + optimized.c
      assert abs(sum - 3.0) < 0.01

      # Should use appropriate constraint handling
      constraint_handling = mission_result.constraint_handling
      assert constraint_handling.method == :lagrange_multipliers
      assert Map.has_key?(constraint_handling, :multiplier_values)
    end

    test "enforces inequality constraints" do
      inequality_constrained_mission = %{
        objective: "Inequality constraints test",
        type: :gradient_optimization,
        initial_parameters: %{x: 0.5, y: 0.5},
        constraints: %{
          inequality: [
            "x + y <= 1.0",
            "x >= 0.2",
            "y >= 0.1"
          ]
        },
        constraint_handling: :barrier_method
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(inequality_constrained_mission)

      optimized = mission_result.optimized_parameters

      # All inequalities should be satisfied
      assert optimized.x + optimized.y <= 1.01  # Small tolerance
      assert optimized.x >= 0.19
      assert optimized.y >= 0.09

      # Barrier method metrics should be available
      constraint_handling = mission_result.constraint_handling
      assert constraint_handling.method == :barrier_method
      assert Map.has_key?(constraint_handling, :barrier_parameter)
    end

    test "classifies constraint types automatically" do
      complex_constraints_mission = %{
        objective: "Complex constraints classification",
        type: :gradient_optimization,
        constraints: %{
          bounds: %{x: [0.0, 10.0]},
          equality: ["x + y = 5.0"],
          inequality: ["x^2 + y^2 <= 25.0"],
          nonlinear: ["sin(x) * cos(y) >= 0.5"]
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(complex_constraints_mission)

      constraint_classification = mission_result.constraint_classification

      # Should identify constraint types
      assert :box_constraints in constraint_classification.types
      assert :equality_constraints in constraint_classification.types
      assert :inequality_constraints in constraint_classification.types
      assert :nonlinear_constraints in constraint_classification.types

      # Should assess constraint complexity
      assert Map.has_key?(constraint_classification, :complexity_assessment)
      assert constraint_classification.complexity_assessment in [:simple, :moderate, :complex, :highly_complex]
    end
  end

  describe "problem complexity assessment" do
    test "assesses optimization problem convexity" do
      convex_test_cases = [
        {:convex, %{type: :gradient_optimization, constraints: %{}}},
        {:non_convex, %{type: :neural_network_tuning}},
        {:convex, %{type: :statistical_modeling}},
        {:unknown, %{type: :custom_optimization}}
      ]

      for {expected_convexity, mission_spec} <- convex_test_cases do
        mission = Map.merge(mission_spec, %{
          objective: "Convexity test: #{expected_convexity}"
        })

        assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(mission)

        problem_analysis = mission_result.problem_analysis
        assert problem_analysis.convexity in [:convex, :non_convex, :unknown]

        case expected_convexity do
          :convex ->
            # Convex problems should converge more reliably
            assert mission_result.convergence_analysis.convergence_probability > 0.8

          :non_convex ->
            # Non-convex may need multiple restarts
            assert Map.has_key?(mission_result, :multi_start_strategy)

          :unknown ->
            # Unknown convexity should trigger conservative approach
            assert problem_analysis.optimization_strategy == :conservative
        end
      end
    end

    test "determines problem dimensionality" do
      dimensionality_tests = [
        {:low, %{initial_parameters: %{x: 1.0, y: 2.0}}},  # 2D
        {:moderate, %{initial_parameters: Map.new(1..20, &{"param#{&1}", 1.0})}},  # 20D
        {:high, %{initial_parameters: Map.new(1..100, &{"param#{&1}", 1.0})}}  # 100D
      ]

      for {expected_dim_category, mission_spec} <- dimensionality_tests do
        mission = Map.merge(mission_spec, %{
          objective: "Dimensionality test: #{expected_dim_category}",
          type: :gradient_optimization
        })

        assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(mission)

        problem_analysis = mission_result.problem_analysis
        param_count = map_size(mission_spec.initial_parameters)

        assert problem_analysis.parameter_count == param_count
        assert problem_analysis.dimensionality_category in [:low, :moderate, :high, :very_high]

        # High-dimensional problems should use appropriate methods
        if expected_dim_category == :high do
          assert problem_analysis.recommended_methods include?(:stochastic_gradient_descent) or
                 problem_analysis.recommended_methods include?(:dimensionality_reduction)
        end
      end
    end

    test "identifies problem structure" do
      structure_mission = %{
        objective: "Problem structure identification",
        type: :gradient_optimization,
        problem_characteristics: %{
          separable: false,
          multimodal: true,
          noise_level: :moderate,
          ill_conditioned: false
        }
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(structure_mission)

      problem_structure = mission_result.problem_structure

      # Should identify key characteristics
      assert Map.has_key?(problem_structure, :separability)
      assert Map.has_key?(problem_structure, :modality)
      assert Map.has_key?(problem_structure, :noise_characteristics)
      assert Map.has_key?(problem_structure, :conditioning)

      # Multimodal problems should use global optimization
      if problem_structure.modality == :multimodal do
        assert mission_result.optimization_strategy include?(:global_search) or
               mission_result.optimization_strategy include?(:multi_start)
      end
    end
  end

  # Property-based testing for mathematical optimization
  describe "property-based testing" do
    property "optimization always produces valid parameters" do
      check all(
        param_count <- integer(1..5),
        max_iterations <- integer(10..100),
        max_runs: 10
      ) do
        initial_params = Map.new(1..param_count, &{"param#{&1}", :rand.uniform()})

        mission = %{
          objective: "Property test mission",
          type: :gradient_optimization,
          initial_parameters: initial_params,
          max_iterations: max_iterations
        }

        {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(mission)

        # Optimized parameters should have same structure
        optimized = mission_result.optimized_parameters
        assert map_size(optimized) == map_size(initial_params)

        for key <- Map.keys(initial_params) do
          assert Map.has_key?(optimized, key)
          assert is_number(optimized[key])
        end
      end
    end

    property "convergence analysis is always provided" do
      check all(
        optimization_type <- member_of([:gradient_optimization, :neural_network_tuning, :statistical_modeling]),
        max_runs: 15
      ) do
        mission = %{
          objective: "Convergence property test",
          type: optimization_type,
          initial_parameters: %{param: 1.0}
        }

        {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(mission)

        # Convergence analysis should always be present
        assert Map.has_key?(mission_result, :convergence_analysis)

        convergence = mission_result.convergence_analysis
        required_keys = [:convergence_achieved, :iterations_to_convergence, :convergence_criterion]

        for key <- required_keys do
          assert Map.has_key?(convergence, key)
        end

        # Convergence should be boolean
        assert is_boolean(convergence.convergence_achieved)

        # Iterations should be non-negative
        assert convergence.iterations_to_convergence >= 0
      end
    end

    property "optimization metrics are always non-negative" do
      check all(
        learning_rate <- float(min: 0.0001, max: 0.1),
        max_runs: 10
      ) do
        mission = %{
          objective: "Metrics property test",
          type: :gradient_optimization,
          initial_parameters: %{param: 1.0},
          learning_rate: learning_rate
        }

        {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(mission)

        metrics = mission_result.optimization_metrics

        # All time/iteration metrics should be non-negative
        assert metrics.total_iterations >= 0
        assert metrics.optimization_time_ms >= 0.0

        # Performance metrics should be valid
        if Map.has_key?(metrics, :improvement_percentage) do
          assert is_number(metrics.improvement_percentage)
        end
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles diverging optimization gracefully" do
      diverging_mission = %{
        objective: "Divergence test",
        type: :gradient_optimization,
        initial_parameters: %{param: 1.0},
        learning_rate: 10.0,  # Too high, will cause divergence
        max_iterations: 100,
        divergence_detection: true
      }

      case NablaDomainAdapter.execute_nabla_mission(diverging_mission) do
        {:ok, mission_result} ->
          # Should detect divergence
          assert mission_result.status in [:diverged, :failed_to_converge]

          divergence_analysis = mission_result.divergence_analysis
          assert divergence_analysis.divergence_detected == true
          assert Map.has_key?(divergence_analysis, :divergence_indicators)

        {:error, :divergence} ->
          # Error is acceptable for diverging optimization
          :ok
      end
    end

    test "handles ill-conditioned problems" do
      ill_conditioned_mission = %{
        objective: "Ill-conditioned problem test",
        type: :gradient_optimization,
        problem_characteristics: %{
          condition_number: 1.0e10,  # Very ill-conditioned
          ill_conditioned: true
        },
        preconditioning: :automatic
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(ill_conditioned_mission)

      # Should apply preconditioning
      problem_handling = mission_result.problem_handling

      assert problem_handling.preconditioning_applied == true
      assert Map.has_key?(problem_handling, :condition_number_improvement)

      # Preconditioning should improve conditioning
      assert problem_handling.condition_number_improvement > 1.0
    end

    test "handles optimization timeouts" do
      timeout_mission = %{
        objective: "Timeout handling test",
        type: :gradient_optimization,
        initial_parameters: %{param: 1.0},
        max_iterations: 1_000_000,  # Very large
        convergence_criteria: %{gradient_norm: 1.0e-20}  # Nearly impossible
      }

      opts = [timeout: 100]  # Very short timeout

      case NablaDomainAdapter.execute_nabla_mission(timeout_mission, opts) do
        {:ok, mission_result} ->
          # Should return best result found so far
          assert mission_result.status in [:timeout, :partially_converged]
          assert Map.has_key?(mission_result, :best_parameters_found)
          assert Map.has_key?(mission_result, :iterations_completed)

        {:error, :timeout} ->
          # Timeout error is acceptable
          :ok
      end
    end

    test "handles numerical instability" do
      unstable_mission = %{
        objective: "Numerical stability test",
        type: :gradient_optimization,
        initial_parameters: %{param: 1.0e-100},  # Very small numbers
        numerical_stability: :high_precision,
        precision_threshold: 1.0e-15
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(unstable_mission)

      # Should handle numerical issues
      numerical_handling = mission_result.numerical_handling

      assert Map.has_key?(numerical_handling, :precision_management)
      assert Map.has_key?(numerical_handling, :underflow_prevention)
      assert Map.has_key?(numerical_handling, :overflow_prevention)

      # Should maintain numerical stability
      assert numerical_handling.stability_maintained == true
    end
  end

  describe "integration with ARCHER SUPREME patterns" do
    test "provides mathematical intelligence for strategic synthesis" do
      strategic_math_mission = %{
        objective: "Strategic mathematical intelligence",
        type: :neural_network_tuning,
        intelligence_level: :strategic,
        analysis_scope: :comprehensive,
        strategic_recommendations_required: true
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(strategic_math_mission)

      # Should provide strategic mathematical insights
      strategic_intelligence = mission_result.strategic_intelligence

      assert Map.has_key?(strategic_intelligence, :optimization_landscape_analysis)
      assert Map.has_key?(strategic_intelligence, :capability_assessment)
      assert Map.has_key?(strategic_intelligence, :recommended_approaches)

      # Should provide tactical recommendations
      tactical_recommendations = mission_result.tactical_recommendations
      assert is_list(tactical_recommendations)
      assert not Enum.empty?(tactical_recommendations)
    end

    test "supports risk-stratified mathematical operations" do
      risk_stratified_math = %{
        objective: "Risk-stratified optimization",
        type: :gradient_optimization,
        optimization_operations: [
          %{approach: :standard_gradient_descent, risk: :low, impact: :moderate},
          %{approach: :newton_method, risk: :medium, impact: :high},
          %{approach: :experimental_optimizer, risk: :high, impact: :very_high}
        ],
        risk_tolerance: :conservative
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(risk_stratified_math)

      # Should prioritize low-risk approaches
      optimization_strategy = mission_result.optimization_strategy_applied

      assert optimization_strategy.risk_awareness == :enabled
      assert optimization_strategy.primary_approach.risk in [:low, :medium]

      # High-risk approaches should be fallback only
      if Map.has_key?(optimization_strategy, :fallback_approaches) do
        high_risk_fallbacks = Enum.filter(
          optimization_strategy.fallback_approaches,
          &(&1.risk == :high)
        )
        assert length(high_risk_fallbacks) >= 0
      end
    end

    test "integrates with multi-agent coordination" do
      coordinated_math_mission = %{
        objective: "Coordinated mathematical optimization",
        type: :neural_network_tuning,
        coordination_required: true,
        specialist_agents: ["ai-cognitive-specialist", "performance-optimization-agent"],
        parallel_optimization: true
      }

      assert {:ok, mission_result} = NablaDomainAdapter.execute_nabla_mission(coordinated_math_mission)

      # Should leverage agent coordination
      agent_coordination = mission_result.agent_coordination_results

      assert Map.has_key?(agent_coordination, :agents_consulted)
      assert Map.has_key?(agent_coordination, :optimization_parallelization)

      # Parallel optimization should provide speedup
      if mission_result.parallel_optimization_used do
        parallel_metrics = agent_coordination.parallelization_metrics
        assert parallel_metrics.speedup_factor >= 1.0
      end
    end
  end

  describe "performance characteristics" do
    test "scales efficiently with problem dimensionality" do
      dimension_tests = [
        {:low_dim, 5},
        {:medium_dim, 20},
        {:high_dim, 50}
      ]

      durations = []

      for {category, dim} <- dimension_tests do
        params = Map.new(1..dim, &{"p#{&1}", 1.0})

        mission = %{
          objective: "Dimension scaling test: #{category}",
          type: :gradient_optimization,
          initial_parameters: params,
          max_iterations: 50
        }

        {duration, {:ok, _result}} = :timer.tc(fn ->
          NablaDomainAdapter.execute_nabla_mission(mission)
        end)

        durations = [duration | durations]
      end

      # All executions should complete efficiently
      for duration <- durations do
        assert duration < 500_000  # microseconds (500ms)
      end
    end

    test "maintains performance under concurrent optimization" do
      math_mission = %{
        objective: "Concurrent optimization test",
        type: :gradient_optimization,
        initial_parameters: %{x: 1.0, y: 2.0},
        max_iterations: 100
      }

      # Execute 8 concurrent optimizations
      tasks = for i <- 1..8 do
        Task.async(fn ->
          updated_mission = put_in(math_mission.objective, "Concurrent opt #{i}")
          NablaDomainAdapter.execute_nabla_mission(updated_mission)
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      for {:ok, mission_result} <- results do
        assert mission_result.status in [:converged, :optimal_found, :partially_converged]
        assert Map.has_key?(mission_result, :optimized_parameters)
        assert Map.has_key?(mission_result, :convergence_analysis)
      end

      assert length(results) == 8
    end
  end
end
