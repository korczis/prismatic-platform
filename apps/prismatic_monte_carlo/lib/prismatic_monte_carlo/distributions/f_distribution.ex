defmodule PrismaticMonteCarlo.Distributions.FDistribution do
  @moduledoc """
  F-distribution (Fisher-Snedecor distribution) implementation.

  The F-distribution is a continuous probability distribution that arises
  frequently as the null distribution of a test statistic, particularly in
  analysis of variance (ANOVA) and regression analysis.

  ## Mathematical Definition

  **Parameters:**
  - `d1` - Degrees of freedom for numerator (d1 > 0)
  - `d2` - Degrees of freedom for denominator (d2 > 0)

  **PDF:**
  ```
  f(x; d1, d2) = sqrt(((d1 * x)^d1 * d2^d2) / (d1 * x + d2)^(d1 + d2))
                 / (x * B(d1/2, d2/2))

  Equivalently:
  f(x; d1, d2) = (d1/d2)^(d1/2) * x^(d1/2 - 1)
                 / (B(d1/2, d2/2) * (1 + d1*x/d2)^((d1+d2)/2))
  ```

  **CDF:**
  ```
  F(x; d1, d2) = I_{d1*x/(d1*x + d2)}(d1/2, d2/2)
  ```
  where I is the regularized incomplete beta function.

  **Mean:**
  ```
  E[X] = d2 / (d2 - 2)  for d2 > 2
  ```

  **Variance:**
  ```
  Var(X) = (2 * d2^2 * (d1 + d2 - 2)) / (d1 * (d2 - 2)^2 * (d2 - 4))
           for d2 > 4
  ```

  ## Properties

  - The F-distribution is the ratio of two chi-squared distributions
  - If X ~ F(d1, d2), then 1/X ~ F(d2, d1)
  - Support: [0, +infinity)
  - Always right-skewed

  ## Usage

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> FDistribution.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> mean = FDistribution.mean(dist)
      iex> Float.round(mean, 4)
      1.1111

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> variance = FDistribution.variance(dist)
      iex> variance > 0
      true

  ## Applications

  - ANOVA F-tests
  - Regression coefficient testing
  - Comparing variances of two populations
  - Model selection in statistics
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:d1, :d2]
  defstruct [:d1, :d2]

  @typedoc "F-distribution struct"
  @type t :: %__MODULE__{
          d1: float(),
          d2: float()
        }

  @doc """
  Creates a new F-distribution.

  ## Parameters

  - `d1` - Degrees of freedom for numerator (must be > 0)
  - `d2` - Degrees of freedom for denominator (must be > 0)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> {dist.d1, dist.d2}
      {5.0, 10.0}

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 1.0, d2: 1.0)
      iex> {dist.d1, dist.d2}
      {1.0, 1.0}

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 100.0, d2: 200.0)
      iex> {dist.d1, dist.d2}
      {100.0, 200.0}
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    d1 = Keyword.fetch!(opts, :d1)
    d2 = Keyword.fetch!(opts, :d2)
    %__MODULE__{d1: d1 / 1, d2: d2 / 1}
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> FDistribution.validate(FDistribution.new(d1: 5.0, d2: 10.0))
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> FDistribution.validate(%PrismaticMonteCarlo.Distributions.FDistribution{d1: -1.0, d2: 10.0})
      {:error, :d1_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> FDistribution.validate(%PrismaticMonteCarlo.Distributions.FDistribution{d1: 5.0, d2: 0.0})
      {:error, :d2_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{d1: d1, d2: d2}) do
    validate_all([
      fn -> validate_positive(d1, :d1) end,
      fn -> validate_positive(d2, :d2) end
    ])
  end

  @doc """
  Generates a single sample from the F-distribution.

  Uses the ratio of two chi-squared distributions:
  F = (X1/d1) / (X2/d2) where X1 ~ Chi-squared(d1), X2 ~ Chi-squared(d2)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> sample = FDistribution.sample(dist)
      iex> sample >= 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> samples = for _ <- 1..1000, do: FDistribution.sample(dist)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> sample = FDistribution.sample(dist)
      iex> is_float(sample)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{d1: d1, d2: d2}) do
    # Chi-squared(k) = Gamma(k/2, 2)
    x1 = gamma_sample(d1 / 2) * 2
    x2 = gamma_sample(d2 / 2) * 2
    x1 / d1 / (x2 / d2)
  end

  @doc """
  Generates n samples from the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> samples = FDistribution.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> samples = FDistribution.sample_n(dist, 1000)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 3.0, d2: 7.0)
      iex> samples = FDistribution.sample_n(dist, 50)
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

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> pdf = FDistribution.pdf(dist, 1.0)
      iex> pdf > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> pdf = FDistribution.pdf(dist, 0.0)
      iex> pdf
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> pdf = FDistribution.pdf(dist, -1.0)
      iex> pdf
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{}, x) when x <= 0, do: 0.0

  def pdf(%__MODULE__{d1: d1, d2: d2}, x) do
    # f(x) = sqrt(((d1*x)^d1 * d2^d2) / (d1*x + d2)^(d1+d2)) / (x * B(d1/2, d2/2))
    half_d1 = d1 / 2
    half_d2 = d2 / 2

    numerator =
      :math.pow(d1 / d2, half_d1) * :math.pow(x, half_d1 - 1)

    denominator =
      beta_function(half_d1, half_d2) * :math.pow(1 + d1 * x / d2, half_d1 + half_d2)

    numerator / denominator
  end

  @doc """
  Computes the cumulative distribution function (CDF).

  Uses the regularized incomplete beta function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> cdf = FDistribution.cdf(dist, 0.0)
      iex> cdf
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> cdf = FDistribution.cdf(dist, 1.0)
      iex> cdf > 0.4 and cdf < 0.6
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> cdf = FDistribution.cdf(dist, 2.0)
      iex> cdf > 0.9
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x <= 0, do: 0.0

  def cdf(%__MODULE__{d1: d1, d2: d2}, x) do
    # CDF = I_{d1*x/(d1*x + d2)}(d1/2, d2/2)
    beta_x = d1 * x / (d1 * x + d2)
    incomplete_beta(beta_x, d1 / 2, d2 / 2)
  end

  @doc """
  Computes the quantile function (inverse CDF).

  Uses numerical bisection method.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> q = FDistribution.quantile(dist, 0.5)
      iex> q > 0.5 and q < 1.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> q = FDistribution.quantile(dist, 0.95)
      iex> q > 1.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> q = FDistribution.quantile(dist, 0.0)
      iex> q
      0.0
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{}, p) when p == 0.0, do: 0.0
  def quantile(%__MODULE__{}, p) when p == 1.0, do: :infinity

  def quantile(%__MODULE__{} = dist, p) when p > 0 and p < 1 do
    PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(__MODULE__, dist, p,
      bounds: {0.0001, 1000.0}
    )
  end

  @doc """
  Returns the mean of the distribution.

  E[X] = d2 / (d2 - 2) for d2 > 2.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> mean = FDistribution.mean(dist)
      iex> Float.round(mean, 4)
      1.25

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> mean = FDistribution.mean(dist)
      iex> Float.round(mean, 4)
      1.1111

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 100.0)
      iex> mean = FDistribution.mean(dist)
      iex> Float.round(mean, 4)
      1.0204
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{d2: d2}) when d2 > 2, do: d2 / (d2 - 2)
  def mean(%__MODULE__{}), do: :nan

  @doc """
  Returns the variance of the distribution.

  Var(X) = (2 * d2^2 * (d1 + d2 - 2)) / (d1 * (d2 - 2)^2 * (d2 - 4)) for d2 > 4.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> variance = FDistribution.variance(dist)
      iex> variance > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> variance = FDistribution.variance(dist)
      iex> variance > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> variance = FDistribution.variance(dist)
      iex> variance < 0.1
      true
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{d1: d1, d2: d2}) when d2 > 4 do
    numerator = 2 * d2 * d2 * (d1 + d2 - 2)
    denominator = d1 * (d2 - 2) * (d2 - 2) * (d2 - 4)
    numerator / denominator
  end

  def variance(%__MODULE__{}), do: :nan

  @doc """
  Returns the skewness of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> skewness = FDistribution.skewness(dist)
      iex> skewness > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> skewness = FDistribution.skewness(dist)
      iex> skewness > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> skewness = FDistribution.skewness(dist)
      iex> skewness > 1
      true
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{d1: d1, d2: d2}) when d2 > 6 do
    numerator = (2 * d1 + d2 - 2) * :math.sqrt(8 * (d2 - 4))
    denominator = (d2 - 6) * :math.sqrt(d1 * (d1 + d2 - 2))
    numerator / denominator
  end

  def skewness(%__MODULE__{}), do: :nan

  @doc """
  Returns the excess kurtosis of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> kurtosis = FDistribution.kurtosis(dist)
      iex> kurtosis > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> kurtosis = FDistribution.kurtosis(dist)
      iex> kurtosis > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> kurtosis = FDistribution.kurtosis(dist)
      iex> kurtosis > 5
      true
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{d1: d1, d2: d2}) when d2 > 8 do
    numerator =
      12 * (d1 * (5 * d2 - 22) * (d1 + d2 - 2) + (d2 - 4) * (d2 - 2) * (d2 - 2))

    denominator = d1 * (d2 - 6) * (d2 - 8) * (d1 + d2 - 2)
    numerator / denominator
  end

  def kurtosis(%__MODULE__{}), do: :nan

  @doc """
  Returns the mode of the distribution.

  Mode = ((d1 - 2) / d1) * (d2 / (d2 + 2)) for d1 > 2.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> mode = FDistribution.mode(dist)
      iex> mode > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> mode = FDistribution.mode(dist)
      iex> mode > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 1.0, d2: 10.0)
      iex> FDistribution.mode(dist)
      nil
  """
  @impl true
  @spec mode(t()) :: float() | nil
  def mode(%__MODULE__{d1: d1, d2: d2}) when d1 > 2 do
    (d1 - 2) / d1 * (d2 / (d2 + 2))
  end

  def mode(%__MODULE__{}), do: nil

  @doc """
  Returns the median of the distribution (computed numerically).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> median = FDistribution.median(dist)
      iex> median > 0.5 and median < 1.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> median = FDistribution.median(dist)
      iex> median > 0.5 and median < 1.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> median = FDistribution.median(dist)
      iex> abs(median - 1.0) < 0.2
      true
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{} = dist) do
    quantile(dist, 0.5)
  end

  @doc """
  Returns the entropy of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 5.0, d2: 10.0)
      iex> entropy = FDistribution.entropy(dist)
      iex> is_float(entropy)
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 10.0, d2: 20.0)
      iex> entropy = FDistribution.entropy(dist)
      iex> is_float(entropy)
      true

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> dist = FDistribution.new(d1: 50.0, d2: 100.0)
      iex> entropy = FDistribution.entropy(dist)
      iex> entropy > 0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{d1: d1, d2: d2}) do
    half_d1 = d1 / 2
    half_d2 = d2 / 2

    :math.log(d2 / d1) +
      lbeta(half_d1, half_d2) +
      (1 - half_d1) * digamma(half_d1) -
      (1 + half_d2) * digamma(half_d2) +
      (half_d1 + half_d2) * digamma(half_d1 + half_d2)
  end

  @doc """
  Returns the support of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.FDistribution
      iex> FDistribution.support(FDistribution.new(d1: 5.0, d2: 10.0))
      {0.0, :infinity}
  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  def support(%__MODULE__{}), do: {0.0, :infinity}

  # Digamma function approximation
  @spec digamma(float()) :: float()
  defp digamma(x) when x > 0 do
    if x < 6 do
      digamma(x + 1) - 1 / x
    else
      x2 = x * x
      x4 = x2 * x2
      x6 = x4 * x2

      :math.log(x) - 1 / (2 * x) - 1 / (12 * x2) + 1 / (120 * x4) - 1 / (252 * x6)
    end
  end
end
