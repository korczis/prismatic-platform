defmodule PrismaticCore.MonteCarlo.PropertyGenerators do
  @moduledoc """
  StreamData generators for property-based testing of Monte Carlo distributions.

  Provides comprehensive generators for all 25+ distribution types with
  mathematically valid parameter ranges.

  ## Usage

  ```elixir
  use ExUnitProperties
  import PrismaticCore.MonteCarlo.PropertyGenerators

  property "uniform samples are bounded" do
    check all params <- uniform_params() do
      sample = MonteCarlo.sample(:uniform, params)
      assert sample >= Map.get(params, :min) and sample <= Map.get(params, :max)
    end
  end
  ```
  """

  use ExUnitProperties

  # ===========================================================================
  # Basic Distribution Parameter Generators
  # ===========================================================================

  @doc "Generates valid uniform distribution parameters"
  def uniform_params do
    gen all min <- float(min: -1000, max: 999),
            spread <- float(min: 0.001, max: 1000) do
      [min: min, max: min + spread]
    end
  end

  @doc "Generates valid normal distribution parameters"
  def normal_params do
    gen all mean <- float(min: -1000, max: 1000),
            std <- float(min: 0.001, max: 100) do
      [mean: mean, std: std]
    end
  end

  @doc "Generates valid beta distribution parameters"
  def beta_params do
    gen all alpha <- float(min: 0.1, max: 50),
            beta_p <- float(min: 0.1, max: 50) do
      [alpha: alpha, beta: beta_p]
    end
  end

  @doc "Generates valid exponential distribution parameters"
  def exponential_params do
    gen all lambda <- float(min: 0.001, max: 100) do
      [lambda: lambda]
    end
  end

  @doc "Generates valid poisson distribution parameters"
  def poisson_params do
    gen all lambda <- float(min: 0.1, max: 100) do
      [lambda: lambda]
    end
  end

  @doc "Generates valid bernoulli distribution parameters"
  def bernoulli_params do
    gen all p <- float(min: 0, max: 1) do
      [p: p]
    end
  end

  # ===========================================================================
  # Extended Distribution Generators (for future distributions)
  # ===========================================================================

  @doc "Generates valid gamma distribution parameters"
  def gamma_params do
    gen all shape <- float(min: 0.1, max: 50),
            scale <- float(min: 0.1, max: 50) do
      [shape: shape, scale: scale]
    end
  end

  @doc "Generates valid log-normal distribution parameters"
  def lognormal_params do
    gen all mu <- float(min: -5, max: 5),
            sigma <- float(min: 0.01, max: 3) do
      [mu: mu, sigma: sigma]
    end
  end

  @doc "Generates valid weibull distribution parameters"
  def weibull_params do
    gen all shape <- float(min: 0.1, max: 10),
            scale <- float(min: 0.1, max: 100) do
      [shape: shape, scale: scale]
    end
  end

  @doc "Generates valid chi-squared distribution parameters"
  def chi_squared_params do
    gen all df <- integer(1..100) do
      [df: df]
    end
  end

  @doc "Generates valid Student's t distribution parameters"
  def t_params do
    gen all df <- integer(1..100),
            loc <- float(min: -10, max: 10),
            scale <- float(min: 0.1, max: 10) do
      [df: df, loc: loc, scale: scale]
    end
  end

  @doc "Generates valid F distribution parameters"
  def f_params do
    gen all df1 <- integer(1..100),
            df2 <- integer(1..100) do
      [df1: df1, df2: df2]
    end
  end

  @doc "Generates valid binomial distribution parameters"
  def binomial_params do
    gen all n <- integer(1..1000),
            p <- float(min: 0, max: 1) do
      [n: n, p: p]
    end
  end

  @doc "Generates valid negative binomial distribution parameters"
  def negative_binomial_params do
    gen all r <- integer(1..100),
            p <- float(min: 0.01, max: 0.99) do
      [r: r, p: p]
    end
  end

  @doc "Generates valid geometric distribution parameters"
  def geometric_params do
    gen all p <- float(min: 0.01, max: 0.99) do
      [p: p]
    end
  end

  @doc "Generates valid hypergeometric distribution parameters"
  def hypergeometric_params do
    gen all population <- integer(10..1000),
            success_states <- bind(constant(population), fn pop ->
              integer(1..(pop - 1))
            end),
            draws <- bind(constant({population, success_states}), fn {pop, _ss} ->
              integer(1..min(pop, 100))
            end) do
      [population: population, success_states: success_states, draws: draws]
    end
  end

  @doc "Generates valid triangular distribution parameters"
  def triangular_params do
    gen all a <- float(min: -100, max: 0),
            c <- float(min: 0, max: 50),
            b <- float(min: 50, max: 100) do
      [a: a, b: b, c: c]  # a <= c <= b
    end
  end

  @doc "Generates valid pareto distribution parameters"
  def pareto_params do
    gen all alpha <- float(min: 0.1, max: 10),
            xm <- float(min: 0.1, max: 100) do
      [alpha: alpha, xm: xm]
    end
  end

  @doc "Generates valid dirichlet distribution parameters"
  def dirichlet_params do
    gen all alpha <- list_of(float(min: 0.1, max: 10), min_length: 2, max_length: 10) do
      [alpha: alpha]
    end
  end

  @doc "Generates valid multivariate normal parameters (2D)"
  def multivariate_normal_2d_params do
    gen all mu1 <- float(min: -100, max: 100),
            mu2 <- float(min: -100, max: 100),
            sigma1 <- float(min: 0.1, max: 10),
            sigma2 <- float(min: 0.1, max: 10),
            rho <- float(min: -0.99, max: 0.99) do
      [
        mu: [mu1, mu2],
        sigma: [[sigma1 * sigma1, rho * sigma1 * sigma2],
                [rho * sigma1 * sigma2, sigma2 * sigma2]]
      ]
    end
  end

  # ===========================================================================
  # Simulation Parameter Generators
  # ===========================================================================

  @doc "Generates valid simulation parameters"
  def simulation_params do
    gen all iterations <- integer(100..10_000),
            parallel <- boolean(),
            collect_samples <- boolean() do
      [
        iterations: iterations,
        parallel: parallel,
        collect_samples: collect_samples
      ]
    end
  end

  @doc "Generates valid convergence simulation parameters"
  def convergence_params do
    gen all threshold <- float(min: 0.001, max: 0.1),
            min_iterations <- integer(100..1000),
            max_iterations <- integer(1000..50_000),
            batch_size <- integer(100..1000) do
      [
        convergence_threshold: threshold,
        min_iterations: min_iterations,
        max_iterations: max(max_iterations, min_iterations + 1000),
        batch_size: batch_size
      ]
    end
  end

  @doc "Generates valid ensemble simulation parameters"
  def ensemble_params do
    gen all ensemble_size <- integer(2..10),
            iterations <- integer(100..1000) do
      [
        ensemble_size: ensemble_size,
        iterations: iterations
      ]
    end
  end

  # ===========================================================================
  # Risk Analysis Parameter Generators
  # ===========================================================================

  @doc "Generates valid VaR confidence levels"
  def var_confidence_level do
    gen all level <- member_of([0.90, 0.95, 0.99, 0.995, 0.999]) do
      level
    end
  end

  @doc "Generates valid portfolio parameters"
  def portfolio_params do
    gen all initial_value <- float(min: 1000, max: 10_000_000),
            stock_weight <- float(min: 0, max: 1),
            volatility <- float(min: 0.05, max: 0.5),
            return <- float(min: -0.1, max: 0.3) do
      %{
        initial_value: initial_value,
        stock_weight: stock_weight,
        bond_weight: 1 - stock_weight,
        volatility: volatility,
        expected_return: return
      }
    end
  end

  @doc "Generates valid sensitivity analysis parameters"
  def sensitivity_params do
    gen all base_value <- float(min: 0.1, max: 10),
            variation_count <- integer(3..10) do
      %{
        base_value: base_value,
        test_values: Enum.map(0..(variation_count - 1), fn i ->
          base_value * (0.5 + i / variation_count)
        end)
      }
    end
  end

  # ===========================================================================
  # Flow and GenStage Parameter Generators
  # ===========================================================================

  @doc "Generates valid Flow simulation parameters"
  def flow_params do
    gen all iterations <- integer(100..5000),
            stages <- integer(1..16),
            max_demand <- integer(50..1000) do
      [
        iterations: iterations,
        stages: stages,
        max_demand: max_demand
      ]
    end
  end

  @doc "Generates valid windowed simulation parameters"
  def windowed_params do
    gen all iterations <- integer(500..5000),
            window_size <- integer(100..500) do
      [
        iterations: iterations,
        window_size: window_size
      ]
    end
  end

  @doc "Generates valid GenStage pipeline parameters"
  def gen_stage_params do
    gen all iterations <- integer(100..1000),
            batch_size <- integer(10..100) do
      [
        iterations: iterations,
        batch_size: batch_size
      ]
    end
  end

  # ===========================================================================
  # Integration Module Parameter Generators
  # ===========================================================================

  @doc "Generates valid MENDEL evolution parameters"
  def mendel_params do
    gen all generations <- integer(2..20),
            population_size <- integer(5..50),
            mutation_rate <- float(min: 0.01, max: 0.3),
            crossover_rate <- float(min: 0.5, max: 0.95) do
      [
        generations: generations,
        population_size: population_size,
        mutation_rate: mutation_rate,
        crossover_rate: crossover_rate,
        mc_iterations: 100
      ]
    end
  end

  @doc "Generates valid Mycelial ensemble parameters"
  def mycelial_params do
    gen all nodes <- integer(2..10),
            iterations_per_node <- integer(100..1000),
            aggregation <- member_of([:weighted_mean, :median, :consensus]) do
      [
        nodes: nodes,
        iterations_per_node: iterations_per_node,
        aggregation: aggregation
      ]
    end
  end

  @doc "Generates valid Societies simulation parameters"
  def societies_params do
    gen all agents <- integer(3..10),
            voting <- member_of([:weighted, :democratic, :unanimous]),
            quorum <- float(min: 0.5, max: 0.9) do
      [
        agents: agents,
        voting: voting,
        quorum: quorum,
        iterations: 100
      ]
    end
  end

  # ===========================================================================
  # Streaming Parameter Generators
  # ===========================================================================

  @doc "Generates valid streaming simulation parameters"
  def streaming_params do
    gen all batch_size <- integer(10..500),
            interval_ms <- integer(10..500),
            max_iterations <- member_of([100, 500, 1000, :infinity]) do
      [
        batch_size: batch_size,
        interval_ms: interval_ms,
        max_iterations: max_iterations
      ]
    end
  end

  # ===========================================================================
  # Composite Generators
  # ===========================================================================

  @doc "Generates any valid distribution type with parameters"
  def any_distribution_with_params do
    gen all {dist, params} <- one_of([
              tuple({constant(:uniform), uniform_params()}),
              tuple({constant(:normal), normal_params()}),
              tuple({constant(:beta), beta_params()}),
              tuple({constant(:exponential), exponential_params()}),
              tuple({constant(:poisson), poisson_params()}),
              tuple({constant(:bernoulli), bernoulli_params()})
            ]) do
      {dist, params}
    end
  end

  @doc "Generates a sample list with distribution"
  def sample_list(min_length \\ 10, max_length \\ 1000) do
    gen all {dist, params} <- any_distribution_with_params(),
            n <- integer(min_length..max_length) do
      samples = for _ <- 1..n, do: PrismaticCore.MonteCarlo.sample(dist, params)
      %{distribution: dist, params: params, samples: samples}
    end
  end

  @doc "Generates valid histogram parameters"
  def histogram_params do
    gen all num_bins <- integer(5..50) do
      [num_bins: num_bins]
    end
  end
end
