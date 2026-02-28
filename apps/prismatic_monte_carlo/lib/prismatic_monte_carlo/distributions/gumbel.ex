defmodule PrismaticMonteCarlo.Distributions.Gumbel do
  @moduledoc """
  Gumbel distribution (Type I extreme value distribution) implementation.

  The Gumbel distribution is a continuous probability distribution used to
  model the distribution of the maximum (or minimum) of a number of samples
  of various distributions. It is one of the three extreme value distributions.

  ## Mathematical Definition

  **Parameters:**
  - `mu` (mu) - Location parameter (mode)
  - `beta` (beta) - Scale parameter (beta > 0)

  **PDF (for maximum):**
  ```
  f(x; mu, beta) = (1/beta) * exp(-(z + exp(-z)))

  where z = (x - mu) / beta
  ```

  **CDF (for maximum):**
  ```
  F(x; mu, beta) = exp(-exp(-(x - mu) / beta))
  ```

  **Mean:**
  ```
  E[X] = mu + beta * gamma

  where gamma is the Euler-Mascheroni constant (approximately 0.5772156649)
  ```

  **Variance:**
  ```
  Var(X) = (pi^2 / 6) * beta^2
  ```

  **Quantile (Inverse CDF):**
  ```
  Q(p) = mu - beta * ln(-ln(p))
  ```

  ## Properties

  - Also known as the log-Weibull distribution
  - The CDF is a double exponential function
  - Support: (-infinity, +infinity)
  - Right-skewed (positive skewness)
  - The difference between two Gumbel-distributed random variables
    follows a logistic distribution

  ## Usage

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> Gumbel.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> mean = Gumbel.mean(dist)
      iex> Float.round(mean, 4)
      0.5772

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> variance = Gumbel.variance(dist)
      iex> Float.round(variance, 4)
      1.6449

  ## Applications

  - Extreme value theory (flood analysis, wind speeds, earthquakes)
  - Reliability engineering
  - Modeling maximum/minimum values
  - Rainfall and temperature extremes
  - Financial risk analysis (extreme returns)
  - Machine learning (Gumbel-softmax trick)
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:mu, :beta]
  defstruct [:mu, :beta]

  # Euler-Mascheroni constant
  @euler_mascheroni 0.5772156649015329

  @typedoc "Gumbel distribution struct"
  @type t :: %__MODULE__{
          mu: float(),
          beta: float()
        }

  @doc """
  Creates a new Gumbel distribution.

  ## Parameters

  - `mu` - Location parameter (mode)
  - `beta` - Scale parameter (must be > 0)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> {dist.mu, dist.beta}
      {0.0, 1.0}

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> {dist.mu, dist.beta}
      {5.0, 2.0}

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: -3.0, beta: 0.5)
      iex> {dist.mu, dist.beta}
      {-3.0, 0.5}
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    mu = Keyword.fetch!(opts, :mu)
    beta = Keyword.fetch!(opts, :beta)
    %__MODULE__{mu: mu / 1, beta: beta / 1}
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.validate(Gumbel.new(mu: 0.0, beta: 1.0))
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.validate(%PrismaticMonteCarlo.Distributions.Gumbel{mu: 0.0, beta: -1.0})
      {:error, :beta_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.validate(%PrismaticMonteCarlo.Distributions.Gumbel{mu: 0.0, beta: 0.0})
      {:error, :beta_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{beta: beta}) do
    validate_positive(beta, :beta)
  end

  @doc """
  Generates a single sample from the Gumbel distribution.

  Uses the inverse transform method with the closed-form quantile function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> sample = Gumbel.sample(dist)
      iex> is_float(sample)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> samples = for _ <- 1..1000, do: Gumbel.sample(dist)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> abs(mean - (5.0 + 2.0 * 0.5772)) < 1.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> samples = for _ <- 1..100, do: Gumbel.sample(dist)
      iex> Enum.all?(samples, &is_number/1)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{mu: mu, beta: beta}) do
    u = :rand.uniform()
    mu - beta * :math.log(-:math.log(u))
  end

  @doc """
  Generates n samples from the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> samples = Gumbel.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> samples = Gumbel.sample_n(dist, 1000)
      iex> Enum.all?(samples, &is_float/1)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 0.5)
      iex> samples = Gumbel.sample_n(dist, 50)
      iex> length(samples) == 50
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{} = dist, n) when n > 0 do
    for _ <- 1..n, do: sample(dist)
  end

  @doc """
  Computes the probability density function (PDF).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> pdf = Gumbel.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.3679

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> pdf = Gumbel.pdf(dist, 1.0)
      iex> pdf > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> pdf = Gumbel.pdf(dist, 5.0)
      iex> Float.round(pdf, 4)
      0.1839
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{mu: mu, beta: beta}, x) do
    z = (x - mu) / beta
    1 / beta * :math.exp(-(z + :math.exp(-z)))
  end

  @doc """
  Computes the cumulative distribution function (CDF).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> cdf = Gumbel.cdf(dist, 0.0)
      iex> Float.round(cdf, 4)
      0.3679

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> cdf = Gumbel.cdf(dist, 2.0)
      iex> cdf > 0.85
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> cdf = Gumbel.cdf(dist, -2.0)
      iex> cdf < 0.1
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{mu: mu, beta: beta}, x) do
    z = (x - mu) / beta
    :math.exp(-:math.exp(-z))
  end

  @doc """
  Computes the quantile function (inverse CDF).

  Uses closed-form solution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> q = Gumbel.quantile(dist, 0.5)
      iex> Float.round(q, 4)
      0.3665

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> q = Gumbel.quantile(dist, 0.9)
      iex> Float.round(q, 4)
      2.2504

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> q = Gumbel.quantile(dist, 0.5)
      iex> Float.round(q, 4)
      5.733
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{}, p) when p == 0.0, do: :neg_infinity
  def quantile(%__MODULE__{}, p) when p == 1.0, do: :infinity

  def quantile(%__MODULE__{mu: mu, beta: beta}, p) when p > 0 and p < 1 do
    mu - beta * :math.log(-:math.log(p))
  end

  @doc """
  Returns the mean of the distribution.

  E[X] = mu + beta * gamma (Euler-Mascheroni constant)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> mean = Gumbel.mean(dist)
      iex> Float.round(mean, 4)
      0.5772

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> mean = Gumbel.mean(dist)
      iex> Float.round(mean, 4)
      6.1544

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 10.0, beta: 0.5)
      iex> mean = Gumbel.mean(dist)
      iex> Float.round(mean, 4)
      10.2886
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{mu: mu, beta: beta}) do
    mu + beta * @euler_mascheroni
  end

  @doc """
  Returns the variance of the distribution.

  Var(X) = (pi^2 / 6) * beta^2

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> variance = Gumbel.variance(dist)
      iex> Float.round(variance, 4)
      1.6449

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 2.0)
      iex> variance = Gumbel.variance(dist)
      iex> Float.round(variance, 4)
      6.5797

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 0.5)
      iex> variance = Gumbel.variance(dist)
      iex> Float.round(variance, 4)
      0.4112
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{beta: beta}) do
    @pi * @pi / 6 * beta * beta
  end

  @doc """
  Returns the skewness of the distribution.

  Skewness = 12 * sqrt(6) * zeta(3) / pi^3 (approximately 1.1395)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> skewness = Gumbel.skewness(Gumbel.new(mu: 0.0, beta: 1.0))
      iex> Float.round(skewness, 4)
      1.1395

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> skewness = Gumbel.skewness(Gumbel.new(mu: 5.0, beta: 2.0))
      iex> Float.round(skewness, 4)
      1.1395

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> skewness = Gumbel.skewness(Gumbel.new(mu: -3.0, beta: 0.5))
      iex> Float.round(skewness, 4)
      1.1395
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{}) do
    # 12 * sqrt(6) * zeta(3) / pi^3
    # zeta(3) = Apery's constant approximately 1.2020569
    zeta_3 = 1.2020569031595943
    12 * :math.sqrt(6) * zeta_3 / :math.pow(@pi, 3)
  end

  @doc """
  Returns the excess kurtosis of the distribution.

  Kurtosis = 12/5 = 2.4

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.kurtosis(Gumbel.new(mu: 0.0, beta: 1.0))
      2.4

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.kurtosis(Gumbel.new(mu: 5.0, beta: 2.0))
      2.4

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.kurtosis(Gumbel.new(mu: -3.0, beta: 0.5))
      2.4
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: 12 / 5

  @doc """
  Returns the mode of the distribution.

  Mode = mu (location parameter).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.mode(Gumbel.new(mu: 0.0, beta: 1.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.mode(Gumbel.new(mu: 5.0, beta: 2.0))
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.mode(Gumbel.new(mu: -3.0, beta: 0.5))
      -3.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{mu: mu}), do: mu

  @doc """
  Returns the median of the distribution.

  Median = mu - beta * ln(ln(2))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> median = Gumbel.median(dist)
      iex> Float.round(median, 4)
      0.3665

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 2.0)
      iex> median = Gumbel.median(dist)
      iex> Float.round(median, 4)
      5.733

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 0.5)
      iex> median = Gumbel.median(dist)
      iex> Float.round(median, 4)
      0.1833
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{mu: mu, beta: beta}) do
    mu - beta * :math.log(:math.log(2))
  end

  @doc """
  Returns the entropy of the distribution.

  H(X) = ln(beta) + gamma + 1

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> entropy = Gumbel.entropy(dist)
      iex> Float.round(entropy, 4)
      1.5772

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 2.0)
      iex> entropy = Gumbel.entropy(dist)
      iex> Float.round(entropy, 4)
      2.2704

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 5.0, beta: 0.5)
      iex> entropy = Gumbel.entropy(dist)
      iex> Float.round(entropy, 4)
      0.8841
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{beta: beta}) do
    :math.log(beta) + @euler_mascheroni + 1
  end

  @doc """
  Returns the support of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> Gumbel.support(Gumbel.new(mu: 0.0, beta: 1.0))
      {:neg_infinity, :infinity}
  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  def support(%__MODULE__{}), do: {:neg_infinity, :infinity}

  @doc """
  Computes the moment generating function (MGF).

  M(t) = Gamma(1 - beta * t) * exp(mu * t) for t < 1/beta

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> mgf = Gumbel.mgf(dist, 0.0)
      iex> Float.round(mgf, 4)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> mgf = Gumbel.mgf(dist, 0.5)
      iex> mgf > 1.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> Gumbel.mgf(dist, 2.0)
      :undefined
  """
  @impl true
  @spec mgf(t(), float()) :: float() | :undefined
  def mgf(%__MODULE__{mu: mu, beta: beta}, t) when t < 1 / beta do
    gamma(1 - beta * t) * :math.exp(mu * t)
  end

  def mgf(%__MODULE__{}, _t), do: :undefined

  @doc """
  Computes the characteristic function.

  phi(t) = Gamma(1 - i * beta * t) * exp(i * mu * t)

  Returns {real, imaginary} tuple.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> {real, imag} = Gumbel.characteristic_fn(dist, 0.0)
      iex> {Float.round(real, 4), Float.round(imag, 4)}
      {1.0, 0.0}

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 0.0, beta: 1.0)
      iex> {real, _imag} = Gumbel.characteristic_fn(dist, 1.0)
      iex> is_float(real)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Gumbel
      iex> dist = Gumbel.new(mu: 1.0, beta: 1.0)
      iex> {_real, imag} = Gumbel.characteristic_fn(dist, 1.0)
      iex> is_float(imag)
      true
  """
  @impl true
  @spec characteristic_fn(t(), float()) :: {float(), float()}
  def characteristic_fn(%__MODULE__{mu: mu, beta: beta}, t) do
    # phi(t) = Gamma(1 - i * beta * t) * exp(i * mu * t)
    # This is complex; we compute using the approximation for small t
    # For practical purposes, use the relationship with the real MGF

    # exp(i * mu * t) = cos(mu * t) + i * sin(mu * t)
    cos_part = :math.cos(mu * t)
    sin_part = :math.sin(mu * t)

    # Gamma(1 - i * beta * t) approximation for the magnitude
    # |Gamma(1 + iy)| = sqrt(pi * y / sinh(pi * y)) for real y
    y = -beta * t

    gamma_magnitude =
      if abs(y) < 0.01 do
        1.0
      else
        :math.sqrt(@pi * abs(y) / sinh_safe(@pi * abs(y)))
      end

    # Phase of Gamma(1 + iy)
    gamma_phase = y * (@euler_mascheroni + harmonic_approx(abs(y)))

    # Combine
    real =
      gamma_magnitude * (cos_part * :math.cos(gamma_phase) - sin_part * :math.sin(gamma_phase))

    imag =
      gamma_magnitude * (cos_part * :math.sin(gamma_phase) + sin_part * :math.cos(gamma_phase))

    {real, imag}
  end

  # Safe sinh for large values
  defp sinh_safe(x) when abs(x) > 700, do: :math.exp(abs(x)) / 2 * sign_of(x)
  defp sinh_safe(x), do: (:math.exp(x) - :math.exp(-x)) / 2

  defp sign_of(x) when x >= 0, do: 1.0
  defp sign_of(_), do: -1.0

  # Harmonic number approximation for characteristic function phase
  defp harmonic_approx(n) when n < 1, do: n * @pi * @pi / 6
  defp harmonic_approx(n), do: :math.log(n) + @euler_mascheroni
end
