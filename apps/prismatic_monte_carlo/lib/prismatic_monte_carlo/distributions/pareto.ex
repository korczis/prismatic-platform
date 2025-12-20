defmodule PrismaticMonteCarlo.Distributions.Pareto do
  @moduledoc """
  Pareto Distribution implementation.

  A power-law probability distribution named after economist Vilfredo Pareto.
  It is used to describe phenomena where a small percentage of items account
  for a large percentage of the total (e.g., 80-20 rule).

  ## Mathematical Definition

  **Parameters:**
  - `scale` (xm): Scale parameter (minimum value), xm > 0
  - `shape` (alpha): Shape parameter (tail index), alpha > 0

  **PDF (Probability Density Function):**

      f(x; xm, alpha) = (alpha * xm^alpha) / x^(alpha+1)

      for x >= xm

  **CDF (Cumulative Distribution Function):**

      F(x; xm, alpha) = 1 - (xm/x)^alpha

      for x >= xm

  **Quantile Function (Inverse CDF):**

      Q(p; xm, alpha) = xm / (1-p)^(1/alpha)

  **Mean:**

      E[X] = alpha*xm / (alpha-1)       for alpha > 1
           = infinity                    for alpha <= 1

  **Variance:**

      Var(X) = xm^2 * alpha / ((alpha-1)^2 * (alpha-2))    for alpha > 2
             = infinity                                     for 1 < alpha <= 2
             = undefined                                    for alpha <= 1

  **Mode:**

      mode = xm

  **Median:**

      median = xm * 2^(1/alpha)

  **Skewness (for alpha > 3):**

      skewness = (2*(1+alpha)/(alpha-3)) * sqrt((alpha-2)/alpha)

  **Excess Kurtosis (for alpha > 4):**

      kurtosis = (6*(alpha^3 + alpha^2 - 6*alpha - 2)) / (alpha*(alpha-3)*(alpha-4))

  **Entropy:**

      H(X) = ln(xm/alpha) + 1/alpha + 1

  ## Properties

  - Heavy-tailed distribution (power law tail)
  - Scale-free property: if X ~ Pareto(xm, alpha), then cX ~ Pareto(c*xm, alpha)
  - Moments exist only for alpha > k (k-th moment)

  ## Applications

  - Income and wealth distributions
  - City population sizes
  - File sizes on the internet
  - Insurance claim sizes
  - Scientific citations
  - Word frequency (Zipf's law)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> dist.scale
      1.0
      iex> dist.shape
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.mean(dist), 4)
      1.5

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 2.0), 4)
      0.75

  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:scale, :shape]
  defstruct [:scale, :shape]

  @typedoc "Pareto distribution struct"
  @type t :: %__MODULE__{
          scale: float(),
          shape: float()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Pareto distribution.

  ## Parameters

  - `scale` (xm) - Scale/minimum parameter, must be positive
  - `shape` (alpha) - Shape/tail index parameter, must be positive

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> dist.scale
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 100.0, shape: 1.5)
      iex> dist.shape
      1.5

      iex> PrismaticMonteCarlo.Distributions.Pareto.new(scale: -1.0, shape: 2.0)
      {:error, :scale_must_be_positive}

  """
  @spec new(keyword()) :: t() | {:error, atom()}
  def new(opts) do
    scale = Keyword.fetch!(opts, :scale)
    shape = Keyword.fetch!(opts, :shape)

    case validate(%__MODULE__{scale: scale, shape: shape}) do
      :ok -> %__MODULE__{scale: scale, shape: shape}
      error -> error
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Pareto distribution.

  Uses inverse transform: X = xm / U^(1/alpha) where U ~ Uniform(0,1)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Pareto.sample(dist)
      iex> is_float(sample) and sample >= 1.0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 5.0, shape: 3.0)
      iex> samples = for _ <- 1..1000, do: PrismaticMonteCarlo.Distributions.Pareto.sample(dist)
      iex> Enum.all?(samples, &(&1 >= 5.0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Pareto.sample(dist)
      iex> sample >= 1.0
      true

  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{scale: xm, shape: alpha}) do
    u = :rand.uniform()
    xm / :math.pow(u, 1.0 / alpha)
  end

  @doc """
  Generate n samples from the Pareto distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Pareto.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Pareto.sample_n(dist, 50)
      iex> Enum.all?(samples, &(&1 >= 1.0))
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Pareto.sample_n(dist, 1000)
      iex> mean = Enum.sum(samples) / length(samples)
      iex> mean > 1.0 and mean < 3.0  # Expected value is 1.5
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

      f(x) = (alpha * xm^alpha) / x^(alpha+1)  for x >= xm
           = 0                                  for x < xm

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.pdf(dist, 1.0), 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.pdf(dist, 2.0), 4)
      0.25

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.pdf(dist, 0.5)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 2.0, shape: 3.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.pdf(dist, 1.0)
      0.0

  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{scale: xm}, x) when x < xm, do: 0.0

  def pdf(%__MODULE__{scale: xm, shape: alpha}, x) do
    alpha * :math.pow(xm, alpha) / :math.pow(x, alpha + 1)
  end

  @doc """
  Compute the cumulative distribution function at point x.

  ## Formula

      F(x) = 1 - (xm/x)^alpha  for x >= xm
           = 0                  for x < xm

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 1.0)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 2.0), 4)
      0.75

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 0.5)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 2.0), 4)
      0.5

  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{scale: xm}, x) when x < xm, do: 0.0

  def cdf(%__MODULE__{scale: xm, shape: alpha}, x) do
    1 - :math.pow(xm / x, alpha)
  end

  @doc """
  Compute the quantile (inverse CDF) for probability p.

  ## Formula

      Q(p) = xm / (1-p)^(1/alpha)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.quantile(dist, 0.0), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.quantile(dist, 0.75), 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> q = PrismaticMonteCarlo.Distributions.Pareto.quantile(dist, 0.5)
      iex> Float.round(q, 4)
      1.4142

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.quantile(dist, 0.5), 4)
      2.0

  """
  @impl true
  @spec quantile(t(), float()) :: float() | :infinity
  def quantile(%__MODULE__{scale: xm}, 0), do: xm
  def quantile(%__MODULE__{}, 1), do: :infinity

  def quantile(%__MODULE__{scale: xm, shape: alpha}, p) when p > 0 and p < 1 do
    xm / :math.pow(1 - p, 1 / alpha)
  end

  @doc """
  Compute the mean (expected value) of the distribution.

  ## Formula

      E[X] = alpha*xm / (alpha-1)  for alpha > 1
           = infinity               for alpha <= 1

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.mean(dist), 4)
      1.5

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.mean(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.mean(dist)
      :infinity

  """
  @impl true
  @spec mean(t()) :: float() | :infinity
  def mean(%__MODULE__{shape: alpha}) when alpha <= 1, do: :infinity

  def mean(%__MODULE__{scale: xm, shape: alpha}) do
    alpha * xm / (alpha - 1)
  end

  @doc """
  Compute the variance of the distribution.

  ## Formula

      Var(X) = xm^2 * alpha / ((alpha-1)^2 * (alpha-2))  for alpha > 2
             = infinity                                   for 1 < alpha <= 2
             = undefined                                  for alpha <= 1

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.variance(dist), 4)
      0.75

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.5)
      iex> PrismaticMonteCarlo.Distributions.Pareto.variance(dist)
      :infinity

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.variance(dist)
      :undefined

  """
  @impl true
  @spec variance(t()) :: float() | :infinity | :undefined
  def variance(%__MODULE__{shape: alpha}) when alpha <= 1, do: :undefined
  def variance(%__MODULE__{shape: alpha}) when alpha <= 2, do: :infinity

  def variance(%__MODULE__{scale: xm, shape: alpha}) do
    xm * xm * alpha / (:math.pow(alpha - 1, 2) * (alpha - 2))
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Compute the standard deviation of the distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> std = PrismaticMonteCarlo.Distributions.Pareto.std_dev(dist)
      iex> Float.round(std, 4)
      0.866

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.5)
      iex> PrismaticMonteCarlo.Distributions.Pareto.std_dev(dist)
      :infinity

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.std_dev(dist)
      :undefined

  """
  @impl true
  @spec std_dev(t()) :: float() | :infinity | :undefined
  def std_dev(%__MODULE__{shape: alpha}) when alpha <= 1, do: :undefined
  def std_dev(%__MODULE__{shape: alpha}) when alpha <= 2, do: :infinity

  def std_dev(%__MODULE__{} = dist) do
    :math.sqrt(variance(dist))
  end

  @doc """
  Compute the mode of the distribution.

  The mode equals the scale parameter (minimum value).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.mode(dist)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 100.0, shape: 3.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.mode(dist)
      100.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 0.5, shape: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.mode(dist)
      0.5

  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{scale: xm}), do: xm

  @doc """
  Compute the median of the distribution.

  ## Formula

      median = xm * 2^(1/alpha)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.median(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.median(dist), 4)
      1.4142

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 2.0, shape: 3.0)
      iex> median = PrismaticMonteCarlo.Distributions.Pareto.median(dist)
      iex> median > 2.0
      true

  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{scale: xm, shape: alpha}) do
    xm * :math.pow(2, 1 / alpha)
  end

  @doc """
  Compute the skewness of the distribution.

  ## Formula (for alpha > 3)

      skewness = (2*(1+alpha)/(alpha-3)) * sqrt((alpha-2)/alpha)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 4.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Pareto.skewness(dist)
      iex> skew > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 5.0)
      iex> skew = PrismaticMonteCarlo.Distributions.Pareto.skewness(dist)
      iex> is_float(skew)
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.5)
      iex> PrismaticMonteCarlo.Distributions.Pareto.skewness(dist)
      :undefined

  """
  @impl true
  @spec skewness(t()) :: float() | :undefined
  def skewness(%__MODULE__{shape: alpha}) when alpha <= 3, do: :undefined

  def skewness(%__MODULE__{shape: alpha}) do
    (2 * (1 + alpha) / (alpha - 3)) * :math.sqrt((alpha - 2) / alpha)
  end

  @doc """
  Compute the excess kurtosis of the distribution.

  ## Formula (for alpha > 4)

      kurtosis = (6*(alpha^3 + alpha^2 - 6*alpha - 2)) / (alpha*(alpha-3)*(alpha-4))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 5.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Pareto.kurtosis(dist)
      iex> kurt > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 6.0)
      iex> kurt = PrismaticMonteCarlo.Distributions.Pareto.kurtosis(dist)
      iex> is_float(kurt)
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.5)
      iex> PrismaticMonteCarlo.Distributions.Pareto.kurtosis(dist)
      :undefined

  """
  @impl true
  @spec kurtosis(t()) :: float() | :undefined
  def kurtosis(%__MODULE__{shape: alpha}) when alpha <= 4, do: :undefined

  def kurtosis(%__MODULE__{shape: alpha}) do
    num = 6 * (alpha * alpha * alpha + alpha * alpha - 6 * alpha - 2)
    den = alpha * (alpha - 3) * (alpha - 4)
    num / den
  end

  @doc """
  Compute the entropy of the distribution.

  ## Formula

      H(X) = ln(xm/alpha) + 1/alpha + 1

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Pareto.entropy(dist)
      iex> Float.round(ent, 4)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Pareto.entropy(dist)
      iex> ent > 0
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 2.0, shape: 3.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Pareto.entropy(dist)
      iex> is_float(ent)
      true

  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{scale: xm, shape: alpha}) do
    :math.log(xm / alpha) + 1 / alpha + 1
  end

  @doc """
  Get the support of the distribution.

  The Pareto distribution is defined on [xm, +infinity).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.support(dist)
      {1.0, :infinity}

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 100.0, shape: 3.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.support(dist)
      {100.0, :infinity}

  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  def support(%__MODULE__{scale: xm}), do: {xm, :infinity}

  # ============================================================================
  # Additional Functions
  # ============================================================================

  @doc """
  Compute the survival function (complementary CDF).

  S(x) = (xm/x)^alpha

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.survival(dist, 2.0), 4)
      0.25

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.survival(dist, 1.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Pareto.cdf(dist, 3.0)
      iex> surv = PrismaticMonteCarlo.Distributions.Pareto.survival(dist, 3.0)
      iex> Float.round(cdf + surv, 4)
      1.0

  """
  @spec survival(t(), number()) :: float()
  def survival(%__MODULE__{scale: xm}, x) when x < xm, do: 1.0

  def survival(%__MODULE__{scale: xm, shape: alpha}, x) do
    :math.pow(xm / x, alpha)
  end

  @doc """
  Compute the hazard function (failure rate).

  h(x) = alpha / x  for x >= xm

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Pareto.hazard(dist, 2.0)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 3.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Pareto.hazard(dist, 3.0), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Pareto.new(scale: 1.0, shape: 2.0)
      iex> h1 = PrismaticMonteCarlo.Distributions.Pareto.hazard(dist, 1.0)
      iex> h2 = PrismaticMonteCarlo.Distributions.Pareto.hazard(dist, 2.0)
      iex> h1 > h2  # Decreasing hazard rate
      true

  """
  @spec hazard(t(), number()) :: float()
  def hazard(%__MODULE__{scale: xm, shape: alpha}, x) when x >= xm do
    alpha / x
  end

  def hazard(%__MODULE__{}, _x), do: 0.0

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate distribution parameters.

  ## Examples

      iex> dist = %PrismaticMonteCarlo.Distributions.Pareto{scale: 1.0, shape: 2.0}
      iex> PrismaticMonteCarlo.Distributions.Pareto.validate(dist)
      :ok

      iex> dist = %PrismaticMonteCarlo.Distributions.Pareto{scale: -1.0, shape: 2.0}
      iex> PrismaticMonteCarlo.Distributions.Pareto.validate(dist)
      {:error, :scale_must_be_positive}

      iex> dist = %PrismaticMonteCarlo.Distributions.Pareto{scale: 1.0, shape: 0.0}
      iex> PrismaticMonteCarlo.Distributions.Pareto.validate(dist)
      {:error, :shape_must_be_positive}

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{scale: scale, shape: shape}) do
    validate_all([
      fn -> validate_positive(scale, :scale) end,
      fn -> validate_positive(shape, :shape) end
    ])
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Pareto do
  alias PrismaticMonteCarlo.Distributions.Pareto

  def sample(dist, _params), do: Pareto.sample(dist)
  def sample_n(dist, n, _params), do: Pareto.sample_n(dist, n)
  def pdf(dist, x, _params), do: Pareto.pdf(dist, x)
  def cdf(dist, x, _params), do: Pareto.cdf(dist, x)
  def quantile(dist, p, _params), do: Pareto.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Pareto.mean(dist),
      variance: Pareto.variance(dist),
      std_dev: Pareto.std_dev(dist),
      skewness: Pareto.skewness(dist),
      kurtosis: Pareto.kurtosis(dist),
      mode: Pareto.mode(dist),
      median: Pareto.median(dist),
      entropy: Pareto.entropy(dist),
      support: Pareto.support(dist)
    }
  end

  def validate_params(dist, _params), do: Pareto.validate(dist)
end
