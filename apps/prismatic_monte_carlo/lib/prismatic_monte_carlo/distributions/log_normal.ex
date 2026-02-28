defmodule PrismaticMonteCarlo.Distributions.LogNormal do
  @moduledoc """
  Log-Normal Distribution implementation.

  A continuous probability distribution of a random variable whose logarithm
  is normally distributed. If X ~ Normal(mu, sigma), then exp(X) ~ LogNormal(mu, sigma).

  ## Mathematical Definition

  **Parameters:**
  - `mu` (mean of log): Location parameter (-infinity, +infinity)
  - `sigma` (std of log): Scale parameter (0, +infinity)

  **PDF (Probability Density Function):**

      f(x; mu, sigma) = (1 / (x * sigma * sqrt(2*pi))) * exp(-(ln(x) - mu)^2 / (2*sigma^2))

      for x > 0

  **CDF (Cumulative Distribution Function):**

      F(x; mu, sigma) = (1/2) * [1 + erf((ln(x) - mu) / (sigma * sqrt(2)))]

      for x > 0

  **Quantile Function (Inverse CDF):**

      Q(p; mu, sigma) = exp(mu + sigma * sqrt(2) * erf_inv(2*p - 1))

  **Mean:**

      E[X] = exp(mu + sigma^2 / 2)

  **Variance:**

      Var(X) = (exp(sigma^2) - 1) * exp(2*mu + sigma^2)

  **Mode:**

      mode = exp(mu - sigma^2)

  **Median:**

      median = exp(mu)

  **Skewness:**

      skewness = (exp(sigma^2) + 2) * sqrt(exp(sigma^2) - 1)

  **Excess Kurtosis:**

      kurtosis = exp(4*sigma^2) + 2*exp(3*sigma^2) + 3*exp(2*sigma^2) - 6

  **Entropy:**

      H(X) = ln(sigma * exp(mu + 0.5) * sqrt(2*pi))

  ## Applications

  - Financial modeling (stock prices, option pricing)
  - Survival analysis (time-to-failure)
  - Environmental data (pollutant concentrations)
  - Income distributions
  - Particle size distributions

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> dist.mu
      0.0
      iex> dist.sigma
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.mean(dist), 4)
      8.3728

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.median(dist)
      1.0

  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:mu, :sigma]
  defstruct [:mu, :sigma]

  @typedoc "Log-Normal distribution struct"
  @type t :: %__MODULE__{
          mu: float(),
          sigma: float()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Log-Normal distribution.

  ## Parameters

  - `mu` - Mean of the underlying normal distribution (log-scale location)
  - `sigma` - Standard deviation of the underlying normal distribution (log-scale)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> dist.mu
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.5, sigma: 0.5)
      iex> dist.sigma
      0.5

      iex> PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: -1.0)
      {:error, :sigma_must_be_positive}

  """
  @spec new(keyword()) :: t() | {:error, atom()}
  def new(opts) do
    mu = Keyword.fetch!(opts, :mu)
    sigma = Keyword.fetch!(opts, :sigma)

    case validate(%__MODULE__{mu: mu, sigma: sigma}) do
      :ok -> %__MODULE__{mu: mu, sigma: sigma}
      error -> error
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Log-Normal distribution.

  Uses the transformation: if Z ~ Normal(0,1), then exp(mu + sigma*Z) ~ LogNormal(mu, sigma)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.LogNormal.sample(dist)
      iex> is_float(sample) and sample > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> samples = for _ <- 1..1000, do: PrismaticMonteCarlo.Distributions.LogNormal.sample(dist)
      iex> Enum.all?(samples, &(&1 > 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.1)
      iex> sample = PrismaticMonteCarlo.Distributions.LogNormal.sample(dist)
      iex> sample > 0
      true

  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{mu: mu, sigma: sigma}) do
    z = box_muller_normal()
    :math.exp(mu + sigma * z)
  end

  @doc """
  Generate n samples from the Log-Normal distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.LogNormal.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 1.0, sigma: 0.5)
      iex> samples = PrismaticMonteCarlo.Distributions.LogNormal.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 > 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.LogNormal.sample_n(dist, 1000)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> mean > 0.5 and mean < 3.0  # Expected value is exp(0.5) ~ 1.65
      true

  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{} = dist, n) when n > 0 do
    for _ <- 1..n, do: sample(dist)
  end

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Compute the probability density function at point x.

  ## Formula

      f(x) = (1 / (x * sigma * sqrt(2*pi))) * exp(-(ln(x) - mu)^2 / (2*sigma^2))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.pdf(dist, 1.0), 4)
      0.3989

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.pdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.pdf(dist, -1.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> pdf = PrismaticMonteCarlo.Distributions.LogNormal.pdf(dist, 7.389)  # exp(2)
      iex> pdf > 0.5
      true

  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{}, x) when x <= 0, do: 0.0

  def pdf(%__MODULE__{mu: mu, sigma: sigma}, x) do
    log_x = :math.log(x)
    exponent = -:math.pow(log_x - mu, 2) / (2 * sigma * sigma)
    1.0 / (x * sigma * @sqrt_2_pi) * :math.exp(exponent)
  end

  @doc """
  Compute the cumulative distribution function at point x.

  ## Formula

      F(x) = (1/2) * [1 + erf((ln(x) - mu) / (sigma * sqrt(2)))]

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.cdf(dist, 1.0), 4)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.LogNormal.cdf(dist, 10.0)
      iex> cdf > 0.9
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> cdf = PrismaticMonteCarlo.Distributions.LogNormal.cdf(dist, 7.389)  # exp(2) = median
      iex> Float.round(cdf, 1)
      0.5

  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x <= 0, do: 0.0

  def cdf(%__MODULE__{mu: mu, sigma: sigma}, x) do
    z = (:math.log(x) - mu) / (sigma * @sqrt_2)
    0.5 * (1 + erf(z))
  end

  @doc """
  Compute the quantile (inverse CDF) for probability p.

  ## Formula

      Q(p) = exp(mu + sigma * sqrt(2) * erf_inv(2*p - 1))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.quantile(dist, 0.5), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> q = PrismaticMonteCarlo.Distributions.LogNormal.quantile(dist, 0.5)
      iex> Float.round(q, 2)
      7.39

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> q_low = PrismaticMonteCarlo.Distributions.LogNormal.quantile(dist, 0.1)
      iex> q_high = PrismaticMonteCarlo.Distributions.LogNormal.quantile(dist, 0.9)
      iex> q_low < 1.0 and q_high > 1.0
      true

  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{mu: mu, sigma: sigma}, p) when p > 0 and p < 1 do
    z = @sqrt_2 * erf_inv(2 * p - 1)
    :math.exp(mu + sigma * z)
  end

  def quantile(%__MODULE__{}, 0), do: 0.0
  def quantile(%__MODULE__{}, 1), do: :infinity

  @doc """
  Compute the mean (expected value) of the distribution.

  ## Formula

      E[X] = exp(mu + sigma^2 / 2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.mean(dist), 4)
      1.6487

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.mean(dist), 4)
      8.3728

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.0001)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.mean(dist), 4)
      1.0

  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{mu: mu, sigma: sigma}) do
    :math.exp(mu + sigma * sigma / 2)
  end

  @doc """
  Compute the variance of the distribution.

  ## Formula

      Var(X) = (exp(sigma^2) - 1) * exp(2*mu + sigma^2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.variance(dist), 4)
      4.6708

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> var = PrismaticMonteCarlo.Distributions.LogNormal.variance(dist)
      iex> var > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.1)
      iex> var = PrismaticMonteCarlo.Distributions.LogNormal.variance(dist)
      iex> var < 0.1
      true

  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{mu: mu, sigma: sigma}) do
    exp_sigma2 = :math.exp(sigma * sigma)
    (exp_sigma2 - 1) * :math.exp(2 * mu + sigma * sigma)
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Compute the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> std = PrismaticMonteCarlo.Distributions.LogNormal.std_dev(dist)
      iex> Float.round(std, 4)
      2.1612

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> std = PrismaticMonteCarlo.Distributions.LogNormal.std_dev(dist)
      iex> std > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.1)
      iex> std = PrismaticMonteCarlo.Distributions.LogNormal.std_dev(dist)
      iex> std < 0.5
      true

  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(%__MODULE__{} = dist) do
    :math.sqrt(variance(dist))
  end

  @doc """
  Compute the mode of the distribution.

  ## Formula

      mode = exp(mu - sigma^2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.mode(dist), 4)
      0.3679

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> mode = PrismaticMonteCarlo.Distributions.LogNormal.mode(dist)
      iex> mode > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 1.0, sigma: 0.5)
      iex> mode = PrismaticMonteCarlo.Distributions.LogNormal.mode(dist)
      iex> median = PrismaticMonteCarlo.Distributions.LogNormal.median(dist)
      iex> mode < median
      true

  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{mu: mu, sigma: sigma}) do
    :math.exp(mu - sigma * sigma)
  end

  @doc """
  Compute the median of the distribution.

  ## Formula

      median = exp(mu)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.median(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 0.5)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.median(dist), 2)
      7.39

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: -1.0, sigma: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.LogNormal.median(dist), 4)
      0.3679

  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{mu: mu}) do
    :math.exp(mu)
  end

  @doc """
  Compute the skewness of the distribution.

  ## Formula

      skewness = (exp(sigma^2) + 2) * sqrt(exp(sigma^2) - 1)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> skew = PrismaticMonteCarlo.Distributions.LogNormal.skewness(dist)
      iex> skew > 0  # Log-normal is always right-skewed
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.5)
      iex> skew = PrismaticMonteCarlo.Distributions.LogNormal.skewness(dist)
      iex> skew > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 1.0)
      iex> skew = PrismaticMonteCarlo.Distributions.LogNormal.skewness(dist)
      iex> Float.round(skew, 2)
      6.18

  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{sigma: sigma}) do
    exp_sigma2 = :math.exp(sigma * sigma)
    (exp_sigma2 + 2) * :math.sqrt(exp_sigma2 - 1)
  end

  @doc """
  Compute the excess kurtosis of the distribution.

  ## Formula

      kurtosis = exp(4*sigma^2) + 2*exp(3*sigma^2) + 3*exp(2*sigma^2) - 6

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.LogNormal.kurtosis(dist)
      iex> kurt > 0  # Log-normal always has positive excess kurtosis
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 0.5)
      iex> kurt = PrismaticMonteCarlo.Distributions.LogNormal.kurtosis(dist)
      iex> kurt > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.LogNormal.kurtosis(dist)
      iex> Float.round(kurt, 1)
      110.9

  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{sigma: sigma}) do
    s2 = sigma * sigma
    :math.exp(4 * s2) + 2 * :math.exp(3 * s2) + 3 * :math.exp(2 * s2) - 6
  end

  @doc """
  Compute the entropy of the distribution.

  ## Formula

      H(X) = 0.5 + 0.5*ln(2*pi*sigma^2) + mu

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.LogNormal.entropy(dist)
      iex> Float.round(ent, 4)
      1.4189

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 2.0, sigma: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.LogNormal.entropy(dist)
      iex> Float.round(ent, 4)
      3.4189

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 2.0)
      iex> ent = PrismaticMonteCarlo.Distributions.LogNormal.entropy(dist)
      iex> ent > 1.5
      true

  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{mu: mu, sigma: sigma}) do
    0.5 + 0.5 * :math.log(2 * @pi * sigma * sigma) + mu
  end

  @doc """
  Get the support of the distribution.

  The Log-Normal distribution is defined on (0, +infinity).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.LogNormal.new(mu: 0.0, sigma: 1.0)
      iex> PrismaticMonteCarlo.Distributions.LogNormal.support(dist)
      {0, :infinity}

  """
  @impl true
  @spec support(t()) :: {number(), :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate distribution parameters.

  ## Examples

      iex> dist = %PrismaticMonteCarlo.Distributions.LogNormal{mu: 0.0, sigma: 1.0}
      iex> PrismaticMonteCarlo.Distributions.LogNormal.validate(dist)
      :ok

      iex> dist = %PrismaticMonteCarlo.Distributions.LogNormal{mu: 0.0, sigma: -1.0}
      iex> PrismaticMonteCarlo.Distributions.LogNormal.validate(dist)
      {:error, :sigma_must_be_positive}

      iex> dist = %PrismaticMonteCarlo.Distributions.LogNormal{mu: 0.0, sigma: 0.0}
      iex> PrismaticMonteCarlo.Distributions.LogNormal.validate(dist)
      {:error, :sigma_must_be_positive}

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{sigma: sigma}) do
    validate_positive(sigma, :sigma)
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.LogNormal do
  alias PrismaticMonteCarlo.Distributions.LogNormal

  def sample(dist, _params), do: LogNormal.sample(dist)
  def sample_n(dist, n, _params), do: LogNormal.sample_n(dist, n)
  def pdf(dist, x, _params), do: LogNormal.pdf(dist, x)
  def cdf(dist, x, _params), do: LogNormal.cdf(dist, x)
  def quantile(dist, p, _params), do: LogNormal.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: LogNormal.mean(dist),
      variance: LogNormal.variance(dist),
      std_dev: LogNormal.std_dev(dist),
      skewness: LogNormal.skewness(dist),
      kurtosis: LogNormal.kurtosis(dist),
      mode: LogNormal.mode(dist),
      median: LogNormal.median(dist),
      entropy: LogNormal.entropy(dist),
      support: LogNormal.support(dist)
    }
  end

  def validate_params(dist, _params), do: LogNormal.validate(dist)
end
