defprotocol PrismaticMonteCarlo.Core.Statistical do
  @moduledoc """
  Protocol for statistical computations.

  Provides a polymorphic interface for computing statistical measures
  on any entity that has statistical properties.

  ## Design Principles

  - **Atomic**: Single responsibility - statistical computations only
  - **Generic**: Works with distributions, samples, simulations
  - **Polymorphic**: Each type computes statistics appropriately
  - **Mathematical**: Based on well-defined statistical theory

  ## Implementation Requirements

  Implementors must provide:
  - `mean/1` - Compute expected value / arithmetic mean
  - `variance/1` - Compute variance (second central moment)
  - `std_dev/1` - Compute standard deviation
  - `percentile/2` - Compute arbitrary percentile

  ## Examples

      # For a distribution (analytical)
      defimpl PrismaticMonteCarlo.Core.Statistical, for: NormalDistribution do
        def mean(%NormalDistribution{mu: mu}), do: mu
        def variance(%NormalDistribution{sigma: sigma}), do: sigma * sigma
        def std_dev(%NormalDistribution{sigma: sigma}), do: abs(sigma)
        def percentile(%NormalDistribution{} = dist, p), do: ...
      end

      # For sample data (empirical)
      defimpl PrismaticMonteCarlo.Core.Statistical, for: SampleSet do
        def mean(%SampleSet{samples: samples}) do
          Enum.sum(samples) / length(samples)
        end
        # ...
      end

  ## Analytical vs Empirical

  Implementations may compute statistics:
  - **Analytically**: Using closed-form formulas (for known distributions)
  - **Empirically**: From sample data (for sample collections)
  - **Numerically**: Using numerical integration/simulation
  """

  @typedoc """
  Any type implementing the Statistical protocol.
  """
  @type t :: term()

  @doc """
  Compute the mean (expected value) of the statistical entity.

  ## Parameters

  - `entity` - The statistical entity

  ## Returns

  The mean as a float.

  ## Mathematical Definition

  For a random variable X:
  - Discrete: E[X] = sum(x * P(X = x))
  - Continuous: E[X] = integral(x * f(x) dx)

  For sample data:
  - mean = (1/n) * sum(x_i)

  ## Examples

      iex> dist = NormalDistribution.new(5.0, 2.0)
      iex> PrismaticMonteCarlo.Core.Statistical.mean(dist)
      5.0

      iex> samples = SampleSet.new([1, 2, 3, 4, 5])
      iex> PrismaticMonteCarlo.Core.Statistical.mean(samples)
      3.0
  """
  @spec mean(t()) :: float()
  def mean(entity)

  @doc """
  Compute the variance of the statistical entity.

  ## Parameters

  - `entity` - The statistical entity

  ## Returns

  The variance as a non-negative float.

  ## Mathematical Definition

  Var(X) = E[(X - E[X])^2] = E[X^2] - (E[X])^2

  For sample data (unbiased estimator):
  - variance = (1/(n-1)) * sum((x_i - mean)^2)

  ## Examples

      iex> dist = NormalDistribution.new(0.0, 2.0)
      iex> PrismaticMonteCarlo.Core.Statistical.variance(dist)
      4.0

      iex> samples = SampleSet.new([2, 4, 4, 4, 5, 5, 7, 9])
      iex> PrismaticMonteCarlo.Core.Statistical.variance(samples)
      4.571428571428571
  """
  @spec variance(t()) :: float()
  def variance(entity)

  @doc """
  Compute the standard deviation of the statistical entity.

  ## Parameters

  - `entity` - The statistical entity

  ## Returns

  The standard deviation as a non-negative float.

  ## Mathematical Definition

  std_dev(X) = sqrt(Var(X))

  ## Examples

      iex> dist = NormalDistribution.new(0.0, 3.0)
      iex> PrismaticMonteCarlo.Core.Statistical.std_dev(dist)
      3.0

  ## Implementation Notes

  Default implementation can be `sqrt(variance(entity))` but
  implementations may provide more efficient direct computation.
  """
  @spec std_dev(t()) :: float()
  def std_dev(entity)

  @doc """
  Compute the p-th percentile of the statistical entity.

  ## Parameters

  - `entity` - The statistical entity
  - `p` - The percentile to compute (0.0 to 1.0)

  ## Returns

  The value at the p-th percentile.

  ## Mathematical Definition

  The p-th percentile is the value x such that P(X <= x) = p.
  Also known as the quantile function or inverse CDF.

  ## Examples

      iex> dist = NormalDistribution.new(0.0, 1.0)
      iex> PrismaticMonteCarlo.Core.Statistical.percentile(dist, 0.5)
      0.0  # median of standard normal

      iex> samples = SampleSet.new([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
      iex> PrismaticMonteCarlo.Core.Statistical.percentile(samples, 0.5)
      5.5

  ## Special Cases

  - `percentile(entity, 0.5)` - median
  - `percentile(entity, 0.25)` - first quartile (Q1)
  - `percentile(entity, 0.75)` - third quartile (Q3)
  - `percentile(entity, 0.0)` - minimum (or negative infinity)
  - `percentile(entity, 1.0)` - maximum (or positive infinity)

  ## Implementation Notes

  For continuous distributions, this is typically the inverse CDF.
  For sample data, linear interpolation may be used.
  """
  @spec percentile(t(), float()) :: float()
  def percentile(entity, p)
end
