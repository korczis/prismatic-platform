defmodule PrismaticMonteCarlo.Distributions.Exponential do
  @moduledoc """
  Exponential Distribution.

  The exponential distribution models the time between events in a Poisson process,
  or more generally, processes with a constant hazard rate. It is the only continuous
  distribution with the memoryless property.

  ## Mathematical Definition

  **Probability Density Function (PDF):**

      f(x; lambda) = lambda * exp(-lambda * x)    for x >= 0
                   = 0                             for x < 0

  Alternative parameterization using scale (beta = 1/lambda):

      f(x; beta) = (1/beta) * exp(-x/beta)

  **Cumulative Distribution Function (CDF):**

      F(x; lambda) = 1 - exp(-lambda * x)    for x >= 0
                   = 0                        for x < 0

  **Quantile Function (Inverse CDF):**

      Q(p; lambda) = -log(1 - p) / lambda    for 0 <= p < 1

  ## Parameters

  - `rate` (lambda): Rate parameter, must be > 0. Default: 1.0

  ## Statistical Properties

  | Property | Formula | Value for Exp(1) |
  |----------|---------|------------------|
  | Mean | 1/lambda | 1 |
  | Variance | 1/lambda^2 | 1 |
  | Std Dev | 1/lambda | 1 |
  | Skewness | 2 | 2 |
  | Excess Kurtosis | 6 | 6 |
  | Entropy | 1 - log(lambda) | 1 |
  | Mode | 0 | 0 |
  | Median | log(2)/lambda | ~0.693 |
  | Support | [0, +inf) | [0, +inf) |

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.mean(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      iex> PrismaticMonteCarlo.Distributions.Exponential.variance(dist)
      4.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.pdf(dist, 0.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Exponential.cdf(dist, 1.0)
      iex> abs(cdf - 0.6321) < 0.001
      true

  ## Applications

  - **Reliability Engineering**: Time to failure of components
  - **Queueing Theory**: Inter-arrival times between customers
  - **Radioactive Decay**: Time between decay events
  - **Survival Analysis**: Time to event (death, failure, etc.)
  - **Memoryless Processes**: Any process without memory
  - **Network Traffic**: Packet inter-arrival times
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Exponential distribution struct"
  @type t :: %__MODULE__{rate: float()}

  defstruct rate: 1.0

  # ===========================================================================
  # Construction
  # ===========================================================================

  @doc """
  Creates a new exponential distribution with the given rate parameter.

  ## Parameters

  - `rate` (lambda) - Rate parameter, must be > 0

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 1.0}

      iex> PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 0.5}

      iex> PrismaticMonteCarlo.Distributions.Exponential.new(2)
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 2.0}
  """
  @spec new(number()) :: t()
  def new(rate) when is_number(rate) and rate > 0 do
    %__MODULE__{rate: rate * 1.0}
  end

  @doc """
  Creates a standard exponential distribution (rate=1).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Exponential.standard()
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 1.0}
  """
  @spec standard() :: t()
  def standard, do: %__MODULE__{rate: 1.0}

  @doc """
  Creates an exponential distribution from the scale (mean) parameter.

  scale = 1/rate, so rate = 1/scale

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Exponential.from_scale(2.0)
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 0.5}

      iex> PrismaticMonteCarlo.Distributions.Exponential.from_scale(0.5)
      %PrismaticMonteCarlo.Distributions.Exponential{rate: 2.0}
  """
  @spec from_scale(number()) :: t()
  def from_scale(scale) when is_number(scale) and scale > 0 do
    %__MODULE__{rate: 1.0 / scale}
  end

  # ===========================================================================
  # Sampler Behaviour Implementation
  # ===========================================================================

  @doc """
  Generates a single random sample from the exponential distribution.

  Uses the inverse transform method: -log(U)/lambda where U ~ Uniform(0,1).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Exponential.sample(dist)
      iex> sample >= 0.0
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{rate: rate}) do
    -:math.log(1.0 - :rand.uniform()) / rate
  end

  @doc """
  Generates n random samples from the exponential distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Exponential.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Exponential.sample_n(dist, 100)
      iex> Enum.all?(samples, fn s -> s >= 0.0 end)
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{rate: rate}, n) when is_integer(n) and n > 0 do
    for _ <- 1..n, do: -:math.log(1.0 - :rand.uniform()) / rate
  end

  # ===========================================================================
  # Statistical Behaviour Implementation
  # ===========================================================================

  @doc """
  Computes the probability density function (PDF) at point x.

  f(x) = lambda * exp(-lambda * x) for x >= 0

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.pdf(dist, 0.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(2.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.pdf(dist, 0.0)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.pdf(dist, -1.0)
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{rate: rate}, x) when is_number(x) and x >= 0 do
    rate * :math.exp(-rate * x)
  end

  def pdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  F(x) = 1 - exp(-lambda * x) for x >= 0

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Exponential.cdf(dist, 1.0)
      iex> abs(cdf - 0.6321) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.cdf(dist, -1.0)
      0.0
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{rate: rate}, x) when is_number(x) and x >= 0 do
    1.0 - :math.exp(-rate * x)
  end

  def cdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Computes the quantile (inverse CDF) for probability p.

  Q(p) = -log(1 - p) / lambda

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.quantile(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> q = PrismaticMonteCarlo.Distributions.Exponential.quantile(dist, 0.5)
      iex> abs(q - 0.6931) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.quantile(dist, 1.0)
      :infinity
  """
  @impl true
  @spec quantile(t(), float()) :: float() | :infinity
  def quantile(%__MODULE__{rate: rate}, p) when is_number(p) and p >= 0 and p < 1 do
    -:math.log(1.0 - p) / rate
  end

  def quantile(%__MODULE__{}, 1.0), do: :infinity

  @doc """
  Returns the mean (expected value) of the distribution.

  Mean = 1/lambda

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.mean(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      iex> PrismaticMonteCarlo.Distributions.Exponential.mean(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(2.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.mean(dist)
      0.5
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{rate: rate}), do: 1.0 / rate

  @doc """
  Returns the variance of the distribution.

  Variance = 1/lambda^2

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.variance(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      iex> PrismaticMonteCarlo.Distributions.Exponential.variance(dist)
      4.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(2.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.variance(dist)
      0.25
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{rate: rate}), do: 1.0 / (rate * rate)

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.validate(dist)
      :ok

      iex> PrismaticMonteCarlo.Distributions.Exponential.validate(%PrismaticMonteCarlo.Distributions.Exponential{rate: -1.0})
      {:error, :rate_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{rate: rate}) do
    cond do
      not is_number(rate) -> {:error, :rate_must_be_number}
      rate <= 0 -> {:error, :rate_must_be_positive}
      true -> :ok
    end
  end

  # ===========================================================================
  # Additional Statistical Functions
  # ===========================================================================

  @doc """
  Returns the standard deviation of the distribution.

  Std Dev = 1/lambda

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.std_dev(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      iex> PrismaticMonteCarlo.Distributions.Exponential.std_dev(dist)
      2.0
  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(%__MODULE__{rate: rate}), do: 1.0 / rate

  @doc """
  Returns the skewness of the exponential distribution.

  Skewness = 2 (always)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.skewness(dist)
      2.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{}), do: 2.0

  @doc """
  Returns the excess kurtosis of the exponential distribution.

  Kurtosis = 6 (always)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.kurtosis(dist)
      6.0
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: 6.0

  @doc """
  Returns the mode of the exponential distribution.

  Mode = 0 (always)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.mode(dist)
      0.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{}), do: 0.0

  @doc """
  Returns the median of the exponential distribution.

  Median = log(2)/lambda

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> median = PrismaticMonteCarlo.Distributions.Exponential.median(dist)
      iex> abs(median - 0.6931) < 0.001
      true
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{rate: rate}) do
    :math.log(2) / rate
  end

  @doc """
  Returns the entropy of the exponential distribution.

  Entropy = 1 - log(lambda)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.standard()
      iex> PrismaticMonteCarlo.Distributions.Exponential.entropy(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(:math.exp(1))
      iex> abs(PrismaticMonteCarlo.Distributions.Exponential.entropy(dist) - 0.0) < 0.001
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{rate: rate}) do
    1.0 - :math.log(rate)
  end

  @doc """
  Returns the support of the exponential distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.support(dist)
      {0.0, :infinity}
  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  def support(%__MODULE__{}), do: {0.0, :infinity}

  @doc """
  Computes the survival function S(x) = 1 - F(x) = P(X > x).

  Also known as the reliability function or complementary CDF.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.survival(dist, 0.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(1.0)
      iex> sf = PrismaticMonteCarlo.Distributions.Exponential.survival(dist, 1.0)
      iex> abs(sf - 0.3679) < 0.001
      true
  """
  @spec survival(t(), number()) :: float()
  def survival(%__MODULE__{rate: rate}, x) when is_number(x) and x >= 0 do
    :math.exp(-rate * x)
  end

  def survival(%__MODULE__{}, _x), do: 1.0

  @doc """
  Computes the hazard function h(x) = f(x) / S(x).

  For exponential distribution, this is constant (memoryless property).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(2.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.hazard(dist, 0.0)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(2.0)
      iex> PrismaticMonteCarlo.Distributions.Exponential.hazard(dist, 100.0)
      2.0
  """
  @spec hazard(t(), number()) :: float()
  def hazard(%__MODULE__{rate: rate}, _x), do: rate

  @doc """
  Returns the scale parameter (1/rate).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Exponential.new(0.5)
      iex> PrismaticMonteCarlo.Distributions.Exponential.scale(dist)
      2.0
  """
  @spec scale(t()) :: float()
  def scale(%__MODULE__{rate: rate}), do: 1.0 / rate
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Exponential do
  alias PrismaticMonteCarlo.Distributions.Exponential

  def sample(dist, _params), do: Exponential.sample(dist)
  def sample_n(dist, n, _params), do: Exponential.sample_n(dist, n)
  def pdf(dist, x, _params), do: Exponential.pdf(dist, x)
  def cdf(dist, x, _params), do: Exponential.cdf(dist, x)
  def quantile(dist, p, _params), do: Exponential.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Exponential.mean(dist),
      variance: Exponential.variance(dist),
      std_dev: Exponential.std_dev(dist),
      skewness: Exponential.skewness(dist),
      kurtosis: Exponential.kurtosis(dist),
      mode: Exponential.mode(dist),
      median: Exponential.median(dist),
      entropy: Exponential.entropy(dist),
      support: Exponential.support(dist)
    }
  end

  def validate_params(dist, _params), do: Exponential.validate(dist)
end
