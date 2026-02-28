defmodule PrismaticMonteCarlo.Distributions.Normal do
  @moduledoc """
  Normal (Gaussian) Distribution.

  The normal distribution is the most fundamental continuous probability distribution
  in statistics, characterized by its symmetric bell-shaped curve. It arises naturally
  as the limit distribution of sums of independent random variables (Central Limit Theorem).

  ## Mathematical Definition

  **Probability Density Function (PDF):**

      f(x; mu, sigma) = (1 / (sigma * sqrt(2*pi))) * exp(-(x - mu)^2 / (2*sigma^2))

  **Cumulative Distribution Function (CDF):**

      F(x; mu, sigma) = (1/2) * [1 + erf((x - mu) / (sigma * sqrt(2)))]

  **Quantile Function (Inverse CDF):**

      Q(p; mu, sigma) = mu + sigma * sqrt(2) * erf_inv(2*p - 1)

  ## Parameters

  - `mean` (mu): Location parameter, center of the distribution. Default: 0.0
  - `std` (sigma): Scale parameter (standard deviation), must be > 0. Default: 1.0

  ## Statistical Properties

  | Property | Formula | Value for N(0,1) |
  |----------|---------|------------------|
  | Mean | mu | 0 |
  | Variance | sigma^2 | 1 |
  | Std Dev | sigma | 1 |
  | Skewness | 0 | 0 |
  | Excess Kurtosis | 0 | 0 |
  | Entropy | (1/2)*log(2*pi*e*sigma^2) | ~1.4189 |
  | Mode | mu | 0 |
  | Median | mu | 0 |
  | Support | (-inf, +inf) | (-inf, +inf) |

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.mean(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.variance(dist)
      225.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.cdf(dist, 0.0)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> abs(PrismaticMonteCarlo.Distributions.Normal.pdf(dist, 0.0) - 0.3989) < 0.001
      true

  ## Applications

  - **Central Limit Theorem**: Sum of many independent random variables
  - **Measurement Errors**: Scientific and engineering measurements
  - **Stock Returns**: Short-term log returns (approximately)
  - **IQ Scores**: Standardized psychological testing
  - **Heights and Weights**: Biological measurements
  - **Quality Control**: Process variation analysis
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Normal distribution struct"
  @type t :: %__MODULE__{mean: float(), std: float()}

  defstruct mean: 0.0, std: 1.0

  # ===========================================================================
  # Construction
  # ===========================================================================

  @doc """
  Creates a new normal distribution with the given mean and standard deviation.

  ## Parameters

  - `mean` - Location parameter (center of distribution)
  - `std` - Scale parameter (standard deviation), must be > 0

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      %PrismaticMonteCarlo.Distributions.Normal{mean: 0.0, std: 1.0}

      iex> PrismaticMonteCarlo.Distributions.Normal.new(100, 15)
      %PrismaticMonteCarlo.Distributions.Normal{mean: 100.0, std: 15.0}

      iex> PrismaticMonteCarlo.Distributions.Normal.new(-5.5, 2.3)
      %PrismaticMonteCarlo.Distributions.Normal{mean: -5.5, std: 2.3}
  """
  @spec new(number(), number()) :: t()
  def new(mean, std) when is_number(mean) and is_number(std) and std > 0 do
    %__MODULE__{mean: mean * 1.0, std: std * 1.0}
  end

  @doc """
  Creates a standard normal distribution (mean=0, std=1).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Normal.standard()
      %PrismaticMonteCarlo.Distributions.Normal{mean: 0.0, std: 1.0}
  """
  @spec standard() :: t()
  def standard, do: %__MODULE__{mean: 0.0, std: 1.0}

  # ===========================================================================
  # Sampler Behaviour Implementation
  # ===========================================================================

  @doc """
  Generates a single random sample from the normal distribution.

  Uses the Box-Muller transform for efficient sampling.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Normal.sample(dist)
      iex> is_float(sample)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{mean: mean, std: std}) do
    box_muller_normal() * std + mean
  end

  @doc """
  Generates n random samples from the normal distribution.

  Uses the Box-Muller transform which produces pairs, making batch sampling efficient.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Normal.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Normal.sample_n(dist, 1000)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> abs(mean - 100.0) < 5.0
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{mean: mean, std: std}, n) when is_integer(n) and n > 0 do
    # Generate pairs using Box-Muller for efficiency
    pairs = div(n + 1, 2)

    samples =
      for _ <- 1..pairs do
        {z1, z2} = box_muller_pair()
        [z1 * std + mean, z2 * std + mean]
      end
      |> List.flatten()

    Enum.take(samples, n)
  end

  # ===========================================================================
  # Statistical Behaviour Implementation
  # ===========================================================================

  @doc """
  Computes the probability density function (PDF) at point x.

  f(x) = (1 / (sigma * sqrt(2*pi))) * exp(-(x - mu)^2 / (2*sigma^2))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> pdf = PrismaticMonteCarlo.Distributions.Normal.pdf(dist, 0.0)
      iex> abs(pdf - 0.3989) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> pdf = PrismaticMonteCarlo.Distributions.Normal.pdf(dist, 100.0)
      iex> abs(pdf - 0.02660) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> pdf1 = PrismaticMonteCarlo.Distributions.Normal.pdf(dist, 1.0)
      iex> pdf2 = PrismaticMonteCarlo.Distributions.Normal.pdf(dist, -1.0)
      iex> abs(pdf1 - pdf2) < 0.0001
      true
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{mean: mean, std: std}, x) when is_number(x) do
    z = (x - mean) / std
    :math.exp(-0.5 * z * z) / (std * @sqrt_2_pi)
  end

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  F(x) = (1/2) * [1 + erf((x - mu) / (sigma * sqrt(2)))]

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> PrismaticMonteCarlo.Distributions.Normal.cdf(dist, 0.0)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> cdf = PrismaticMonteCarlo.Distributions.Normal.cdf(dist, 1.96)
      iex> abs(cdf - 0.975) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> cdf = PrismaticMonteCarlo.Distributions.Normal.cdf(dist, -1.96)
      iex> abs(cdf - 0.025) < 0.001
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{mean: mean, std: std}, x) when is_number(x) do
    z = (x - mean) / std
    standard_normal_cdf(z)
  end

  @doc """
  Computes the quantile (inverse CDF) for probability p.

  Returns the value x such that P(X <= x) = p.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> PrismaticMonteCarlo.Distributions.Normal.quantile(dist, 0.5)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> q = PrismaticMonteCarlo.Distributions.Normal.quantile(dist, 0.975)
      iex> abs(q - 1.96) < 0.01
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> q = PrismaticMonteCarlo.Distributions.Normal.quantile(dist, 0.5)
      iex> abs(q - 100.0) < 0.001
      true
  """
  @impl true
  @spec quantile(t(), float()) :: float() | :neg_infinity | :infinity
  def quantile(%__MODULE__{mean: mean, std: std}, p) when is_number(p) and p > 0 and p < 1 do
    z = standard_normal_quantile(p)
    z * std + mean
  end

  def quantile(%__MODULE__{}, 0), do: :neg_infinity
  def quantile(%__MODULE__{}, 1), do: :infinity

  @doc """
  Returns the mean (expected value) of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.mean(dist)
      100.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> PrismaticMonteCarlo.Distributions.Normal.mean(dist)
      0.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{mean: mean}), do: mean

  @doc """
  Returns the variance of the distribution.

  Variance = sigma^2

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.variance(dist)
      225.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> PrismaticMonteCarlo.Distributions.Normal.variance(dist)
      1.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{std: std}), do: std * std

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(0.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.validate(dist)
      :ok

      iex> PrismaticMonteCarlo.Distributions.Normal.validate(%PrismaticMonteCarlo.Distributions.Normal{mean: 0.0, std: -1.0})
      {:error, :std_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{mean: mean, std: std}) do
    cond do
      not is_number(mean) -> {:error, :mean_must_be_number}
      not is_number(std) -> {:error, :std_must_be_number}
      std <= 0 -> {:error, :std_must_be_positive}
      true -> :ok
    end
  end

  # ===========================================================================
  # Additional Statistical Functions
  # ===========================================================================

  @doc """
  Returns the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.std_dev(dist)
      15.0
  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(%__MODULE__{std: std}), do: std

  @doc """
  Returns the skewness of the normal distribution.

  The normal distribution is symmetric, so skewness = 0.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.skewness(dist)
      0.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{}), do: 0.0

  @doc """
  Returns the excess kurtosis of the normal distribution.

  The normal distribution has zero excess kurtosis by definition.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.kurtosis(dist)
      0.0
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: 0.0

  @doc """
  Returns the mode of the normal distribution.

  The mode equals the mean for a normal distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.mode(dist)
      100.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{mean: mean}), do: mean

  @doc """
  Returns the median of the normal distribution.

  The median equals the mean for a symmetric distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.median(dist)
      100.0
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{mean: mean}), do: mean

  @doc """
  Returns the entropy of the normal distribution.

  Entropy = (1/2) * log(2 * pi * e * sigma^2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.standard()
      iex> entropy = PrismaticMonteCarlo.Distributions.Normal.entropy(dist)
      iex> abs(entropy - 1.4189) < 0.001
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{std: std}) do
    0.5 * :math.log(2 * @pi * @e * std * std)
  end

  @doc """
  Returns the support of the normal distribution.

  The normal distribution is defined on the entire real line.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.support(dist)
      {:neg_infinity, :infinity}
  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  def support(%__MODULE__{}), do: {:neg_infinity, :infinity}

  @doc """
  Computes the z-score for a given value.

  z = (x - mu) / sigma

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.z_score(dist, 115.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> PrismaticMonteCarlo.Distributions.Normal.z_score(dist, 85.0)
      -1.0
  """
  @spec z_score(t(), number()) :: float()
  def z_score(%__MODULE__{mean: mean, std: std}, x) when is_number(x) do
    (x - mean) / std
  end

  @doc """
  Computes the confidence interval for a given confidence level.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Normal.new(100.0, 15.0)
      iex> {lower, upper} = PrismaticMonteCarlo.Distributions.Normal.confidence_interval(dist, 0.95)
      iex> abs(lower - 70.6) < 0.1 and abs(upper - 129.4) < 0.1
      true
  """
  @spec confidence_interval(t(), float()) :: {float(), float()}
  def confidence_interval(%__MODULE__{} = dist, level \\ 0.95) when level > 0 and level < 1 do
    alpha = (1 - level) / 2
    lower = quantile(dist, alpha)
    upper = quantile(dist, 1 - alpha)
    {lower, upper}
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Normal do
  alias PrismaticMonteCarlo.Distributions.Normal

  def sample(dist, _params), do: Normal.sample(dist)
  def sample_n(dist, n, _params), do: Normal.sample_n(dist, n)
  def pdf(dist, x, _params), do: Normal.pdf(dist, x)
  def cdf(dist, x, _params), do: Normal.cdf(dist, x)
  def quantile(dist, p, _params), do: Normal.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Normal.mean(dist),
      variance: Normal.variance(dist),
      std_dev: Normal.std_dev(dist),
      skewness: Normal.skewness(dist),
      kurtosis: Normal.kurtosis(dist),
      mode: Normal.mode(dist),
      median: Normal.median(dist),
      entropy: Normal.entropy(dist),
      support: Normal.support(dist)
    }
  end

  def validate_params(dist, _params), do: Normal.validate(dist)
end
