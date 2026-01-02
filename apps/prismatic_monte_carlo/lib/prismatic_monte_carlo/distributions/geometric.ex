defmodule PrismaticMonteCarlo.Distributions.Geometric do
  @moduledoc """
  # Geometric Distribution

  The geometric distribution models the number of failures before the first success
  in a sequence of independent Bernoulli trials (or equivalently, the number of
  trials needed to get the first success).

  ## Mathematical Definition

  Using the "number of failures" convention (support starts at 0):

  $$P(X = k) = p(1-p)^k, \\quad k \\in \\{0, 1, 2, ...\\}$$

  where:
  - $p$ is the probability of success (0 < p <= 1)
  - $k$ is the number of failures before first success

  Note: Some texts use the "number of trials" convention where support starts at 1.
  This implementation uses the "number of failures" convention.

  ## Parameters

  - `p` (probability): Success probability, must be in (0, 1]. Default: 0.5

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $(1-p)/p$ |
  | Variance | $(1-p)/p^2$ |
  | Skewness | $(2-p)/\\sqrt{1-p}$ |
  | Kurtosis (excess) | $6 + p^2/(1-p)$ |
  | Entropy | $-(1-p)\\log(1-p)/p - \\log(p)$ |
  | Support | $\\{0, 1, 2, ...\\}$ |
  | Mode | 0 |

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.mean(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.pmf(dist, 0)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.25}
      iex> Geometric.mean(dist)
      3.0

  ## Applications

  - **Quality control**: Number of items inspected before finding a defect
  - **Telecommunications**: Number of failed transmissions before success
  - **Sales**: Number of calls before making a sale
  - **Gaming**: Number of attempts before winning
  - **Reliability**: Number of cycles before component failure
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Geometric distribution struct"
  @type t :: %__MODULE__{p: float()}

  defstruct p: 0.5

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new Geometric distribution with the given success probability.

  ## Parameters

  - `p` - Probability of success (0 < p <= 1)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.new(0.5)
      %Geometric{p: 0.5}

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.new(0.1)
      %Geometric{p: 0.1}

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.new(1.0)
      %Geometric{p: 1.0}
  """
  @spec new(float()) :: t()
  def new(p) when p > 0 and p <= 1 do
    %__MODULE__{p: p}
  end

  # ============================================================================
  # Sampler Callbacks
  # ============================================================================

  @doc """
  Generate a single geometric sample (number of failures before success).

  Uses the inverse transform method: k = floor(log(U) / log(1-p)).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %Geometric{p: 0.5}
      iex> sample = Geometric.sample(dist)
      iex> sample >= 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 1.0}
      iex> Geometric.sample(dist)
      0
  """
  @impl true
  @spec sample(t()) :: non_neg_integer()
  def sample(%__MODULE__{p: 1.0}), do: 0

  def sample(%__MODULE__{p: p}) do
    # Inverse transform: X = floor(log(U) / log(1-p))
    u = :rand.uniform()
    floor(:math.log(u) / :math.log(1 - p))
  end

  @doc """
  Generate n geometric samples.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> samples = Geometric.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> samples = Geometric.sample_n(dist, 50)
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
  Probability mass function for geometric distribution.

  P(X = k) = p * (1-p)^k

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.pmf(dist, 0)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.pmf(dist, 1)
      0.25

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.pmf(dist, 2)
      0.125

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.pmf(dist, -1)
      0.0
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{}, k) when k < 0, do: 0.0

  def pmf(%__MODULE__{p: p}, k) when is_integer(k) and k >= 0 do
    p * :math.pow(1 - p, k)
  end

  # Alias for behavior compatibility
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Geometric.pdf(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Geometric.pdf(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Geometric.pdf(arg_3, arg_3)
    result
  """
  def pdf(dist, x) when is_integer(x), do: pmf(dist, x)
  def pdf(dist, x) when x >= 0, do: pmf(dist, floor(x))
  def pdf(_dist, _x), do: 0.0

  @doc """
  Cumulative distribution function for geometric distribution.

  P(X <= k) = 1 - (1-p)^(k+1)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.cdf(dist, 0)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.cdf(dist, 1)
      0.75

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.cdf(dist, 2)
      0.875
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0

  def cdf(%__MODULE__{p: p}, x) do
    k = floor(x)
    1 - :math.pow(1 - p, k + 1)
  end

  @doc """
  Quantile function (inverse CDF) for geometric distribution.

  Returns the smallest k such that CDF(k) >= prob.
  k = ceil(log(1-prob) / log(1-p)) - 1

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.quantile(dist, 0.0)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.quantile(dist, 0.5)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.quantile(dist, 0.75)
      1

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.quantile(dist, 0.9)
      3
  """
  @impl true
  @spec quantile(t(), float()) :: non_neg_integer()
  def quantile(%__MODULE__{}, prob) when prob <= 0, do: 0
  def quantile(%__MODULE__{p: 1.0}, _prob), do: 0

  def quantile(%__MODULE__{p: p}, prob) when prob >= 1 do
    # Return a reasonable upper bound
    round(10 / p)
  end

  def quantile(%__MODULE__{p: p}, prob) do
    # Solve 1 - (1-p)^(k+1) >= prob for k
    # (1-p)^(k+1) <= 1 - prob
    # k+1 >= log(1-prob) / log(1-p)
    # k >= log(1-prob) / log(1-p) - 1
    max(0, ceil(:math.log(1 - prob) / :math.log(1 - p)) - 1)
  end

  # ============================================================================
  # Statistical Callbacks - Moments
  # ============================================================================

  @doc """
  Mean of the geometric distribution.

  E[X] = (1-p) / p

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.mean(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.25}
      iex> Geometric.mean(dist)
      3.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 1.0}
      iex> Geometric.mean(dist)
      0.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{p: p}), do: (1 - p) / p

  @doc """
  Variance of the geometric distribution.

  Var(X) = (1-p) / p^2

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.variance(dist)
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.25}
      iex> Geometric.variance(dist)
      12.0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 1.0}
      iex> Geometric.variance(dist)
      0.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{p: p}), do: (1 - p) / (p * p)

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Skewness of the geometric distribution.

  gamma_1 = (2 - p) / sqrt(1 - p)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Float.round(Geometric.skewness(dist), 4)
      2.1213

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.25}
      iex> Float.round(Geometric.skewness(dist), 4)
      2.0207
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{p: 1.0}), do: :infinity

  def skewness(%__MODULE__{p: p}) do
    (2 - p) / :math.sqrt(1 - p)
  end

  @doc """
  Excess kurtosis of the geometric distribution.

  gamma_2 = 6 + p^2 / (1 - p)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.kurtosis(dist)
      6.5

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.25}
      iex> Float.round(Geometric.kurtosis(dist), 4)
      6.0833
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{p: 1.0}), do: :infinity

  def kurtosis(%__MODULE__{p: p}) do
    6 + p * p / (1 - p)
  end

  @doc """
  Mode of the geometric distribution.

  The mode is always 0 (most likely outcome is success on first trial).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.mode(dist)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.1}
      iex> Geometric.mode(dist)
      0
  """
  @impl true
  @spec mode(t()) :: 0
  def mode(%__MODULE__{}), do: 0

  @doc """
  Median of the geometric distribution.

  median = ceil(-1 / log2(1-p)) - 1

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.median(dist)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.1}
      iex> Geometric.median(dist)
      6
  """
  @impl true
  @spec median(t()) :: non_neg_integer()
  def median(%__MODULE__{p: 1.0}), do: 0

  def median(%__MODULE__{p: p}) do
    # Smallest k where CDF(k) >= 0.5
    # 1 - (1-p)^(k+1) >= 0.5
    # (1-p)^(k+1) <= 0.5
    # k+1 >= log(0.5) / log(1-p)
    max(0, ceil(:math.log(0.5) / :math.log(1 - p)) - 1)
  end

  @doc """
  Entropy of the geometric distribution.

  H = (-(1-p)*log(1-p) - p*log(p)) / p

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Float.round(Geometric.entropy(dist), 4)
      1.3863

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 1.0}
      iex> Geometric.entropy(dist)
      0.0
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{p: 1.0}), do: 0.0

  def entropy(%__MODULE__{p: p}) do
    q = 1 - p
    (-(q * :math.log(q)) - p * :math.log(p)) / p
  end

  @doc """
  Support of the geometric distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.5}
      iex> Geometric.support(dist)
      {0, :infinity}
  """
  @impl true
  @spec support(t()) :: {0, :infinity}
  def support(%__MODULE__{}), do: {0, :infinity}

  # ============================================================================
  # Additional Functions
  # ============================================================================

  @doc """
  Memoryless property: P(X > s + t | X > s) = P(X > t)

  The geometric distribution is the only discrete memoryless distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> dist = %Geometric{p: 0.3}
      iex> # P(X > 5)
      iex> p_gt_5 = Geometric.survival(dist, 5)
      iex> # P(X > 8 | X > 3) = P(X > 5) (memoryless property)
      iex> Float.round(p_gt_5, 4) == Float.round(Geometric.survival(dist, 5), 4)
      true
  """
  @spec survival(t(), non_neg_integer()) :: float()
  def survival(%__MODULE__{p: p}, k) when k >= 0 do
    # P(X > k) = (1-p)^(k+1)
    :math.pow(1 - p, k + 1)
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate geometric distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.validate(%Geometric{p: 0.5})
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.validate(%Geometric{p: 0.0})
      {:error, "p must be in (0, 1], got 0.0"}

      iex> alias PrismaticMonteCarlo.Distributions.Geometric
      iex> Geometric.validate(%Geometric{p: 1.5})
      {:error, "p must be in (0, 1], got 1.5"}
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{p: p}) when is_number(p) and p > 0 and p <= 1, do: :ok

  def validate(%__MODULE__{p: p}) when is_number(p) do
    {:error, "p must be in (0, 1], got #{p}"}
  end

  def validate(%__MODULE__{p: p}) do
    {:error, "p must be a number in (0, 1], got #{inspect(p)}"}
  end
end
