defmodule PrismaticMonteCarlo do
  @moduledoc """
  # Prismatic Monte Carlo Simulation Engine

  General-purpose Monte Carlo simulation framework for probabilistic analysis,
  risk assessment, and uncertainty quantification across the Prismatic platform.

  ## Overview

  This module provides a comprehensive Monte Carlo simulation toolkit with:
  - **Multiple Distribution Support** - Uniform, Normal, Beta, Exponential, custom
  - **Parallel Execution** - Flow-based parallel simulation runs
  - **Statistical Analysis** - Mean, variance, percentiles, confidence intervals
  - **Convergence Detection** - Early stopping when results stabilize
  - **Reproducibility** - Seed-based random generation for deterministic testing

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                     Monte Carlo Engine                          │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Distributions │  │   Simulator     │  │   Analyzer     │  │
  │  │  - Uniform      │  │  - Sequential   │  │  - Statistics  │  │
  │  │  - Normal       │  │  - Parallel     │  │  - Percentiles │  │
  │  │  - Beta         │  │  - Convergent   │  │  - CI          │  │
  │  │  - Exponential  │  │                 │  │  - Histogram   │  │
  │  │  - Custom       │  │                 │  │                │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

  ### Basic Simulation

  ```elixir
  alias PrismaticMonteCarlo, as: MonteCarlo

  # Define a simple simulation function
  simulation_fn = fn _iteration, params ->
    # Simulate investment return
    market_return = MonteCarlo.sample(:normal, mean: 0.08, std: 0.15)
    investment = params.initial_investment
    investment * (1 + market_return)
  end

  # Run simulation
  {:ok, result} = MonteCarlo.simulate(
    simulation_fn,
    %{initial_investment: 100_000},
    iterations: 10_000
  )

  # Analyze results
  IO.puts("Expected value: \#{result.statistics.mean}")
  IO.puts("95% CI: \#{inspect(result.statistics.confidence_interval_95)}")
  ```

  ### Risk Assessment

  ```elixir
  # Define risk scenario
  risk_fn = fn _iter, params ->
    # Multiple risk factors
    market_risk = MonteCarlo.sample(:normal, mean: 0, std: params.market_vol)
    credit_risk = MonteCarlo.sample(:beta, alpha: 2, beta: 5)
    operational_risk = MonteCarlo.sample(:exponential, lambda: 0.1)

    %{
      market_loss: abs(market_risk) * params.exposure,
      credit_loss: credit_risk * params.credit_exposure,
      operational_loss: operational_risk * params.op_budget
    }
  end

  {:ok, result} = MonteCarlo.simulate(
    risk_fn,
    %{market_vol: 0.2, exposure: 1_000_000, credit_exposure: 500_000, op_budget: 100_000},
    iterations: 50_000,
    parallel: true
  )
  ```

  ### Convergence-Based Simulation

  ```elixir
  {:ok, result} = MonteCarlo.simulate_until_converged(
    simulation_fn,
    params,
    convergence_threshold: 0.01,
    min_iterations: 1000,
    max_iterations: 100_000
  )
  ```

  ## AIAD Integration

  This module is fully integrated with AIAD for:
  - Automated test generation with Monte Carlo scenarios
  - Risk assessment in due diligence workflows
  - Confidence interval estimation for OSINT data
  - Bayesian prior/posterior validation
  """

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Distribution specification"
  @type distribution ::
          :uniform
          | :normal
          | :log_normal
          | :beta
          | :exponential
          | :poisson
          | :bernoulli
          | :triangular
          | :weibull
          | :pareto
          | :cauchy
          | :students_t
          | :chi_squared
          | {:custom, (keyword() -> float())}

  @typedoc "Simulation result"
  @type simulation_result :: %{
          iterations: non_neg_integer(),
          samples: [term()],
          statistics: statistics(),
          converged: boolean(),
          execution_time_ms: non_neg_integer(),
          metadata: map()
        }

  @typedoc "Statistical summary"
  @type statistics :: %{
          mean: float(),
          variance: float(),
          std_dev: float(),
          min: float(),
          max: float(),
          median: float(),
          percentiles: %{integer() => float()},
          confidence_interval_95: {float(), float()},
          confidence_interval_99: {float(), float()},
          skewness: float(),
          kurtosis: float()
        }

  @typedoc "Histogram bin"
  @type histogram_bin :: %{
          lower: float(),
          upper: float(),
          count: non_neg_integer(),
          frequency: float()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_iterations 10_000
  @default_seed nil
  @default_parallel false
  @default_convergence_threshold 0.01
  @default_percentiles [5, 10, 25, 50, 75, 90, 95, 99]

  # ===========================================================================
  # Public API - Sampling
  # ===========================================================================

  @doc """
  Samples a value from the specified distribution.

  ## Distributions

  ### Continuous Distributions
  - `:uniform` - Uniform distribution (opts: `min`, `max`)
  - `:normal` - Normal/Gaussian distribution (opts: `mean`, `std`)
  - `:log_normal` - Log-normal distribution (opts: `mu`, `sigma`)
  - `:beta` - Beta distribution (opts: `alpha`, `beta`)
  - `:exponential` - Exponential distribution (opts: `lambda`)
  - `:triangular` - Triangular distribution (opts: `min`, `mode`, `max`)
  - `:weibull` - Weibull distribution (opts: `shape`, `scale`)
  - `:pareto` - Pareto distribution (opts: `alpha`, `x_min`)
  - `:cauchy` - Cauchy distribution (opts: `location`, `scale`)
  - `:students_t` - Student's t distribution (opts: `df`)
  - `:chi_squared` - Chi-squared distribution (opts: `df`)

  ### Discrete Distributions
  - `:poisson` - Poisson distribution (opts: `lambda`)
  - `:bernoulli` - Bernoulli distribution (opts: `p`)

  ### Custom Distributions
  - `{:custom, fn}` - Custom distribution function

  ## Examples

      iex> MonteCarlo.sample(:uniform, min: 0, max: 1)
      0.7234...

      iex> MonteCarlo.sample(:normal, mean: 100, std: 15)
      112.5...

      iex> MonteCarlo.sample(:triangular, min: 0, mode: 50, max: 100)
      45.2...

      iex> MonteCarlo.sample(:weibull, shape: 2, scale: 1)
      0.89...

      iex> MonteCarlo.sample(:students_t, df: 5)
      -0.34...
  """
  @spec sample(distribution(), keyword()) :: float()
  def sample(distribution, opts \\ [])

  def sample(:uniform, opts) do
    min = Keyword.get(opts, :min, 0.0)
    max = Keyword.get(opts, :max, 1.0)
    min + :rand.uniform() * (max - min)
  end

  def sample(:normal, opts) do
    mean = Keyword.get(opts, :mean, 0.0)
    std = Keyword.get(opts, :std, 1.0)
    box_muller_normal() * std + mean
  end

  def sample(:beta, opts) do
    alpha = Keyword.get(opts, :alpha, 2.0)
    beta_param = Keyword.get(opts, :beta, 2.0)
    sample_beta(alpha, beta_param)
  end

  def sample(:exponential, opts) do
    lambda = Keyword.get(opts, :lambda, 1.0)
    -:math.log(1 - :rand.uniform()) / lambda
  end

  def sample(:poisson, opts) do
    lambda = Keyword.get(opts, :lambda, 1.0)
    sample_poisson(lambda)
  end

  def sample(:bernoulli, opts) do
    p = Keyword.get(opts, :p, 0.5)
    if :rand.uniform() < p, do: 1.0, else: 0.0
  end

  def sample(:log_normal, opts) do
    mu = Keyword.get(opts, :mu, 0.0)
    sigma = Keyword.get(opts, :sigma, 1.0)
    :math.exp(mu + sigma * box_muller_normal())
  end

  def sample(:triangular, opts) do
    a = Keyword.get(opts, :min, 0.0)
    c = Keyword.get(opts, :mode, 0.5)
    b = Keyword.get(opts, :max, 1.0)
    sample_triangular(a, b, c)
  end

  def sample(:weibull, opts) do
    shape = Keyword.get(opts, :shape, 1.0)
    scale = Keyword.get(opts, :scale, 1.0)
    scale * :math.pow(-:math.log(1 - :rand.uniform()), 1 / shape)
  end

  def sample(:pareto, opts) do
    alpha = Keyword.get(opts, :alpha, 1.0)
    x_min = Keyword.get(opts, :x_min, 1.0)
    x_min / :math.pow(:rand.uniform(), 1 / alpha)
  end

  def sample(:cauchy, opts) do
    x0 = Keyword.get(opts, :location, 0.0)
    gamma = Keyword.get(opts, :scale, 1.0)
    x0 + gamma * :math.tan(:math.pi() * (:rand.uniform() - 0.5))
  end

  def sample(:students_t, opts) do
    df = Keyword.get(opts, :df, 1.0)
    sample_students_t(df)
  end

  def sample(:chi_squared, opts) do
    df = Keyword.get(opts, :df, 1.0)
    # Chi-squared is a special case of gamma distribution
    sample_gamma(df / 2) * 2
  end

  def sample({:custom, sampler_fn}, opts) when is_function(sampler_fn, 1) do
    sampler_fn.(opts)
  end

  @doc """
  Samples multiple values from a distribution.
  """
  @spec sample_n(distribution(), non_neg_integer(), keyword()) :: [float()]
  @doc """
  Executes sample n.

    iex> PrismaticMonteCarlo.sample_n(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.sample_n(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.sample_n(arg_3, arg_3, arg_3)
    result
  """
  def sample_n(distribution, n, opts \\ []) do
    for _ <- 1..n, do: sample(distribution, opts)
  end

  # ===========================================================================
  # Public API - Simulation
  # ===========================================================================

  @doc """
  Runs a Monte Carlo simulation.

  ## Parameters

  - `simulation_fn` - Function `(iteration, params) -> result`
  - `params` - Parameters passed to simulation function
  - `opts` - Simulation options:
    - `:iterations` - Number of iterations (default: 10,000)
    - `:seed` - Random seed for reproducibility
    - `:parallel` - Run in parallel (default: false)
    - `:collect_samples` - Collect all samples (default: true)

  ## Returns

  - `{:ok, simulation_result}` - Simulation completed
  - `{:error, reason}` - Simulation failed
  """
  @spec simulate((non_neg_integer(), map() -> term()), map(), keyword()) ::
          {:ok, simulation_result()} | {:error, term()}
  def simulate(simulation_fn, params \\ %{}, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    seed = Keyword.get(opts, :seed, @default_seed)
    parallel = Keyword.get(opts, :parallel, @default_parallel)
    collect_samples = Keyword.get(opts, :collect_samples, true)

    # Set seed if provided
    if seed, do: :rand.seed(:exsplus, {seed, seed, seed})

    start_time = System.monotonic_time(:millisecond)

    samples =
      if parallel do
        run_parallel(simulation_fn, params, iterations)
      else
        run_sequential(simulation_fn, params, iterations)
      end

    end_time = System.monotonic_time(:millisecond)

    # Compute statistics (handle both numeric and map results)
    statistics = compute_statistics(samples)

    result = %{
      iterations: iterations,
      samples: if(collect_samples, do: samples, else: []),
      statistics: statistics,
      converged: false,
      execution_time_ms: end_time - start_time,
      metadata: %{
        seed: seed,
        parallel: parallel,
        params: params
      }
    }

    {:ok, result}
  rescue
    e -> {:error, {:simulation_failed, Exception.message(e)}}
  end

  @doc """
  Runs simulation until results converge.

  Continues running until the rolling mean stabilizes within the
  convergence threshold.
  """
  @spec simulate_until_converged((non_neg_integer(), map() -> float()), map(), keyword()) ::
          {:ok, simulation_result()} | {:error, term()}
  def simulate_until_converged(simulation_fn, params \\ %{}, opts \\ []) do
    threshold = Keyword.get(opts, :convergence_threshold, @default_convergence_threshold)
    min_iterations = Keyword.get(opts, :min_iterations, 1000)
    max_iterations = Keyword.get(opts, :max_iterations, 100_000)
    batch_size = Keyword.get(opts, :batch_size, 1000)
    seed = Keyword.get(opts, :seed, @default_seed)

    if seed, do: :rand.seed(:exsplus, {seed, seed, seed})

    start_time = System.monotonic_time(:millisecond)

    {samples, converged, iterations} =
      converge_loop(
        simulation_fn,
        params,
        [],
        0,
        nil,
        threshold,
        min_iterations,
        max_iterations,
        batch_size
      )

    end_time = System.monotonic_time(:millisecond)

    statistics = compute_statistics(samples)

    result = %{
      iterations: iterations,
      samples: samples,
      statistics: statistics,
      converged: converged,
      execution_time_ms: end_time - start_time,
      metadata: %{
        convergence_threshold: threshold,
        seed: seed,
        params: params
      }
    }

    {:ok, result}
  end

  @doc """
  Runs multiple independent simulations for comparison or ensemble analysis.
  """
  @spec simulate_ensemble(
          (non_neg_integer(), map() -> term()),
          map(),
          non_neg_integer(),
          keyword()
        ) :: {:ok, [simulation_result()]}
  def simulate_ensemble(simulation_fn, params, ensemble_size, opts \\ []) do
    results =
      for i <- 1..ensemble_size do
        # Use different seed for each ensemble member
        seed = Keyword.get(opts, :base_seed, :rand.uniform(1_000_000)) + i
        {:ok, result} = simulate(simulation_fn, params, Keyword.put(opts, :seed, seed))
        result
      end

    {:ok, results}
  end

  # ===========================================================================
  # Public API - Analysis
  # ===========================================================================

  @doc """
  Computes comprehensive statistics for a list of samples.
  """
  @spec compute_statistics([number()]) :: statistics()
  @doc """
  Computes statistics given samples.

    iex> PrismaticMonteCarlo.compute_statistics(arg_1)
    result

    iex> PrismaticMonteCarlo.compute_statistics(arg_2)
    result

    iex> PrismaticMonteCarlo.compute_statistics(arg_3)
    result
  """
  def compute_statistics(samples) when is_list(samples) do
    # Handle map results by extracting numeric values
    numeric_samples = extract_numeric_samples(samples)

    if numeric_samples == [] do
      empty_statistics()
    else
      n = length(numeric_samples)
      sorted = Enum.sort(numeric_samples)

      mean = Enum.sum(numeric_samples) / n
      variance = compute_variance(numeric_samples, mean)
      std_dev = :math.sqrt(variance)

      %{
        mean: Float.round(mean, 6),
        variance: Float.round(variance, 6),
        std_dev: Float.round(std_dev, 6),
        min: Enum.min(sorted),
        max: Enum.max(sorted),
        median: percentile(sorted, 50),
        percentiles: compute_percentiles(sorted),
        confidence_interval_95: confidence_interval(mean, std_dev, n, 0.95),
        confidence_interval_99: confidence_interval(mean, std_dev, n, 0.99),
        skewness: compute_skewness(numeric_samples, mean, std_dev),
        kurtosis: compute_kurtosis(numeric_samples, mean, std_dev)
      }
    end
  end

  @doc """
  Computes a histogram from samples.
  """
  @spec histogram([number()], non_neg_integer()) :: [histogram_bin()]
  @doc """
  Executes histogram.

    iex> PrismaticMonteCarlo.histogram(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.histogram(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.histogram(arg_3, arg_3)
    result
  """
  def histogram(samples, num_bins \\ 20) do
    numeric_samples = extract_numeric_samples(samples)

    if numeric_samples == [] do
      []
    else
      min_val = Enum.min(numeric_samples)
      max_val = Enum.max(numeric_samples)
      range = max_val - min_val
      bin_width = if range == 0, do: 1, else: range / num_bins

      bins =
        for i <- 0..(num_bins - 1) do
          lower = min_val + i * bin_width
          upper = min_val + (i + 1) * bin_width
          {lower, upper}
        end

      counts =
        Enum.map(bins, fn {lower, upper} ->
          Enum.count(numeric_samples, fn x ->
            x >= lower and (x < upper or (upper == max_val and x == upper))
          end)
        end)

      total = length(numeric_samples)

      Enum.zip(bins, counts)
      |> Enum.map(fn {{lower, upper}, count} ->
        %{
          lower: Float.round(lower, 4),
          upper: Float.round(upper, 4),
          count: count,
          frequency: Float.round(count / total, 4)
        }
      end)
    end
  end

  @doc """
  Computes Value at Risk (VaR) at specified confidence level.
  """
  @spec value_at_risk([number()], float()) :: float()
  @doc """
  Executes value at risk.

    iex> PrismaticMonteCarlo.value_at_risk(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.value_at_risk(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.value_at_risk(arg_3, arg_3)
    result
  """
  def value_at_risk(samples, confidence_level \\ 0.95) do
    sorted = samples |> extract_numeric_samples() |> Enum.sort()
    percentile_level = (1 - confidence_level) * 100
    percentile(sorted, percentile_level)
  end

  @doc """
  Computes Expected Shortfall (CVaR) at specified confidence level.
  """
  @spec expected_shortfall([number()], float()) :: float()
  @doc """
  Executes expected shortfall.

    iex> PrismaticMonteCarlo.expected_shortfall(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.expected_shortfall(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.expected_shortfall(arg_3, arg_3)
    result
  """
  def expected_shortfall(samples, confidence_level \\ 0.95) do
    sorted = samples |> extract_numeric_samples() |> Enum.sort()
    var = value_at_risk(sorted, confidence_level)
    tail = Enum.filter(sorted, &(&1 <= var))

    if tail == [] do
      var
    else
      Enum.sum(tail) / length(tail)
    end
  end

  @doc """
  Performs sensitivity analysis by varying one parameter.
  """
  @spec sensitivity_analysis(
          (non_neg_integer(), map() -> number()),
          map(),
          atom(),
          [number()],
          keyword()
        ) :: {:ok, [%{parameter_value: number(), result: simulation_result()}]}
  def sensitivity_analysis(simulation_fn, base_params, param_key, param_values, opts \\ []) do
    results =
      Enum.map(param_values, fn value ->
        modified_params = Map.put(base_params, param_key, value)
        {:ok, result} = simulate(simulation_fn, modified_params, opts)
        %{parameter_value: value, result: result}
      end)

    {:ok, results}
  end

  # ===========================================================================
  # Public API - Utilities
  # ===========================================================================

  @doc """
  Sets the random seed for reproducible results.
  """
  @spec set_seed(integer()) :: :ok
  @doc """
  Sets seed given seed.

    iex> PrismaticMonteCarlo.set_seed(arg_1)
    result

    iex> PrismaticMonteCarlo.set_seed(arg_2)
    result

    iex> PrismaticMonteCarlo.set_seed(arg_3)
    result
  """
  def set_seed(seed) do
    :rand.seed(:exsplus, {seed, seed, seed})
    :ok
  end

  @doc """
  Generates a random seed.
  """
  @spec generate_seed() :: integer()
  def generate_seed do
    :rand.uniform(1_000_000_000)
  end

  # ===========================================================================
  # Private Implementation - Simulation Runners
  # ===========================================================================

  defp run_sequential(simulation_fn, params, iterations) do
    for i <- 1..iterations, do: simulation_fn.(i, params)
  end

  defp run_parallel(simulation_fn, params, iterations) do
    1..iterations
    |> Task.async_stream(fn i -> simulation_fn.(i, params) end,
      max_concurrency: System.schedulers_online() * 2
    )
    |> Enum.map(fn {:ok, result} -> result end)
  end

  defp converge_loop(
         _fn,
         _params,
         samples,
         iterations,
         _prev_mean,
         _threshold,
         _min,
         max,
         _batch
       )
       when iterations >= max do
    {samples, false, iterations}
  end

  defp converge_loop(
         simulation_fn,
         params,
         samples,
         iterations,
         prev_mean,
         threshold,
         min,
         max,
         batch_size
       ) do
    # Run a batch
    new_samples = for i <- 1..batch_size, do: simulation_fn.(iterations + i, params)
    all_samples = samples ++ new_samples
    new_iterations = iterations + batch_size

    # Compute current mean
    numeric = extract_numeric_samples(all_samples)
    current_mean = if numeric == [], do: 0, else: Enum.sum(numeric) / length(numeric)

    # Check convergence
    if new_iterations >= min and prev_mean != nil do
      change = abs(current_mean - prev_mean) / abs(prev_mean + 0.0001)

      if change < threshold do
        {all_samples, true, new_iterations}
      else
        converge_loop(
          simulation_fn,
          params,
          all_samples,
          new_iterations,
          current_mean,
          threshold,
          min,
          max,
          batch_size
        )
      end
    else
      converge_loop(
        simulation_fn,
        params,
        all_samples,
        new_iterations,
        current_mean,
        threshold,
        min,
        max,
        batch_size
      )
    end
  end

  # ===========================================================================
  # Private Implementation - Distribution Samplers
  # ===========================================================================

  # Box-Muller transform for normal distribution
  defp box_muller_normal do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
  end

  # Beta distribution via gamma sampling
  defp sample_beta(alpha, beta_param) do
    x = sample_gamma(alpha)
    y = sample_gamma(beta_param)
    x / (x + y)
  end

  # Gamma distribution (Marsaglia and Tsang's method)
  defp sample_gamma(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)

    loop_gamma(d, c)
  end

  defp sample_gamma(shape) when shape < 1 do
    sample_gamma(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
  end

  defp loop_gamma(d, c) do
    x = box_muller_normal()
    v = :math.pow(1 + c * x, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * x * x * x * x or
           :math.log(u) < 0.5 * x * x + d * (1 - v + :math.log(v)) do
        d * v
      else
        loop_gamma(d, c)
      end
    else
      loop_gamma(d, c)
    end
  end

  # Poisson distribution
  defp sample_poisson(lambda) when lambda < 30 do
    # Direct method for small lambda
    l = :math.exp(-lambda)
    loop_poisson(l, 1.0, 0)
  end

  defp sample_poisson(lambda) do
    # Normal approximation for large lambda
    round(max(0, box_muller_normal() * :math.sqrt(lambda) + lambda))
  end

  defp loop_poisson(l, p, k) do
    new_p = p * :rand.uniform()

    if new_p > l do
      loop_poisson(l, new_p, k + 1)
    else
      k
    end
  end

  # Triangular distribution
  defp sample_triangular(a, b, c) do
    u = :rand.uniform()
    fc = (c - a) / (b - a)

    if u < fc do
      a + :math.sqrt(u * (b - a) * (c - a))
    else
      b - :math.sqrt((1 - u) * (b - a) * (b - c))
    end
  end

  # Student's t distribution
  defp sample_students_t(df) when df > 0 do
    # Using the ratio of normal to chi-squared
    z = box_muller_normal()
    chi2 = sample_gamma(df / 2) * 2
    z / :math.sqrt(chi2 / df)
  end

  # ===========================================================================
  # Private Implementation - Statistics
  # ===========================================================================

  defp extract_numeric_samples(samples) do
    Enum.flat_map(samples, fn
      x when is_number(x) -> [x]
      %{} = map -> Map.values(map) |> Enum.filter(&is_number/1)
      _ -> []
    end)
  end

  defp empty_statistics do
    %{
      mean: 0.0,
      variance: 0.0,
      std_dev: 0.0,
      min: 0.0,
      max: 0.0,
      median: 0.0,
      percentiles: %{},
      confidence_interval_95: {0.0, 0.0},
      confidence_interval_99: {0.0, 0.0},
      skewness: 0.0,
      kurtosis: 0.0
    }
  end

  defp compute_variance(samples, mean) do
    n = length(samples)

    if n < 2 do
      0.0
    else
      sum_sq = Enum.reduce(samples, 0, fn x, acc -> acc + (x - mean) * (x - mean) end)
      sum_sq / (n - 1)
    end
  end

  defp compute_percentiles(sorted_samples) do
    @default_percentiles
    |> Enum.map(fn p -> {p, percentile(sorted_samples, p)} end)
    |> Map.new()
  end

  defp percentile(sorted_samples, p) do
    n = length(sorted_samples)

    if n == 0 do
      0.0
    else
      k = p / 100 * (n - 1)
      f = floor(k)
      c = ceil(k)

      if f == c do
        Enum.at(sorted_samples, trunc(f))
      else
        lower = Enum.at(sorted_samples, trunc(f))
        upper = Enum.at(sorted_samples, min(trunc(c), n - 1))
        lower + (upper - lower) * (k - f)
      end
    end
  end

  defp confidence_interval(mean, std_dev, n, confidence) do
    # Z-scores for common confidence levels
    z =
      case confidence do
        0.90 -> 1.645
        0.95 -> 1.96
        0.99 -> 2.576
        _ -> 1.96
      end

    margin = z * std_dev / :math.sqrt(n)
    {Float.round(mean - margin, 6), Float.round(mean + margin, 6)}
  end

  defp compute_skewness(samples, mean, std_dev) do
    n = length(samples)

    if n < 3 or std_dev == 0 do
      0.0
    else
      sum_cubed =
        Enum.reduce(samples, 0, fn x, acc ->
          acc + :math.pow((x - mean) / std_dev, 3)
        end)

      Float.round(n / ((n - 1) * (n - 2)) * sum_cubed, 4)
    end
  end

  defp compute_kurtosis(samples, mean, std_dev) do
    n = length(samples)

    if n < 4 or std_dev == 0 do
      0.0
    else
      sum_fourth =
        Enum.reduce(samples, 0, fn x, acc ->
          acc + :math.pow((x - mean) / std_dev, 4)
        end)

      excess_kurtosis =
        n * (n + 1) / ((n - 1) * (n - 2) * (n - 3)) * sum_fourth -
          3 * (n - 1) * (n - 1) / ((n - 2) * (n - 3))

      Float.round(excess_kurtosis, 4)
    end
  end
end
