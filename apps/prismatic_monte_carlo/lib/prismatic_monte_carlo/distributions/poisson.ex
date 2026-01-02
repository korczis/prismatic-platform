defmodule PrismaticMonteCarlo.Distributions.Poisson do
  @moduledoc """
  # Poisson Distribution

  The Poisson distribution models the number of events occurring in a fixed interval
  of time or space, given a constant average rate of occurrence.

  ## Mathematical Definition

  The probability mass function (PMF) is:

  $$P(X = k) = \\frac{\\lambda^k e^{-\\lambda}}{k!}$$

  where:
  - $\\lambda$ is the rate parameter (expected number of events, lambda > 0)
  - $k$ is the number of events (k >= 0)

  ## Parameters

  - `lambda` (rate): Expected number of events, must be > 0. Default: 1.0

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $\\lambda$ |
  | Variance | $\\lambda$ |
  | Skewness | $1/\\sqrt{\\lambda}$ |
  | Kurtosis (excess) | $1/\\lambda$ |
  | Entropy | $\\frac{\\lambda}{2}(1 - \\log\\lambda) + e^{-\\lambda}\\sum_{k=0}^{\\infty}\\frac{\\lambda^k\\log(k!)}{k!}$ |
  | Support | $\\{0, 1, 2, ...\\}$ |
  | Mode | $\\lfloor \\lambda \\rfloor$ |

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.variance(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 3.0}
      iex> Float.round(Poisson.pmf(dist, 3), 4)
      0.224

  ## Applications

  - **Call centers**: Number of calls per hour
  - **Network traffic**: Packet arrivals per second
  - **Epidemiology**: Disease occurrences in a population
  - **Quality control**: Number of defects per unit
  - **Nuclear physics**: Radioactive decay events
  - **Insurance**: Number of claims per period
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Poisson distribution struct"
  @type t :: %__MODULE__{lambda: float()}

  defstruct lambda: 1.0

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new Poisson distribution with the given rate parameter.

  ## Parameters

  - `lambda` - Rate parameter (expected number of events), must be > 0

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.new(5.0)
      %Poisson{lambda: 5.0}

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.new(0.5)
      %Poisson{lambda: 0.5}

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.new(10)
      %Poisson{lambda: 10.0}
  """
  @spec new(number()) :: t()
  def new(lambda) when is_number(lambda) and lambda > 0 do
    %__MODULE__{lambda: lambda * 1.0}
  end

  # ============================================================================
  # Sampler Callbacks
  # ============================================================================

  @doc """
  Generate a single Poisson sample.

  Uses the inverse transform method for small lambda, and normal approximation
  for large lambda (> 30).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %Poisson{lambda: 5.0}
      iex> sample = Poisson.sample(dist)
      iex> sample >= 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %Poisson{lambda: 5.0}
      iex> sample = Poisson.sample(dist)
      iex> is_integer(sample)
      true
  """
  @impl true
  @spec sample(t()) :: non_neg_integer()
  def sample(%__MODULE__{lambda: lambda}) when lambda < 30 do
    # Knuth's algorithm for small lambda
    l = :math.exp(-lambda)
    sample_loop(l, 1.0, 0)
  end

  def sample(%__MODULE__{lambda: lambda}) do
    # Normal approximation for large lambda
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    z = :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
    result = round(lambda + z * :math.sqrt(lambda))
    max(0, result)
  end

  defp sample_loop(l, p, k) do
    new_p = p * :rand.uniform()

    if new_p > l do
      sample_loop(l, new_p, k + 1)
    else
      k
    end
  end

  @doc """
  Generate n Poisson samples.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> samples = Poisson.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> samples = Poisson.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 >= 0))
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [non_neg_integer()]
  def sample_n(dist, n) when n > 0 do
    for _ <- 1..n, do: sample(dist)
  end

  # ============================================================================
  # Statistical Callbacks - PMF, CDF, Quantile
  # ============================================================================

  @doc """
  Probability mass function for Poisson distribution.

  P(X = k) = (lambda^k * e^(-lambda)) / k!

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Float.round(Poisson.pmf(dist, 0), 4)
      0.3679

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Float.round(Poisson.pmf(dist, 1), 4)
      0.3679

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Float.round(Poisson.pmf(dist, 5), 4)
      0.1755

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.pmf(dist, -1)
      0.0
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{}, k) when k < 0, do: 0.0

  def pmf(%__MODULE__{lambda: lambda}, k) when is_integer(k) and k >= 0 do
    # Use log-space for numerical stability
    log_pmf = k * :math.log(lambda) - lambda - lgamma(k + 1)
    :math.exp(log_pmf)
  end

  # Alias for behavior compatibility
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Poisson.pdf(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Poisson.pdf(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Poisson.pdf(arg_3, arg_3)
    result
  """
  def pdf(dist, x) when is_integer(x), do: pmf(dist, x)
  def pdf(dist, x) when x >= 0, do: pmf(dist, floor(x))
  def pdf(_dist, _x), do: 0.0

  @doc """
  Cumulative distribution function for Poisson distribution.

  P(X <= k) = sum from i=0 to k of P(X = i) = Q(k+1, lambda) / Gamma(k+1)

  Uses the regularized incomplete gamma function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Float.round(Poisson.cdf(dist, 0), 4)
      0.3679

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Float.round(Poisson.cdf(dist, 1), 4)
      0.7358

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Float.round(Poisson.cdf(dist, 5), 4)
      0.9994
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0

  def cdf(%__MODULE__{lambda: lambda}, x) do
    k = floor(x)
    # Use regularized upper incomplete gamma
    # CDF = Q(k+1, lambda) = 1 - P(k+1, lambda)
    1 - incomplete_gamma(k + 1, lambda)
  end

  @doc """
  Quantile function (inverse CDF) for Poisson distribution.

  Returns the smallest k such that CDF(k) >= prob.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.quantile(dist, 0.0)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.quantile(dist, 0.5)
      5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.quantile(dist, 0.99)
      4
  """
  @impl true
  @spec quantile(t(), float()) :: non_neg_integer()
  def quantile(%__MODULE__{}, prob) when prob <= 0, do: 0

  def quantile(%__MODULE__{lambda: lambda}, prob) when prob >= 1 do
    # Return a reasonable upper bound
    round(lambda + 10 * :math.sqrt(lambda))
  end

  def quantile(%__MODULE__{lambda: _lambda} = dist, prob) do
    find_quantile(dist, prob, 0, 0.0)
  end

  defp find_quantile(%__MODULE__{} = dist, prob, k, cumulative) do
    new_cumulative = cumulative + pmf(dist, k)

    if new_cumulative >= prob do
      k
    else
      find_quantile(dist, prob, k + 1, new_cumulative)
    end
  end

  # ============================================================================
  # Statistical Callbacks - Moments
  # ============================================================================

  @doc """
  Mean of the Poisson distribution.

  E[X] = lambda

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 0.5}
      iex> Poisson.mean(dist)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 100.0}
      iex> Poisson.mean(dist)
      100.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{lambda: lambda}), do: lambda

  @doc """
  Variance of the Poisson distribution.

  Var(X) = lambda

  The Poisson distribution has the property that mean equals variance.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.variance(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 10.0}
      iex> Poisson.variance(dist)
      10.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 0.1}
      iex> Poisson.variance(dist)
      0.1
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{lambda: lambda}), do: lambda

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Skewness of the Poisson distribution.

  gamma_1 = 1 / sqrt(lambda)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 4.0}
      iex> Poisson.skewness(dist)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.skewness(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 100.0}
      iex> Poisson.skewness(dist)
      0.1
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{lambda: lambda}) do
    1.0 / :math.sqrt(lambda)
  end

  @doc """
  Excess kurtosis of the Poisson distribution.

  gamma_2 = 1 / lambda

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 4.0}
      iex> Poisson.kurtosis(dist)
      0.25

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.kurtosis(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 100.0}
      iex> Poisson.kurtosis(dist)
      0.01
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{lambda: lambda}) do
    1.0 / lambda
  end

  @doc """
  Mode of the Poisson distribution.

  The most likely number of events is floor(lambda).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.mode(dist)
      5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.5}
      iex> Poisson.mode(dist)
      5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 0.5}
      iex> Poisson.mode(dist)
      0
  """
  @impl true
  @spec mode(t()) :: non_neg_integer()
  def mode(%__MODULE__{lambda: lambda}) do
    floor(lambda)
  end

  @doc """
  Median of the Poisson distribution.

  Approximated as floor(lambda + 1/3 - 0.02/lambda).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.median(dist)
      5

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 10.0}
      iex> Poisson.median(dist)
      10

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.median(dist)
      1
  """
  @impl true
  @spec median(t()) :: non_neg_integer()
  def median(%__MODULE__{lambda: lambda}) do
    # Good approximation for Poisson median
    floor(lambda + 1 / 3 - 0.02 / lambda)
  end

  @doc """
  Entropy of the Poisson distribution.

  Approximation using Stirling's formula for large lambda.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 1.0}
      iex> Poisson.entropy(dist) > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 10.0}
      iex> Poisson.entropy(dist) > Poisson.entropy(%Poisson{lambda: 1.0})
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{lambda: lambda}) when lambda <= 10 do
    # Exact calculation for small lambda
    max_k = round(lambda + 10 * :math.sqrt(lambda))

    Enum.reduce(0..max_k, 0.0, fn k, acc ->
      prob = pmf(%__MODULE__{lambda: lambda}, k)

      if prob > 1.0e-15 do
        acc - prob * :math.log(prob)
      else
        acc
      end
    end)
  end

  def entropy(%__MODULE__{lambda: lambda}) do
    # Approximation for large lambda
    0.5 * :math.log(2 * :math.pi() * :math.exp(1) * lambda) - 1 / (12 * lambda)
  end

  @doc """
  Support of the Poisson distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> dist = %Poisson{lambda: 5.0}
      iex> Poisson.support(dist)
      {0, :infinity}
  """
  @impl true
  @spec support(t()) :: {0, :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate Poisson distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.validate(%Poisson{lambda: 5.0})
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.validate(%Poisson{lambda: 0.0})
      {:error, "lambda must be positive, got 0.0"}

      iex> alias PrismaticMonteCarlo.Distributions.Poisson
      iex> Poisson.validate(%Poisson{lambda: -1.0})
      {:error, "lambda must be positive, got -1.0"}
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{lambda: lambda}) when is_number(lambda) and lambda > 0, do: :ok

  def validate(%__MODULE__{lambda: lambda}) when is_number(lambda) do
    {:error, "lambda must be positive, got #{lambda}"}
  end

  def validate(%__MODULE__{lambda: lambda}) do
    {:error, "lambda must be a positive number, got #{inspect(lambda)}"}
  end
end
