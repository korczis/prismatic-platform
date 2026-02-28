defmodule PrismaticMonteCarlo.Distributions.Beta do
  @moduledoc """
  Beta Distribution.

  The beta distribution is a continuous probability distribution defined on the
  interval [0, 1]. It is commonly used as a prior distribution for probabilities
  in Bayesian inference and is extremely versatile due to its flexible shape.

  ## Mathematical Definition

  **Probability Density Function (PDF):**

      f(x; alpha, beta) = x^(alpha-1) * (1-x)^(beta-1) / B(alpha, beta)

  where B(alpha, beta) = Gamma(alpha) * Gamma(beta) / Gamma(alpha + beta)
  is the beta function.

  **Cumulative Distribution Function (CDF):**

      F(x; alpha, beta) = I_x(alpha, beta)

  where I_x is the regularized incomplete beta function.

  **Quantile Function:**

  No closed form; computed numerically via Newton-Raphson method.

  ## Parameters

  - `alpha`: First shape parameter, must be > 0. Default: 2.0
  - `beta`: Second shape parameter, must be > 0. Default: 2.0

  ## Statistical Properties

  | Property | Formula | Value for Beta(2,2) |
  |----------|---------|---------------------|
  | Mean | alpha / (alpha + beta) | 0.5 |
  | Variance | alpha*beta / ((alpha+beta)^2*(alpha+beta+1)) | 0.05 |
  | Mode | (alpha-1) / (alpha+beta-2) for alpha,beta > 1 | 0.5 |
  | Skewness | 2(beta-alpha)*sqrt(alpha+beta+1) / ((alpha+beta+2)*sqrt(alpha*beta)) | 0 |
  | Support | [0, 1] | [0, 1] |

  ## Special Cases

  - alpha = beta = 1: Uniform distribution on [0, 1]
  - alpha = beta: Symmetric distribution
  - alpha < 1, beta < 1: U-shaped distribution
  - alpha > 1, beta > 1: Unimodal distribution
  - alpha = 1 or beta = 1: J-shaped distribution

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> mean = PrismaticMonteCarlo.Distributions.Beta.mean(dist)
      iex> abs(mean - 0.2857) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.mean(dist)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.mode(dist)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.symmetric(3.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.skewness(dist)
      0.0

  ## Applications

  - **Bayesian Inference**: Conjugate prior for Bernoulli/Binomial likelihoods
  - **Proportion Modeling**: Probabilities, percentages, rates
  - **Project Management**: PERT duration estimation
  - **A/B Testing**: Posterior distribution for conversion rates
  - **Allele Frequencies**: Population genetics
  - **Order Statistics**: Distribution of k-th smallest value
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Beta distribution struct"
  @type t :: %__MODULE__{alpha: float(), beta: float()}

  defstruct alpha: 2.0, beta: 2.0

  # ===========================================================================
  # Construction
  # ===========================================================================

  @doc """
  Creates a new beta distribution with the given alpha and beta parameters.

  ## Parameters

  - `alpha` - First shape parameter, must be > 0
  - `beta` - Second shape parameter, must be > 0

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      %PrismaticMonteCarlo.Distributions.Beta{alpha: 2.0, beta: 5.0}

      iex> PrismaticMonteCarlo.Distributions.Beta.new(0.5, 0.5)
      %PrismaticMonteCarlo.Distributions.Beta{alpha: 0.5, beta: 0.5}

      iex> PrismaticMonteCarlo.Distributions.Beta.new(1, 1)
      %PrismaticMonteCarlo.Distributions.Beta{alpha: 1.0, beta: 1.0}
  """
  @spec new(number(), number()) :: t()
  def new(alpha, beta) when is_number(alpha) and is_number(beta) and alpha > 0 and beta > 0 do
    %__MODULE__{alpha: alpha * 1.0, beta: beta * 1.0}
  end

  @doc """
  Creates a symmetric beta distribution (alpha = beta).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Beta.symmetric(3.0)
      %PrismaticMonteCarlo.Distributions.Beta{alpha: 3.0, beta: 3.0}
  """
  @spec symmetric(number()) :: t()
  def symmetric(shape) when is_number(shape) and shape > 0 do
    %__MODULE__{alpha: shape * 1.0, beta: shape * 1.0}
  end

  @doc """
  Creates a uniform distribution on [0, 1] (Beta(1, 1)).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Beta.uniform()
      %PrismaticMonteCarlo.Distributions.Beta{alpha: 1.0, beta: 1.0}
  """
  @spec uniform() :: t()
  def uniform, do: %__MODULE__{alpha: 1.0, beta: 1.0}

  @doc """
  Creates a beta distribution from mean and concentration parameters.

  concentration = alpha + beta (higher = more peaked)

  ## Examples

      iex> {:ok, dist} = PrismaticMonteCarlo.Distributions.Beta.from_mean_concentration(0.3, 10.0)
      iex> abs(PrismaticMonteCarlo.Distributions.Beta.mean(dist) - 0.3) < 0.001
      true
  """
  @spec from_mean_concentration(float(), float()) :: {:ok, t()} | {:error, String.t()}
  def from_mean_concentration(mean, concentration)
      when mean > 0 and mean < 1 and concentration > 0 do
    alpha = mean * concentration
    beta = (1 - mean) * concentration
    {:ok, %__MODULE__{alpha: alpha, beta: beta}}
  end

  def from_mean_concentration(_, _), do: {:error, "mean must be in (0, 1) and concentration > 0"}

  @doc """
  Creates a beta distribution from mean and variance.

  ## Examples

      iex> {:ok, dist} = PrismaticMonteCarlo.Distributions.Beta.from_mean_variance(0.5, 0.05)
      iex> abs(PrismaticMonteCarlo.Distributions.Beta.mean(dist) - 0.5) < 0.001
      true
  """
  @spec from_mean_variance(float(), float()) :: {:ok, t()} | {:error, String.t()}
  def from_mean_variance(mean, variance) when mean > 0 and mean < 1 and variance > 0 do
    max_variance = mean * (1 - mean)

    if variance >= max_variance do
      {:error, "variance must be less than mean * (1 - mean) = #{max_variance}"}
    else
      common = mean * (1 - mean) / variance - 1
      alpha = mean * common
      beta = (1 - mean) * common
      {:ok, %__MODULE__{alpha: alpha, beta: beta}}
    end
  end

  def from_mean_variance(_, _), do: {:error, "mean must be in (0, 1) and variance > 0"}

  # ===========================================================================
  # Sampler Behaviour Implementation
  # ===========================================================================

  @doc """
  Generates a single random sample from the beta distribution.

  Uses the gamma distribution ratio method: Beta(a,b) = Gamma(a) / (Gamma(a) + Gamma(b))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Beta.sample(dist)
      iex> sample >= 0.0 and sample <= 1.0
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{alpha: alpha, beta: beta}) do
    x = sample_gamma_internal(alpha)
    y = sample_gamma_internal(beta)
    x / (x + y)
  end

  @doc """
  Generates n random samples from the beta distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Beta.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Beta.sample_n(dist, 100)
      iex> Enum.all?(samples, fn s -> s >= 0.0 and s <= 1.0 end)
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{alpha: alpha, beta: beta}, n) when is_integer(n) and n > 0 do
    for _ <- 1..n do
      x = sample_gamma_internal(alpha)
      y = sample_gamma_internal(beta)
      x / (x + y)
    end
  end

  # ===========================================================================
  # Statistical Behaviour Implementation
  # ===========================================================================

  @doc """
  Computes the probability density function (PDF) at point x.

  f(x) = x^(alpha-1) * (1-x)^(beta-1) / B(alpha, beta)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> pdf = PrismaticMonteCarlo.Distributions.Beta.pdf(dist, 0.5)
      iex> abs(pdf - 1.5) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.uniform()
      iex> PrismaticMonteCarlo.Distributions.Beta.pdf(dist, 0.5)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.pdf(dist, -0.1)
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{alpha: alpha, beta: beta_param}, x) when is_number(x) and x > 0 and x < 1 do
    log_pdf_val =
      (alpha - 1) * :math.log(x) + (beta_param - 1) * :math.log(1 - x) - lbeta(alpha, beta_param)

    :math.exp(log_pdf_val)
  end

  def pdf(%__MODULE__{alpha: alpha}, x) when x == 0 and alpha < 1, do: :infinity
  def pdf(%__MODULE__{alpha: alpha}, x) when x == 0 and alpha == 1, do: 1.0
  def pdf(%__MODULE__{}, x) when x == 0, do: 0.0

  def pdf(%__MODULE__{beta: beta_param}, x) when x == 1 and beta_param < 1, do: :infinity
  def pdf(%__MODULE__{beta: beta_param}, x) when x == 1 and beta_param == 1, do: 1.0
  def pdf(%__MODULE__{}, x) when x == 1, do: 0.0

  def pdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  F(x) = I_x(alpha, beta) - regularized incomplete beta function

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.uniform()
      iex> PrismaticMonteCarlo.Distributions.Beta.cdf(dist, 0.5)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.cdf(dist, 1.0)
      1.0
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x <= 0, do: 0.0
  def cdf(%__MODULE__{}, x) when x >= 1, do: 1.0

  def cdf(%__MODULE__{alpha: alpha, beta: beta_param}, x) when is_number(x) do
    incomplete_beta(x, alpha, beta_param)
  end

  @doc """
  Computes the quantile (inverse CDF) for probability p.

  Uses Newton-Raphson method for numerical inversion.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.uniform()
      iex> PrismaticMonteCarlo.Distributions.Beta.quantile(dist, 0.5)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> q = PrismaticMonteCarlo.Distributions.Beta.quantile(dist, 0.5)
      iex> abs(q - 0.5) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.quantile(dist, 0.0)
      0.0
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{}, p) when p <= 0, do: 0.0
  def quantile(%__MODULE__{}, p) when p >= 1, do: 1.0

  def quantile(%__MODULE__{alpha: alpha, beta: beta_param}, p)
      when is_number(p) and p > 0 and p < 1 do
    inverse_beta_cdf(p, alpha, beta_param)
  end

  @doc """
  Returns the mean (expected value) of the distribution.

  Mean = alpha / (alpha + beta)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> mean = PrismaticMonteCarlo.Distributions.Beta.mean(dist)
      iex> abs(mean - 0.2857) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.symmetric(3.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.mean(dist)
      0.5
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{alpha: alpha, beta: beta_param}) do
    alpha / (alpha + beta_param)
  end

  @doc """
  Returns the variance of the distribution.

  Variance = alpha * beta / ((alpha + beta)^2 * (alpha + beta + 1))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.variance(dist)
      0.05

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> var = PrismaticMonteCarlo.Distributions.Beta.variance(dist)
      iex> abs(var - 0.0255) < 0.001
      true
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{alpha: alpha, beta: beta_param}) do
    sum = alpha + beta_param
    alpha * beta_param / (sum * sum * (sum + 1))
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.validate(dist)
      :ok

      iex> PrismaticMonteCarlo.Distributions.Beta.validate(%PrismaticMonteCarlo.Distributions.Beta{alpha: -1.0, beta: 2.0})
      {:error, :alpha_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{alpha: alpha, beta: beta_param}) do
    cond do
      not is_number(alpha) -> {:error, :alpha_must_be_number}
      not is_number(beta_param) -> {:error, :beta_must_be_number}
      alpha <= 0 -> {:error, :alpha_must_be_positive}
      beta_param <= 0 -> {:error, :beta_must_be_positive}
      true -> :ok
    end
  end

  # ===========================================================================
  # Additional Statistical Functions
  # ===========================================================================

  @doc """
  Returns the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> std = PrismaticMonteCarlo.Distributions.Beta.std_dev(dist)
      iex> abs(std - 0.2236) < 0.001
      true
  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(dist), do: :math.sqrt(variance(dist))

  @doc """
  Returns the skewness of the beta distribution.

  Skewness = 2 * (beta - alpha) * sqrt(alpha + beta + 1) / ((alpha + beta + 2) * sqrt(alpha * beta))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.symmetric(3.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.skewness(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Beta.skewness(dist)
      iex> skew > 0
      true
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{alpha: alpha, beta: beta_param}) do
    sum = alpha + beta_param
    2 * (beta_param - alpha) * :math.sqrt(sum + 1) / ((sum + 2) * :math.sqrt(alpha * beta_param))
  end

  @doc """
  Returns the excess kurtosis of the beta distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 2.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Beta.kurtosis(dist)
      iex> kurt < 0
      true
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{alpha: alpha, beta: beta_param}) do
    sum = alpha + beta_param
    prod = alpha * beta_param
    diff = alpha - beta_param

    numerator = 6 * (diff * diff * (sum + 1) - prod * (sum + 2))
    denominator = prod * (sum + 2) * (sum + 3)
    numerator / denominator
  end

  @doc """
  Returns the mode of the beta distribution.

  Mode = (alpha - 1) / (alpha + beta - 2) for alpha, beta > 1
  Returns nil for distributions without a unique mode.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> mode = PrismaticMonteCarlo.Distributions.Beta.mode(dist)
      iex> abs(mode - 0.2) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(0.5, 0.5)
      iex> PrismaticMonteCarlo.Distributions.Beta.mode(dist)
      nil
  """
  @impl true
  @spec mode(t()) :: float() | nil
  def mode(%__MODULE__{alpha: alpha, beta: beta_param}) do
    cond do
      alpha > 1 and beta_param > 1 ->
        (alpha - 1) / (alpha + beta_param - 2)

      alpha <= 1 and beta_param > 1 ->
        0.0

      alpha > 1 and beta_param <= 1 ->
        1.0

      # U-shaped or flat
      true ->
        nil
    end
  end

  @doc """
  Returns the median of the beta distribution.

  Computed as quantile(0.5).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.symmetric(3.0)
      iex> median = PrismaticMonteCarlo.Distributions.Beta.median(dist)
      iex> abs(median - 0.5) < 0.001
      true
  """
  @impl true
  @spec median(t()) :: float()
  def median(dist), do: quantile(dist, 0.5)

  @doc """
  Returns the entropy of the beta distribution.

  Entropy = log(B(alpha, beta)) - (alpha - 1)*psi(alpha) - (beta - 1)*psi(beta) + (alpha + beta - 2)*psi(alpha + beta)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.uniform()
      iex> entropy = PrismaticMonteCarlo.Distributions.Beta.entropy(dist)
      iex> abs(entropy - 0.0) < 0.001
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{alpha: alpha, beta: beta_param}) do
    sum = alpha + beta_param

    lbeta(alpha, beta_param) -
      (alpha - 1) * digamma(alpha) -
      (beta_param - 1) * digamma(beta_param) +
      (sum - 2) * digamma(sum)
  end

  @doc """
  Returns the support of the beta distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.support(dist)
      {0.0, 1.0}
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  def support(%__MODULE__{}), do: {0.0, 1.0}

  @doc """
  Returns the concentration (alpha + beta) of the distribution.

  Higher concentration means more peaked distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Beta.new(2.0, 5.0)
      iex> PrismaticMonteCarlo.Distributions.Beta.concentration(dist)
      7.0
  """
  @spec concentration(t()) :: float()
  def concentration(%__MODULE__{alpha: alpha, beta: beta_param}), do: alpha + beta_param

  # ===========================================================================
  # Private Implementation - Sampling
  # ===========================================================================

  # Gamma sampler using Marsaglia and Tsang's method
  defp sample_gamma_internal(shape) when shape >= 1 do
    d = shape - 1.0 / 3.0
    c = 1.0 / :math.sqrt(9.0 * d)
    gamma_loop(d, c)
  end

  defp sample_gamma_internal(shape) when shape > 0 and shape < 1 do
    sample_gamma_internal(shape + 1) * :math.pow(:rand.uniform(), 1.0 / shape)
  end

  defp gamma_loop(d, c) do
    x = box_muller_normal()
    v = :math.pow(1 + c * x, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * x * x * x * x or
           :math.log(u) < 0.5 * x * x + d * (1 - v + :math.log(v)) do
        d * v
      else
        gamma_loop(d, c)
      end
    else
      gamma_loop(d, c)
    end
  end

  # ===========================================================================
  # Private Implementation - Special Functions
  # ===========================================================================

  # Newton-Raphson for inverse beta CDF
  defp inverse_beta_cdf(p, alpha, beta_param) do
    # Initial guess using normal approximation
    x0 = initial_guess(p, alpha, beta_param)
    newton_raphson_beta(x0, p, alpha, beta_param, 0, 50)
  end

  defp initial_guess(p, alpha, beta_param) do
    mean = alpha / (alpha + beta_param)

    var =
      alpha * beta_param /
        ((alpha + beta_param) * (alpha + beta_param) * (alpha + beta_param + 1))

    std = :math.sqrt(var)

    z = standard_normal_quantile(p)
    guess = mean + z * std

    # Clamp to valid range
    max(0.001, min(0.999, guess))
  end

  defp newton_raphson_beta(x, p, alpha, beta_param, iter, max_iter) when iter < max_iter do
    f = incomplete_beta(x, alpha, beta_param) - p

    if abs(f) < 1.0e-10 do
      x
    else
      # PDF at x
      f_prime =
        :math.pow(x, alpha - 1) * :math.pow(1 - x, beta_param - 1) /
          beta_function(alpha, beta_param)

      x_new = x - f / max(f_prime, 1.0e-10)
      x_new = max(0.001, min(0.999, x_new))
      newton_raphson_beta(x_new, p, alpha, beta_param, iter + 1, max_iter)
    end
  end

  defp newton_raphson_beta(x, _p, _alpha, _beta_param, _iter, _max_iter), do: x

  # Digamma function (psi function)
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

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Beta do
  alias PrismaticMonteCarlo.Distributions.Beta

  def sample(dist, _params), do: Beta.sample(dist)
  def sample_n(dist, n, _params), do: Beta.sample_n(dist, n)
  def pdf(dist, x, _params), do: Beta.pdf(dist, x)
  def cdf(dist, x, _params), do: Beta.cdf(dist, x)
  def quantile(dist, p, _params), do: Beta.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Beta.mean(dist),
      variance: Beta.variance(dist),
      std_dev: Beta.std_dev(dist),
      skewness: Beta.skewness(dist),
      kurtosis: Beta.kurtosis(dist),
      mode: Beta.mode(dist),
      median: Beta.median(dist),
      entropy: Beta.entropy(dist),
      support: Beta.support(dist)
    }
  end

  def validate_params(dist, _params), do: Beta.validate(dist)
end
