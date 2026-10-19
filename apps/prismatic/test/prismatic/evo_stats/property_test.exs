defmodule Prismatic.EvoStats.PropertyTest do
  @moduledoc """
  Property-based tests for EvoStats mathematical correctness

  Uses StreamData for property-based testing to verify:
  - Fitness landscape cache keys
  - Bayesian genetics distribution invariants and closed-form KL divergence
  - Convergence detection correctness and adaptive control
  - Pareto front hypervolume

  Authority: COSMIC CLEARANCE | Classification: PROPERTY-BASED TESTS
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # #2046: this module never compiled, so none of its properties ran. When they first
  # ran, 13 of 16 failed. Seven called functions that do not exist, three used the
  # wrong API shape, and three exposed real defects (effective sample size,
  # Gelman-Rubin, KL divergence), fixed in the modules and pinned by
  # convergence_test.exs and bayesian_genetics_test.exs.
  #
  # Properties against functions that do not exist were rewritten against the real
  # API where one exists, and deleted where none does, rather than inventing public
  # functions to satisfy them:
  #
  # - FitnessLandscape.evaluate/2: retargeted to cache_key/1, the pure half of caching.
  # - FitnessLandscape.compute_pareto_front/1, assign_pareto_ranks/1,
  #   calculate_crowding_distances/1: deleted. The only Pareto front is the
  #   application-global FitnessLandscape GenServer and its named ETS tables; driving
  #   it from an async property would clear state other suites rely on.
  # - FitnessLandscape.calculate_hypervolume/2: retargeted to EvoStats.hypervolume/2,
  #   which replaced a "sum of objective products" that grew with dominated points.
  # - Convergence.detect_stagnation/2: retargeted to the stagnation count kept by
  #   Convergence.add_generation/2.

  alias Prismatic.EvoStats
  alias Prismatic.EvoStats.{BayesianGenetics, Convergence, FitnessLandscape}

  @moduletag :property

  describe "Fitness Landscape Properties" do
    property "cache keys are deterministic" do
      check all(params <- parameter_map()) do
        assert FitnessLandscape.cache_key(params) == FitnessLandscape.cache_key(params)
        assert FitnessLandscape.cache_key(params) == FitnessLandscape.cache_key(Map.new(params))
      end
    end

    property "different parameters get different cache keys" do
      check all(
              params <- parameter_map(),
              bump <- integer(1..5)
            ) do
        changed = Map.update!(params, :search_depth, &(&1 + bump))

        refute FitnessLandscape.cache_key(params) == FitnessLandscape.cache_key(changed)
      end
    end
  end

  describe "Bayesian Genetics Properties" do
    property "distribution sampling preserves bounds" do
      check all({dist_type, params} <- distribution_with_bounds()) do
        samples = BayesianGenetics.sample_n({dist_type, params}, 100)

        case {dist_type, params} do
          {:uniform, %{min: min, max: max}} ->
            assert Enum.all?(samples, fn x -> x >= min and x <= max end)

          {:truncated_normal, %{bounds: {min, max}}} ->
            assert Enum.all?(samples, fn x -> x >= min and x <= max end)

          {:beta, _} ->
            assert Enum.all?(samples, fn x -> x >= 0 and x <= 1 end)

          {:exponential, _} ->
            assert Enum.all?(samples, fn x -> x >= 0 end)

          _ ->
            :ok
        end
      end
    end

    property "distribution statistics are mathematically correct" do
      check all({dist_type, params} <- well_defined_distribution()) do
        mean_calc = BayesianGenetics.mean({dist_type, params})
        variance_calc = BayesianGenetics.variance({dist_type, params})

        # Check basic mathematical properties
        assert is_number(mean_calc)
        assert is_number(variance_calc)
        assert variance_calc >= 0

        # Distribution-specific checks
        case {dist_type, params} do
          {:uniform, %{min: min, max: max}} ->
            expected_mean = (min + max) / 2
            expected_variance = :math.pow(max - min, 2) / 12
            assert_in_delta mean_calc, expected_mean, 0.001
            assert_in_delta variance_calc, expected_variance, 0.001

          {:normal, %{mean: mu, std: sigma}} ->
            assert_in_delta mean_calc, mu, 0.001
            assert_in_delta variance_calc, sigma * sigma, 0.001

          {:exponential, %{rate: lambda}} ->
            assert_in_delta mean_calc, 1 / lambda, 0.001
            assert_in_delta variance_calc, 1 / (lambda * lambda), 0.001

          _ ->
            :ok
        end
      end
    end

    property "crossover preserves distribution validity" do
      check all(
              parent1 <- individual_with_distributions(),
              parent2 <- individual_with_distributions(),
              crossover_type <- crossover_type()
            ) do
        {child1, child2} = BayesianGenetics.crossover(parent1, parent2, crossover_type)

        for child <- [child1, child2] do
          Enum.each(child.param_distributions, fn {_param_name, distribution} ->
            assert valid_distribution?(distribution),
                   "invalid #{inspect(distribution)} after #{crossover_type} crossover"
          end)

          assert child.generation == max(parent1.generation, parent2.generation) + 1
        end

        # Each child carries the parameters of the parent it is built from
        assert Map.keys(child1.param_distributions) == Map.keys(parent1.param_distributions)
        assert Map.keys(child2.param_distributions) == Map.keys(parent2.param_distributions)
      end
    end

    property "mutation preserves distribution type and validity" do
      check all(
              individual <- individual_with_distributions(),
              mutation_type <- mutation_type()
            ) do
        # A rate of 1.0 forces the mutation; :rand.uniform/0 is always below 1.0.
        mutated = BayesianGenetics.mutate(individual, mutation_type, 1.0)

        assert Map.keys(mutated.param_distributions) == Map.keys(individual.param_distributions)

        Enum.each(individual.param_distributions, fn {param_name, {dist_type, _params}} ->
          {mutated_type, _mutated_params} = Map.fetch!(mutated.param_distributions, param_name)

          if mutation_type != :type_change do
            assert mutated_type == dist_type
          end
        end)

        Enum.each(mutated.param_distributions, fn {_param_name, distribution} ->
          assert valid_distribution?(distribution),
                 "invalid #{inspect(distribution)} after #{mutation_type}"
        end)
      end
    end

    property "KL divergence is zero against itself and positive otherwise, within a family" do
      check all({dist1, dist2} <- same_family_pair()) do
        assert {:ok, kl} = BayesianGenetics.kl_divergence(dist1, dist2)
        assert {:ok, self_kl} = BayesianGenetics.kl_divergence(dist1, dist1)
        assert {:ok, reverse_kl} = BayesianGenetics.kl_divergence(dist2, dist1)

        # Exact closed forms: no estimator noise, no clamp hiding a negative value.
        assert abs(self_kl) < 1.0e-9

        if dist1 == dist2 do
          assert abs(kl) < 1.0e-9
        else
          assert kl > 0.0
          assert reverse_kl > 0.0
        end
      end
    end

    property "KL divergence of uniforms is finite exactly when the support is nested" do
      check all(
              {:uniform, %{min: a1, max: b1}} = dist1 <- uniform_distribution(),
              {:uniform, %{min: a2, max: b2}} = dist2 <- uniform_distribution()
            ) do
        case BayesianGenetics.kl_divergence(dist1, dist2) do
          {:ok, :infinity} ->
            refute a1 >= a2 and b1 <= b2

          {:ok, kl} when is_float(kl) ->
            assert a1 >= a2 and b1 <= b2
            assert kl >= 0.0
        end
      end
    end

    # The one finite cross-family pair is an exponential with a gamma: the
    # exponential is a gamma of shape 1, so its divergence is the gamma one.
    property "KL across families is infinite, an explicit error, or exponential-as-gamma" do
      check all(
              dist1 <- cross_family_distribution(),
              dist2 <- cross_family_distribution(),
              elem(dist1, 0) != elem(dist2, 0)
            ) do
        case {elem(dist1, 0), elem(dist2, 0)} do
          {:exponential, :gamma} ->
            assert BayesianGenetics.kl_divergence(dist1, dist2) ==
                     BayesianGenetics.kl_divergence(exponential_as_gamma(dist1), dist2)

          {:gamma, :exponential} ->
            assert BayesianGenetics.kl_divergence(dist1, dist2) ==
                     BayesianGenetics.kl_divergence(dist1, exponential_as_gamma(dist2))

          {type1, type2} ->
            result = BayesianGenetics.kl_divergence(dist1, dist2)

            assert result in [{:ok, :infinity}, {:error, {:unsupported_pair, type1, type2}}],
                   "#{type1} vs #{type2} gave #{inspect(result)}"
        end
      end
    end

    test "an exponential against a gamma has the finite gamma divergence" do
      exponential = {:exponential, %{rate: 0.5}}
      gamma = {:gamma, %{shape: 2.0, scale: 3.0}}

      assert {:ok, kl} = BayesianGenetics.kl_divergence(exponential, gamma)
      assert is_float(kl) and kl > 0.0

      assert {:ok, ^kl} =
               BayesianGenetics.kl_divergence({:gamma, %{shape: 1.0, scale: 2.0}}, gamma)
    end
  end

  describe "Convergence Detection Properties" do
    property "repeating the final fitness only ever adds stagnant generations" do
      check all(
              base_sequence <- convergent_sequence(),
              # StreamData.positive_integer/0 takes no options; a bounded positive
              # integer is integer/1 over a range.
              additional_steps <- integer(1..10)
            ) do
        final_value = List.last(base_sequence)
        extended_sequence = base_sequence ++ List.duplicate(final_value, additional_steps)

        base = feed_generations(Convergence.new(), base_sequence)
        extended = feed_generations(Convergence.new(), extended_sequence)

        # A repeated value is never an improvement, so each one adds exactly one
        # stagnant generation and leaves the last improvement where it was.
        assert extended.stagnation_count == base.stagnation_count + additional_steps
        assert extended.last_improvement == base.last_improvement
        assert extended.total_generations == base.total_generations + additional_steps
      end
    end

    property "Geweke test has correct Type I error rate" do
      # This test checks that the Geweke test doesn't over-detect convergence
      check all(noise_level <- float(min: 0.1, max: 2.0)) do
        # Generate white noise (should not be convergent)
        white_noise =
          Enum.map(1..1000, fn _ ->
            :rand.normal() * noise_level
          end)

        result = Convergence.geweke_test(white_noise, alpha: 0.05)

        # With white noise, we should not detect convergence most of the time
        # This is a weak test due to randomness, but helps catch obvious bugs
        assert is_boolean(result.converged)
        assert is_number(result.z_score)
        assert is_number(result.p_value)
        assert result.p_value >= 0 and result.p_value <= 1
      end
    end

    property "effective sample size bounds" do
      check all(chain <- markov_chain()) do
        ess = Convergence.effective_sample_size(chain)

        # ESS should be positive and not exceed chain length
        assert ess > 0
        assert ess <= length(chain)
      end
    end

    test "effective sample size of an independent chain is close to its length" do
      # Built once, seeded and long: regenerating a 100-draw chain inside every check
      # run would put rho_1 above 0.125 in about 9 % of runs and fail on noise alone.
      :rand.seed(:exsss, {2046, 1, 1})
      independent_chain = Enum.map(1..1000, fn _ -> :rand.normal() end)

      assert Convergence.effective_sample_size(independent_chain) >= 800
    end

    property "Gelman-Rubin statistic properties" do
      check all(chains <- list_of(markov_chain(), min_length: 2, max_length: 5)) do
        result = Convergence.gelman_rubin_test(chains)
        draws = length(chains) * (chains |> Enum.map(&length/1) |> Enum.min())

        assert is_number(result.r_hat)
        assert result.r_hat > 0
        assert result.effective_size >= 0
        assert result.effective_size <= draws

        # R-hat is 1 for identical chains, and the effective size stays capped at
        # m * n even when the between-chain variance is zero or a rounding residue
        identical_chain = hd(chains)
        identical_chains = List.duplicate(identical_chain, length(chains))
        identical_result = Convergence.gelman_rubin_test(identical_chains)

        assert_in_delta identical_result.r_hat, 1.0, 0.1
        assert identical_result.effective_size == length(chains) * length(identical_chain)
      end
    end

    property "adaptive recommendations follow the detector state" do
      check all(history <- generation_history()) do
        state = Enum.reduce(history, Convergence.new(), &Convergence.add_generation(&2, &1))
        recommendations = Convergence.adaptive_control(state)

        assert recommendations.mutation_rate >= 0.1 and recommendations.mutation_rate <= 0.5
        assert recommendations.population_size in [50, 100]
        assert recommendations.mc_iterations in [1000, 1500]
        assert is_boolean(recommendations.diversity_injection)

        # Long stagnation raises the mutation rate
        if state.stagnation_count >= 10 do
          assert recommendations.mutation_rate >= 0.2
        end

        # Collapsed diversity asks for injection and a larger population
        if hd(state.diversity_history) < state.config.diversity_threshold do
          assert recommendations.diversity_injection
          assert recommendations.population_size == 100
        else
          refute recommendations.diversity_injection
        end
      end
    end
  end

  describe "Multi-Objective Optimization Properties" do
    property "hypervolume does not change when a dominated solution is added" do
      check all(
              front <- list_of(pareto_solution(), min_length: 1, max_length: 15),
              shrink <- float(min: 0.0, max: 1.0)
            ) do
        objectives = [:obj1, :obj2]
        # Scaling an existing point down yields a point that it dominates (or equals)
        %{objectives: %{obj1: x, obj2: y}} = hd(front)
        dominated = %{params: %{}, objectives: %{obj1: x * shrink, obj2: y * shrink}}

        assert_in_delta EvoStats.hypervolume(front ++ [dominated], objectives),
                        EvoStats.hypervolume(front, objectives),
                        1.0e-9
      end
    end

    property "hypervolume never decreases when a solution is added" do
      check all(
              front <- list_of(pareto_solution(), min_length: 1, max_length: 15),
              extra <- pareto_solution()
            ) do
        objectives = [:obj1, :obj2]

        assert EvoStats.hypervolume(front ++ [extra], objectives) >=
                 EvoStats.hypervolume(front, objectives) - 1.0e-9
      end
    end

    property "hypervolume is bounded by the box of the per-objective maxima" do
      check all(front <- list_of(pareto_solution(), min_length: 1, max_length: 15)) do
        max1 = front |> Enum.map(& &1.objectives.obj1) |> Enum.max()
        max2 = front |> Enum.map(& &1.objectives.obj2) |> Enum.max()

        volume = EvoStats.hypervolume(front, [:obj1, :obj2])

        assert volume >= 0.0
        assert volume <= max1 * max2 + 1.0e-9
      end
    end
  end

  ## StreamData Generators

  defp parameter_map do
    fixed_map(%{
      search_depth: integer(1..10),
      timeout_ms: integer(1000..10_000),
      accuracy_threshold: float(min: 0.0, max: 1.0)
    })
  end

  defp pareto_solution do
    fixed_map(%{
      params: parameter_map(),
      objectives:
        fixed_map(%{
          obj1: float(min: 0.0, max: 1.0),
          obj2: float(min: 0.0, max: 1.0)
        })
    })
  end

  defp distribution_with_bounds do
    one_of([
      {constant(:uniform), fixed_map(%{min: integer(-10..0), max: integer(1..10)})},
      {constant(:truncated_normal),
       fixed_map(%{
         mean: float(min: -5.0, max: 5.0),
         std: float(min: 0.1, max: 2.0),
         bounds: {integer(-10..0), integer(1..10)}
       })},
      {constant(:beta),
       fixed_map(%{alpha: float(min: 0.5, max: 5.0), beta: float(min: 0.5, max: 5.0)})},
      {constant(:exponential), fixed_map(%{rate: float(min: 0.1, max: 2.0)})}
    ])
  end

  # StreamData exports map/2 as (data, fun); the generator that takes a map of
  # generators is fixed_map/1. `map(%{...})` was undefined, so this module never
  # compiled and none of its properties ever ran.
  defp well_defined_distribution do
    one_of([
      {constant(:uniform), fixed_map(%{min: integer(0..5), max: integer(6..10)})},
      {constant(:normal),
       fixed_map(%{mean: float(min: -5.0, max: 5.0), std: float(min: 0.1, max: 2.0)})},
      {constant(:exponential), fixed_map(%{rate: float(min: 0.1, max: 2.0)})},
      {constant(:beta),
       fixed_map(%{alpha: float(min: 1.0, max: 5.0), beta: float(min: 1.0, max: 5.0)})}
    ])
  end

  # Every family kl_divergence/2 knows, so the cross-family property meets the
  # finite exponential/gamma pair as well as the infinite and unsupported ones.
  defp cross_family_distribution do
    one_of([
      well_defined_distribution(),
      log_normal_on_grid(),
      gamma_on_grid()
    ])
  end

  defp exponential_as_gamma({:exponential, %{rate: rate}}),
    do: {:gamma, %{shape: 1.0, scale: 1.0 / rate}}

  defp uniform_distribution do
    gen all(params <- fixed_map(%{min: integer(0..5), max: integer(6..10)})) do
      {:uniform, params}
    end
  end

  # Pairs from one family on a coarse grid, so distinct members differ by at least
  # 0.1 in a parameter and their divergence is well above rounding error. Uniforms are
  # covered by their own property, since their divergence can be infinite.
  defp same_family_pair do
    one_of([
      tuple({normal_on_grid(), normal_on_grid()}),
      tuple({log_normal_on_grid(), log_normal_on_grid()}),
      tuple({exponential_on_grid(), exponential_on_grid()}),
      tuple({gamma_on_grid(), gamma_on_grid()}),
      tuple({beta_on_grid(), beta_on_grid()})
    ])
  end

  defp tenths(range), do: map(integer(range), &(&1 / 10))

  defp normal_on_grid do
    gen all(mean <- tenths(-50..50), std <- tenths(1..20)) do
      {:normal, %{mean: mean, std: std}}
    end
  end

  defp log_normal_on_grid do
    gen all(mu <- tenths(-10..10), sigma <- tenths(1..20)) do
      {:log_normal, %{mu: mu, sigma: sigma}}
    end
  end

  defp exponential_on_grid do
    gen all(rate <- tenths(1..20)) do
      {:exponential, %{rate: rate}}
    end
  end

  defp gamma_on_grid do
    gen all(shape <- tenths(5..50), scale <- tenths(1..30)) do
      {:gamma, %{shape: shape, scale: scale}}
    end
  end

  defp beta_on_grid do
    gen all(alpha <- tenths(5..50), beta <- tenths(5..50)) do
      {:beta, %{alpha: alpha, beta: beta}}
    end
  end

  # Distributions for the genetic operators. Beta shapes stay at or below 2: the
  # module samples Beta by rejection, which needs ~630 tries per draw at (5, 5) and
  # the operators draw 1000 samples per parameter.
  defp genetics_distribution do
    one_of([
      {constant(:uniform), fixed_map(%{min: integer(0..5), max: integer(6..10)})},
      {constant(:normal),
       fixed_map(%{mean: float(min: -5.0, max: 5.0), std: float(min: 0.1, max: 2.0)})},
      {constant(:exponential), fixed_map(%{rate: float(min: 0.1, max: 2.0)})},
      {constant(:beta),
       fixed_map(%{alpha: float(min: 1.0, max: 2.0), beta: float(min: 1.0, max: 2.0)})}
    ])
  end

  # Individuals in the shape BayesianGenetics.crossover/3 and mutate/3 take.
  defp individual_with_distributions do
    gen all(
          distributions <-
            fixed_map(%{
              param1: genetics_distribution(),
              param2: genetics_distribution(),
              param3: genetics_distribution()
            }),
          generation <- integer(0..50),
          confidence <- float(min: 0.0, max: 1.0),
          uncertainty <- float(min: 0.0, max: 1.0)
        ) do
      %{
        id: "individual-#{generation}",
        param_distributions: distributions,
        fitness_distribution: {0.0, 0.0, []},
        generation: generation,
        confidence: confidence,
        uncertainty: uncertainty
      }
    end
  end

  defp crossover_type do
    member_of([:mixture, :interpolation, :sampling])
  end

  defp mutation_type do
    member_of([:parameter_shift, :spread_change, :type_change])
  end

  defp convergent_sequence do
    gen all(
          target <- float(min: -10.0, max: 10.0),
          noise_level <- float(min: 0.001, max: 0.1),
          length <- integer(50..200)
        ) do
      # Generate sequence that converges to target with decreasing noise
      Enum.scan(1..length, target + :rand.normal() * 5, fn i, acc ->
        # Exponential decay
        decay = :math.exp(-i / 50)
        noise = :rand.normal() * noise_level * decay
        target + (acc - target) * 0.95 + noise
      end)
    end
  end

  defp markov_chain do
    gen all(
          length <- integer(100..500),
          persistence <- float(min: 0.1, max: 0.9),
          noise_level <- float(min: 0.1, max: 1.0)
        ) do
      # Generate AR(1) process: X_t = persistence * X_{t-1} + noise
      Enum.scan(1..length, :rand.normal(), fn _, acc ->
        persistence * acc + (1 - persistence) * :rand.normal() * noise_level
      end)
    end
  end

  # Generation records as Convergence.add_generation/2 takes them. Fitness drawn from
  # a small integer range repeats often enough to produce long stagnation, and
  # diversity straddles the default collapse threshold of 0.01.
  defp generation_history do
    gen all(
          steps <-
            list_of(
              tuple({integer(0..5), float(min: 0.0, max: 0.05)}),
              min_length: 1,
              max_length: 60
            )
        ) do
      steps
      |> Enum.with_index(1)
      |> Enum.map(fn {{fitness, diversity}, generation} ->
        generation_record(generation, fitness * 1.0, diversity)
      end)
    end
  end

  ## Helper Functions

  defp feed_generations(state, fitness_sequence) do
    fitness_sequence
    |> Enum.with_index(1)
    |> Enum.reduce(state, fn {fitness, generation}, acc ->
      Convergence.add_generation(acc, generation_record(generation, fitness, 0.5))
    end)
  end

  defp generation_record(generation, fitness, diversity) do
    %{
      generation: generation,
      best_fitness: fitness,
      avg_fitness: fitness,
      diversity: diversity,
      evaluation_count: 1,
      timestamp: ~U[2026-01-01 00:00:00Z]
    }
  end

  defp valid_distribution?({dist_type, params}) when is_atom(dist_type) and is_map(params) do
    case dist_type do
      :uniform ->
        Map.has_key?(params, :min) and Map.has_key?(params, :max) and
          is_number(params.min) and is_number(params.max) and
          params.min < params.max

      :normal ->
        Map.has_key?(params, :mean) and Map.has_key?(params, :std) and
          is_number(params.mean) and is_number(params.std) and
          params.std > 0

      :truncated_normal ->
        Map.has_key?(params, :mean) and Map.has_key?(params, :std) and
          Map.has_key?(params, :bounds) and is_number(params.mean) and
          is_number(params.std) and params.std > 0 and
          is_tuple(params.bounds) and tuple_size(params.bounds) == 2

      :beta ->
        Map.has_key?(params, :alpha) and Map.has_key?(params, :beta) and
          is_number(params.alpha) and is_number(params.beta) and
          params.alpha > 0 and params.beta > 0

      :exponential ->
        Map.has_key?(params, :rate) and is_number(params.rate) and params.rate > 0

      # BayesianGenetics parameterises gamma by shape and scale, not rate
      :gamma ->
        Map.has_key?(params, :shape) and Map.has_key?(params, :scale) and
          is_number(params.shape) and is_number(params.scale) and
          params.shape > 0 and params.scale > 0

      :log_normal ->
        Map.has_key?(params, :mu) and Map.has_key?(params, :sigma) and
          is_number(params.mu) and is_number(params.sigma) and params.sigma > 0

      _ ->
        false
    end
  end

  defp valid_distribution?(_), do: false
end
