defmodule PrismaticMonteCarlo.Distributions.Bernoulli do
  @moduledoc """
  # Bernoulli Distribution

  The Bernoulli distribution is the simplest discrete probability distribution,
  modeling a single trial with two possible outcomes: success (1) or failure (0).

  ## Mathematical Definition

  The probability mass function (PMF) is:

  $$P(X = k) = \\begin{cases} p & \\text{if } k = 1 \\\\ 1-p & \\text{if } k = 0 \\end{cases}$$

  Or equivalently:

  $$P(X = k) = p^k (1-p)^{1-k}, \\quad k \\in \\{0, 1\\}$$

  where:
  - $p$ is the probability of success (0 <= p <= 1)

  ## Parameters

  - `p` (probability): Success probability, must be in [0, 1]. Default: 0.5

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $p$ |
  | Variance | $p(1-p)$ |
  | Skewness | $\\frac{1-2p}{\\sqrt{p(1-p)}}$ |
  | Kurtosis (excess) | $\\frac{1-6p(1-p)}{p(1-p)}$ |
  | Entropy | $-p\\log(p) - (1-p)\\log(1-p)$ |
  | Support | $\\{0, 1\\}$ |
  | Mode | 0 if p < 0.5, 1 if p > 0.5, both if p = 0.5 |

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Bernoulli.mean(dist)
      0.7

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.pmf(dist, 1)
      0.3

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.variance(dist)
      0.25

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.4}
      iex> Bernoulli.cdf(dist, 0)
      0.6

  ## Applications

  - **Coin flips**: Fair or biased coin tosses
  - **Quality control**: Pass/fail testing
  - **A/B testing**: Conversion events
  - **Binary classification**: True/false outcomes
  - **Building block**: Foundation for binomial distribution
  """

  use PrismaticMonteCarlo.Distributions.Base

  @typedoc "Bernoulli distribution struct"
  @type t :: %__MODULE__{p: float()}

  defstruct p: 0.5

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new Bernoulli distribution with the given probability of success.

  ## Parameters

  - `p` - Probability of success (0 <= p <= 1)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.new(0.7)
      %Bernoulli{p: 0.7}

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.new(0.5)
      %Bernoulli{p: 0.5}

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.new(0.0)
      %Bernoulli{p: 0.0}
  """
  @spec new(float()) :: t()
  def new(p) when p >= 0 and p <= 1 do
    %__MODULE__{p: p}
  end

  # ============================================================================
  # Sampler Callbacks
  # ============================================================================

  @doc """
  Generate a single Bernoulli sample (0 or 1).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> :rand.seed(:exsplus, {1, 2, 3})
      iex> dist = %Bernoulli{p: 0.5}
      iex> sample = Bernoulli.sample(dist)
      iex> sample in [0, 1]
      true
  """
  @impl true
  @spec sample(t()) :: 0 | 1
  def sample(%__MODULE__{p: p}) do
    if :rand.uniform() < p, do: 1, else: 0
  end

  @doc """
  Generate n Bernoulli samples.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> samples = Bernoulli.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> samples = Bernoulli.sample_n(dist, 10)
      iex> Enum.all?(samples, &(&1 in [0, 1]))
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [0 | 1]
  def sample_n(%__MODULE__{p: p}, n) when n > 0 do
    for _ <- 1..n, do: if(:rand.uniform() < p, do: 1, else: 0)
  end

  # ============================================================================
  # Statistical Callbacks - PMF, CDF, Quantile
  # ============================================================================

  @doc """
  Probability mass function for Bernoulli distribution.

  Returns P(X = k) for k in {0, 1}.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Bernoulli.pmf(dist, 1)
      0.7

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Float.round(Bernoulli.pmf(dist, 0), 1)
      0.3

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.pmf(dist, 2)
      0.0
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{p: p}, 1), do: p
  def pmf(%__MODULE__{p: p}, 0), do: 1.0 - p
  def pmf(%__MODULE__{}, _k), do: 0.0

  # Alias for behavior compatibility - discrete distributions use pmf
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Bernoulli.pdf(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Bernoulli.pdf(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Bernoulli.pdf(arg_3, arg_3)
    result
  """
  def pdf(dist, x), do: pmf(dist, round(x))

  @doc """
  Cumulative distribution function for Bernoulli distribution.

  Returns P(X <= x).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.cdf(dist, 0)
      0.7

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.cdf(dist, 1)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.cdf(dist, 0.5)
      0.7
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{}, x) when x < 0, do: 0.0
  def cdf(%__MODULE__{p: p}, x) when x < 1, do: 1.0 - p
  def cdf(%__MODULE__{}, _x), do: 1.0

  @doc """
  Quantile function (inverse CDF) for Bernoulli distribution.

  Returns the smallest k such that CDF(k) >= p.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.quantile(dist, 0.5)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.quantile(dist, 0.8)
      1

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Bernoulli.quantile(dist, 0.2)
      0
  """
  @impl true
  @spec quantile(t(), float()) :: 0 | 1
  def quantile(%__MODULE__{p: p}, prob) when prob >= 0 and prob <= 1 do
    if prob <= 1.0 - p, do: 0, else: 1
  end

  # ============================================================================
  # Statistical Callbacks - Moments
  # ============================================================================

  @doc """
  Mean (expected value) of the Bernoulli distribution.

  E[X] = p

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Bernoulli.mean(dist)
      0.7

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.0}
      iex> Bernoulli.mean(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 1.0}
      iex> Bernoulli.mean(dist)
      1.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{p: p}), do: p

  @doc """
  Variance of the Bernoulli distribution.

  Var(X) = p(1-p)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.variance(dist)
      0.25

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Float.round(Bernoulli.variance(dist), 4)
      0.21

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.0}
      iex> Bernoulli.variance(dist)
      0.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{p: p}), do: p * (1.0 - p)

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Skewness of the Bernoulli distribution.

  gamma_1 = (1 - 2p) / sqrt(p(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.skewness(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Float.round(Bernoulli.skewness(dist), 4)
      0.8729
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{p: p}) when p == 0 or p == 1, do: :infinity

  def skewness(%__MODULE__{p: p}) do
    (1.0 - 2.0 * p) / :math.sqrt(p * (1.0 - p))
  end

  @doc """
  Excess kurtosis of the Bernoulli distribution.

  gamma_2 = (1 - 6p(1-p)) / (p(1-p))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.kurtosis(dist)
      -2.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Float.round(Bernoulli.kurtosis(dist), 4)
      -1.2381
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{p: p}) when p == 0 or p == 1, do: :infinity

  def kurtosis(%__MODULE__{p: p}) do
    q = 1.0 - p
    (1.0 - 6.0 * p * q) / (p * q)
  end

  @doc """
  Mode of the Bernoulli distribution.

  Returns 0 if p < 0.5, 1 if p > 0.5, or [0, 1] if p = 0.5.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.3}
      iex> Bernoulli.mode(dist)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.7}
      iex> Bernoulli.mode(dist)
      1

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.mode(dist)
      [0, 1]
  """
  @impl true
  @spec mode(t()) :: 0 | 1 | [0 | 1]
  def mode(%__MODULE__{p: p}) when p < 0.5, do: 0
  def mode(%__MODULE__{p: p}) when p > 0.5, do: 1
  def mode(%__MODULE__{p: 0.5}), do: [0, 1]

  @doc """
  Entropy of the Bernoulli distribution.

  H = -p*log(p) - (1-p)*log(1-p)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Float.round(Bernoulli.entropy(dist), 4)
      0.6931

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.0}
      iex> Bernoulli.entropy(dist)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 1.0}
      iex> Bernoulli.entropy(dist)
      0.0
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{p: p}) when p == 0 or p == 1, do: 0.0

  def entropy(%__MODULE__{p: p}) do
    q = 1.0 - p
    -p * :math.log(p) - q * :math.log(q)
  end

  @doc """
  Support of the Bernoulli distribution.

  The Bernoulli distribution is defined on {0, 1}.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> dist = %Bernoulli{p: 0.5}
      iex> Bernoulli.support(dist)
      {0, 1}
  """
  @impl true
  @spec support(t()) :: {0, 1}
  def support(%__MODULE__{}), do: {0, 1}

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate Bernoulli distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.validate(%Bernoulli{p: 0.5})
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.validate(%Bernoulli{p: 1.5})
      {:error, "p must be in [0, 1], got 1.5"}

      iex> alias PrismaticMonteCarlo.Distributions.Bernoulli
      iex> Bernoulli.validate(%Bernoulli{p: -0.1})
      {:error, "p must be in [0, 1], got -0.1"}
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{p: p}) when is_number(p) and p >= 0 and p <= 1, do: :ok
  def validate(%__MODULE__{p: p}) when is_number(p), do: {:error, "p must be in [0, 1], got #{p}"}
  def validate(%__MODULE__{p: p}), do: {:error, "p must be a number, got #{inspect(p)}"}
end
