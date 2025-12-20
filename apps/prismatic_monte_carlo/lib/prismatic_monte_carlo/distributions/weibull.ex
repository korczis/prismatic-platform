defmodule PrismaticMonteCarlo.Distributions.Weibull do
  @moduledoc """
  Weibull Distribution implementation.

  A continuous probability distribution commonly used in reliability engineering,
  survival analysis, and extreme value theory. The Weibull distribution can model
  systems with increasing, decreasing, or constant failure rates.

  ## Mathematical Definition

  **Parameters:**
  - `shape` (k): Shape parameter, k > 0
  - `scale` (lambda): Scale parameter, lambda > 0

  **PDF (Probability Density Function):**

      f(x; k, lambda) = (k/lambda) * (x/lambda)^(k-1) * exp(-(x/lambda)^k)

      for x >= 0

  **CDF (Cumulative Distribution Function):**

      F(x; k, lambda) = 1 - exp(-(x/lambda)^k)

      for x >= 0

  **Quantile Function (Inverse CDF):**

      Q(p; k, lambda) = lambda * (-ln(1-p))^(1/k)

  **Mean:**

      E[X] = lambda * Gamma(1 + 1/k)

  **Variance:**

      Var(X) = lambda^2 * [Gamma(1 + 2/k) - Gamma(1 + 1/k)^2]

  **Mode:**

      mode = lambda * ((k-1)/k)^(1/k)  for k > 1
      mode = 0                          for k <= 1

  **Median:**

      median = lambda * (ln(2))^(1/k)

  **Entropy:**

      H(X) = gamma*(1 - 1/k) + ln(lambda/k) + 1

      where gamma is Euler-Mascheroni constant (~0.5772)

  ## Special Cases

  - k = 1: Exponential distribution
  - k = 2: Rayleigh distribution (with appropriate parameterization)
  - k < 1: Decreasing failure rate (infant mortality)
  - k = 1: Constant failure rate (random failures)
  - k > 1: Increasing failure rate (wear-out failures)

  ## Applications

  - Reliability engineering and failure analysis
  - Survival analysis (time-to-event)
  - Weather forecasting (wind speed)
  - Materials science (breaking strength)
  - Hydrology (flood frequency)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> dist.shape
      2.0
      iex> dist.scale
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.mean(dist), 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, 1.0), 4)
      0.6321

  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:shape, :scale]
  defstruct [:shape, :scale]

  @typedoc "Weibull distribution struct"
  @type t :: %__MODULE__{
          shape: float(),
          scale: float()
        }

  # Euler-Mascheroni constant
  @euler_mascheroni 0.5772156649015329

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Weibull distribution.

  ## Parameters

  - `shape` (k) - Shape parameter, must be positive
  - `scale` (lambda) - Scale parameter, must be positive

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> dist.shape
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.5, scale: 3.0)
      iex> dist.scale
      3.0

      iex> PrismaticMonteCarlo.Distributions.Weibull.new(shape: -1.0, scale: 1.0)
      {:error, :shape_must_be_positive}

  """
  @spec new(keyword()) :: t() | {:error, atom()}
  def new(opts) do
    shape = Keyword.fetch!(opts, :shape)
    scale = Keyword.fetch!(opts, :scale)

    case validate(%__MODULE__{shape: shape, scale: scale}) do
      :ok -> %__MODULE__{shape: shape, scale: scale}
      error -> error
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Weibull distribution.

  Uses inverse transform: X = lambda * (-ln(U))^(1/k) where U ~ Uniform(0,1)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Weibull.sample(dist)
      iex> is_float(sample) and sample >= 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 2.0)
      iex> samples = for _ <- 1..1000, do: PrismaticMonteCarlo.Distributions.Weibull.sample(dist)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 3.0, scale: 5.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Weibull.sample(dist)
      iex> sample >= 0
      true

  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{shape: k, scale: lambda}) do
    u = :rand.uniform()
    lambda * :math.pow(-:math.log(u), 1.0 / k)
  end

  @doc """
  Generate n samples from the Weibull distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Weibull.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Weibull.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Weibull.sample_n(dist, 1000)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> mean > 0.5 and mean < 1.5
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

      f(x) = (k/lambda) * (x/lambda)^(k-1) * exp(-(x/lambda)^k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.pdf(dist, 1.0), 4)
      0.7358

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.pdf(dist, 0.0), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.pdf(dist, -1.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 2.0)
      iex> pdf = PrismaticMonteCarlo.Distributions.Weibull.pdf(dist, 2.0)
      iex> Float.round(pdf, 4)
      0.1839

  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{}, x) when x < 0, do: 0.0

  def pdf(%__MODULE__{shape: k, scale: lambda}, x) when x == 0 do
    if k < 1 do
      :infinity
    else
      if k == 1, do: 1.0 / lambda, else: 0.0
    end
  end

  def pdf(%__MODULE__{shape: k, scale: lambda}, x) do
    scaled = x / lambda
    (k / lambda) * :math.pow(scaled, k - 1) * :math.exp(-:math.pow(scaled, k))
  end

  @doc """
  Compute the cumulative distribution function at point x.

  ## Formula

      F(x) = 1 - exp(-(x/lambda)^k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, 1.0), 4)
      0.6321

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 2.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, 3.0)
      iex> cdf > 0.8
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, -1.0)
      0.0

  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0
  def cdf(%__MODULE__{}, 0), do: 0.0

  def cdf(%__MODULE__{shape: k, scale: lambda}, x) do
    1 - :math.exp(-:math.pow(x / lambda, k))
  end

  @doc """
  Compute the quantile (inverse CDF) for probability p.

  ## Formula

      Q(p) = lambda * (-ln(1-p))^(1/k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> q = PrismaticMonteCarlo.Distributions.Weibull.quantile(dist, 0.5)
      iex> Float.round(q, 4)
      0.8326

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> q = PrismaticMonteCarlo.Distributions.Weibull.quantile(dist, 0.6321)
      iex> Float.round(q, 1)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> q_low = PrismaticMonteCarlo.Distributions.Weibull.quantile(dist, 0.1)
      iex> q_high = PrismaticMonteCarlo.Distributions.Weibull.quantile(dist, 0.9)
      iex> q_low < q_high
      true

  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{}, 0), do: 0.0
  def quantile(%__MODULE__{}, 1), do: :infinity

  def quantile(%__MODULE__{shape: k, scale: lambda}, p) when p > 0 and p < 1 do
    lambda * :math.pow(-:math.log(1 - p), 1.0 / k)
  end

  @doc """
  Compute the mean (expected value) of the distribution.

  ## Formula

      E[X] = lambda * Gamma(1 + 1/k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.mean(dist), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> mean = PrismaticMonteCarlo.Distributions.Weibull.mean(dist)
      iex> Float.round(mean, 4)
      0.8862

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.mean(dist)
      2.0

  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{shape: k, scale: lambda}) do
    lambda * gamma(1 + 1 / k)
  end

  @doc """
  Compute the variance of the distribution.

  ## Formula

      Var(X) = lambda^2 * [Gamma(1 + 2/k) - Gamma(1 + 1/k)^2]

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.variance(dist), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> var = PrismaticMonteCarlo.Distributions.Weibull.variance(dist)
      iex> var > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 3.0, scale: 2.0)
      iex> var = PrismaticMonteCarlo.Distributions.Weibull.variance(dist)
      iex> var > 0
      true

  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{shape: k, scale: lambda}) do
    gamma1 = gamma(1 + 1 / k)
    gamma2 = gamma(1 + 2 / k)
    lambda * lambda * (gamma2 - gamma1 * gamma1)
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Compute the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.std_dev(dist), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> std = PrismaticMonteCarlo.Distributions.Weibull.std_dev(dist)
      iex> std > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 3.0, scale: 2.0)
      iex> std = PrismaticMonteCarlo.Distributions.Weibull.std_dev(dist)
      iex> std > 0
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

      mode = lambda * ((k-1)/k)^(1/k)  for k > 1
      mode = 0                          for k <= 1

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> mode = PrismaticMonteCarlo.Distributions.Weibull.mode(dist)
      iex> Float.round(mode, 4)
      0.7071

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.mode(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 0.5, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.mode(dist)
      0.0

  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{shape: k}) when k <= 1, do: 0.0

  def mode(%__MODULE__{shape: k, scale: lambda}) do
    lambda * :math.pow((k - 1) / k, 1 / k)
  end

  @doc """
  Compute the median of the distribution.

  ## Formula

      median = lambda * (ln(2))^(1/k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Weibull.median(dist), 4)
      0.6931

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> median = PrismaticMonteCarlo.Distributions.Weibull.median(dist)
      iex> Float.round(median, 4)
      0.8326

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 2.0)
      iex> median = PrismaticMonteCarlo.Distributions.Weibull.median(dist)
      iex> Float.round(median, 4)
      1.6651

  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{shape: k, scale: lambda}) do
    lambda * :math.pow(:math.log(2), 1 / k)
  end

  @doc """
  Compute the skewness of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Weibull.skewness(dist)
      iex> Float.round(skew, 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Weibull.skewness(dist)
      iex> skew > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 3.6, scale: 1.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Weibull.skewness(dist)
      iex> abs(skew) < 0.1  # Approximately symmetric for k ~ 3.6
      true

  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{shape: k, scale: lambda}) do
    g1 = gamma(1 + 1 / k)
    g2 = gamma(1 + 2 / k)
    g3 = gamma(1 + 3 / k)
    _mu = lambda * g1
    sigma2 = lambda * lambda * (g2 - g1 * g1)
    sigma = :math.sqrt(sigma2)

    mu3 = lambda * lambda * lambda * (g3 - 3 * g1 * g2 + 2 * g1 * g1 * g1)
    mu3 / :math.pow(sigma, 3)
  end

  @doc """
  Compute the excess kurtosis of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Weibull.kurtosis(dist)
      iex> Float.round(kurt, 4)
      6.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Weibull.kurtosis(dist)
      iex> kurt > -1 and kurt < 10
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 3.0, scale: 1.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Weibull.kurtosis(dist)
      iex> is_float(kurt)
      true

  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{shape: k, scale: lambda}) do
    g1 = gamma(1 + 1 / k)
    g2 = gamma(1 + 2 / k)
    g3 = gamma(1 + 3 / k)
    g4 = gamma(1 + 4 / k)

    sigma2 = lambda * lambda * (g2 - g1 * g1)

    mu4 =
      lambda * lambda * lambda * lambda *
        (g4 - 4 * g1 * g3 + 6 * g1 * g1 * g2 - 3 * :math.pow(g1, 4))

    mu4 / (sigma2 * sigma2) - 3
  end

  @doc """
  Compute the entropy of the distribution.

  ## Formula

      H(X) = gamma*(1 - 1/k) + ln(lambda/k) + 1

      where gamma is Euler-Mascheroni constant

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Weibull.entropy(dist)
      iex> Float.round(ent, 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Weibull.entropy(dist)
      iex> ent > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 2.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Weibull.entropy(dist)
      iex> ent > 1.0
      true

  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{shape: k, scale: lambda}) do
    @euler_mascheroni * (1 - 1 / k) + :math.log(lambda / k) + 1
  end

  @doc """
  Get the support of the distribution.

  The Weibull distribution is defined on [0, +infinity).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.support(dist)
      {0, :infinity}

  """
  @impl true
  @spec support(t()) :: {number(), :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Reliability Functions
  # ============================================================================

  @doc """
  Compute the survival function (reliability function).

  S(x) = 1 - F(x) = exp(-(x/lambda)^k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> surv = PrismaticMonteCarlo.Distributions.Weibull.survival(dist, 1.0)
      iex> Float.round(surv, 4)
      0.3679

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Weibull.survival(dist, 0.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Weibull.cdf(dist, 1.0)
      iex> surv = PrismaticMonteCarlo.Distributions.Weibull.survival(dist, 1.0)
      iex> Float.round(cdf + surv, 4)
      1.0

  """
  @spec survival(t(), number()) :: float()
  def survival(%__MODULE__{}, x) when x < 0, do: 1.0
  def survival(%__MODULE__{}, 0), do: 1.0

  def survival(%__MODULE__{shape: k, scale: lambda}, x) do
    :math.exp(-:math.pow(x / lambda, k))
  end

  @doc """
  Compute the hazard function (failure rate).

  h(x) = f(x) / S(x) = (k/lambda) * (x/lambda)^(k-1)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 2.0, scale: 1.0)
      iex> hazard = PrismaticMonteCarlo.Distributions.Weibull.hazard(dist, 1.0)
      iex> Float.round(hazard, 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 1.0, scale: 1.0)
      iex> hazard = PrismaticMonteCarlo.Distributions.Weibull.hazard(dist, 2.0)
      iex> Float.round(hazard, 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Weibull.new(shape: 0.5, scale: 1.0)
      iex> h1 = PrismaticMonteCarlo.Distributions.Weibull.hazard(dist, 1.0)
      iex> h2 = PrismaticMonteCarlo.Distributions.Weibull.hazard(dist, 2.0)
      iex> h1 > h2  # Decreasing hazard for k < 1
      true

  """
  @spec hazard(t(), number()) :: float()
  def hazard(%__MODULE__{shape: k}, x) when x <= 0 and k < 1, do: :infinity
  def hazard(%__MODULE__{shape: k, scale: lambda}, x) when x <= 0 and k == 1, do: k / lambda
  def hazard(%__MODULE__{}, x) when x <= 0, do: 0.0

  def hazard(%__MODULE__{shape: k, scale: lambda}, x) do
    (k / lambda) * :math.pow(x / lambda, k - 1)
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate distribution parameters.

  ## Examples

      iex> dist = %PrismaticMonteCarlo.Distributions.Weibull{shape: 2.0, scale: 1.0}
      iex> PrismaticMonteCarlo.Distributions.Weibull.validate(dist)
      :ok

      iex> dist = %PrismaticMonteCarlo.Distributions.Weibull{shape: -1.0, scale: 1.0}
      iex> PrismaticMonteCarlo.Distributions.Weibull.validate(dist)
      {:error, :shape_must_be_positive}

      iex> dist = %PrismaticMonteCarlo.Distributions.Weibull{shape: 1.0, scale: 0.0}
      iex> PrismaticMonteCarlo.Distributions.Weibull.validate(dist)
      {:error, :scale_must_be_positive}

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{shape: shape, scale: scale}) do
    validate_all([
      fn -> validate_positive(shape, :shape) end,
      fn -> validate_positive(scale, :scale) end
    ])
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Weibull do
  alias PrismaticMonteCarlo.Distributions.Weibull

  def sample(dist, _params), do: Weibull.sample(dist)
  def sample_n(dist, n, _params), do: Weibull.sample_n(dist, n)
  def pdf(dist, x, _params), do: Weibull.pdf(dist, x)
  def cdf(dist, x, _params), do: Weibull.cdf(dist, x)
  def quantile(dist, p, _params), do: Weibull.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Weibull.mean(dist),
      variance: Weibull.variance(dist),
      std_dev: Weibull.std_dev(dist),
      skewness: Weibull.skewness(dist),
      kurtosis: Weibull.kurtosis(dist),
      mode: Weibull.mode(dist),
      median: Weibull.median(dist),
      entropy: Weibull.entropy(dist),
      support: Weibull.support(dist)
    }
  end

  def validate_params(dist, _params), do: Weibull.validate(dist)
end
