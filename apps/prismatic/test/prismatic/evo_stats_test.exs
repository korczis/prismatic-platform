defmodule Prismatic.EvoStatsTest do
  @moduledoc """
  Comprehensive test suite for EvoStats - Monte Carlo + Genetics integration

  Tests cover all 7 domains from the 3NL implementation:
  1. Runtime Foundation
  2. Coordination Engine
  3. Fitness Evaluation
  4. Bayesian Genetics
  5. Convergence Intelligence
  6. Tooling Interface
  7. Observability

  Authority: COSMIC CLEARANCE | Classification: EVOLUTIONARY OPTIMIZATION TESTS
  """

  use ExUnit.Case, async: true
  alias Prismatic.EvoStats

  # Mock data for testing
  @test_config %{
    objective: :osint_quality,
    generations: 10,
    population_size: 20,
    parameters: %{
      search_depth: {:uniform, %{min: 1, max: 10}},
      timeout_ms: {:normal, %{mean: 5000, std: 1000}}
    },
    options: %{
      multi_objective: false,
      bayesian_genetics: true,
      aiad_guidance: true
    }
  }

  describe "EvoStats Context (Main API)" do
    test "evolve_and_validate/3 executes full evolution cycle" do
      assert {:ok, result} = EvoStats.evolve_and_validate(:osint_quality, @test_config, [])

      assert is_map(result)
      assert Map.has_key?(result, :best_individual)
      assert Map.has_key?(result, :fitness_history)
      assert Map.has_key?(result, :convergence_stats)
      assert Map.has_key?(result, :generation_count)
    end

    test "bayesian_optimize/3 uses distribution-valued parameters" do
      bayesian_config = %{
        parameters: %{
          search_depth: {:truncated_normal, %{mean: 5, std: 2, bounds: {1, 10}}},
          confidence: {:beta, %{alpha: 2, beta: 1}}
        },
        uncertainty_quantification: true,
        confidence_level: 0.95
      }

      assert {:ok, result} = EvoStats.bayesian_optimize(:performance, bayesian_config, [])

      assert Map.has_key?(result, :uncertainty_metrics)
      assert Map.has_key?(result, :confidence_intervals)
      assert result.uncertainty_quantification == true
    end

    test "find_robust_params/3 returns low variance solutions" do
      robust_config = Map.put(@test_config, :objective, :robust_performance)

      assert {:ok, result} = EvoStats.find_robust_params(:performance, robust_config, [])

      assert Map.has_key?(result, :robustness_metrics)
      assert result.variance_threshold != nil
      assert result.robust_solutions != []
    end

    test "pareto_optimize/3 handles multi-objective optimization" do
      pareto_config = %{
        @test_config
        | objective: :multi_objective,
          objectives: [
            %{name: :accuracy, weight: 0.6, minimize: false},
            %{name: :latency, weight: 0.4, minimize: true}
          ]
      }

      assert {:ok, result} = EvoStats.pareto_optimize(:multi_objective, pareto_config, [])

      assert Map.has_key?(result, :pareto_front)
      assert Map.has_key?(result, :hypervolume)
      assert result.pareto_front != []
    end

    test "distributed_evolve/4 coordinates across network" do
      network_config = Map.put(@test_config, :distributed, true)

      assert {:ok, result} =
               EvoStats.distributed_evolve(:performance, network_config, [], node_count: 2)

      assert Map.has_key?(result, :node_contributions)
      assert Map.has_key?(result, :consensus_metrics)
      assert result.distributed == true
    end
  end

  describe "EvoStats Supervisor" do
    test "starts and supervises child processes" do
      children = Supervisor.which_children(Prismatic.EvoStats.Supervisor)

      assert Enum.any?(children, fn {id, _pid, _type, _modules} ->
               id == Prismatic.EvoStats.Coordinator
             end)

      assert Enum.any?(children, fn {id, _pid, _type, _modules} ->
               id == Prismatic.EvoStats.FitnessLandscape
             end)

      assert Enum.any?(children, fn {id, _pid, _type, _modules} ->
               id == Prismatic.EvoStats.TelemetryBridge
             end)
    end

    test "restarts failed children" do
      # Test supervision strategy by killing a child process
      [{_, coordinator_pid, _, _}] =
        Supervisor.which_children(Prismatic.EvoStats.Supervisor)
        |> Enum.filter(fn {id, _, _, _} -> id == Prismatic.EvoStats.Coordinator end)

      Process.exit(coordinator_pid, :kill)

      # Wait for restart
      Process.sleep(100)

      # Verify new coordinator is running
      new_children = Supervisor.which_children(Prismatic.EvoStats.Supervisor)

      assert Enum.any?(new_children, fn {id, pid, _, _} ->
               id == Prismatic.EvoStats.Coordinator and pid != coordinator_pid
             end)
    end
  end

  describe "EvoStats Coordinator" do
    test "manages evolution cycles" do
      session_id = start_test_evolution()

      assert {:ok, status} = EvoStats.get_status(session_id)
      assert status.state in [:running, :converged, :stopped]
      assert is_integer(status.generation)
      assert is_number(status.best_fitness)
    end

    test "handles stigmergy trails" do
      session_id = start_test_evolution()

      # Allow some evolution cycles
      Process.sleep(500)

      assert {:ok, trails} = EvoStats.get_stigmergy_trails(session_id)
      assert is_list(trails.pheromone_levels)
      assert is_number(trails.decay_rate)
      assert trails.reinforcement_count >= 0
    end

    test "manages distributed crossover" do
      session_id = start_test_evolution(distributed: true)

      assert {:ok, crossover_stats} = EvoStats.get_crossover_stats(session_id)
      assert Map.has_key?(crossover_stats, :local_crossovers)
      assert Map.has_key?(crossover_stats, :foreign_genetic_material)
      assert crossover_stats.diversity_improvement >= 0
    end
  end

  describe "Fitness Landscape" do
    test "caches fitness evaluations" do
      params = %{search_depth: 5, timeout_ms: 3000}

      # First evaluation
      start_time = System.monotonic_time(:microsecond)
      {:ok, fitness1} = EvoStats.FitnessLandscape.evaluate(params, :osint_quality)
      first_duration = System.monotonic_time(:microsecond) - start_time

      # Second evaluation (should be cached)
      start_time = System.monotonic_time(:microsecond)
      {:ok, fitness2} = EvoStats.FitnessLandscape.evaluate(params, :osint_quality)
      second_duration = System.monotonic_time(:microsecond) - start_time

      assert fitness1 == fitness2
      # Cache should be much faster
      assert second_duration < first_duration / 2
    end

    test "maintains Pareto frontier" do
      # Add multiple solutions
      solutions = [
        %{params: %{a: 1, b: 2}, objectives: %{accuracy: 0.8, latency: 100}},
        %{params: %{a: 2, b: 1}, objectives: %{accuracy: 0.9, latency: 120}},
        %{params: %{a: 3, b: 0}, objectives: %{accuracy: 0.7, latency: 80}}
      ]

      Enum.each(solutions, fn sol ->
        EvoStats.FitnessLandscape.store_evaluation(sol.params, sol.objectives)
      end)

      {:ok, pareto_front} = EvoStats.FitnessLandscape.get_pareto_front()

      assert length(pareto_front) >= 2

      assert Enum.all?(pareto_front, fn point ->
               Map.has_key?(point, :dominance_rank) and
                 Map.has_key?(point, :crowding_distance)
             end)
    end

    test "calculates hypervolume indicator" do
      # Test multi-objective hypervolume calculation
      pareto_points = [
        %{objectives: %{obj1: 0.8, obj2: 0.2}},
        %{objectives: %{obj1: 0.6, obj2: 0.4}},
        %{objectives: %{obj1: 0.4, obj2: 0.7}}
      ]

      hypervolume =
        EvoStats.FitnessLandscape.calculate_hypervolume(
          pareto_points,
          reference_point: %{obj1: 0, obj2: 0}
        )

      assert is_number(hypervolume)
      assert hypervolume > 0
    end
  end

  describe "Bayesian Genetics" do
    test "samples from different distribution types" do
      distributions = [
        {:normal, %{mean: 5, std: 1}},
        {:uniform, %{min: 0, max: 10}},
        {:log_normal, %{mu: 1.5, sigma: 0.5}},
        {:beta, %{alpha: 2, beta: 5}},
        {:gamma, %{shape: 2, rate: 0.5}},
        {:exponential, %{rate: 0.2}}
      ]

      Enum.each(distributions, fn dist ->
        samples = EvoStats.BayesianGenetics.sample_n(dist, 100)

        assert length(samples) == 100
        assert Enum.all?(samples, &is_number/1)

        # Basic distribution property checks
        case dist do
          {:uniform, %{min: min, max: max}} ->
            assert Enum.all?(samples, fn x -> x >= min and x <= max end)

          {:beta, _} ->
            assert Enum.all?(samples, fn x -> x >= 0 and x <= 1 end)

          {:exponential, _} ->
            assert Enum.all?(samples, fn x -> x >= 0 end)

          _ ->
            :ok
        end
      end)
    end

    test "calculates distribution statistics" do
      dist = {:normal, %{mean: 10, std: 2}}

      mean = EvoStats.BayesianGenetics.mean(dist)
      variance = EvoStats.BayesianGenetics.variance(dist)
      {lower, upper} = EvoStats.BayesianGenetics.confidence_interval(dist, 0.95)

      assert_in_delta mean, 10, 0.01
      assert_in_delta variance, 4, 0.01
      assert lower < mean
      assert upper > mean
    end

    test "performs distribution-aware crossover" do
      parent1 = %{
        param1: {:normal, %{mean: 5, std: 1}},
        param2: {:uniform, %{min: 0, max: 10}}
      }

      parent2 = %{
        param1: {:normal, %{mean: 8, std: 1.5}},
        param2: {:uniform, %{min: 2, max: 12}}
      }

      offspring = EvoStats.BayesianGenetics.crossover(parent1, parent2, :mixture)

      assert Map.has_key?(offspring, :param1)
      assert Map.has_key?(offspring, :param2)

      # Offspring should be valid distributions
      assert {:normal, _} = offspring.param1
      assert {:uniform, _} = offspring.param2
    end

    test "performs distribution-aware mutation" do
      individual = %{
        param1: {:normal, %{mean: 5, std: 1}},
        param2: {:beta, %{alpha: 2, beta: 3}}
      }

      mutated = EvoStats.BayesianGenetics.mutate(individual, :parameter_shift, intensity: 0.1)

      assert Map.has_key?(mutated, :param1)
      assert Map.has_key?(mutated, :param2)

      # Parameters should still be valid distributions of same type
      assert {:normal, mutated_normal} = mutated.param1
      assert {:beta, mutated_beta} = mutated.param2

      assert is_number(mutated_normal.mean)
      assert is_number(mutated_beta.alpha)
    end

    test "calculates KL divergence between distributions" do
      dist1 = {:normal, %{mean: 5, std: 1}}
      dist2 = {:normal, %{mean: 6, std: 1.2}}

      assert {:ok, kl_div} = EvoStats.BayesianGenetics.kl_divergence(dist1, dist2)
      assert_in_delta kl_div, 0.376766001238399, 1.0e-12

      # The closed form for two equal normals evaluates to exactly zero
      assert {:ok, same_kl} = EvoStats.BayesianGenetics.kl_divergence(dist1, dist1)
      assert abs(same_kl) < 1.0e-12
    end
  end

  describe "Convergence Detection" do
    test "detects fitness stagnation" do
      fitness_history = [100, 105, 106, 106.1, 106.1, 106.1, 106.1, 106.1]

      stagnation =
        EvoStats.Convergence.detect_stagnation(
          fitness_history,
          window_size: 5,
          threshold: 0.01
        )

      assert stagnation.detected == true
      assert stagnation.stagnant_generations >= 5
    end

    test "performs Geweke convergence test" do
      # Simulate chain that converges
      chain = generate_convergent_chain(1000)

      geweke_result = EvoStats.Convergence.geweke_test(chain)

      assert Map.has_key?(geweke_result, :converged)
      assert Map.has_key?(geweke_result, :z_score)
      assert Map.has_key?(geweke_result, :p_value)
      assert is_boolean(geweke_result.converged)
    end

    test "calculates Gelman-Rubin statistic" do
      # Multiple chains for Gelman-Rubin test
      chains = Enum.map(1..3, fn _ -> generate_convergent_chain(500) end)

      gelman_rubin_result = EvoStats.Convergence.gelman_rubin_test(chains)

      assert Map.has_key?(gelman_rubin_result, :converged)
      assert Map.has_key?(gelman_rubin_result, :r_hat)
      assert Map.has_key?(gelman_rubin_result, :effective_size)
      assert is_boolean(gelman_rubin_result.converged)
    end

    test "calculates effective sample size" do
      chain = generate_autocorrelated_chain(1000)

      ess = EvoStats.Convergence.effective_sample_size(chain)

      assert is_integer(ess)
      assert ess > 0
      assert ess <= length(chain)
    end

    test "provides adaptive control recommendations" do
      convergence_state = %{
        fitness_stagnation: true,
        diversity_low: true,
        geweke_converged: false,
        gelman_rubin_converged: false,
        generation: 25
      }

      recommendations = EvoStats.Convergence.adaptive_control(convergence_state)

      assert is_number(recommendations.mutation_rate)
      assert is_integer(recommendations.population_size)
      assert is_integer(recommendations.mc_iterations)
      assert is_boolean(recommendations.diversity_injection)
    end
  end

  describe "AIAD Evolution" do
    test "creates AIAD guide with multiple agents" do
      guide_config = [
        agents: [:population_reviewer, :crossover_suggester, :stagnation_diagnostician],
        performance_tracking: true,
        learning_enabled: true
      ]

      guide = EvoStats.AIADEvolution.new(guide_config)

      assert Map.has_key?(guide, :agents)
      assert Map.has_key?(guide, :performance_history)
      assert length(Map.keys(guide.agents)) == 3
    end

    test "provides guided evolution recommendations" do
      guide = EvoStats.AIADEvolution.new([])

      evolution_state = %{
        generation: 15,
        best_fitness: 85.5,
        avg_fitness: 72.1,
        diversity: 0.4,
        stagnation_count: 3
      }

      {recommendations, updated_guide} =
        EvoStats.AIADEvolution.get_recommendations(
          guide,
          evolution_state
        )

      assert is_list(recommendations)
      assert recommendations != []
      assert Map.has_key?(updated_guide, :performance_history)

      Enum.each(recommendations, fn rec ->
        assert Map.has_key?(rec, :agent)
        assert Map.has_key?(rec, :suggestion)
        assert Map.has_key?(rec, :confidence)
      end)
    end

    test "tracks agent performance over time" do
      guide = EvoStats.AIADEvolution.new(performance_tracking: true)

      # Simulate multiple recommendation cycles
      evolution_states =
        Enum.map(1..5, fn gen ->
          %{generation: gen, best_fitness: 80 + gen * 2, avg_fitness: 70 + gen}
        end)

      final_guide =
        Enum.reduce(evolution_states, guide, fn state, acc_guide ->
          {_recommendations, updated_guide} =
            EvoStats.AIADEvolution.get_recommendations(
              acc_guide,
              state
            )

          updated_guide
        end)

      assert length(final_guide.performance_history) == 5

      assert Enum.all?(final_guide.performance_history, fn entry ->
               Map.has_key?(entry, :generation) and Map.has_key?(entry, :fitness_improvement)
             end)
    end
  end

  describe "Telemetry Integration" do
    test "emits telemetry events during evolution" do
      # Set up telemetry capture
      events = []
      test_pid = self()

      :telemetry.attach_many(
        "evo_stats_test",
        [
          [:evo_stats, :generation, :completed],
          [:evo_stats, :fitness, :improved],
          [:evo_stats, :convergence, :detected]
        ],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Start evolution that will emit events
      session_id = start_test_evolution()

      # Allow some evolution and collect events
      Process.sleep(1000)

      events = collect_telemetry_events([])

      assert events != []

      assert Enum.any?(events, fn {event, _, _} ->
               event == [:evo_stats, :generation, :completed]
             end)

      :telemetry.detach("evo_stats_test")
    end
  end

  describe "Mix Tasks" do
    test "evo_stats.evolve task executes" do
      # Test the mix task by capturing output
      {output, exit_code} =
        System.cmd("mix", ["evo_stats.evolve", "--generations", "5", "--dry-run"])

      assert exit_code == 0
      assert String.contains?(output, "Evolution configuration:")
      assert String.contains?(output, "generations: 5")
    end

    test "evo_stats.status task shows system status" do
      {output, exit_code} = System.cmd("mix", ["evo_stats.status"])

      assert exit_code == 0
      assert String.contains?(output, "EvoStats System Status")
      assert String.contains?(output, "Coordinator")
      assert String.contains?(output, "Fitness Landscape")
    end
  end

  describe "Property-Based Testing" do
    @tag :property
    test "fitness improvements are monotonic" do
      # Property: Best fitness should never decrease in elitist evolution
      session_id = start_test_evolution(elitism: true)

      fitness_history = collect_fitness_history(session_id, 10)

      # Check monotonic improvement
      improvements = Enum.zip(fitness_history, tl(fitness_history))
      assert Enum.all?(improvements, fn {prev, curr} -> curr >= prev end)
    end

    @tag :property
    test "Pareto front contains only non-dominated solutions" do
      # Property: No solution in Pareto front should dominate another
      pareto_front = generate_test_pareto_front(20)

      # Check non-domination property
      for i <- 0..(length(pareto_front) - 1) do
        for j <- 0..(length(pareto_front) - 1) do
          if i != j do
            sol_i = Enum.at(pareto_front, i)
            sol_j = Enum.at(pareto_front, j)

            refute dominates?(sol_i, sol_j),
                   "Solution #{i} dominates solution #{j} in Pareto front"
          end
        end
      end
    end

    @tag :property
    test "convergence detection is eventually correct" do
      # Property: Convergence should be detected for converged sequences
      converged_sequence = generate_converged_sequence(100)

      result = EvoStats.Convergence.geweke_test(converged_sequence)

      assert result.converged == true, "Failed to detect convergence in converged sequence"
    end
  end

  ## Test Helpers

  defp start_test_evolution(opts \\ []) do
    config = Enum.into(opts, @test_config)
    {:ok, session_id} = EvoStats.start_evolution(config)
    session_id
  end

  defp generate_convergent_chain(length) do
    # Generate chain that converges to a stationary distribution
    target = 50.0
    noise_scale = 2.0

    Enum.scan(1..length, 25.0, fn _, acc ->
      noise = :rand.normal() * noise_scale
      # Simple AR(1) process converging to target
      0.95 * acc + 0.05 * target + noise
    end)
  end

  defp generate_autocorrelated_chain(length) do
    # Generate chain with autocorrelation for ESS testing
    Enum.scan(1..length, 0.0, fn _, acc ->
      0.8 * acc + 0.2 * :rand.normal()
    end)
  end

  defp collect_telemetry_events(events) do
    receive do
      {:telemetry_event, event, measurements, metadata} ->
        collect_telemetry_events([{event, measurements, metadata} | events])
    after
      100 -> Enum.reverse(events)
    end
  end

  defp collect_fitness_history(session_id, generations) do
    Enum.map(1..generations, fn _ ->
      # Wait for evolution step
      Process.sleep(100)
      {:ok, status} = EvoStats.get_status(session_id)
      status.best_fitness
    end)
  end

  defp generate_test_pareto_front(size) do
    # Generate valid Pareto front for testing
    Enum.map(1..size, fn i ->
      x = i / size
      # Concave Pareto front
      y = 1 - x * x
      %{objectives: %{obj1: x, obj2: y}}
    end)
  end

  defp dominates?(sol_a, sol_b) do
    # Check if solution A dominates solution B (minimization assumed)
    obj_a = sol_a.objectives
    obj_b = sol_b.objectives

    all_better_or_equal =
      Enum.all?(obj_a, fn {key, val_a} ->
        val_a <= Map.get(obj_b, key, :infinity)
      end)

    at_least_one_strictly_better =
      Enum.any?(obj_a, fn {key, val_a} ->
        val_a < Map.get(obj_b, key, :infinity)
      end)

    all_better_or_equal and at_least_one_strictly_better
  end

  defp generate_converged_sequence(length) do
    # Generate sequence that has clearly converged
    base_value = 100.0
    small_noise = 0.01

    Enum.map(1..length, fn _ ->
      base_value + (:rand.uniform() - 0.5) * small_noise
    end)
  end
end
