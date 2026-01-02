defmodule PrismaticMonteCarlo.Distributions.NegativeBinomial do
  @moduledoc """
  # Negative Binomial Distribution

  The negative binomial distribution models the number of failures before achieving
  a specified number of successes in a sequence of independent Bernoulli trials.
  It generalizes the geometric distribution to multiple successes.

  ## Mathematical Definition

  The probability mass function (PMF) is:

  $$P(X = k) = \\binom{k + r - 1}{k} p^r (1-p)^k$$

  where:
  - $r$ is the number of successes required (r > 0)
  - $p$ is the probability of success (0 < p <= 1)
  - $k$ is the number of failures (k >= 0)
  - $\\binom{k + r - 1}{k}$ is the binomial coefficient

  Note: This uses the "number of failures" convention. Some texts use the
  "number of trials" convention where X represents total trials to get r successes.

  ## Parameters

  - `r` (successes): Number of successes required, must be > 0. Default: 1
  - `p` (probability): Success probability per trial, must be in (0, 1]. Default: 0.5

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $r(1-p)/p$ |
  | Variance | $r(1-p)/p^2$ |
  | Skewness | $(2-p)/\\sqrt{r(1-p)}$ |
  | Kurtosis (excess) | $6/r + p^2/(r(1-p))$ |
  | Support | $\\{0, 1, 2, ...\\}$ |
  | Mode | $\\lfloor (r-1)(1-p)/p \\rfloor$ for $r > 1$, 0 otherwise |

  ## Special Cases

  - When r = 1: Geometric distribution
  - As r -> infinity with fixed mean: Approaches Poisson distribution

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.mean(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 3, p: 0.4}
      iex> Float.round(NegativeBinomial.variance(dist), 2)
      11.25

  ## Applications

  - **Epidemiology**: Modeling overdispersed count data
  - **Insurance**: Number of claims before a threshold
  - **Sports**: Games needed to win a playoff series
  - **Marketing**: Purchases before customer churns
  - **Quality control**: Tests until required number of defects found
  - **Ecology**: Species abundance modeling
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Negative binomial distribution struct"
  @type t :: %__MODULE__{r: number(), p: float()}

  defstruct r: 1, p: 0.5

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new Negative Binomial distribution.

  ## Parameters

  - `r` - Number of successes required (positive number, can be non-integer)
  - `p` - Probability of success per trial (0 < p <= 1)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.new(5, 0.5)
      %NegativeBinomial{r: 5, p: 0.5}

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.new(1, 0.3)
      %NegativeBinomial{r: 1, p: 0.3}

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.new(2.5, 0.5)
      %NegativeBinomial{r: 2.5, p: 0.5}
  """
  @spec new(number(), float()) :: t()
  def new(r, p) when r > 0 and p > 0 and p <= 1 do
    %__MODULE__{r: r, p: p}
  end

  # ============================================================================
  # Sampler Callbacks
  # ============================================================================

  @doc """
  Generate a single negative binomial sample (number of failures).

  For integer r, uses direct simulation. For non-integer r, uses Gamma-Poisson
  mixture (negative binomial as compound distribution).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> sample = NegativeBinomial.sample(dist)
      iex> sample >= 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 1.0}
      iex> NegativeBinomial.sample(dist)
      0
  """
  @impl true
  @spec sample(t()) :: non_neg_integer()
  def sample(%__MODULE__{p: 1.0}), do: 0

  def sample(%__MODULE__{r: r, p: p}) when is_integer(r) and r <= 20 do
    # Direct simulation: sum of r geometric random variables
    Enum.reduce(1..r, 0, fn _, acc ->
      acc + sample_geometric(p)
    end)
  end

  def sample(%__MODULE__{r: r, p: p}) do
    # Use Gamma-Poisson mixture for efficiency or non-integer r
    # NegBin(r, p) ~ Poisson(Gamma(r, (1-p)/p))
    # First sample from Gamma(r, (1-p)/p)
    lambda = gamma_sample_local(r) * (1 - p) / p
    # Then sample from Poisson(lambda)
    poisson_sample_local(lambda)
  end

  defp sample_geometric(p) do
    if p == 1.0 do
      0
    else
      floor(:math.log(:rand.uniform()) / :math.log(1 - p))
    end
  end

  @doc """
  Generate n negative binomial samples.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> samples = NegativeBinomial.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 3, p: 0.5}
      iex> samples = NegativeBinomial.sample_n(dist, 50)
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
  Probability mass function for negative binomial distribution.

  P(X = k) = C(k+r-1, k) * p^r * (1-p)^k

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> Float.round(NegativeBinomial.pmf(dist, 0), 2)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> Float.round(NegativeBinomial.pmf(dist, 1), 2)
      0.25

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 3, p: 0.5}
      iex> Float.round(NegativeBinomial.pmf(dist, 2), 4)
      0.1875

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 3, p: 0.5}
      iex> NegativeBinomial.pmf(dist, -1)
      0.0
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{}, k) when k < 0, do: 0.0

  def pmf(%__MODULE__{r: r, p: p}, k) when is_integer(k) and k >= 0 do
    # Use log-space for numerical stability
    # log(C(k+r-1, k)) = lgamma(k+r) - lgamma(k+1) - lgamma(r)
    log_binom = lgamma(k + r) - lgamma(k + 1) - lgamma(r)
    log_pmf = log_binom + r * :math.log(p + 1.0e-300) + k * :math.log(1 - p + 1.0e-300)
    :math.exp(log_pmf)
  end

  # Alias for behavior compatibility
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.NegativeBinomial.pdf(arg_3, arg_3)
    result
  """
  def pdf(dist, x) when is_integer(x), do: pmf(dist, x)
  def pdf(dist, x) when x >= 0, do: pmf(dist, floor(x))
  def pdf(_dist, _x), do: 0.0

  @doc """
  Cumulative distribution function for negative binomial distribution.

  P(X <= k) = I_p(r, k+1) where I is the regularized incomplete beta function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> Float.round(NegativeBinomial.cdf(dist, 0), 2)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> Float.round(NegativeBinomial.cdf(dist, 1), 2)
      0.75

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 3, p: 0.5}
      iex> Float.round(NegativeBinomial.cdf(dist, 5), 4)
      0.8555
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0

  def cdf(%__MODULE__{r: r, p: p}, x) do
    k = floor(x)
    # CDF = I_p(r, k+1) = regularized incomplete beta function
    incomplete_beta(p, r, k + 1)
  end

  @doc """
  Quantile function (inverse CDF) for negative binomial distribution.

  Returns the smallest k such that CDF(k) >= prob.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.quantile(dist, 0.0)
      0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.quantile(dist, 0.5)
      4

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.quantile(dist, 0.75)
      1
  """
  @impl true
  @spec quantile(t(), float()) :: non_neg_integer()
  def quantile(%__MODULE__{}, prob) when prob <= 0, do: 0

  def quantile(%__MODULE__{r: r, p: p}, prob) when prob >= 1 do
    # Return a reasonable upper bound
    round(r * (1 - p) / p + 10 * :math.sqrt(r * (1 - p) / (p * p)))
  end

  def quantile(%__MODULE__{r: _r, p: _p} = dist, prob) do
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
  Mean of the negative binomial distribution.

  E[X] = r(1-p) / p

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.mean(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 10, p: 0.25}
      iex> NegativeBinomial.mean(dist)
      30.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{r: r, p: p}), do: r * (1 - p) / p

  @doc """
  Variance of the negative binomial distribution.

  Var(X) = r(1-p) / p^2

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.variance(dist)
      10.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.variance(dist)
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 10, p: 0.25}
      iex> NegativeBinomial.variance(dist)
      120.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{r: r, p: p}), do: r * (1 - p) / (p * p)

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Skewness of the negative binomial distribution.

  gamma_1 = (2 - p) / sqrt(r(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> Float.round(NegativeBinomial.skewness(dist), 4)
      0.9487

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> Float.round(NegativeBinomial.skewness(dist), 4)
      2.1213
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{p: 1.0}), do: :infinity

  def skewness(%__MODULE__{r: r, p: p}) do
    (2 - p) / :math.sqrt(r * (1 - p))
  end

  @doc """
  Excess kurtosis of the negative binomial distribution.

  gamma_2 = 6/r + p^2 / (r(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> Float.round(NegativeBinomial.kurtosis(dist), 2)
      1.3

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.kurtosis(dist)
      6.5
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{p: 1.0}), do: :infinity

  def kurtosis(%__MODULE__{r: r, p: p}) do
    6 / r + p * p / (r * (1 - p))
  end

  @doc """
  Mode of the negative binomial distribution.

  For r > 1: floor((r-1)(1-p) / p)
  For r <= 1: 0

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.mode(dist)
      4

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 0.5}
      iex> NegativeBinomial.mode(dist)
      0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 10, p: 0.4}
      iex> NegativeBinomial.mode(dist)
      13
  """
  @impl true
  @spec mode(t()) :: non_neg_integer()
  def mode(%__MODULE__{r: r}) when r <= 1, do: 0

  def mode(%__MODULE__{r: r, p: p}) do
    floor((r - 1) * (1 - p) / p)
  end

  @doc """
  Entropy of the negative binomial distribution (approximation).

  Uses numerical summation for small means, asymptotic approximation for large.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.entropy(dist) > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 1, p: 1.0}
      iex> NegativeBinomial.entropy(dist)
      0.0
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{p: 1.0}), do: 0.0

  def entropy(%__MODULE__{r: _r, p: _p} = dist) do
    mu = mean(dist)

    if mu <= 50 do
      # Direct calculation for small mean
      max_k = round(mu + 10 * :math.sqrt(variance(dist)))

      Enum.reduce(0..max_k, 0.0, fn k, acc ->
        prob = pmf(dist, k)

        if prob > 1.0e-15 do
          acc - prob * :math.log(prob)
        else
          acc
        end
      end)
    else
      # Asymptotic approximation
      var = variance(dist)
      0.5 * :math.log(2 * :math.pi() * :math.exp(1) * var)
    end
  end

  @doc """
  Support of the negative binomial distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.support(dist)
      {0, :infinity}
  """
  @impl true
  @spec support(t()) :: {0, :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Additional Functions
  # ============================================================================

  @doc """
  Overdispersion index: variance / mean.

  For negative binomial: 1/p > 1, showing overdispersion relative to Poisson.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 5, p: 0.5}
      iex> NegativeBinomial.overdispersion(dist)
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> dist = %NegativeBinomial{r: 10, p: 0.25}
      iex> NegativeBinomial.overdispersion(dist)
      4.0
  """
  @spec overdispersion(t()) :: float()
  def overdispersion(%__MODULE__{p: p}), do: 1 / p

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate negative binomial distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.validate(%NegativeBinomial{r: 5, p: 0.5})
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.validate(%NegativeBinomial{r: 0, p: 0.5})
      {:error, "r must be positive, got 0"}

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.validate(%NegativeBinomial{r: 5, p: 0.0})
      {:error, "p must be in (0, 1], got 0.0"}

      iex> alias PrismaticMonteCarlo.Distributions.NegativeBinomial
      iex> NegativeBinomial.validate(%NegativeBinomial{r: 5, p: 1.5})
      {:error, "p must be in (0, 1], got 1.5"}
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{r: r, p: p}) do
    cond do
      not is_number(r) or r <= 0 ->
        {:error, "r must be positive, got #{inspect(r)}"}

      not is_number(p) or p <= 0 or p > 1 ->
        {:error, "p must be in (0, 1], got #{inspect(p)}"}

      true ->
        :ok
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  # Local gamma sample using Marsaglia and Tsang's method
  defp gamma_sample_local(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)
    gamma_loop(d, c)
  end

  defp gamma_sample_local(shape) when shape > 0 and shape < 1 do
    gamma_sample_local(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
  end

  defp gamma_loop(d, c) do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    z = :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
    v = :math.pow(1 + c * z, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * z * z * z * z or
           :math.log(u) < 0.5 * z * z + d * (1 - v + :math.log(v)) do
        d * v
      else
        gamma_loop(d, c)
      end
    else
      gamma_loop(d, c)
    end
  end

  # Local Poisson sample using Knuth's algorithm
  defp poisson_sample_local(lambda) when lambda < 30 do
    l = :math.exp(-lambda)
    poisson_loop(l, 1.0, 0)
  end

  defp poisson_sample_local(lambda) do
    # Normal approximation for large lambda
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    z = :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
    round(max(0, z * :math.sqrt(lambda) + lambda))
  end

  defp poisson_loop(l, p, k) do
    new_p = p * :rand.uniform()

    if new_p > l do
      poisson_loop(l, new_p, k + 1)
    else
      k
    end
  end
end
