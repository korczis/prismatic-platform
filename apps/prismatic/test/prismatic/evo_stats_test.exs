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

  # Not async: these tests drive the application-global Coordinator and
  # FitnessLandscape, clear the Pareto front, and kill the Coordinator to test its
  # restart. Running them beside other suites would disturb those suites' state.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.EvoStats
  alias Prismatic.EvoStats.AIADEvolution
  alias Prismatic.EvoStats.Convergence
  alias Prismatic.EvoStats.FitnessLandscape

  doctest Prismatic.EvoStats, only: [hypervolume: 2]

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

  # Every optimiser takes a simulation function `(params, opts) -> number` (a map of
  # objective values for pareto_optimize/4). The tests used to pass an atom such as
  # :performance there, which raised BadFunctionError, and used result keys none of
  # the functions return. They are kept small: these run synchronously in the
  # Coordinator.
  @small_run [generations: 3, population_size: 6, mc_iterations: 5]

  describe "EvoStats Context (Main API)" do
    test "evolve_and_validate/3 executes full evolution cycle" do
      assert {:ok, result} =
               EvoStats.evolve_and_validate(&peak_at_one/2, %{x: 0.5, y: 0.5}, @small_run)

      assert %{x: x, y: y} = result.best_params
      assert is_float(x) and is_float(y)
      assert is_float(result.best_fitness)
      assert result.generations == 3
      assert length(result.history) == 3
      assert Enum.map(result.history, & &1.generation) == [1, 2, 3]
      # Breeding used the Coordinator's default population of 50 after the first
      # generation.
      assert result.final_population_size == 6
    end

    test "bayesian_optimize/3 uses distribution-valued parameters" do
      # bayesian_optimize/3 samples keyword-style distributions.
      distributions = %{
        x: {:truncated_normal, [mean: 0.5, std: 0.2, bounds: {0.0, 1.0}]},
        y: {:uniform, [min: 0.0, max: 1.0]}
      }

      assert {:ok, result} =
               EvoStats.bayesian_optimize(&peak_at_one/2, distributions,
                 generations: 2,
                 population_size: 4,
                 samples_per_eval: 5,
                 mc_iterations: 40
               )

      # The distributions are sampled once into the initial population, so the
      # result carries point values drawn from them, not refined distributions.
      assert %{x: x, y: y} = result.best_distribution
      assert x >= 0.0 and x <= 1.0
      assert y >= 0.0 and y <= 1.0
      assert is_float(result.best_expected_fitness)
      {lower, upper} = result.confidence_interval
      assert lower <= upper
      assert length(result.samples) == 40
      assert length(result.history) == 2
    end

    test "find_robust_params/3 penalises variance" do
      noisy = fn params, _opts -> peak_at_one(params, []) + :rand.normal() * 0.1 end

      assert {:ok, result} =
               EvoStats.find_robust_params(noisy, %{x: 0.5, y: 0.5},
                 generations: 2,
                 min_samples: 20,
                 variance_penalty: 0.5
               )

      assert %{x: _, y: _} = result.robust_params
      assert result.fitness_std > 0.0

      assert_in_delta result.robustness_score,
                      result.mean_fitness - 0.5 * result.fitness_std,
                      1.0e-9
    end

    test "pareto_optimize/4 reports the hypervolume of the front it returns" do
      # The front is application-global; start it empty so earlier points cannot
      # dominate this run's points.
      :ok = FitnessLandscape.clear()
      on_exit(fn -> FitnessLandscape.clear() end)

      objectives = [:accuracy, :speed]

      simulation = fn params, _opts ->
        %{accuracy: abs(params.x) + 0.1, speed: abs(params.y) + 0.1}
      end

      assert {:ok, result} =
               EvoStats.pareto_optimize(simulation, %{x: 0.5, y: 0.5}, objectives,
                 generations: 2,
                 population_size: 6
               )

      assert result.pareto_front != []
      assert result.generations == 2
      assert result.hypervolume > 0.0
      assert result.hypervolume == EvoStats.hypervolume(result.pareto_front, objectives)
    end

    test "distributed_evolve/4 without nodes falls back to local evolution" do
      assert {:ok, result} =
               EvoStats.distributed_evolve(&peak_at_one/2, %{x: 0.5, y: 0.5}, [], @small_run)

      assert result.generations == 3
      assert result.final_population_size == 6
    end

    test "distributed_evolve/4 sizes the population to a multiple of the node count" do
      # Distribution across nodes is not implemented: the run is local, with
      # div(population_size, nodes) individuals per node.
      opts = Keyword.put(@small_run, :population_size, 7)
      nodes = [:"a@127.0.0.1", :"b@127.0.0.1"]

      assert {:ok, result} =
               EvoStats.distributed_evolve(&peak_at_one/2, %{x: 0.5, y: 0.5}, nodes, opts)

      assert result.final_population_size == 6
    end

    test "get_fitness_landscape/2 reports the front's hypervolume, not its size" do
      :ok = FitnessLandscape.clear()
      on_exit(fn -> FitnessLandscape.clear() end)

      assert :ok = FitnessLandscape.add_to_pareto(%{p: 1}, %{a: 2.0, b: 1.0})
      assert :ok = FitnessLandscape.add_to_pareto(%{p: 2}, %{a: 1.0, b: 2.0})

      session_id = start_test_evolution()
      assert {:ok, landscape} = EvoStats.get_fitness_landscape(session_id)

      # Two unit-overlapping boxes: 2 + 2 - 1. The field used to carry the count, 2.
      assert landscape.hypervolume == 3.0
      assert length(landscape.pareto_front) == 2
      assert landscape.objectives == [:a, :b]
    end
  end

  # EvoStats.pareto_optimize/4 reported a "hypervolume" that was the sum of objective
  # products, which grows when a dominated point is added (#2046).
  describe "EvoStats.hypervolume/2" do
    test "two points overlapping in one unit square" do
      front = [%{objectives: %{a: 2.0, b: 1.0}}, %{objectives: %{a: 1.0, b: 2.0}}]

      # Union of a 2x1 and a 1x2 box. The sum of objective products said 4.0.
      assert EvoStats.hypervolume(front, [:a, :b]) == 3.0
    end

    test "a dominated point adds nothing" do
      front = [%{objectives: %{a: 1.0, b: 1.0}}]
      dominated = %{objectives: %{a: 0.5, b: 0.5}}

      assert EvoStats.hypervolume(front, [:a, :b]) == 1.0
      assert EvoStats.hypervolume(front ++ [dominated], [:a, :b]) == 1.0
    end

    test "a three-point front in two objectives" do
      front = [
        %{objectives: %{obj1: 0.8, obj2: 0.2}},
        %{objectives: %{obj1: 0.6, obj2: 0.4}},
        %{objectives: %{obj1: 0.4, obj2: 0.7}}
      ]

      # 0.2 * 0.2 + 0.2 * 0.4 + 0.4 * 0.7
      assert_in_delta EvoStats.hypervolume(front, [:obj1, :obj2]), 0.40, 1.0e-12
    end

    test "three objectives" do
      front = [
        %{objectives: %{a: 1.0, b: 1.0, c: 1.0}},
        %{objectives: %{a: 2.0, b: 0.5, c: 0.5}}
      ]

      # Unit cube plus the 1 x 0.5 x 0.5 slab beyond it.
      assert_in_delta EvoStats.hypervolume(front, [:a, :b, :c]), 1.25, 1.0e-12
    end

    test "non-positive and missing objectives contribute nothing" do
      assert EvoStats.hypervolume([%{objectives: %{a: -1.0, b: 5.0}}], [:a, :b]) == 0.0
      assert EvoStats.hypervolume([%{objectives: %{a: 3.0}}], [:a, :b]) == 0.0
      assert EvoStats.hypervolume([%{objectives: %{a: 3.0}}], []) == 0.0
      assert EvoStats.hypervolume([%{params: %{x: 1}}], [:a]) == 0.0
      # An :objectives value that is not a map is malformed, not a crash.
      assert EvoStats.hypervolume([%{objectives: nil}, %{objectives: [a: 2.0]}], [:a]) == 0.0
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

    test "exposes stigmergy trails as trail records" do
      # There is no get_stigmergy_trails/1 or per-session trail; the Coordinator
      # keeps one trail map, reinforced by elite parameters from peers.
      trails = EvoStats.get_pheromone_trails()

      assert is_map(trails)

      for {key, trail} <- trails do
        assert is_binary(key)
        assert trail.strength > 0.01
        assert is_list(trail.contributors)
      end
    end

    # "manages distributed crossover" was removed: it called get_crossover_stats/1,
    # which does not exist, and no crossover statistics are kept per session.
  end

  describe "Fitness Landscape" do
    # FitnessLandscape has no evaluate/2 or store_evaluation/2 (#2046); caching is
    # cache_key/1 plus store/4 and lookup/1. A Pareto-front test was removed rather
    # than rewritten: the front is application-global state shared with other suites.
    test "caches fitness evaluations" do
      params = %{search_depth: 5, timeout_ms: 3000, run: System.unique_integer([:positive])}
      key = EvoStats.FitnessLandscape.cache_key(params)

      assert EvoStats.FitnessLandscape.lookup(key) == :miss
      assert :ok = EvoStats.FitnessLandscape.store(key, 0.75, params)
      assert EvoStats.FitnessLandscape.lookup(key) == {:ok, 0.75}
      assert EvoStats.FitnessLandscape.cache_key(params) == key
    end

    test "calculates hypervolume indicator" do
      pareto_points = [
        %{objectives: %{obj1: 0.8, obj2: 0.2}},
        %{objectives: %{obj1: 0.6, obj2: 0.4}},
        %{objectives: %{obj1: 0.4, obj2: 0.7}}
      ]

      # Union of the three boxes from the origin: 0.2 * 0.2 + 0.2 * 0.4 + 0.4 * 0.7.
      # The former "sum of objective products" gave 0.68.
      assert_in_delta EvoStats.hypervolume(pareto_points, [:obj1, :obj2]), 0.40, 1.0e-12
    end
  end

  describe "Bayesian Genetics" do
    test "samples from different distribution types" do
      distributions = [
        {:normal, %{mean: 5, std: 1}},
        {:uniform, %{min: 0, max: 10}},
        {:log_normal, %{mu: 1.5, sigma: 0.5}},
        {:beta, %{alpha: 2, beta: 5}},
        {:gamma, %{shape: 2, scale: 2.0}},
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
      parent1 =
        dist_individual(%{
          param1: {:normal, %{mean: 5, std: 1}},
          param2: {:uniform, %{min: 0, max: 10}}
        })

      parent2 =
        dist_individual(%{
          param1: {:normal, %{mean: 8, std: 1.5}},
          param2: {:uniform, %{min: 2, max: 12}}
        })

      # crossover/3 takes individuals and returns both children
      {child1, child2} = EvoStats.BayesianGenetics.crossover(parent1, parent2, :mixture)

      for child <- [child1, child2] do
        assert {:normal, %{mean: mean, std: std}} = child.param_distributions.param1
        assert {:uniform, %{min: min, max: max}} = child.param_distributions.param2

        # A 70/30 blend stays between the parents
        assert mean >= 5 and mean <= 8
        assert std >= 1 and std <= 1.5
        assert min >= 0 and min <= 2
        assert max >= 10 and max <= 12
      end
    end

    test "performs distribution-aware mutation" do
      individual =
        dist_individual(%{
          param1: {:normal, %{mean: 5, std: 1}},
          param2: {:beta, %{alpha: 2, beta: 3}}
        })

      # The third argument is the mutation rate; 1.0 forces the mutation.
      mutated = EvoStats.BayesianGenetics.mutate(individual, :parameter_shift, 1.0)

      # Parameters should still be valid distributions of same type
      assert {:normal, mutated_normal} = mutated.param_distributions.param1
      assert {:beta, mutated_beta} = mutated.param_distributions.param2

      assert is_number(mutated_normal.mean)
      assert mutated_normal.std > 0
      assert is_number(mutated_beta.alpha)
      assert mutated.uncertainty > individual.uncertainty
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
      # Convergence has no detect_stagnation/2 (#2046); the detector counts stagnant
      # generations as they are added.
      fitness_history = [100, 105, 106, 106.1, 106.1, 106.1, 106.1, 106.1]

      state = feed_fitness(EvoStats.Convergence.new(), fitness_history)

      # 106.1 first arrives as an improvement; its four repeats are stagnant
      assert state.stagnation_count == 4
      assert state.last_improvement == 4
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
      # adaptive_control/1 reads the detector state built by new/1 and
      # add_generation/2: 25 generations with no improvement after the first, and
      # diversity below the default collapse threshold of 0.01.
      state = feed_fitness(EvoStats.Convergence.new(), List.duplicate(50.0, 25), 0.005)

      recommendations = EvoStats.Convergence.adaptive_control(state)

      assert state.stagnation_count == 24
      assert_in_delta recommendations.mutation_rate, 0.3, 1.0e-12
      assert recommendations.population_size == 100
      assert recommendations.mc_iterations == 1500
      assert recommendations.diversity_injection
    end
  end

  describe "AIAD Evolution" do
    test "creates AIAD guide with multiple agents" do
      agents = [:population_reviewer, :crossover_suggester, :stagnation_diagnostician]

      guide = AIADEvolution.new(agents: agents)

      # agents is a list of agent configs, not a map; there is no
      # :performance_history, the per-agent record is :performance_metrics.
      assert Enum.map(guide.agents, & &1.type) == agents
      assert guide.performance_metrics |> Map.keys() |> Enum.sort() == Enum.sort(agents)
      assert guide.invocation_history == []
    end

    test "provides guided evolution recommendations" do
      # exploration_rate 1.0 activates every agent. A flat fitness history with one
      # individual is stagnation with no diversity problem, which the diagnostician
      # reads as insufficient selection pressure.
      guide =
        AIADEvolution.new(agents: [:stagnation_diagnostician], config: %{exploration_rate: 1.0})

      {recommendations, updated_guide} =
        AIADEvolution.get_recommendations(guide, stagnant_state(15))

      assert [recommendation] = recommendations
      assert recommendation.agent == :stagnation_diagnostician
      assert recommendation.recommendation_type == :increase_selection
      assert recommendation.generation == 15
      assert recommendation.confidence == 0.75
      assert is_binary(recommendation.reasoning)

      assert [invocation] = updated_guide.invocation_history
      assert invocation.outcome == :success
    end

    test "tracks agent performance over time" do
      guide = AIADEvolution.new(agents: [:stagnation_diagnostician])
      recommendation = %{agent: :stagnation_diagnostician}

      improved = AIADEvolution.update_performance(guide, [recommendation], 0.5)
      metrics = improved.performance_metrics.stagnation_diagnostician

      # Exponential moving average with learning rate 0.1 from 0.5 / 0.0.
      assert_in_delta metrics.success_rate, 0.55, 1.0e-12
      assert_in_delta metrics.avg_improvement, 0.05, 1.0e-12

      worsened = AIADEvolution.update_performance(improved, [recommendation], -0.5)
      metrics = worsened.performance_metrics.stagnation_diagnostician

      assert_in_delta metrics.success_rate, 0.495, 1.0e-12
      assert_in_delta metrics.avg_improvement, -0.005, 1.0e-12
    end
  end

  describe "Telemetry Integration" do
    test "emits telemetry events during evolution" do
      # The events are [:evo_stats, :generation, :complete] and
      # [:evo_stats, :evolution, :complete]; the test listened for :completed, and
      # start_evolution/1 only registers a session, it runs no generations.
      test_pid = self()
      handler_id = "evo-stats-test-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach_many(
          handler_id,
          [[:evo_stats, :generation, :complete], [:evo_stats, :evolution, :complete]],
          fn event, measurements, _metadata, _config ->
            send(test_pid, {:telemetry_event, event, measurements})
          end,
          nil
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      assert {:ok, _result} =
               EvoStats.evolve_and_validate(&peak_at_one/2, %{x: 0.5, y: 0.5}, @small_run)

      assert_receive {:telemetry_event, [:evo_stats, :generation, :complete], _}, 1_000
      assert_receive {:telemetry_event, [:evo_stats, :evolution, :complete], _}, 1_000
    end
  end

  describe "Mix Tasks" do
    # Run in-process: spawning `mix` from inside `mix test` starts a second VM that
    # recompiles the umbrella (the nested-mix class of #2069).
    test "evo_stats.evolve runs the demo" do
      output =
        capture_io(fn ->
          Mix.Tasks.EvoStats.Evolve.run(
            ~w(--demo --generations 2 --population 6 --mc-iterations 5)
          )
        end)

      assert output =~ "Generations: 2"
      assert output =~ "EVOLUTION COMPLETE"
      assert output =~ "Best Fitness:"
    end

    test "evo_stats.evolve refuses to run without --demo" do
      stderr =
        capture_io(:stderr, fn ->
          assert catch_exit(Mix.Tasks.EvoStats.Evolve.run([])) == {:shutdown, 1}
        end)

      assert stderr =~ "--demo flag required"
    end

    test "evo_stats.status task shows system status" do
      output = capture_io(fn -> Mix.Tasks.EvoStats.Status.run([]) end)

      assert output =~ "EVOSTATS SYSTEM STATUS"
      assert output =~ "Component Health:"
      assert output =~ "coordinator: healthy"
      assert output =~ "fitness_landscape: healthy"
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

  # Deterministic objective with its maximum, 0.0, at x = y = 1.0.
  defp peak_at_one(params, _opts) do
    -(:math.pow(params.x - 1.0, 2) + :math.pow(params.y - 1.0, 2))
  end

  defp stagnant_state(generation) do
    %{
      generation: generation,
      population: %{individuals: [%{fitness: 50.0}]},
      fitness_history: List.duplicate(50.0, 12),
      diversity_history: [],
      operator_performance: %{},
      convergence_state: Convergence.new(),
      recommendations_history: []
    }
  end

  defp start_test_evolution(opts \\ []) do
    config = Enum.into(opts, @test_config)
    {:ok, session_id} = EvoStats.start_evolution(config)
    session_id
  end

  defp dist_individual(param_distributions) do
    %{
      id: "test-individual",
      param_distributions: param_distributions,
      fitness_distribution: {0.0, 0.0, []},
      generation: 0,
      confidence: 0.5,
      uncertainty: 0.2
    }
  end

  defp feed_fitness(state, fitness_history, diversity \\ 0.5) do
    fitness_history
    |> Enum.with_index(1)
    |> Enum.reduce(state, fn {fitness, generation}, acc ->
      EvoStats.Convergence.add_generation(acc, %{
        generation: generation,
        best_fitness: fitness,
        avg_fitness: fitness,
        diversity: diversity,
        evaluation_count: 1,
        timestamp: ~U[2026-01-01 00:00:00Z]
      })
    end)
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
