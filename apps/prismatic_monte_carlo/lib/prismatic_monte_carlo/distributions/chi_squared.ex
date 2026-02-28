defmodule PrismaticMonteCarlo.Distributions.ChiSquared do
  @moduledoc """
  Chi-Squared Distribution implementation.

  A continuous probability distribution that arises as the distribution of a sum
  of squares of k independent standard normal random variables. It is a special
  case of the Gamma distribution with shape = k/2 and rate = 1/2.

  ## Mathematical Definition

  **Parameters:**
  - `df` (k): Degrees of freedom, k > 0 (typically a positive integer)

  **PDF (Probability Density Function):**

      f(x; k) = (1 / (2^(k/2) * Gamma(k/2))) * x^(k/2 - 1) * exp(-x/2)

      for x >= 0

  **CDF (Cumulative Distribution Function):**

      F(x; k) = gamma(k/2, x/2) / Gamma(k/2)
              = P(k/2, x/2)   (regularized incomplete gamma function)

  **Quantile Function (Inverse CDF):**

      Q(p; k) = 2 * gamma_inv(k/2, p)

      where gamma_inv is the inverse of the regularized incomplete gamma function

  **Mean:**

      E[X] = k

  **Variance:**

      Var(X) = 2k

  **Mode:**

      mode = max(k - 2, 0)

  **Median (approximation for k >= 1):**

      median ~ k * (1 - 2/(9*k))^3

  **Skewness:**

      skewness = sqrt(8/k)

  **Excess Kurtosis:**

      kurtosis = 12/k

  **Entropy:**

      H(X) = k/2 + ln(2*Gamma(k/2)) + (1 - k/2)*psi(k/2)

      where psi is the digamma function

  ## Properties

  - Chi-squared is a special case of Gamma(k/2, 1/2)
  - Sum of n independent chi-squared(k_i) is chi-squared(sum of k_i)
  - If X ~ Normal(0,1), then X^2 ~ ChiSquared(1)
  - Used in hypothesis testing (goodness of fit, independence)

  ## Applications

  - Statistical hypothesis testing
  - Goodness-of-fit tests
  - Tests of independence in contingency tables
  - Confidence intervals for variance
  - Variance estimation
  - Maximum likelihood estimation

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> dist.df
      5

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mean(dist)
      10.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 4)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.variance(dist), 1)
      8.0

  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:df]
  defstruct [:df]

  @typedoc "Chi-Squared distribution struct"
  @type t :: %__MODULE__{
          df: number()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Chi-Squared distribution.

  ## Parameters

  - `df` (k) - Degrees of freedom, must be positive

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> dist.df
      5

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10.5)
      iex> dist.df
      10.5

      iex> PrismaticMonteCarlo.Distributions.ChiSquared.new(df: -1)
      {:error, :df_must_be_positive}

  """
  @spec new(keyword()) :: t() | {:error, atom()}
  def new(opts) do
    df = Keyword.fetch!(opts, :df)

    case validate(%__MODULE__{df: df}) do
      :ok -> %__MODULE__{df: df}
      error -> error
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Chi-Squared distribution.

  Uses the relationship: ChiSquared(k) = Gamma(k/2, 2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> sample = PrismaticMonteCarlo.Distributions.ChiSquared.sample(dist)
      iex> is_float(sample) and sample >= 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> samples = for _ <- 1..1000, do: PrismaticMonteCarlo.Distributions.ChiSquared.sample(dist)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> sample = PrismaticMonteCarlo.Distributions.ChiSquared.sample(dist)
      iex> sample >= 0
      true

  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{df: k}) do
    # Chi-squared(k) = Gamma(k/2, 2) = 2 * Gamma(k/2, 1)
    2 * gamma_sample(k / 2)
  end

  @doc """
  Generate n samples from the Chi-Squared distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> samples = PrismaticMonteCarlo.Distributions.ChiSquared.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> samples = PrismaticMonteCarlo.Distributions.ChiSquared.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 >= 0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> samples = PrismaticMonteCarlo.Distributions.ChiSquared.sample_n(dist, 1000)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> mean > 3.0 and mean < 7.0  # Expected value is 5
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

      f(x) = (1 / (2^(k/2) * Gamma(k/2))) * x^(k/2 - 1) * exp(-x/2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.pdf(dist, 2.0), 4)
      0.1839

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 4)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.pdf(dist, 4.0), 4)
      0.1353

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.pdf(dist, -1.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 3)
      iex> pdf = PrismaticMonteCarlo.Distributions.ChiSquared.pdf(dist, 1.0)
      iex> pdf > 0
      true

  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{}, x) when x < 0, do: 0.0

  def pdf(%__MODULE__{df: k}, x) when x == 0 do
    cond do
      k < 2 -> :infinity
      k == 2 -> 0.5
      true -> 0.0
    end
  end

  def pdf(%__MODULE__{df: k}, x) do
    half_k = k / 2
    normalizer = :math.pow(2, half_k) * gamma(half_k)
    :math.pow(x, half_k - 1) * :math.exp(-x / 2) / normalizer
  end

  @doc """
  Compute the cumulative distribution function at point x.

  Uses the regularized incomplete gamma function.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.cdf(dist, 2.0), 4)
      0.6321

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> cdf = PrismaticMonteCarlo.Distributions.ChiSquared.cdf(dist, 11.07)
      iex> cdf > 0.9  # This is approximately the 0.95 quantile
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> cdf = PrismaticMonteCarlo.Distributions.ChiSquared.cdf(dist, 3.841)
      iex> cdf > 0.9  # 95th percentile
      true

  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x <= 0, do: 0.0

  def cdf(%__MODULE__{df: k}, x) do
    incomplete_gamma(k / 2, x / 2)
  end

  @doc """
  Compute the quantile (inverse CDF) for probability p.

  Uses numerical inversion of the CDF.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> q = PrismaticMonteCarlo.Distributions.ChiSquared.quantile(dist, 0.5)
      iex> q > 4.0 and q < 5.0  # Median for df=5 is approximately 4.35
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> q = PrismaticMonteCarlo.Distributions.ChiSquared.quantile(dist, 0.95)
      iex> q > 3.5 and q < 4.0  # 95th percentile for df=1 is approximately 3.84
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> q = PrismaticMonteCarlo.Distributions.ChiSquared.quantile(dist, 0.05)
      iex> q > 3.0 and q < 4.0  # 5th percentile for df=10 is approximately 3.94
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.quantile(dist, 0.0)
      0.0

  """
  @impl true
  @spec quantile(t(), float()) :: float() | :infinity
  def quantile(%__MODULE__{}, 0), do: 0.0
  def quantile(%__MODULE__{}, 1), do: :infinity

  def quantile(%__MODULE__{df: k} = dist, p) when p > 0 and p < 1 do
    # Use Wilson-Hilferty approximation as starting point, then refine with Newton's method
    initial = chi_squared_quantile_approx(k, p)
    newton_quantile(dist, p, initial, 50, 1.0e-10)
  end

  # Wilson-Hilferty approximation for initial guess
  defp chi_squared_quantile_approx(k, p) do
    z = standard_normal_quantile(p)

    if k > 2 do
      h = 2 / (9 * k)
      term = 1 - h + z * :math.sqrt(h)
      k * :math.pow(max(term, 0.001), 3)
    else
      # For small df, use a simpler approximation
      max(0.001, k * (0.5 + z * :math.sqrt(0.5)))
    end
  end

  # Newton-Raphson refinement
  defp newton_quantile(_dist, _p, x, 0, _tol), do: x

  defp newton_quantile(dist, p, x, iterations, tol) do
    cdf_val = cdf(dist, x)
    pdf_val = pdf(dist, x)

    if pdf_val < 1.0e-15 or abs(cdf_val - p) < tol do
      x
    else
      delta = (cdf_val - p) / pdf_val
      new_x = max(0.0001, x - delta)
      newton_quantile(dist, p, new_x, iterations - 1, tol)
    end
  end

  @doc """
  Compute the mean (expected value) of the distribution.

  ## Formula

      E[X] = k

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mean(dist)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mean(dist)
      10.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mean(dist)
      1.0

  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{df: k}) do
    k * 1.0
  end

  @doc """
  Compute the variance of the distribution.

  ## Formula

      Var(X) = 2k

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.variance(dist)
      10.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.variance(dist)
      20.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.variance(dist)
      2.0

  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{df: k}) do
    2.0 * k
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Compute the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.std_dev(dist), 4)
      3.1623

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.std_dev(dist), 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> std = PrismaticMonteCarlo.Distributions.ChiSquared.std_dev(dist)
      iex> Float.round(std, 4)
      4.4721

  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(%__MODULE__{} = dist) do
    :math.sqrt(variance(dist))
  end

  @doc """
  Compute the mode of the distribution.

  ## Formula

      mode = max(k - 2, 0)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mode(dist)
      3.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mode(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.mode(dist)
      0.0

  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{df: k}) do
    max(k - 2, 0) * 1.0
  end

  @doc """
  Compute the median of the distribution (approximation).

  ## Formula (approximation for k >= 1)

      median ~ k * (1 - 2/(9*k))^3

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> median = PrismaticMonteCarlo.Distributions.ChiSquared.median(dist)
      iex> median > 4.0 and median < 5.0  # True median is approximately 4.35
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> median = PrismaticMonteCarlo.Distributions.ChiSquared.median(dist)
      iex> median > 9.0 and median < 10.0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> median = PrismaticMonteCarlo.Distributions.ChiSquared.median(dist)
      iex> median > 0.3 and median < 0.6
      true

  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{df: k}) do
    # Wilson-Hilferty approximation
    h = 2 / (9 * k)
    k * :math.pow(1 - h, 3)
  end

  @doc """
  Compute the skewness of the distribution.

  ## Formula

      skewness = sqrt(8/k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.skewness(dist), 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 8)
      iex> Float.round(PrismaticMonteCarlo.Distributions.ChiSquared.skewness(dist), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 50)
      iex> skew = PrismaticMonteCarlo.Distributions.ChiSquared.skewness(dist)
      iex> skew < 0.5  # Approaches normal as df increases
      true

  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{df: k}) do
    :math.sqrt(8 / k)
  end

  @doc """
  Compute the excess kurtosis of the distribution.

  ## Formula

      kurtosis = 12/k

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 4)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.kurtosis(dist)
      3.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 12)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.kurtosis(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 100)
      iex> kurt = PrismaticMonteCarlo.Distributions.ChiSquared.kurtosis(dist)
      iex> kurt < 0.2  # Approaches normal as df increases
      true

  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{df: k}) do
    12.0 / k
  end

  @doc """
  Compute the entropy of the distribution.

  ## Formula

      H(X) = k/2 + ln(2*Gamma(k/2)) + (1 - k/2)*digamma(k/2)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 2)
      iex> ent = PrismaticMonteCarlo.Distributions.ChiSquared.entropy(dist)
      iex> Float.round(ent, 4)
      1.6931

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> ent = PrismaticMonteCarlo.Distributions.ChiSquared.entropy(dist)
      iex> ent > 2.0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> ent = PrismaticMonteCarlo.Distributions.ChiSquared.entropy(dist)
      iex> ent > 2.5
      true

  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{df: k}) do
    half_k = k / 2
    psi = digamma(half_k)
    half_k + :math.log(2 * gamma(half_k)) + (1 - half_k) * psi
  end

  # Digamma function approximation
  defp digamma(x) when x < 1 do
    # Use recurrence relation: psi(x) = psi(x+1) - 1/x
    digamma(x + 1) - 1 / x
  end

  defp digamma(x) do
    # Asymptotic expansion for x >= 1
    if x >= 6 do
      # Use asymptotic series
      digamma_asymptotic(x)
    else
      # Use recurrence to get to larger x
      digamma(x + 1) - 1 / x
    end
  end

  defp digamma_asymptotic(x) do
    # Asymptotic expansion: psi(x) ~ ln(x) - 1/(2x) - 1/(12x^2) + 1/(120x^4) - ...
    :math.log(x) - 1 / (2 * x) - 1 / (12 * x * x) + 1 / (120 * :math.pow(x, 4))
  end

  @doc """
  Get the support of the distribution.

  The Chi-Squared distribution is defined on [0, +infinity).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.support(dist)
      {0, :infinity}

  """
  @impl true
  @spec support(t()) :: {number(), :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Additional Functions
  # ============================================================================

  @doc """
  Compute the survival function (complementary CDF).

  S(x) = 1 - F(x)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> surv = PrismaticMonteCarlo.Distributions.ChiSquared.survival(dist, 11.07)
      iex> surv < 0.1
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.survival(dist, 0.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> cdf = PrismaticMonteCarlo.Distributions.ChiSquared.cdf(dist, 5.0)
      iex> surv = PrismaticMonteCarlo.Distributions.ChiSquared.survival(dist, 5.0)
      iex> Float.round(cdf + surv, 4)
      1.0

  """
  @spec survival(t(), number()) :: float()
  def survival(%__MODULE__{} = dist, x) do
    1 - cdf(dist, x)
  end

  @doc """
  Critical value for hypothesis testing.

  Returns the value x such that P(X > x) = alpha.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> cv = PrismaticMonteCarlo.Distributions.ChiSquared.critical_value(dist, 0.05)
      iex> cv > 11.0 and cv < 11.2  # Critical value for df=5, alpha=0.05
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> cv = PrismaticMonteCarlo.Distributions.ChiSquared.critical_value(dist, 0.05)
      iex> cv > 3.8 and cv < 3.9  # Critical value for df=1, alpha=0.05
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 10)
      iex> cv = PrismaticMonteCarlo.Distributions.ChiSquared.critical_value(dist, 0.01)
      iex> cv > 23.0 and cv < 24.0
      true

  """
  @spec critical_value(t(), float()) :: float()
  def critical_value(%__MODULE__{} = dist, alpha) when alpha > 0 and alpha < 1 do
    quantile(dist, 1 - alpha)
  end

  @doc """
  Compute the p-value for an observed chi-squared statistic.

  Returns P(X >= observed) under the null hypothesis.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> pval = PrismaticMonteCarlo.Distributions.ChiSquared.p_value(dist, 11.07)
      iex> pval < 0.05
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 5)
      iex> pval = PrismaticMonteCarlo.Distributions.ChiSquared.p_value(dist, 5.0)
      iex> pval > 0.3  # Moderate p-value for mean observation
      true

      iex> dist = PrismaticMonteCarlo.Distributions.ChiSquared.new(df: 1)
      iex> pval = PrismaticMonteCarlo.Distributions.ChiSquared.p_value(dist, 3.841)
      iex> pval < 0.05 and pval > 0.04
      true

  """
  @spec p_value(t(), number()) :: float()
  def p_value(%__MODULE__{} = dist, observed) do
    survival(dist, observed)
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate distribution parameters.

  ## Examples

      iex> dist = %PrismaticMonteCarlo.Distributions.ChiSquared{df: 5}
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.validate(dist)
      :ok

      iex> dist = %PrismaticMonteCarlo.Distributions.ChiSquared{df: -1}
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.validate(dist)
      {:error, :df_must_be_positive}

      iex> dist = %PrismaticMonteCarlo.Distributions.ChiSquared{df: 0}
      iex> PrismaticMonteCarlo.Distributions.ChiSquared.validate(dist)
      {:error, :df_must_be_positive}

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{df: df}) do
    validate_positive(df, :df)
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.ChiSquared do
  alias PrismaticMonteCarlo.Distributions.ChiSquared

  def sample(dist, _params), do: ChiSquared.sample(dist)
  def sample_n(dist, n, _params), do: ChiSquared.sample_n(dist, n)
  def pdf(dist, x, _params), do: ChiSquared.pdf(dist, x)
  def cdf(dist, x, _params), do: ChiSquared.cdf(dist, x)
  def quantile(dist, p, _params), do: ChiSquared.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: ChiSquared.mean(dist),
      variance: ChiSquared.variance(dist),
      std_dev: ChiSquared.std_dev(dist),
      skewness: ChiSquared.skewness(dist),
      kurtosis: ChiSquared.kurtosis(dist),
      mode: ChiSquared.mode(dist),
      median: ChiSquared.median(dist),
      entropy: ChiSquared.entropy(dist),
      support: ChiSquared.support(dist)
    }
  end

  def validate_params(dist, _params), do: ChiSquared.validate(dist)
end
