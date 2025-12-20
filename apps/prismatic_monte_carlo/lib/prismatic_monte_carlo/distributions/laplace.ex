defmodule PrismaticMonteCarlo.Distributions.Laplace do
  @moduledoc """
  Laplace distribution (double exponential distribution) implementation.

  The Laplace distribution is a continuous probability distribution that
  consists of two exponential distributions spliced together back-to-back.
  It is also known as the double exponential distribution.

  ## Mathematical Definition

  **Parameters:**
  - `mu` (mu) - Location parameter (mean)
  - `b` - Scale parameter (b > 0)

  **PDF:**
  ```
  f(x; mu, b) = (1 / 2b) * exp(-|x - mu| / b)
  ```

  **CDF:**
  ```
  For x < mu:
    F(x) = (1/2) * exp((x - mu) / b)

  For x >= mu:
    F(x) = 1 - (1/2) * exp(-(x - mu) / b)
  ```

  **Mean:**
  ```
  E[X] = mu
  ```

  **Variance:**
  ```
  Var(X) = 2 * b^2
  ```

  **Quantile (Inverse CDF):**
  ```
  For p < 0.5:
    Q(p) = mu + b * ln(2p)

  For p >= 0.5:
    Q(p) = mu - b * ln(2(1 - p))
  ```

  ## Properties

  - Heavier tails than normal distribution
  - Mean = Median = Mode = mu
  - Support: (-infinity, +infinity)
  - The Laplace distribution is the distribution of the difference of
    two independent exponential random variables with the same scale

  ## Usage

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> Laplace.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> mean = Laplace.mean(dist)
      iex> mean
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 2.0)
      iex> variance = Laplace.variance(dist)
      iex> variance
      8.0

  ## Applications

  - Image processing and compression
  - Speech recognition
  - Financial modeling (stock returns)
  - Differential privacy mechanisms
  - Sparse signal recovery (LASSO regularization)
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:mu, :b]
  defstruct [:mu, :b]

  @typedoc "Laplace distribution struct"
  @type t :: %__MODULE__{
          mu: float(),
          b: float()
        }

  @doc """
  Creates a new Laplace distribution.

  ## Parameters

  - `mu` - Location parameter (mean)
  - `b` - Scale parameter (must be > 0)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> {dist.mu, dist.b}
      {0.0, 1.0}

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> {dist.mu, dist.b}
      {5.0, 2.0}

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: -3.0, b: 0.5)
      iex> {dist.mu, dist.b}
      {-3.0, 0.5}
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    mu = Keyword.fetch!(opts, :mu)
    b = Keyword.fetch!(opts, :b)
    %__MODULE__{mu: mu / 1, b: b / 1}
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.validate(Laplace.new(mu: 0.0, b: 1.0))
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.validate(%PrismaticMonteCarlo.Distributions.Laplace{mu: 0.0, b: -1.0})
      {:error, :b_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.validate(%PrismaticMonteCarlo.Distributions.Laplace{mu: 0.0, b: 0.0})
      {:error, :b_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{b: b}) do
    validate_positive(b, :b)
  end

  @doc """
  Generates a single sample from the Laplace distribution.

  Uses the inverse transform method with the closed-form quantile function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> sample = Laplace.sample(dist)
      iex> is_float(sample)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> samples = for _ <- 1..1000, do: Laplace.sample(dist)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> abs(mean - 5.0) < 0.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> samples = for _ <- 1..100, do: Laplace.sample(dist)
      iex> Enum.all?(samples, &is_number/1)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{mu: mu, b: b}) do
    u = :rand.uniform() - 0.5
    mu - b * sign(u) * :math.log(1 - 2 * abs(u))
  end

  # Helper function for sign
  defp sign(x) when x >= 0, do: 1
  defp sign(_), do: -1

  @doc """
  Generates n samples from the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> samples = Laplace.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> samples = Laplace.sample_n(dist, 1000)
      iex> Enum.all?(samples, &is_float/1)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 0.5)
      iex> samples = Laplace.sample_n(dist, 50)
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

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> pdf = Laplace.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> pdf = Laplace.pdf(dist, 1.0)
      iex> Float.round(pdf, 4)
      0.1839

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> pdf = Laplace.pdf(dist, 5.0)
      iex> Float.round(pdf, 4)
      0.25
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{mu: mu, b: b}, x) do
    (1 / (2 * b)) * :math.exp(-abs(x - mu) / b)
  end

  @doc """
  Computes the cumulative distribution function (CDF).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> cdf = Laplace.cdf(dist, 0.0)
      iex> Float.round(cdf, 4)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> cdf = Laplace.cdf(dist, 1.0)
      iex> cdf > 0.8
      true

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> cdf = Laplace.cdf(dist, -1.0)
      iex> cdf < 0.2
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{mu: mu, b: b}, x) when x < mu do
    0.5 * :math.exp((x - mu) / b)
  end

  def cdf(%__MODULE__{mu: mu, b: b}, x) do
    1 - 0.5 * :math.exp(-(x - mu) / b)
  end

  @doc """
  Computes the quantile function (inverse CDF).

  Uses closed-form solution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> q = Laplace.quantile(dist, 0.5)
      iex> abs(q) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> q = Laplace.quantile(dist, 0.75)
      iex> Float.round(q, 4)
      0.6931

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> q = Laplace.quantile(dist, 0.5)
      iex> q
      5.0
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{}, p) when p == 0.0, do: :neg_infinity
  def quantile(%__MODULE__{}, p) when p == 1.0, do: :infinity

  def quantile(%__MODULE__{mu: mu, b: b}, p) when p > 0 and p < 1 do
    if p < 0.5 do
      mu + b * :math.log(2 * p)
    else
      mu - b * :math.log(2 * (1 - p))
    end
  end

  @doc """
  Returns the mean of the distribution.

  E[X] = mu

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> Laplace.mean(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 2.0)
      iex> Laplace.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: -3.0, b: 1.5)
      iex> Laplace.mean(dist)
      -3.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{mu: mu}), do: mu

  @doc """
  Returns the variance of the distribution.

  Var(X) = 2 * b^2

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> Laplace.variance(dist)
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 2.0)
      iex> Laplace.variance(dist)
      8.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 0.5)
      iex> Laplace.variance(dist)
      0.5
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{b: b}), do: 2 * b * b

  @doc """
  Returns the skewness of the distribution.

  Skewness is always 0 (symmetric distribution).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.skewness(Laplace.new(mu: 0.0, b: 1.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.skewness(Laplace.new(mu: 5.0, b: 2.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.skewness(Laplace.new(mu: -3.0, b: 0.5))
      0.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{}), do: 0.0

  @doc """
  Returns the excess kurtosis of the distribution.

  Kurtosis is always 3 (leptokurtic - heavier tails than normal).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.kurtosis(Laplace.new(mu: 0.0, b: 1.0))
      3.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.kurtosis(Laplace.new(mu: 5.0, b: 2.0))
      3.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.kurtosis(Laplace.new(mu: -3.0, b: 0.5))
      3.0
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: 3.0

  @doc """
  Returns the mode of the distribution.

  Mode = mu (same as mean and median).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.mode(Laplace.new(mu: 0.0, b: 1.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.mode(Laplace.new(mu: 5.0, b: 2.0))
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.mode(Laplace.new(mu: -3.0, b: 0.5))
      -3.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{mu: mu}), do: mu

  @doc """
  Returns the median of the distribution.

  Median = mu (same as mean and mode).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.median(Laplace.new(mu: 0.0, b: 1.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.median(Laplace.new(mu: 5.0, b: 2.0))
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.median(Laplace.new(mu: -3.0, b: 0.5))
      -3.0
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{mu: mu}), do: mu

  @doc """
  Returns the entropy of the distribution.

  H(X) = 1 + ln(2b)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> entropy = Laplace.entropy(dist)
      iex> Float.round(entropy, 4)
      1.6931

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 2.0)
      iex> entropy = Laplace.entropy(dist)
      iex> Float.round(entropy, 4)
      2.3863

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 5.0, b: 0.5)
      iex> entropy = Laplace.entropy(dist)
      iex> Float.round(entropy, 4)
      1.0
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{b: b}) do
    1 + :math.log(2 * b)
  end

  @doc """
  Returns the support of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> Laplace.support(Laplace.new(mu: 0.0, b: 1.0))
      {:neg_infinity, :infinity}
  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  def support(%__MODULE__{}), do: {:neg_infinity, :infinity}

  @doc """
  Computes the moment generating function (MGF).

  M(t) = exp(mu * t) / (1 - b^2 * t^2) for |t| < 1/b

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> mgf = Laplace.mgf(dist, 0.0)
      iex> mgf
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> mgf = Laplace.mgf(dist, 0.5)
      iex> Float.round(mgf, 4)
      1.3333

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> Laplace.mgf(dist, 2.0)
      :undefined
  """
  @impl true
  @spec mgf(t(), float()) :: float() | :undefined
  def mgf(%__MODULE__{mu: mu, b: b}, t) when abs(t) < 1 / b do
    :math.exp(mu * t) / (1 - b * b * t * t)
  end

  def mgf(%__MODULE__{}, _t), do: :undefined

  @doc """
  Computes the characteristic function.

  phi(t) = exp(i * mu * t) / (1 + b^2 * t^2)

  Returns {real, imaginary} tuple.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> {real, imag} = Laplace.characteristic_fn(dist, 0.0)
      iex> {Float.round(real, 4), Float.round(imag, 4)}
      {1.0, 0.0}

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 0.0, b: 1.0)
      iex> {real, _imag} = Laplace.characteristic_fn(dist, 1.0)
      iex> Float.round(real, 4)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Laplace
      iex> dist = Laplace.new(mu: 1.0, b: 1.0)
      iex> {_real, imag} = Laplace.characteristic_fn(dist, 1.0)
      iex> abs(imag) > 0
      true
  """
  @impl true
  @spec characteristic_fn(t(), float()) :: {float(), float()}
  def characteristic_fn(%__MODULE__{mu: mu, b: b}, t) do
    # exp(i * mu * t) / (1 + b^2 * t^2)
    # = (cos(mu * t) + i * sin(mu * t)) / (1 + b^2 * t^2)
    denominator = 1 + b * b * t * t
    real = :math.cos(mu * t) / denominator
    imag = :math.sin(mu * t) / denominator
    {real, imag}
  end
end
