defmodule PrismaticMonteCarlo.Distributions.Uniform do
  @moduledoc """
  Continuous Uniform Distribution.

  The uniform distribution represents equal probability for all values within
  a given interval [a, b]. It is the fundamental continuous probability distribution
  and serves as the basis for generating samples from other distributions.

  ## Mathematical Definition

  **Probability Density Function (PDF):**

      f(x) = 1 / (b - a)    for a <= x <= b
           = 0              otherwise

  **Cumulative Distribution Function (CDF):**

      F(x) = 0              for x < a
           = (x - a)/(b-a)  for a <= x <= b
           = 1              for x > b

  **Quantile Function (Inverse CDF):**

      Q(p) = a + p * (b - a)    for 0 <= p <= 1

  ## Parameters

  - `min` (a): Lower bound of the interval. Default: 0.0
  - `max` (b): Upper bound of the interval, must be > min. Default: 1.0

  ## Statistical Properties

  | Property | Formula | Value for U(0,1) |
  |----------|---------|------------------|
  | Mean | (a + b) / 2 | 0.5 |
  | Variance | (b - a)^2 / 12 | 1/12 ~ 0.0833 |
  | Std Dev | (b - a) / sqrt(12) | ~0.2887 |
  | Skewness | 0 | 0 |
  | Excess Kurtosis | -6/5 | -1.2 |
  | Entropy | log(b - a) | 0 |
  | Mode | any x in [a, b] | 0.5 (by convention) |
  | Support | [a, b] | [0, 1] |

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.mean(dist)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.variance(dist)
      8.333333333333334

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.pdf(dist, 5.0)
      0.1

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.cdf(dist, 5.0)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.quantile(dist, 0.5)
      5.0

  ## Applications

  - **Random Number Generation**: Foundation for all other distributions via inverse transform
  - **Simulation**: When all outcomes in an interval are equally likely
  - **Prior Distributions**: Non-informative (flat) priors in Bayesian analysis
  - **Round-off Errors**: Modeling quantization and rounding effects
  - **Monte Carlo Integration**: Basis for importance sampling
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Uniform distribution struct"
  @type t :: %__MODULE__{min: float(), max: float()}

  defstruct min: 0.0, max: 1.0

  # ===========================================================================
  # Construction
  # ===========================================================================

  @doc """
  Creates a new uniform distribution with the given bounds.

  ## Parameters

  - `min` - Lower bound of the interval
  - `max` - Upper bound of the interval (must be > min)

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 1.0)
      %PrismaticMonteCarlo.Distributions.Uniform{min: 0.0, max: 1.0}

      iex> PrismaticMonteCarlo.Distributions.Uniform.new(-5.0, 5.0)
      %PrismaticMonteCarlo.Distributions.Uniform{min: -5.0, max: 5.0}

      iex> PrismaticMonteCarlo.Distributions.Uniform.new(100, 200)
      %PrismaticMonteCarlo.Distributions.Uniform{min: 100.0, max: 200.0}
  """
  @spec new(number(), number()) :: t()
  def new(min, max) when is_number(min) and is_number(max) and max > min do
    %__MODULE__{min: min * 1.0, max: max * 1.0}
  end

  @doc """
  Creates a standard uniform distribution on [0, 1].

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Uniform.standard()
      %PrismaticMonteCarlo.Distributions.Uniform{min: 0.0, max: 1.0}
  """
  @spec standard() :: t()
  def standard, do: %__MODULE__{min: 0.0, max: 1.0}

  # ===========================================================================
  # Sampler Behaviour Implementation
  # ===========================================================================

  @doc """
  Generates a single random sample from the uniform distribution.

  Uses the built-in :rand.uniform() for efficient sampling.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Uniform.sample(dist)
      iex> sample >= 0.0 and sample <= 10.0
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{min: min, max: max}) do
    min + :rand.uniform() * (max - min)
  end

  @doc """
  Generates n random samples from the uniform distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Uniform.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Uniform.sample_n(dist, 100)
      iex> Enum.all?(samples, fn s -> s >= 0.0 and s <= 1.0 end)
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{min: min, max: max}, n) when is_integer(n) and n > 0 do
    range = max - min
    for _ <- 1..n, do: min + :rand.uniform() * range
  end

  # ===========================================================================
  # Statistical Behaviour Implementation
  # ===========================================================================

  @doc """
  Computes the probability density function (PDF) at point x.

  Returns 1/(b-a) for x in [a, b], 0 otherwise.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.pdf(dist, 5.0)
      0.1

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.pdf(dist, -1.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.pdf(dist, 11.0)
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{min: min, max: max}, x) when is_number(x) do
    if x >= min and x <= max do
      1.0 / (max - min)
    else
      0.0
    end
  end

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  Returns P(X <= x) = (x - a) / (b - a) for x in [a, b].

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.cdf(dist, 5.0)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.cdf(dist, 10.0)
      1.0
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{min: min, max: max}, x) when is_number(x) do
    cond do
      x < min -> 0.0
      x > max -> 1.0
      true -> (x - min) / (max - min)
    end
  end

  @doc """
  Computes the quantile (inverse CDF) for probability p.

  Returns the value x such that P(X <= x) = p.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.quantile(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.quantile(dist, 0.5)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.quantile(dist, 1.0)
      10.0
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{min: min, max: max}, p) when is_number(p) and p >= 0 and p <= 1 do
    min + p * (max - min)
  end

  @doc """
  Returns the mean (expected value) of the distribution.

  Mean = (a + b) / 2

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.mean(dist)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(-5.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.mean(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.standard()
      iex> PrismaticMonteCarlo.Distributions.Uniform.mean(dist)
      0.5
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{min: min, max: max}) do
    (min + max) / 2.0
  end

  @doc """
  Returns the variance of the distribution.

  Variance = (b - a)^2 / 12

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 12.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.variance(dist)
      12.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.standard()
      iex> Float.round(PrismaticMonteCarlo.Distributions.Uniform.variance(dist), 6)
      0.083333
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{min: min, max: max}) do
    range = max - min
    range * range / 12.0
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.validate(dist)
      :ok

      iex> PrismaticMonteCarlo.Distributions.Uniform.validate(%PrismaticMonteCarlo.Distributions.Uniform{min: 10.0, max: 0.0})
      {:error, :max_must_be_greater_than_min}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{min: min, max: max}) do
    cond do
      not is_number(min) -> {:error, :min_must_be_number}
      not is_number(max) -> {:error, :max_must_be_number}
      max <= min -> {:error, :max_must_be_greater_than_min}
      true -> :ok
    end
  end

  # ===========================================================================
  # Additional Statistical Functions
  # ===========================================================================

  @doc """
  Returns the standard deviation of the distribution.

  Std Dev = (b - a) / sqrt(12)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 12.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Uniform.std_dev(dist), 6)
      3.464102
  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(dist), do: :math.sqrt(variance(dist))

  @doc """
  Returns the skewness of the uniform distribution.

  The uniform distribution is symmetric, so skewness = 0.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.skewness(dist)
      0.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{}), do: 0.0

  @doc """
  Returns the excess kurtosis of the uniform distribution.

  Kurtosis = -6/5 = -1.2

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.kurtosis(dist)
      -1.2
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: -1.2

  @doc """
  Returns the mode of the uniform distribution.

  Any value in [a, b] is a mode. Returns the midpoint by convention.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.mode(dist)
      5.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(dist), do: mean(dist)

  @doc """
  Returns the median of the uniform distribution.

  Median = (a + b) / 2 (same as mean for symmetric distribution)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.median(dist)
      5.0
  """
  @impl true
  @spec median(t()) :: float()
  def median(dist), do: mean(dist)

  @doc """
  Returns the entropy of the uniform distribution.

  Entropy = log(b - a)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.standard()
      iex> PrismaticMonteCarlo.Distributions.Uniform.entropy(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, :math.exp(1))
      iex> Float.round(PrismaticMonteCarlo.Distributions.Uniform.entropy(dist), 6)
      1.0
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{min: min, max: max}) do
    :math.log(max - min)
  end

  @doc """
  Returns the support of the uniform distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.support(dist)
      {0.0, 10.0}
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  def support(%__MODULE__{min: min, max: max}), do: {min, max}

  @doc """
  Returns the range (width) of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Uniform.new(0.0, 10.0)
      iex> PrismaticMonteCarlo.Distributions.Uniform.range(dist)
      10.0
  """
  @spec range(t()) :: float()
  def range(%__MODULE__{min: min, max: max}), do: max - min
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Uniform do
  alias PrismaticMonteCarlo.Distributions.Uniform

  def sample(dist, _params), do: Uniform.sample(dist)
  def sample_n(dist, n, _params), do: Uniform.sample_n(dist, n)
  def pdf(dist, x, _params), do: Uniform.pdf(dist, x)
  def cdf(dist, x, _params), do: Uniform.cdf(dist, x)
  def quantile(dist, p, _params), do: Uniform.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Uniform.mean(dist),
      variance: Uniform.variance(dist),
      std_dev: Uniform.std_dev(dist),
      skewness: Uniform.skewness(dist),
      kurtosis: Uniform.kurtosis(dist),
      mode: Uniform.mode(dist),
      median: Uniform.median(dist),
      entropy: Uniform.entropy(dist),
      support: Uniform.support(dist)
    }
  end

  def validate_params(dist, _params), do: Uniform.validate(dist)
end
