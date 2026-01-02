defmodule PrismaticMonteCarlo.Distributions.Binomial do
  @moduledoc """
  # Binomial Distribution

  The binomial distribution models the number of successes in a fixed number of
  independent Bernoulli trials, each with the same probability of success.

  ## Mathematical Definition

  The probability mass function (PMF) is:

  $$P(X = k) = \\binom{n}{k} p^k (1-p)^{n-k}$$

  where:
  - $n$ is the number of trials (n >= 0)
  - $p$ is the probability of success in each trial (0 <= p <= 1)
  - $k$ is the number of successes (0 <= k <= n)
  - $\\binom{n}{k} = \\frac{n!}{k!(n-k)!}$ is the binomial coefficient

  ## Parameters

  - `n` (trials): Number of independent trials, must be non-negative integer. Default: 10
  - `p` (probability): Success probability per trial, must be in [0, 1]. Default: 0.5

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $np$ |
  | Variance | $np(1-p)$ |
  | Skewness | $\\frac{1-2p}{\\sqrt{np(1-p)}}$ |
  | Kurtosis (excess) | $\\frac{1-6p(1-p)}{np(1-p)}$ |
  | Entropy | $\\frac{1}{2}\\log(2\\pi e np(1-p)) + O(1/n)$ |
  | Support | $\\{0, 1, 2, ..., n\\}$ |
  | Mode | $\\lfloor (n+1)p \\rfloor$ or $\\lceil (n+1)p \\rceil - 1$ |

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.3}
      iex> Float.round(Binomial.variance(dist), 1)
      2.1

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Float.round(Binomial.pmf(dist, 3), 4)
      0.3125

  ## Applications

  - **Quality control**: Number of defective items in a batch
  - **Clinical trials**: Number of patients responding to treatment
  - **Survey sampling**: Number of respondents with a characteristic
  - **A/B testing**: Number of conversions in experiment groups
  - **Network reliability**: Number of successful transmissions
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Binomial distribution struct"
  @type t :: %__MODULE__{n: non_neg_integer(), p: float()}

  defstruct n: 10, p: 0.5

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new Binomial distribution.

  ## Parameters

  - `n` - Number of trials (non-negative integer)
  - `p` - Probability of success per trial (0 <= p <= 1)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.new(10, 0.5)
      %Binomial{n: 10, p: 0.5}

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.new(20, 0.3)
      %Binomial{n: 20, p: 0.3}

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.new(0, 0.5)
      %Binomial{n: 0, p: 0.5}
  """
  @spec new(non_neg_integer(), float()) :: t()
  def new(n, p) when is_integer(n) and n >= 0 and p >= 0 and p <= 1 do
    %__MODULE__{n: n, p: p}
  end

  # ============================================================================
  # Sampler Callbacks
  # ============================================================================

  @doc """
  Generate a single binomial sample (number of successes).

  Uses direct sampling for small n, and normal approximation for large n.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> sample = Binomial.sample(dist)
      iex> sample >= 0 and sample <= 10
      true
  """
  @impl true
  @spec sample(t()) :: non_neg_integer()
  def sample(%__MODULE__{n: 0}), do: 0
  def sample(%__MODULE__{n: _n, p: p}) when p == +0.0 or p == -0.0, do: 0
  def sample(%__MODULE__{n: n, p: p}) when p == 1.0, do: n

  def sample(%__MODULE__{n: n, p: p}) when n <= 30 do
    # Direct sampling: sum of n Bernoulli trials
    Enum.reduce(1..n, 0, fn _, acc ->
      if :rand.uniform() < p, do: acc + 1, else: acc
    end)
  end

  def sample(%__MODULE__{n: n, p: p}) do
    # For large n, use normal approximation with continuity correction
    mean = n * p
    std = :math.sqrt(n * p * (1 - p))

    # Box-Muller transform
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    z = :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)

    # Round and clamp to valid range
    result = round(mean + z * std)
    max(0, min(n, result))
  end

  @doc """
  Generate n binomial samples.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> samples = Binomial.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> samples = Binomial.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 >= 0 and &1 <= 10))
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
  Probability mass function for binomial distribution.

  P(X = k) = C(n,k) * p^k * (1-p)^(n-k)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Float.round(Binomial.pmf(dist, 0), 5)
      0.03125

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Float.round(Binomial.pmf(dist, 2), 4)
      0.3125

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Float.round(Binomial.pmf(dist, 5), 5)
      0.03125

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Binomial.pmf(dist, 6)
      0.0
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{n: n}, k) when k < 0 or k > n, do: 0.0

  def pmf(%__MODULE__{n: n, p: p}, k) when is_integer(k) do
    # Use log-space for numerical stability
    log_pmf =
      log_binomial_coeff(n, k) + k * :math.log(p + 1.0e-300) +
        (n - k) * :math.log(1 - p + 1.0e-300)

    :math.exp(log_pmf)
  end

  # Alias for behavior compatibility
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Binomial.pdf(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Binomial.pdf(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Binomial.pdf(arg_3, arg_3)
    result
  """
  def pdf(dist, x) when is_integer(x), do: pmf(dist, x)
  def pdf(dist, x), do: pmf(dist, round(x))

  @doc """
  Cumulative distribution function for binomial distribution.

  P(X <= k) = sum from i=0 to k of P(X = i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Binomial.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Binomial.cdf(dist, 5)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 5, p: 0.5}
      iex> Float.round(Binomial.cdf(dist, 2), 4)
      0.5
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0
  def cdf(%__MODULE__{n: n}, x) when x >= n, do: 1.0

  def cdf(%__MODULE__{n: n, p: p}, x) do
    k = floor(x)
    # Sum PMF values
    Enum.reduce(0..k, 0.0, fn i, acc ->
      acc + pmf(%__MODULE__{n: n, p: p}, i)
    end)
  end

  @doc """
  Quantile function (inverse CDF) for binomial distribution.

  Returns the smallest k such that CDF(k) >= prob.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.quantile(dist, 0.0)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.quantile(dist, 1.0)
      10

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.quantile(dist, 0.5)
      5
  """
  @impl true
  @spec quantile(t(), float()) :: non_neg_integer()
  def quantile(%__MODULE__{}, prob) when prob <= 0, do: 0
  def quantile(%__MODULE__{n: n}, prob) when prob >= 1, do: n

  def quantile(%__MODULE__{n: n, p: p}, prob) do
    find_quantile(%__MODULE__{n: n, p: p}, prob, 0, 0.0)
  end

  defp find_quantile(%__MODULE__{n: n}, _prob, k, _cumulative) when k > n, do: n

  defp find_quantile(%__MODULE__{n: _n, p: _p} = dist, prob, k, cumulative) do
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
  Mean of the binomial distribution.

  E[X] = np

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 20, p: 0.3}
      iex> Binomial.mean(dist)
      6.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 0, p: 0.5}
      iex> Binomial.mean(dist)
      0.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{n: n, p: p}), do: n * p

  @doc """
  Variance of the binomial distribution.

  Var(X) = np(1-p)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.variance(dist)
      2.5

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.3}
      iex> Float.round(Binomial.variance(dist), 1)
      2.1

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.0}
      iex> Binomial.variance(dist)
      0.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{n: n, p: p}), do: n * p * (1.0 - p)

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Skewness of the binomial distribution.

  gamma_1 = (1 - 2p) / sqrt(np(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.skewness(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.3}
      iex> Float.round(Binomial.skewness(dist), 4)
      0.2760
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{n: 0}), do: 0.0
  def skewness(%__MODULE__{p: p}) when p == 0 or p == 1, do: :infinity

  def skewness(%__MODULE__{n: n, p: p}) do
    (1.0 - 2.0 * p) / :math.sqrt(n * p * (1.0 - p))
  end

  @doc """
  Excess kurtosis of the binomial distribution.

  gamma_2 = (1 - 6p(1-p)) / (np(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.kurtosis(dist)
      -0.2

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 20, p: 0.3}
      iex> Float.round(Binomial.kurtosis(dist), 4)
      -0.0619
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{n: 0}), do: 0.0
  def kurtosis(%__MODULE__{p: p}) when p == 0 or p == 1, do: :infinity

  def kurtosis(%__MODULE__{n: n, p: p}) do
    q = 1.0 - p
    (1.0 - 6.0 * p * q) / (n * p * q)
  end

  @doc """
  Mode of the binomial distribution.

  The most likely number of successes.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.mode(dist)
      5

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.3}
      iex> Binomial.mode(dist)
      3

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 0, p: 0.5}
      iex> Binomial.mode(dist)
      0
  """
  @impl true
  @spec mode(t()) :: non_neg_integer()
  def mode(%__MODULE__{n: 0}), do: 0

  def mode(%__MODULE__{n: n, p: p}) do
    floor((n + 1) * p)
  end

  @doc """
  Entropy of the binomial distribution (approximation for large n).

  H ≈ (1/2) * log(2 * pi * e * n * p * (1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 100, p: 0.5}
      iex> Float.round(Binomial.entropy(dist), 2)
      3.03

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.entropy(dist) > 0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{n: 0}), do: 0.0
  def entropy(%__MODULE__{p: p}) when p == 0 or p == 1, do: 0.0

  def entropy(%__MODULE__{n: n, p: p}) do
    # Exact calculation for small n
    if n <= 20 do
      Enum.reduce(0..n, 0.0, fn k, acc ->
        prob = pmf(%__MODULE__{n: n, p: p}, k)

        if prob > 0 do
          acc - prob * :math.log(prob)
        else
          acc
        end
      end)
    else
      # Approximation for large n
      0.5 * :math.log(2 * :math.pi() * :math.exp(1) * n * p * (1 - p))
    end
  end

  @doc """
  Support of the binomial distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 10, p: 0.5}
      iex> Binomial.support(dist)
      {0, 10}

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> dist = %Binomial{n: 0, p: 0.5}
      iex> Binomial.support(dist)
      {0, 0}
  """
  @impl true
  @spec support(t()) :: {0, non_neg_integer()}
  def support(%__MODULE__{n: n}), do: {0, n}

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate binomial distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.validate(%Binomial{n: 10, p: 0.5})
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.validate(%Binomial{n: -1, p: 0.5})
      {:error, "n must be a non-negative integer, got -1"}

      iex> alias PrismaticMonteCarlo.Distributions.Binomial
      iex> Binomial.validate(%Binomial{n: 10, p: 1.5})
      {:error, "p must be in [0, 1], got 1.5"}
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{n: n, p: p}) do
    cond do
      not is_integer(n) or n < 0 ->
        {:error, "n must be a non-negative integer, got #{inspect(n)}"}

      not is_number(p) or p < 0 or p > 1 ->
        {:error, "p must be in [0, 1], got #{inspect(p)}"}

      true ->
        :ok
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  # Log of binomial coefficient using log-gamma for numerical stability
  defp log_binomial_coeff(n, k) when k < 0 or k > n, do: :neg_infinity

  defp log_binomial_coeff(n, k) do
    lgamma(n + 1) - lgamma(k + 1) - lgamma(n - k + 1)
  end
end
