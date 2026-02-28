defmodule PrismaticMonteCarlo.Distributions.StudentT do
  @moduledoc """
  Student's t-distribution implementation.

  The Student's t-distribution is a continuous probability distribution that
  arises when estimating the mean of a normally distributed population when
  the sample size is small and the population standard deviation is unknown.

  ## Mathematical Definition

  **Parameters:**
  - `nu` (nu, degrees of freedom): nu > 0

  **PDF:**
  ```
  f(x; nu) = Gamma((nu + 1) / 2) / (sqrt(nu * pi) * Gamma(nu / 2)) * (1 + x^2 / nu)^(-(nu + 1) / 2)
  ```

  **CDF:**
  ```
  F(x; nu) = 1/2 + x * Gamma((nu + 1) / 2) / (sqrt(nu * pi) * Gamma(nu / 2))
             * 2F1(1/2, (nu + 1) / 2; 3/2; -x^2 / nu)
  ```
  where 2F1 is the hypergeometric function.

  For practical computation, the CDF is computed using the regularized incomplete beta function:
  ```
  F(x; nu) = 1 - 1/2 * I_{nu / (nu + x^2)}(nu/2, 1/2)    for x > 0
           = 1/2 * I_{nu / (nu + x^2)}(nu/2, 1/2)        for x < 0
  ```

  **Mean:**
  ```
  E[X] = 0  for nu > 1
       = undefined for nu <= 1
  ```

  **Variance:**
  ```
  Var(X) = nu / (nu - 2)  for nu > 2
         = infinity       for 1 < nu <= 2
         = undefined      for nu <= 1
  ```

  **Quantile:**
  Computed numerically using bisection on the CDF.

  ## Properties

  - As nu -> infinity, the t-distribution converges to the standard normal distribution
  - For nu = 1, this is the Cauchy distribution
  - The t-distribution has heavier tails than the normal distribution
  - Support: (-infinity, +infinity)

  ## Usage

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> StudentT.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> mean = StudentT.mean(dist)
      iex> mean
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> variance = StudentT.variance(dist)
      iex> Float.round(variance, 4)
      1.6667

  ## Applications

  - Statistical hypothesis testing (t-tests)
  - Confidence interval construction
  - Robust regression analysis
  - Bayesian inference with unknown variance
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:nu]
  defstruct [:nu]

  @typedoc "Student's t-distribution struct"
  @type t :: %__MODULE__{
          nu: float()
        }

  @doc """
  Creates a new Student's t-distribution.

  ## Parameters

  - `nu` - Degrees of freedom (must be > 0)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> dist.nu
      10.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 1.0)
      iex> dist.nu
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> dist.nu
      30.0
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    nu = Keyword.fetch!(opts, :nu)
    %__MODULE__{nu: nu / 1}
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.validate(StudentT.new(nu: 10.0))
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.validate(%PrismaticMonteCarlo.Distributions.StudentT{nu: -1.0})
      {:error, :nu_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.validate(%PrismaticMonteCarlo.Distributions.StudentT{nu: 0.0})
      {:error, :nu_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{nu: nu}) do
    validate_positive(nu, :nu)
  end

  @doc """
  Generates a single sample from the Student's t-distribution.

  Uses the ratio of a standard normal to the square root of a chi-squared
  divided by its degrees of freedom: T = Z / sqrt(V/nu)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> sample = StudentT.sample(dist)
      iex> is_float(sample)
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> samples = for _ <- 1..1000, do: StudentT.sample(dist)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> abs(mean) < 0.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 100.0)
      iex> sample = StudentT.sample(dist)
      iex> is_number(sample)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{nu: nu}) do
    # T = Z / sqrt(V/nu) where Z ~ N(0,1) and V ~ Chi-squared(nu)
    z = box_muller_normal()
    # Chi-squared(nu) = Gamma(nu/2, 2)
    v = gamma_sample(nu / 2) * 2
    z / :math.sqrt(v / nu)
  end

  @doc """
  Generates n samples from the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> samples = StudentT.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> samples = StudentT.sample_n(dist, 1000)
      iex> Enum.all?(samples, &is_float/1)
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> samples = StudentT.sample_n(dist, 50)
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

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> pdf = StudentT.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.3891

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 1.0)
      iex> pdf = StudentT.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.3183

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> pdf = StudentT.pdf(dist, 0.0)
      iex> Float.round(pdf, 4)
      0.3956
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{nu: nu}, x) do
    coefficient = gamma((nu + 1) / 2) / (:math.sqrt(nu * @pi) * gamma(nu / 2))
    coefficient * :math.pow(1 + x * x / nu, -(nu + 1) / 2)
  end

  @doc """
  Computes the cumulative distribution function (CDF).

  Uses the regularized incomplete beta function for computation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> cdf = StudentT.cdf(dist, 0.0)
      iex> Float.round(cdf, 4)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> cdf = StudentT.cdf(dist, 2.228)
      iex> cdf > 0.97
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> cdf_neg = StudentT.cdf(dist, -2.0)
      iex> cdf_neg < 0.1
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{nu: nu}, x) do
    if x == 0 do
      0.5
    else
      t_squared = x * x
      beta_x = nu / (nu + t_squared)

      if x > 0 do
        1 - 0.5 * incomplete_beta(beta_x, nu / 2, 0.5)
      else
        0.5 * incomplete_beta(beta_x, nu / 2, 0.5)
      end
    end
  end

  @doc """
  Computes the quantile function (inverse CDF).

  Uses numerical bisection method.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> q = StudentT.quantile(dist, 0.5)
      iex> abs(q) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> q = StudentT.quantile(dist, 0.975)
      iex> Float.round(q, 2)
      2.23

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> q = StudentT.quantile(dist, 0.025)
      iex> q < -2.0
      true
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{} = dist, p) when p >= 0 and p <= 1 do
    cond do
      p == 0.0 ->
        :neg_infinity

      p == 1.0 ->
        :infinity

      p == 0.5 ->
        0.0

      true ->
        PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(
          __MODULE__,
          dist,
          p,
          bounds: {-100.0, 100.0}
        )
    end
  end

  @doc """
  Returns the mean of the distribution.

  The mean is 0 for nu > 1, undefined otherwise.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> StudentT.mean(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> StudentT.mean(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 2.0)
      iex> StudentT.mean(dist)
      0.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{nu: nu}) when nu > 1, do: 0.0
  def mean(%__MODULE__{}), do: :nan

  @doc """
  Returns the variance of the distribution.

  Var(X) = nu / (nu - 2) for nu > 2.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> variance = StudentT.variance(dist)
      iex> Float.round(variance, 4)
      1.25

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> variance = StudentT.variance(dist)
      iex> Float.round(variance, 4)
      1.6667

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> variance = StudentT.variance(dist)
      iex> Float.round(variance, 4)
      1.0714
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{nu: nu}) when nu > 2, do: nu / (nu - 2)
  def variance(%__MODULE__{nu: nu}) when nu > 1, do: :infinity
  def variance(%__MODULE__{}), do: :nan

  @doc """
  Returns the skewness of the distribution.

  Skewness is 0 for nu > 3 (symmetric distribution).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> StudentT.skewness(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 5.0)
      iex> StudentT.skewness(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> StudentT.skewness(dist)
      0.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{nu: nu}) when nu > 3, do: 0.0
  def skewness(%__MODULE__{}), do: :nan

  @doc """
  Returns the excess kurtosis of the distribution.

  Kurtosis = 6 / (nu - 4) for nu > 4.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> kurtosis = StudentT.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 6.0)
      iex> kurtosis = StudentT.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      3.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> kurtosis = StudentT.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      0.2308
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{nu: nu}) when nu > 4, do: 6 / (nu - 4)
  def kurtosis(%__MODULE__{}), do: :infinity

  @doc """
  Returns the mode of the distribution (always 0).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.mode(StudentT.new(nu: 10.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.mode(StudentT.new(nu: 5.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.mode(StudentT.new(nu: 1.0))
      0.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{}), do: 0.0

  @doc """
  Returns the median of the distribution (always 0).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.median(StudentT.new(nu: 10.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.median(StudentT.new(nu: 5.0))
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.median(StudentT.new(nu: 1.0))
      0.0
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{}), do: 0.0

  @doc """
  Returns the entropy of the distribution.

  H(X) = (nu + 1) / 2 * (digamma((nu + 1) / 2) - digamma(nu / 2))
         + ln(sqrt(nu) * B(nu/2, 1/2))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 10.0)
      iex> entropy = StudentT.entropy(dist)
      iex> entropy > 1.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 1.0)
      iex> entropy = StudentT.entropy(dist)
      iex> entropy > 2.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> dist = StudentT.new(nu: 30.0)
      iex> entropy = StudentT.entropy(dist)
      iex> entropy > 1.0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{nu: nu}) do
    half_nu = nu / 2
    half_nu_plus_1 = (nu + 1) / 2

    half_nu_plus_1 * (digamma(half_nu_plus_1) - digamma(half_nu)) +
      :math.log(:math.sqrt(nu) * beta_function(half_nu, 0.5))
  end

  @doc """
  Returns the support of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.StudentT
      iex> StudentT.support(StudentT.new(nu: 10.0))
      {:neg_infinity, :infinity}
  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  def support(%__MODULE__{}), do: {:neg_infinity, :infinity}

  # Digamma function approximation
  @spec digamma(float()) :: float()
  defp digamma(x) when x > 0 do
    if x < 6 do
      # Use recurrence relation: psi(x+1) = psi(x) + 1/x
      digamma(x + 1) - 1 / x
    else
      # Asymptotic expansion for large x
      x2 = x * x
      x4 = x2 * x2
      x6 = x4 * x2

      :math.log(x) - 1 / (2 * x) - 1 / (12 * x2) + 1 / (120 * x4) - 1 / (252 * x6)
    end
  end
end
