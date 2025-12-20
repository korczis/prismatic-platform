defmodule PrismaticCore.MonteCarlo.DSL.Sampling do
  @moduledoc """
  # Distribution Sampling DSL

  Provides elegant, natural syntax for sampling from probability distributions.

  ## Usage

  ```elixir
  import PrismaticCore.MonteCarlo.DSL.Sampling

  # Simple sampling
  value = sample normal(mean: 100, std: 15)
  values = sample normal(mean: 100, std: 15), count: 1000

  # Distribution constructors
  dist = normal(mean: 0, std: 1)
  dist = beta(alpha: 2, beta: 5)
  dist = uniform(min: 0, max: 100)
  dist = exponential(lambda: 0.5)
  dist = poisson(lambda: 5)
  dist = bernoulli(p: 0.7)

  # Piped sampling
  samples = normal(mean: 100, std: 15) |> take(500)

  # Batch operations
  samples = sample_batch [
    normal(mean: 100, std: 15),
    beta(alpha: 2, beta: 5),
    uniform(min: 0, max: 1)
  ], count: 1000

  # Correlated sampling
  {x, y} = sample_correlated(
    normal(mean: 0, std: 1),
    normal(mean: 0, std: 1),
    correlation: 0.7
  )

  # Mixture distributions
  value = sample mixture([
    {0.3, normal(mean: 0, std: 1)},
    {0.7, normal(mean: 5, std: 2)}
  ])

  # Truncated distributions
  value = sample truncated(normal(mean: 0, std: 1), min: -2, max: 2)
  ```
  """

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Distribution Constructors
  # ===========================================================================

  @doc """
  Creates a normal (Gaussian) distribution specification.

  ## Options

  - `:mean` - Distribution mean (default: 0.0)
  - `:std` - Standard deviation (default: 1.0)

  ## Examples

      iex> dist = normal(mean: 100, std: 15)
      iex> dist.type
      :normal
  """
  @spec normal(keyword()) :: map()
  def normal(opts \\ []) do
    %{
      type: :normal,
      mean: Keyword.get(opts, :mean, 0.0),
      std: Keyword.get(opts, :std, 1.0)
    }
  end

  @doc """
  Creates a beta distribution specification.

  ## Options

  - `:alpha` - Shape parameter alpha (default: 2.0)
  - `:beta` - Shape parameter beta (default: 2.0)

  ## Examples

      iex> dist = beta(alpha: 2, beta: 5)
      iex> dist.type
      :beta
  """
  @spec beta(keyword()) :: map()
  def beta(opts \\ []) do
    %{
      type: :beta,
      alpha: Keyword.get(opts, :alpha, 2.0),
      beta: Keyword.get(opts, :beta, 2.0)
    }
  end

  @doc """
  Creates a uniform distribution specification.

  ## Options

  - `:min` - Minimum value (default: 0.0)
  - `:max` - Maximum value (default: 1.0)

  ## Examples

      iex> dist = uniform(min: 0, max: 100)
      iex> dist.type
      :uniform
  """
  @spec uniform(keyword()) :: map()
  def uniform(opts \\ []) do
    %{
      type: :uniform,
      min: Keyword.get(opts, :min, 0.0),
      max: Keyword.get(opts, :max, 1.0)
    }
  end

  @doc """
  Creates an exponential distribution specification.

  ## Options

  - `:lambda` - Rate parameter (default: 1.0)

  ## Examples

      iex> dist = exponential(lambda: 0.5)
      iex> dist.type
      :exponential
  """
  @spec exponential(keyword()) :: map()
  def exponential(opts \\ []) do
    %{
      type: :exponential,
      lambda: Keyword.get(opts, :lambda, 1.0)
    }
  end

  @doc """
  Creates a Poisson distribution specification.

  ## Options

  - `:lambda` - Expected value (default: 1.0)

  ## Examples

      iex> dist = poisson(lambda: 5)
      iex> dist.type
      :poisson
  """
  @spec poisson(keyword()) :: map()
  def poisson(opts \\ []) do
    %{
      type: :poisson,
      lambda: Keyword.get(opts, :lambda, 1.0)
    }
  end

  @doc """
  Creates a Bernoulli distribution specification.

  ## Options

  - `:p` - Success probability (default: 0.5)

  ## Examples

      iex> dist = bernoulli(p: 0.7)
      iex> dist.type
      :bernoulli
  """
  @spec bernoulli(keyword()) :: map()
  def bernoulli(opts \\ []) do
    %{
      type: :bernoulli,
      p: Keyword.get(opts, :p, 0.5)
    }
  end

  @doc """
  Creates a gamma distribution specification.

  ## Options

  - `:shape` - Shape parameter k (default: 1.0)
  - `:scale` - Scale parameter theta (default: 1.0)

  ## Examples

      iex> dist = gamma(shape: 2, scale: 0.5)
      iex> dist.type
      :gamma
  """
  @spec gamma(keyword()) :: map()
  def gamma(opts \\ []) do
    %{
      type: :gamma,
      shape: Keyword.get(opts, :shape, 1.0),
      scale: Keyword.get(opts, :scale, 1.0)
    }
  end

  @doc """
  Creates a log-normal distribution specification.

  ## Options

  - `:mu` - Mean of the natural logarithm (default: 0.0)
  - `:sigma` - Standard deviation of the natural logarithm (default: 1.0)

  ## Examples

      iex> dist = lognormal(mu: 0, sigma: 0.5)
      iex> dist.type
      :lognormal
  """
  @spec lognormal(keyword()) :: map()
  def lognormal(opts \\ []) do
    %{
      type: :lognormal,
      mu: Keyword.get(opts, :mu, 0.0),
      sigma: Keyword.get(opts, :sigma, 1.0)
    }
  end

  @doc """
  Creates a Student's t distribution specification.

  ## Options

  - `:df` - Degrees of freedom (default: 1)
  - `:loc` - Location parameter (default: 0.0)
  - `:scale` - Scale parameter (default: 1.0)

  ## Examples

      iex> dist = students_t(df: 5)
      iex> dist.type
      :students_t
  """
  @spec students_t(keyword()) :: map()
  def students_t(opts \\ []) do
    %{
      type: :students_t,
      df: Keyword.get(opts, :df, 1),
      loc: Keyword.get(opts, :loc, 0.0),
      scale: Keyword.get(opts, :scale, 1.0)
    }
  end

  @doc """
  Creates a categorical distribution specification.

  ## Options

  - `:categories` - List of {value, probability} tuples

  ## Examples

      iex> dist = categorical(categories: [{:a, 0.3}, {:b, 0.5}, {:c, 0.2}])
      iex> dist.type
      :categorical
  """
  @spec categorical(keyword()) :: map()
  def categorical(opts) do
    %{
      type: :categorical,
      categories: Keyword.fetch!(opts, :categories)
    }
  end

  # ===========================================================================
  # Sampling Functions
  # ===========================================================================

  @doc """
  Samples from a distribution specification.

  ## Options

  - `:count` - Number of samples (default: 1)
  - `:seed` - Random seed for reproducibility

  ## Examples

      # Single sample
      iex> value = sample normal(mean: 100, std: 15)
      iex> is_number(value)
      true

      # Multiple samples
      iex> values = sample normal(mean: 0, std: 1), count: 100
      iex> length(values)
      100
  """
  @spec sample(map(), keyword()) :: number() | [number()]
  def sample(distribution, opts \\ [])

  def sample(%{type: type} = dist, opts) when is_atom(type) do
    count = Keyword.get(opts, :count, 1)
    seed = Keyword.get(opts, :seed)

    if seed, do: MonteCarlo.set_seed(seed)

    if count == 1 do
      sample_single(dist)
    else
      for _ <- 1..count, do: sample_single(dist)
    end
  end

  @doc """
  Takes n samples from a distribution. Designed for pipe usage.

  ## Examples

      iex> samples = normal(mean: 0, std: 1) |> take(100)
      iex> length(samples)
      100
  """
  @spec take(map(), non_neg_integer()) :: [number()]
  def take(distribution, count) do
    sample(distribution, count: count)
  end

  @doc """
  Samples from multiple distributions in batch.

  ## Examples

      iex> results = sample_batch [normal(mean: 0, std: 1), beta(alpha: 2, beta: 5)], count: 100
      iex> map_size(results)
      2
  """
  @spec sample_batch([map()], keyword()) :: map()
  def sample_batch(distributions, opts \\ []) do
    count = Keyword.get(opts, :count, 1)

    distributions
    |> Enum.with_index()
    |> Enum.map(fn {dist, idx} ->
      samples = sample(dist, count: count)
      {:"dist_#{idx}", samples}
    end)
    |> Map.new()
  end

  @doc """
  Samples from correlated distributions using Cholesky decomposition.

  ## Options

  - `:correlation` - Correlation coefficient (-1 to 1)

  ## Examples

      iex> {x, y} = sample_correlated(normal(mean: 0, std: 1), normal(mean: 0, std: 1), correlation: 0.7)
      iex> is_number(x) and is_number(y)
      true
  """
  @spec sample_correlated(map(), map(), keyword()) :: {number(), number()}
  def sample_correlated(%{type: :normal} = dist1, %{type: :normal} = dist2, opts) do
    rho = Keyword.get(opts, :correlation, 0.0)

    # Generate independent standard normals
    z1 = sample_single(%{type: :normal, mean: 0, std: 1})
    z2 = sample_single(%{type: :normal, mean: 0, std: 1})

    # Apply Cholesky decomposition for correlation
    x = z1
    y = rho * z1 + :math.sqrt(1 - rho * rho) * z2

    # Transform to target distributions
    x_scaled = x * dist1.std + dist1.mean
    y_scaled = y * dist2.std + dist2.mean

    {x_scaled, y_scaled}
  end

  @doc """
  Samples n pairs from correlated distributions.

  ## Examples

      iex> pairs = sample_correlated_n(normal(mean: 0, std: 1), normal(mean: 0, std: 1), 100, correlation: 0.7)
      iex> length(pairs)
      100
  """
  @spec sample_correlated_n(map(), map(), non_neg_integer(), keyword()) :: [{number(), number()}]
  def sample_correlated_n(dist1, dist2, n, opts \\ []) do
    for _ <- 1..n, do: sample_correlated(dist1, dist2, opts)
  end

  @doc """
  Samples from a mixture of distributions.

  ## Examples

      iex> dist = mixture([{0.3, normal(mean: 0, std: 1)}, {0.7, normal(mean: 5, std: 2)}])
      iex> value = sample dist
      iex> is_number(value)
      true
  """
  @spec mixture([{float(), map()}]) :: map()
  def mixture(components) do
    %{
      type: :mixture,
      components: components
    }
  end

  @doc """
  Creates a truncated distribution specification.

  ## Examples

      iex> dist = truncated(normal(mean: 0, std: 1), min: -2, max: 2)
      iex> dist.type
      :truncated
  """
  @spec truncated(map(), keyword()) :: map()
  def truncated(base_dist, opts) do
    %{
      type: :truncated,
      base: base_dist,
      min: Keyword.get(opts, :min, :neg_infinity),
      max: Keyword.get(opts, :max, :infinity)
    }
  end

  @doc """
  Creates an empirical distribution from data.

  ## Examples

      iex> data = [1, 2, 3, 4, 5]
      iex> dist = empirical(data)
      iex> dist.type
      :empirical
  """
  @spec empirical([number()]) :: map()
  def empirical(data) when is_list(data) do
    %{
      type: :empirical,
      data: data
    }
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp sample_single(%{type: :normal, mean: mean, std: std}) do
    MonteCarlo.sample(:normal, mean: mean, std: std)
  end

  defp sample_single(%{type: :beta, alpha: alpha, beta: beta_param}) do
    MonteCarlo.sample(:beta, alpha: alpha, beta: beta_param)
  end

  defp sample_single(%{type: :uniform, min: min, max: max}) do
    MonteCarlo.sample(:uniform, min: min, max: max)
  end

  defp sample_single(%{type: :exponential, lambda: lambda}) do
    MonteCarlo.sample(:exponential, lambda: lambda)
  end

  defp sample_single(%{type: :poisson, lambda: lambda}) do
    MonteCarlo.sample(:poisson, lambda: lambda)
  end

  defp sample_single(%{type: :bernoulli, p: p}) do
    MonteCarlo.sample(:bernoulli, p: p)
  end

  defp sample_single(%{type: :gamma, shape: shape, scale: scale}) do
    # Gamma via rejection sampling or transformation
    sample_gamma(shape) * scale
  end

  defp sample_single(%{type: :lognormal, mu: mu, sigma: sigma}) do
    z = MonteCarlo.sample(:normal, mean: 0, std: 1)
    :math.exp(mu + sigma * z)
  end

  defp sample_single(%{type: :students_t, df: df, loc: loc, scale: scale}) do
    # Student's t via ratio of normal and chi-squared
    z = MonteCarlo.sample(:normal, mean: 0, std: 1)
    chi2 = sample_chi_squared(df)
    t = z / :math.sqrt(chi2 / df)
    loc + scale * t
  end

  defp sample_single(%{type: :categorical, categories: categories}) do
    u = :rand.uniform()

    Enum.reduce_while(categories, {0.0, nil}, fn {value, prob}, {cumulative, _} ->
      new_cumulative = cumulative + prob

      if u <= new_cumulative do
        {:halt, {new_cumulative, value}}
      else
        {:cont, {new_cumulative, value}}
      end
    end)
    |> elem(1)
  end

  defp sample_single(%{type: :mixture, components: components}) do
    u = :rand.uniform()

    {_, selected_dist} =
      Enum.reduce_while(components, {0.0, nil}, fn {prob, dist}, {cumulative, _} ->
        new_cumulative = cumulative + prob

        if u <= new_cumulative do
          {:halt, {new_cumulative, dist}}
        else
          {:cont, {new_cumulative, dist}}
        end
      end)

    sample_single(selected_dist)
  end

  defp sample_single(%{type: :truncated, base: base, min: min_val, max: max_val}) do
    # Rejection sampling for truncated distributions
    sample_truncated(base, min_val, max_val, 0)
  end

  defp sample_single(%{type: :empirical, data: data}) do
    Enum.random(data)
  end

  defp sample_truncated(_base, _min, _max, attempts) when attempts > 10_000 do
    raise "Truncated sampling failed: too many rejections"
  end

  defp sample_truncated(base, min_val, max_val, attempts) do
    x = sample_single(base)

    min_ok = min_val == :neg_infinity or x >= min_val
    max_ok = max_val == :infinity or x <= max_val

    if min_ok and max_ok do
      x
    else
      sample_truncated(base, min_val, max_val, attempts + 1)
    end
  end

  # Gamma distribution helper (Marsaglia and Tsang's method)
  defp sample_gamma(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)
    gamma_loop(d, c)
  end

  defp sample_gamma(shape) when shape < 1 do
    sample_gamma(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
  end

  defp gamma_loop(d, c) do
    z = MonteCarlo.sample(:normal, mean: 0, std: 1)
    v = :math.pow(1 + c * z, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * z * z * z * z or
           :math.log(u) < 0.5 * z * z + d * (1 - v + :math.log(v)) do
        d * v
      else
        gamma_loop(d, c)
      end
    else
      gamma_loop(d, c)
    end
  end

  # Chi-squared distribution (sum of squared standard normals)
  defp sample_chi_squared(df) do
    Enum.sum(for _ <- 1..df, do: :math.pow(MonteCarlo.sample(:normal, mean: 0, std: 1), 2))
  end
end
