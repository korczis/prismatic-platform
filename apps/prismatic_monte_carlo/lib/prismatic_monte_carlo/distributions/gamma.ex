defmodule PrismaticMonteCarlo.Distributions.Gamma do
  @moduledoc """
  Gamma Distribution.

  The gamma distribution is a two-parameter family of continuous probability
  distributions. It is widely used in Bayesian statistics, queuing theory,
  reliability analysis, and as a conjugate prior for exponential family distributions.

  ## Mathematical Definition

  **Probability Density Function (PDF):**

      f(x; k, theta) = x^(k-1) * exp(-x/theta) / (theta^k * Gamma(k))    for x > 0

  Alternative parameterization using shape-rate (alpha, beta):

      f(x; alpha, beta) = beta^alpha * x^(alpha-1) * exp(-beta*x) / Gamma(alpha)

  **Cumulative Distribution Function (CDF):**

      F(x; k, theta) = P(k, x/theta) / Gamma(k)

  where P(k, x) is the lower incomplete gamma function.

  **Quantile Function:**

  No closed form; computed numerically via Newton-Raphson method.

  ## Parameters

  - `shape` (k or alpha): Shape parameter, must be > 0. Default: 2.0
  - `scale` (theta = 1/beta): Scale parameter, must be > 0. Default: 1.0

  ## Statistical Properties

  | Property | Formula | Value for Gamma(2,1) |
  |----------|---------|----------------------|
  | Mean | k * theta | 2 |
  | Variance | k * theta^2 | 2 |
  | Std Dev | sqrt(k) * theta | ~1.414 |
  | Skewness | 2 / sqrt(k) | ~1.414 |
  | Excess Kurtosis | 6 / k | 3 |
  | Mode | (k-1)*theta for k>=1 | 1 |
  | Support | (0, +inf) | (0, +inf) |

  ## Special Cases

  - k = 1: Exponential distribution
  - k = n/2, theta = 2: Chi-squared with n degrees of freedom
  - Integer k: Erlang distribution

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mean(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 3.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.variance(dist)
      18.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mode(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.skewness(dist)
      1.4142135623730951

  ## Applications

  - **Bayesian Statistics**: Conjugate prior for exponential/Poisson likelihoods
  - **Waiting Times**: Sum of exponential waiting times (Erlang)
  - **Rainfall Modeling**: Amount of precipitation
  - **Insurance Claims**: Size of claims distribution
  - **Reliability Analysis**: Time to failure modeling
  - **Chi-squared Tests**: Test statistic distribution
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Gamma distribution struct"
  @type t :: %__MODULE__{shape: float(), scale: float()}

  defstruct shape: 2.0, scale: 1.0

  # ===========================================================================
  # Construction
  # ===========================================================================

  @doc """
  Creates a new gamma distribution with the given shape and scale parameters.

  ## Parameters

  - `shape` (k) - Shape parameter, must be > 0
  - `scale` (theta) - Scale parameter, must be > 0

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 2.0, scale: 1.0}

      iex> PrismaticMonteCarlo.Distributions.Gamma.new(3, 2)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 3.0, scale: 2.0}

      iex> PrismaticMonteCarlo.Distributions.Gamma.new(0.5, 1.0)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 0.5, scale: 1.0}
  """
  @spec new(number(), number()) :: t()
  def new(shape, scale) when is_number(shape) and is_number(scale) and shape > 0 and scale > 0 do
    %__MODULE__{shape: shape * 1.0, scale: scale * 1.0}
  end

  @doc """
  Creates a gamma distribution from shape and rate parameters.

  rate = 1/scale

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Gamma.from_shape_rate(2.0, 0.5)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 2.0, scale: 2.0}
  """
  @spec from_shape_rate(number(), number()) :: t()
  def from_shape_rate(shape, rate)
      when is_number(shape) and is_number(rate) and shape > 0 and rate > 0 do
    %__MODULE__{shape: shape * 1.0, scale: 1.0 / rate}
  end

  @doc """
  Creates an exponential distribution as a special case of gamma (shape=1).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Gamma.exponential(2.0)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 1.0, scale: 2.0}
  """
  @spec exponential(number()) :: t()
  def exponential(scale) when is_number(scale) and scale > 0 do
    %__MODULE__{shape: 1.0, scale: scale * 1.0}
  end

  @doc """
  Creates a chi-squared distribution as a special case of gamma.

  Chi-squared(df) = Gamma(df/2, 2)

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Gamma.chi_squared(4)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 2.0, scale: 2.0}
  """
  @spec chi_squared(pos_integer()) :: t()
  def chi_squared(df) when is_integer(df) and df > 0 do
    %__MODULE__{shape: df / 2.0, scale: 2.0}
  end

  @doc """
  Creates an Erlang distribution (gamma with integer shape).

  ## Examples

      iex> PrismaticMonteCarlo.Distributions.Gamma.erlang(3, 1.0)
      %PrismaticMonteCarlo.Distributions.Gamma{shape: 3.0, scale: 1.0}
  """
  @spec erlang(pos_integer(), number()) :: t()
  def erlang(shape, scale)
      when is_integer(shape) and shape > 0 and is_number(scale) and scale > 0 do
    %__MODULE__{shape: shape * 1.0, scale: scale * 1.0}
  end

  # ===========================================================================
  # Sampler Behaviour Implementation
  # ===========================================================================

  @doc """
  Generates a single random sample from the gamma distribution.

  Uses Marsaglia and Tsang's method for efficient sampling.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Gamma.sample(dist)
      iex> sample > 0.0
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{shape: shape, scale: scale}) do
    sample_gamma_internal(shape) * scale
  end

  @doc """
  Generates n random samples from the gamma distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Gamma.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Gamma.sample_n(dist, 100)
      iex> Enum.all?(samples, fn s -> s > 0.0 end)
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{shape: shape, scale: scale}, n) when is_integer(n) and n > 0 do
    for _ <- 1..n, do: sample_gamma_internal(shape) * scale
  end

  # ===========================================================================
  # Statistical Behaviour Implementation
  # ===========================================================================

  @doc """
  Computes the probability density function (PDF) at point x.

  f(x) = x^(k-1) * exp(-x/theta) / (theta^k * Gamma(k))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.pdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> pdf = PrismaticMonteCarlo.Distributions.Gamma.pdf(dist, 1.0)
      iex> abs(pdf - 0.3679) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.pdf(dist, -1.0)
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{}, x) when is_number(x) and x <= 0, do: 0.0

  def pdf(%__MODULE__{shape: shape, scale: scale}, x) when is_number(x) do
    # Use log for numerical stability
    log_pdf_val =
      (shape - 1) * :math.log(x) - x / scale - shape * :math.log(scale) - lgamma(shape)

    :math.exp(log_pdf_val)
  end

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  F(x) = P(k, x/theta) / Gamma(k) - regularized incomplete gamma function

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.cdf(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(1.0, 1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Gamma.cdf(dist, 1.0)
      iex> abs(cdf - 0.6321) < 0.001
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.cdf(dist, -1.0)
      0.0
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when is_number(x) and x <= 0, do: 0.0

  def cdf(%__MODULE__{shape: shape, scale: scale}, x) when is_number(x) do
    incomplete_gamma(shape, x / scale)
  end

  @doc """
  Computes the quantile (inverse CDF) for probability p.

  Uses Newton-Raphson method for numerical inversion.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.quantile(dist, 0.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> q = PrismaticMonteCarlo.Distributions.Gamma.quantile(dist, 0.5)
      iex> abs(q - 1.678) < 0.01
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.quantile(dist, 1.0)
      :infinity
  """
  @impl true
  @spec quantile(t(), float()) :: float() | :infinity
  def quantile(%__MODULE__{}, p) when p <= 0, do: 0.0
  def quantile(%__MODULE__{}, p) when p >= 1, do: :infinity

  def quantile(%__MODULE__{shape: shape, scale: scale}, p)
      when is_number(p) and p > 0 and p < 1 do
    inverse_gamma_cdf(p, shape) * scale
  end

  @doc """
  Returns the mean (expected value) of the distribution.

  Mean = k * theta

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 3.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mean(dist)
      6.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(1.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mean(dist)
      1.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{shape: shape, scale: scale}), do: shape * scale

  @doc """
  Returns the variance of the distribution.

  Variance = k * theta^2

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 3.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.variance(dist)
      18.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(1.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.variance(dist)
      1.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{shape: shape, scale: scale}), do: shape * scale * scale

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.validate(dist)
      :ok

      iex> PrismaticMonteCarlo.Distributions.Gamma.validate(%PrismaticMonteCarlo.Distributions.Gamma{shape: -1.0, scale: 1.0})
      {:error, :shape_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{shape: shape, scale: scale}) do
    cond do
      not is_number(shape) -> {:error, :shape_must_be_number}
      not is_number(scale) -> {:error, :scale_must_be_number}
      shape <= 0 -> {:error, :shape_must_be_positive}
      scale <= 0 -> {:error, :scale_must_be_positive}
      true -> :ok
    end
  end

  # ===========================================================================
  # Additional Statistical Functions
  # ===========================================================================

  @doc """
  Returns the standard deviation of the distribution.

  Std Dev = sqrt(k) * theta

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(4.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.std_dev(dist)
      2.0
  """
  @impl true
  @spec std_dev(t()) :: float()
  def std_dev(dist), do: :math.sqrt(variance(dist))

  @doc """
  Returns the skewness of the gamma distribution.

  Skewness = 2 / sqrt(k)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(4.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.skewness(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(1.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.skewness(dist)
      2.0
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{shape: shape}) do
    2.0 / :math.sqrt(shape)
  end

  @doc """
  Returns the excess kurtosis of the gamma distribution.

  Kurtosis = 6 / k

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.kurtosis(dist)
      3.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(6.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.kurtosis(dist)
      1.0
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{shape: shape}) do
    6.0 / shape
  end

  @doc """
  Returns the mode of the gamma distribution.

  Mode = (k - 1) * theta for k >= 1, 0 otherwise

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mode(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(0.5, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.mode(dist)
      0.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{shape: shape, scale: scale}) do
    if shape >= 1 do
      (shape - 1) * scale
    else
      0.0
    end
  end

  @doc """
  Returns the entropy of the gamma distribution.

  Entropy = k + log(theta) + log(Gamma(k)) + (1-k)*psi(k)

  where psi is the digamma function.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(1.0, 1.0)
      iex> entropy = PrismaticMonteCarlo.Distributions.Gamma.entropy(dist)
      iex> abs(entropy - 1.0) < 0.001
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{shape: shape, scale: scale}) do
    shape + :math.log(scale) + lgamma(shape) + (1 - shape) * digamma(shape)
  end

  @doc """
  Returns the support of the gamma distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.support(dist)
      {0.0, :infinity}
  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  def support(%__MODULE__{}), do: {0.0, :infinity}

  @doc """
  Computes the rate parameter (1/scale).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(2.0, 2.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.rate(dist)
      0.5
  """
  @spec rate(t()) :: float()
  def rate(%__MODULE__{scale: scale}), do: 1.0 / scale

  @doc """
  Computes the coefficient of variation (std/mean = 1/sqrt(k)).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Gamma.new(4.0, 1.0)
      iex> PrismaticMonteCarlo.Distributions.Gamma.cv(dist)
      0.5
  """
  @spec cv(t()) :: float()
  def cv(%__MODULE__{shape: shape}), do: 1.0 / :math.sqrt(shape)

  # ===========================================================================
  # Private Implementation - Sampling
  # ===========================================================================

  # Marsaglia and Tsang's method for gamma sampling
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

  # Newton-Raphson for inverse gamma CDF
  defp inverse_gamma_cdf(p, shape) do
    # Initial guess based on Wilson-Hilferty approximation
    x0 =
      max(
        0.001,
        shape *
          :math.pow(1 - 1 / (9 * shape) + standard_normal_quantile(p) / :math.sqrt(9 * shape), 3)
      )

    newton_raphson_gamma(x0, p, shape, 0, 50)
  end

  defp newton_raphson_gamma(x, p, shape, iter, max_iter) when iter < max_iter do
    f = incomplete_gamma(shape, x) - p

    if abs(f) < 1.0e-10 do
      x
    else
      # PDF at x (gamma PDF with scale=1)
      f_prime = :math.pow(x, shape - 1) * :math.exp(-x) / gamma(shape)
      x_new = x - f / max(f_prime, 1.0e-10)
      x_new = max(0.001, x_new)
      newton_raphson_gamma(x_new, p, shape, iter + 1, max_iter)
    end
  end

  defp newton_raphson_gamma(x, _p, _shape, _iter, _max_iter), do: x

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
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Gamma do
  alias PrismaticMonteCarlo.Distributions.Gamma

  def sample(dist, _params), do: Gamma.sample(dist)
  def sample_n(dist, n, _params), do: Gamma.sample_n(dist, n)
  def pdf(dist, x, _params), do: Gamma.pdf(dist, x)
  def cdf(dist, x, _params), do: Gamma.cdf(dist, x)
  def quantile(dist, p, _params), do: Gamma.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Gamma.mean(dist),
      variance: Gamma.variance(dist),
      std_dev: Gamma.std_dev(dist),
      skewness: Gamma.skewness(dist),
      kurtosis: Gamma.kurtosis(dist),
      mode: Gamma.mode(dist),
      median: nil,
      entropy: Gamma.entropy(dist),
      support: Gamma.support(dist)
    }
  end

  def validate_params(dist, _params), do: Gamma.validate(dist)
end
