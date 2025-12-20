defmodule PrismaticMonteCarlo.Distributions.Cauchy do
  @moduledoc """
  Cauchy Distribution implementation.

  A continuous probability distribution that is the ratio of two independent
  standard normal random variables. Also known as the Lorentz distribution
  in physics, it is notable for having undefined mean and variance (they don't exist).

  ## Mathematical Definition

  **Parameters:**
  - `location` (x0): Location parameter (center), any real number
  - `scale` (gamma): Scale parameter (half-width at half-maximum), gamma > 0

  **PDF (Probability Density Function):**

      f(x; x0, gamma) = 1 / (pi * gamma * [1 + ((x - x0) / gamma)^2])

  **CDF (Cumulative Distribution Function):**

      F(x; x0, gamma) = (1/pi) * arctan((x - x0) / gamma) + 0.5

  **Quantile Function (Inverse CDF):**

      Q(p; x0, gamma) = x0 + gamma * tan(pi * (p - 0.5))

  **Mean:**

      E[X] = undefined (does not exist)

  **Variance:**

      Var(X) = undefined (does not exist)

  **Mode:**

      mode = x0

  **Median:**

      median = x0

  **Entropy:**

      H(X) = ln(4 * pi * gamma)

  ## Properties

  - Heavy-tailed distribution (outlier-prone)
  - Mean and variance do not exist (not even infinite)
  - The sum of two Cauchy random variables is also Cauchy
  - The standard Cauchy (x0=0, gamma=1) is also Student's t with df=1
  - Law of large numbers does not apply

  ## Applications

  - Physics: Resonance behavior, spectral line shapes (Lorentzian)
  - Finance: Modeling extreme events and heavy-tailed returns
  - Engineering: Phase noise analysis
  - Statistics: Robust estimation (resistant to outliers)
  - Signal processing: Impulse noise modeling

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> dist.location
      0.0
      iex> dist.scale
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, 0.0), 4)
      0.3183

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.median(dist)
      0.0

  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:location, :scale]
  defstruct [:location, :scale]

  @typedoc "Cauchy distribution struct"
  @type t :: %__MODULE__{
          location: float(),
          scale: float()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Cauchy distribution.

  ## Parameters

  - `location` (x0) - Location parameter (center/peak)
  - `scale` (gamma) - Scale parameter (half-width at half-maximum), must be positive

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> dist.location
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> dist.scale
      2.0

      iex> PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: -1.0)
      {:error, :scale_must_be_positive}

  """
  @spec new(keyword()) :: t() | {:error, atom()}
  def new(opts) do
    location = Keyword.fetch!(opts, :location)
    scale = Keyword.fetch!(opts, :scale)

    case validate(%__MODULE__{location: location, scale: scale}) do
      :ok -> %__MODULE__{location: location, scale: scale}
      error -> error
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Cauchy distribution.

  Uses inverse transform: X = x0 + gamma * tan(pi * (U - 0.5)) where U ~ Uniform(0,1)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> sample = PrismaticMonteCarlo.Distributions.Cauchy.sample(dist)
      iex> is_float(sample)
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> samples = for _ <- 1..100, do: PrismaticMonteCarlo.Distributions.Cauchy.sample(dist)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> samples = for _ <- 1..1000, do: PrismaticMonteCarlo.Distributions.Cauchy.sample(dist)
      iex> Enum.all?(samples, &is_float/1)
      true

  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{location: x0, scale: gamma}) do
    u = :rand.uniform()
    x0 + gamma * :math.tan(@pi * (u - 0.5))
  end

  @doc """
  Generate n samples from the Cauchy distribution.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Cauchy.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Cauchy.sample_n(dist, 50)
      iex> Enum.all?(samples, &is_float/1)
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 10.0, scale: 1.0)
      iex> samples = PrismaticMonteCarlo.Distributions.Cauchy.sample_n(dist, 1000)
      iex> median = Enum.sort(samples) |> Enum.at(500)
      iex> abs(median - 10.0) < 1.0  # Median should be close to location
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

      f(x) = 1 / (pi * gamma * [1 + ((x - x0) / gamma)^2])

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, 0.0), 4)
      0.3183

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, 1.0), 4)
      0.1592

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> pdf_at_mode = PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, 5.0)
      iex> Float.round(pdf_at_mode, 4)
      0.1592

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> pdf_left = PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, -2.0)
      iex> pdf_right = PrismaticMonteCarlo.Distributions.Cauchy.pdf(dist, 2.0)
      iex> Float.round(pdf_left, 6) == Float.round(pdf_right, 6)  # Symmetric
      true

  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{location: x0, scale: gamma}, x) do
    z = (x - x0) / gamma
    1.0 / (@pi * gamma * (1 + z * z))
  end

  @doc """
  Compute the cumulative distribution function at point x.

  ## Formula

      F(x) = (1/pi) * arctan((x - x0) / gamma) + 0.5

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.cdf(dist, 0.0), 4)
      0.5

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.cdf(dist, 1.0), 4)
      0.75

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> cdf = PrismaticMonteCarlo.Distributions.Cauchy.cdf(dist, -1.0)
      iex> Float.round(cdf, 4)
      0.25

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.cdf(dist, 5.0)
      0.5

  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{location: x0, scale: gamma}, x) do
    (1 / @pi) * :math.atan((x - x0) / gamma) + 0.5
  end

  @doc """
  Compute the quantile (inverse CDF) for probability p.

  ## Formula

      Q(p) = x0 + gamma * tan(pi * (p - 0.5))

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.quantile(dist, 0.5), 4)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.quantile(dist, 0.75), 4)
      1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> Float.round(PrismaticMonteCarlo.Distributions.Cauchy.quantile(dist, 0.25), 4)
      -1.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.quantile(dist, 0.5)
      5.0

  """
  @impl true
  @spec quantile(t(), float()) :: float() | :neg_infinity | :infinity
  def quantile(%__MODULE__{}, 0), do: :neg_infinity
  def quantile(%__MODULE__{}, 1), do: :infinity

  def quantile(%__MODULE__{location: x0, scale: gamma}, p) when p > 0 and p < 1 do
    x0 + gamma * :math.tan(@pi * (p - 0.5))
  end

  @doc """
  Mean of the Cauchy distribution.

  The mean is undefined (does not exist) for the Cauchy distribution.
  Returns NaN to indicate this.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mean(dist)
      :undefined

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mean(dist)
      :undefined

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 100.0, scale: 0.1)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mean(dist)
      :undefined

  """
  @impl true
  @spec mean(t()) :: :undefined
  def mean(%__MODULE__{}), do: :undefined

  @doc """
  Variance of the Cauchy distribution.

  The variance is undefined (does not exist) for the Cauchy distribution.
  Returns NaN to indicate this.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.variance(dist)
      :undefined

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.variance(dist)
      :undefined

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 100.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.variance(dist)
      :undefined

  """
  @impl true
  @spec variance(t()) :: :undefined
  def variance(%__MODULE__{}), do: :undefined

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Standard deviation of the Cauchy distribution.

  Undefined (does not exist).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.std_dev(dist)
      :undefined

  """
  @impl true
  @spec std_dev(t()) :: :undefined
  def std_dev(%__MODULE__{}), do: :undefined

  @doc """
  Compute the mode of the distribution.

  The mode equals the location parameter.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mode(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mode(dist)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: -3.5, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.mode(dist)
      -3.5

  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{location: x0}), do: x0

  @doc """
  Compute the median of the distribution.

  The median equals the location parameter.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.median(dist)
      0.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.median(dist)
      5.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: -10.0, scale: 0.5)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.median(dist)
      -10.0

  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{location: x0}), do: x0

  @doc """
  Skewness of the Cauchy distribution.

  Undefined (does not exist).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.skewness(dist)
      :undefined

  """
  @impl true
  @spec skewness(t()) :: :undefined
  def skewness(%__MODULE__{}), do: :undefined

  @doc """
  Kurtosis of the Cauchy distribution.

  Undefined (does not exist).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.kurtosis(dist)
      :undefined

  """
  @impl true
  @spec kurtosis(t()) :: :undefined
  def kurtosis(%__MODULE__{}), do: :undefined

  @doc """
  Compute the entropy of the distribution.

  ## Formula

      H(X) = ln(4 * pi * gamma)

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Cauchy.entropy(dist)
      iex> Float.round(ent, 4)
      2.5310

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> ent = PrismaticMonteCarlo.Distributions.Cauchy.entropy(dist)
      iex> ent > 2.5
      true

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 0.5)
      iex> ent = PrismaticMonteCarlo.Distributions.Cauchy.entropy(dist)
      iex> ent < 2.5
      true

  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{scale: gamma}) do
    :math.log(4 * @pi * gamma)
  end

  @doc """
  Get the support of the distribution.

  The Cauchy distribution is defined on (-infinity, +infinity).

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.support(dist)
      {:neg_infinity, :infinity}

  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  def support(%__MODULE__{}), do: {:neg_infinity, :infinity}

  # ============================================================================
  # Additional Functions
  # ============================================================================

  @doc """
  Compute the interquartile range (IQR).

  For the Cauchy distribution, IQR = 2 * gamma.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.iqr(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 5.0, scale: 2.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.iqr(dist)
      4.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 0.5)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.iqr(dist)
      1.0

  """
  @spec iqr(t()) :: float()
  def iqr(%__MODULE__{scale: gamma}) do
    2 * gamma
  end

  @doc """
  Full width at half maximum (FWHM).

  For the Cauchy/Lorentzian distribution, FWHM = 2 * gamma.

  ## Examples

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 1.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.fwhm(dist)
      2.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 5.0)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.fwhm(dist)
      10.0

      iex> dist = PrismaticMonteCarlo.Distributions.Cauchy.new(location: 0.0, scale: 0.25)
      iex> PrismaticMonteCarlo.Distributions.Cauchy.fwhm(dist)
      0.5

  """
  @spec fwhm(t()) :: float()
  def fwhm(%__MODULE__{scale: gamma}) do
    2 * gamma
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate distribution parameters.

  ## Examples

      iex> dist = %PrismaticMonteCarlo.Distributions.Cauchy{location: 0.0, scale: 1.0}
      iex> PrismaticMonteCarlo.Distributions.Cauchy.validate(dist)
      :ok

      iex> dist = %PrismaticMonteCarlo.Distributions.Cauchy{location: 0.0, scale: -1.0}
      iex> PrismaticMonteCarlo.Distributions.Cauchy.validate(dist)
      {:error, :scale_must_be_positive}

      iex> dist = %PrismaticMonteCarlo.Distributions.Cauchy{location: 0.0, scale: 0.0}
      iex> PrismaticMonteCarlo.Distributions.Cauchy.validate(dist)
      {:error, :scale_must_be_positive}

  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{scale: scale}) do
    validate_positive(scale, :scale)
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution, for: PrismaticMonteCarlo.Distributions.Cauchy do
  alias PrismaticMonteCarlo.Distributions.Cauchy

  def sample(dist, _params), do: Cauchy.sample(dist)
  def sample_n(dist, n, _params), do: Cauchy.sample_n(dist, n)
  def pdf(dist, x, _params), do: Cauchy.pdf(dist, x)
  def cdf(dist, x, _params), do: Cauchy.cdf(dist, x)
  def quantile(dist, p, _params), do: Cauchy.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Cauchy.mean(dist),
      variance: Cauchy.variance(dist),
      std_dev: Cauchy.std_dev(dist),
      skewness: Cauchy.skewness(dist),
      kurtosis: Cauchy.kurtosis(dist),
      mode: Cauchy.mode(dist),
      median: Cauchy.median(dist),
      entropy: Cauchy.entropy(dist),
      support: Cauchy.support(dist)
    }
  end

  def validate_params(dist, _params), do: Cauchy.validate(dist)
end
