defprotocol PrismaticMonteCarlo.Distribution do
  @moduledoc """
  Protocol defining the behavior contract for statistical distributions.

  This protocol establishes a unified interface for all probability distributions
  in the Monte Carlo framework, enabling polymorphic dispatch and consistent
  behavior across 25+ distribution types.

  ## Protocol Functions

  - `sample/2` - Generate a single random sample
  - `sample_n/3` - Generate multiple samples efficiently
  - `pdf/3` - Probability density/mass function
  - `cdf/3` - Cumulative distribution function
  - `quantile/3` - Inverse CDF (quantile function)
  - `statistics/2` - Distribution statistics (mean, variance, etc.)
  - `validate_params/2` - Parameter validation

  ## Implementation Requirements

  Implementations must provide all protocol functions. The `@fallback_to_any`
  directive ensures graceful degradation for unknown types.

  ## Example Implementation

  ```elixir
  defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Normal do
    def sample(dist, _params), do: PrismaticMonteCarlo.Distributions.Normal.sample(dist)
    def pdf(dist, x, _params), do: PrismaticMonteCarlo.Distributions.Normal.pdf(dist, x)
    # ... other implementations
  end
  ```

  ## Usage

  ```elixir
  alias PrismaticMonteCarlo.Distribution
  alias PrismaticMonteCarlo.Distributions.Normal

  dist = Normal.new(mean: 100.0, std: 15.0)

  # Sample from distribution
  value = Distribution.sample(dist, [])

  # Get PDF at point
  density = Distribution.pdf(dist, 100.0, [])

  # Get distribution statistics
  stats = Distribution.statistics(dist, [])
  ```
  """

  @fallback_to_any true

  @typedoc "Distribution implementation struct"
  @type t :: term()

  @typedoc "Distribution parameters (keyword list or map)"
  @type params :: keyword() | map()

  @typedoc "Numeric value"
  @type numeric :: number()

  @typedoc "Probability value in [0, 1]"
  @type probability :: float()

  @typedoc "Distribution statistics map"
  @type stats :: %{
          mean: numeric(),
          variance: numeric(),
          std_dev: numeric(),
          skewness: numeric(),
          kurtosis: numeric(),
          mode: numeric() | nil,
          median: numeric() | nil,
          entropy: numeric() | nil,
          support: {numeric() | :neg_infinity, numeric() | :infinity}
        }

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, atom() | String.t()}

  @doc """
  Sample a single value from the distribution.

  ## Parameters

  - `distribution` - The distribution struct
  - `params` - Additional sampling parameters (e.g., random seed)

  ## Returns

  A randomly sampled value from the distribution.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> value = Distribution.sample(dist, [])
      iex> is_float(value)
      true
  """
  @spec sample(t(), params()) :: numeric()
  def sample(distribution, params)

  @doc """
  Generate n samples efficiently from the distribution.

  This function may be optimized for batch sampling compared to
  calling `sample/2` n times.

  ## Parameters

  - `distribution` - The distribution struct
  - `n` - Number of samples to generate
  - `params` - Additional sampling parameters

  ## Returns

  A list of n randomly sampled values.

  ## Examples

      iex> dist = Uniform.new(min: 0.0, max: 1.0)
      iex> samples = Distribution.sample_n(dist, 1000, [])
      iex> length(samples)
      1000
  """
  @spec sample_n(t(), non_neg_integer(), params()) :: [numeric()]
  def sample_n(distribution, n, params)

  @doc """
  Compute the probability density function (PDF) or probability mass function (PMF).

  For continuous distributions, returns the probability density at x.
  For discrete distributions, returns the probability mass at x.

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - The point at which to evaluate the PDF/PMF
  - `params` - Additional parameters

  ## Returns

  The probability density/mass at point x.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> pdf = Distribution.pdf(dist, 0.0, [])
      iex> Float.round(pdf, 4)
      0.3989
  """
  @spec pdf(t(), numeric(), params()) :: float()
  def pdf(distribution, x, params)

  @doc """
  Compute the cumulative distribution function (CDF).

  Returns the probability that a random variable from this distribution
  is less than or equal to x: P(X <= x).

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - The point at which to evaluate the CDF
  - `params` - Additional parameters

  ## Returns

  The cumulative probability at point x (value in [0, 1]).

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> cdf = Distribution.cdf(dist, 0.0, [])
      iex> Float.round(cdf, 4)
      0.5
  """
  @spec cdf(t(), numeric(), params()) :: probability()
  def cdf(distribution, x, params)

  @doc """
  Compute the quantile function (inverse CDF).

  Returns the value x such that P(X <= x) = p.

  ## Parameters

  - `distribution` - The distribution struct
  - `p` - The probability (must be in [0, 1])
  - `params` - Additional parameters

  ## Returns

  The quantile value corresponding to probability p.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> q = Distribution.quantile(dist, 0.5, [])
      iex> Float.round(q, 4)
      0.0
  """
  @spec quantile(t(), probability(), params()) :: numeric()
  def quantile(distribution, p, params)

  @doc """
  Get distribution statistics (mean, variance, etc.).

  Returns a map containing analytical values for the distribution's
  statistical properties.

  ## Parameters

  - `distribution` - The distribution struct
  - `params` - Additional parameters

  ## Returns

  A map containing distribution statistics:
  - `:mean` - Expected value
  - `:variance` - Variance
  - `:std_dev` - Standard deviation
  - `:skewness` - Skewness (third standardized moment)
  - `:kurtosis` - Excess kurtosis (fourth standardized moment - 3)
  - `:mode` - Most likely value (may be nil for some distributions)
  - `:median` - Median value (may be nil if not analytically known)
  - `:entropy` - Shannon entropy (may be nil)
  - `:support` - Tuple of {lower_bound, upper_bound}

  ## Examples

      iex> dist = Normal.new(mean: 100.0, std: 15.0)
      iex> stats = Distribution.statistics(dist, [])
      iex> stats.mean
      100.0
      iex> stats.std_dev
      15.0
  """
  @spec statistics(t(), params()) :: stats()
  def statistics(distribution, params)

  @doc """
  Validate parameters for this distribution.

  Checks that all required parameters are present and within valid ranges.

  ## Parameters

  - `distribution` - The distribution struct
  - `params` - Parameters to validate (may be empty if validating struct)

  ## Returns

  - `:ok` - Parameters are valid
  - `{:error, reason}` - Parameters are invalid

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: -1.0)
      iex> Distribution.validate_params(dist, [])
      {:error, :std_must_be_positive}
  """
  @spec validate_params(t(), params()) :: validation_result()
  def validate_params(distribution, params)
end

# Fallback implementation for Any
defimpl PrismaticMonteCarlo.Distribution, for: Any do
  @moduledoc false

  def sample(_distribution, _params) do
    raise Protocol.UndefinedError,
      protocol: PrismaticMonteCarlo.Distribution,
      value: "unknown distribution type"
  end

  def sample_n(distribution, n, params) do
    for _ <- 1..n, do: PrismaticMonteCarlo.Distribution.sample(distribution, params)
  end

  def pdf(_distribution, _x, _params) do
    raise Protocol.UndefinedError,
      protocol: PrismaticMonteCarlo.Distribution,
      value: "pdf not implemented"
  end

  def cdf(_distribution, _x, _params) do
    raise Protocol.UndefinedError,
      protocol: PrismaticMonteCarlo.Distribution,
      value: "cdf not implemented"
  end

  def quantile(_distribution, _p, _params) do
    raise Protocol.UndefinedError,
      protocol: PrismaticMonteCarlo.Distribution,
      value: "quantile not implemented"
  end

  def statistics(_distribution, _params) do
    %{
      mean: nil,
      variance: nil,
      std_dev: nil,
      skewness: nil,
      kurtosis: nil,
      mode: nil,
      median: nil,
      entropy: nil,
      support: {:neg_infinity, :infinity}
    }
  end

  def validate_params(_distribution, _params) do
    {:error, :unknown_distribution}
  end
end
