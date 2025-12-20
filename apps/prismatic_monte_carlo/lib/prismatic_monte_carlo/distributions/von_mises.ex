defmodule PrismaticMonteCarlo.Distributions.VonMises do
  @moduledoc """
  Von Mises distribution implementation.

  The von Mises distribution (also known as the circular normal distribution) is
  a continuous probability distribution on the circle. It is the circular analogue
  of the normal distribution and is widely used for directional statistics.

  ## Mathematical Definition

  ### Parameters
  - `mu` (mean direction): Mean angle in radians, mu in [0, 2*pi)
  - `kappa` (concentration): Concentration parameter, kappa >= 0

  ### Probability Density Function (PDF)

      f(x; mu, kappa) = exp(kappa * cos(x - mu)) / (2 * pi * I_0(kappa))

  where I_0(kappa) is the modified Bessel function of the first kind of order 0.

  Domain: x in [0, 2*pi) or equivalently (-pi, pi]

  ### Mean Direction

      E[cos(X)] = A(kappa) * cos(mu)
      E[sin(X)] = A(kappa) * sin(mu)

  where A(kappa) = I_1(kappa) / I_0(kappa)

  ### Circular Variance

      Var_c(X) = 1 - A(kappa)

  where A(kappa) = I_1(kappa) / I_0(kappa)

  ## Use Cases

  - Wind direction analysis
  - Animal orientation studies
  - Protein structure (dihedral angles)
  - Signal phase analysis
  - Arrival times (circular time data)
  - Geographic directions

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> dist.mu
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 2.0)
      iex> dist.kappa
      2.0
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:mu, :kappa]
  defstruct [:mu, :kappa]

  @typedoc "Von Mises distribution struct"
  @type t :: %__MODULE__{
          mu: float(),
          kappa: float()
        }

  @two_pi 2 * :math.pi()

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new von Mises distribution.

  ## Parameters

  - `mu`: Mean direction in radians (will be normalized to [0, 2*pi))
  - `kappa`: Concentration parameter (kappa >= 0, higher = more concentrated)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> dist.mu
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 5.0)
      iex> dist.kappa
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 7.0, kappa: 2.0)
      iex> dist.mu < 2 * :math.pi()
      true
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    mu = Keyword.fetch!(opts, :mu)
    kappa = Keyword.fetch!(opts, :kappa)

    # Normalize mu to [0, 2*pi)
    normalized_mu = normalize_angle(mu)

    %__MODULE__{
      mu: normalized_mu,
      kappa: kappa
    }
  end

  defp normalize_angle(theta) do
    two_pi = @two_pi
    result = :math.fmod(theta, two_pi)

    if result < 0 do
      result + two_pi
    else
      result
    end
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the von Mises distribution.

  Uses the algorithm of Best and Fisher (1979).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> sample = VonMises.sample(dist)
      iex> sample >= 0 and sample < 2 * :math.pi()
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 10.0)
      iex> samples = for _ <- 1..100, do: VonMises.sample(dist)
      iex> mean_cos = Enum.sum(Enum.map(samples, &:math.cos/1)) / 100
      iex> mean_cos < 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> sample = VonMises.sample(dist)
      iex> is_float(sample)
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{mu: mu, kappa: kappa}) do
    if kappa < 1.0e-10 do
      # Uniform distribution for kappa ~ 0
      :rand.uniform() * @two_pi
    else
      # Best-Fisher algorithm
      sample_von_mises(mu, kappa)
    end
  end

  defp sample_von_mises(mu, kappa) do
    # Best and Fisher (1979) algorithm
    a = 1 + :math.sqrt(1 + 4 * kappa * kappa)
    b = (a - :math.sqrt(2 * a)) / (2 * kappa)
    r = (1 + b * b) / (2 * b)

    sample_loop(mu, kappa, r, b)
  end

  defp sample_loop(mu, kappa, r, b) do
    u1 = :rand.uniform()
    z = :math.cos(:math.pi() * u1)
    f = (1 + r * z) / (r + z)
    c = kappa * (r - f)

    u2 = :rand.uniform()

    if u2 < c * (2 - c) or u2 <= c * :math.exp(1 - c) do
      u3 = :rand.uniform()
      sign = if u3 > 0.5, do: 1, else: -1
      theta = mu + sign * :math.acos(f)
      normalize_angle(theta)
    else
      sample_loop(mu, kappa, r, b)
    end
  end

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Probability density function (PDF) for the von Mises distribution.

  f(x; mu, kappa) = exp(kappa * cos(x - mu)) / (2 * pi * I_0(kappa))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> pdf = VonMises.pdf(dist, 0.0)
      iex> abs(pdf - 1 / (2 * :math.pi())) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> pdf_at_mean = VonMises.pdf(dist, 0.0)
      iex> pdf_opposite = VonMises.pdf(dist, :math.pi())
      iex> pdf_at_mean > pdf_opposite
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi()/2, kappa: 2.0)
      iex> pdf = VonMises.pdf(dist, :math.pi()/2)
      iex> pdf > 0.5
      true
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{mu: mu, kappa: kappa}, x) do
    normalized_x = normalize_angle(x)
    i0_kappa = bessel_i0(kappa)
    :math.exp(kappa * :math.cos(normalized_x - mu)) / (@two_pi * i0_kappa)
  end

  @doc """
  Cumulative distribution function (CDF) for the von Mises distribution.

  Uses numerical integration for the CDF.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> cdf = VonMises.cdf(dist, :math.pi())
      iex> abs(cdf - 0.5) < 0.01
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> VonMises.cdf(dist, 0.0)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 2.0)
      iex> cdf = VonMises.cdf(dist, 2 * :math.pi())
      iex> abs(cdf - 1.0) < 0.01
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{mu: _mu, kappa: _kappa} = dist, x) do
    if x <= 0 do
      0.0
    else
      x = min(x, @two_pi)
      # Numerical integration using trapezoidal rule
      n_steps = 100
      step = x / n_steps

      0..(n_steps - 1)
      |> Enum.reduce(0.0, fn i, acc ->
        x0 = i * step
        x1 = (i + 1) * step
        acc + (pdf(dist, x0) + pdf(dist, x1)) * step / 2
      end)
    end
  end

  @doc """
  Quantile function (inverse CDF) for the von Mises distribution.

  Uses bisection search.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> q = VonMises.quantile(dist, 0.5)
      iex> abs(q - :math.pi()) < 0.1
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 2.0)
      iex> q = VonMises.quantile(dist, 0.5)
      iex> abs(q - :math.pi()) < 0.2
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> q = VonMises.quantile(dist, 0.0)
      iex> q == 0.0
      true
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{} = dist, p) when p >= 0 and p <= 1 do
    cond do
      p == 0.0 -> 0.0
      p == 1.0 -> @two_pi
      true -> bisection_quantile(dist, p, 0.0, @two_pi, 1.0e-6, 50)
    end
  end

  defp bisection_quantile(_dist, _p, lower, upper, _tolerance, 0) do
    (lower + upper) / 2
  end

  defp bisection_quantile(dist, p, lower, upper, tolerance, iterations) do
    mid = (lower + upper) / 2
    cdf_mid = cdf(dist, mid)

    cond do
      abs(cdf_mid - p) < tolerance ->
        mid

      cdf_mid < p ->
        bisection_quantile(dist, p, mid, upper, tolerance, iterations - 1)

      true ->
        bisection_quantile(dist, p, lower, mid, tolerance, iterations - 1)
    end
  end

  @doc """
  Mean direction of the von Mises distribution.

  The mean direction is simply mu.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 1.5, kappa: 2.0)
      iex> VonMises.mean(dist)
      1.5

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: :math.pi(), kappa: 5.0)
      iex> abs(VonMises.mean(dist) - :math.pi()) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> VonMises.mean(dist)
      0.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{mu: mu}), do: mu

  @doc """
  Circular variance of the von Mises distribution.

  Var_c = 1 - A(kappa) where A(kappa) = I_1(kappa) / I_0(kappa)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> var = VonMises.variance(dist)
      iex> abs(var - 1.0) < 0.01
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 10.0)
      iex> var = VonMises.variance(dist)
      iex> var < 0.1
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 1.0, kappa: 2.0)
      iex> var = VonMises.variance(dist)
      iex> var > 0 and var < 1
      true
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{kappa: kappa}) do
    if kappa < 1.0e-10 do
      1.0
    else
      a_kappa = bessel_i1(kappa) / bessel_i0(kappa)
      1 - a_kappa
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate von Mises distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> VonMises.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = %PrismaticMonteCarlo.Distributions.VonMises{mu: 0.0, kappa: -1.0}
      iex> VonMises.validate(dist)
      {:error, :kappa_must_be_non_negative}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{kappa: kappa}) do
    cond do
      kappa < 0 -> {:error, :kappa_must_be_non_negative}
      true -> :ok
    end
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Mean resultant length (concentration measure).

  R = A(kappa) = I_1(kappa) / I_0(kappa)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> r = VonMises.mean_resultant_length(dist)
      iex> r < 0.01
      true

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 10.0)
      iex> r = VonMises.mean_resultant_length(dist)
      iex> r > 0.9
      true
  """
  @spec mean_resultant_length(t()) :: float()
  def mean_resultant_length(%__MODULE__{kappa: kappa}) do
    if kappa < 1.0e-10 do
      0.0
    else
      bessel_i1(kappa) / bessel_i0(kappa)
    end
  end

  @doc """
  Mode of the von Mises distribution (same as mean).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 1.5, kappa: 2.0)
      iex> VonMises.mode(dist)
      1.5
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{mu: mu}), do: mu

  @doc """
  Entropy of the von Mises distribution.

  H = log(2 * pi * I_0(kappa)) - kappa * A(kappa)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 0.0)
      iex> entropy = VonMises.entropy(dist)
      iex> abs(entropy - :math.log(2 * :math.pi())) < 0.001
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{kappa: kappa}) do
    i0 = bessel_i0(kappa)
    a_kappa = if kappa < 1.0e-10, do: 0.0, else: bessel_i1(kappa) / i0
    :math.log(@two_pi * i0) - kappa * a_kappa
  end

  @doc """
  Support of the von Mises distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> dist = VonMises.new(mu: 0.0, kappa: 1.0)
      iex> VonMises.support(dist)
      {0.0, 6.283185307179586}
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  def support(%__MODULE__{}), do: {0.0, @two_pi}

  @doc """
  Convert angle from radians to degrees.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> VonMises.to_degrees(:math.pi())
      180.0
  """
  @spec to_degrees(float()) :: float()
  def to_degrees(radians), do: radians * 180 / :math.pi()

  @doc """
  Convert angle from degrees to radians.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.VonMises
      iex> VonMises.to_radians(180.0)
      3.141592653589793
  """
  @spec to_radians(float()) :: float()
  def to_radians(degrees), do: degrees * :math.pi() / 180

  # ============================================================================
  # Helper Functions - Bessel Functions
  # ============================================================================

  # Modified Bessel function of the first kind, order 0
  defp bessel_i0(x) when x == 0, do: 1.0

  defp bessel_i0(x) do
    ax = abs(x)

    if ax < 3.75 do
      y = x / 3.75
      y = y * y

      1.0 +
        y *
          (3.5156229 +
             y *
               (3.0899424 +
                  y *
                    (1.2067492 +
                       y * (0.2659732 + y * (0.0360768 + y * 0.0045813)))))
    else
      y = 3.75 / ax

      :math.exp(ax) / :math.sqrt(ax) *
        (0.39894228 +
           y *
             (0.01328592 +
                y *
                  (0.00225319 +
                     y *
                       (-0.00157565 +
                          y *
                            (0.00916281 +
                               y *
                                 (-0.02057706 +
                                    y * (0.02635537 + y * (-0.01647633 + y * 0.00392377))))))))
    end
  end

  # Modified Bessel function of the first kind, order 1
  defp bessel_i1(x) when x == 0, do: 0.0

  defp bessel_i1(x) do
    ax = abs(x)

    if ax < 3.75 do
      y = x / 3.75
      y = y * y

      ax *
        (0.5 +
           y *
             (0.87890594 +
                y *
                  (0.51498869 +
                     y *
                       (0.15084934 +
                          y * (0.02658733 + y * (0.00301532 + y * 0.00032411))))))
    else
      y = 3.75 / ax
      ans = 0.02282967 + y * (-0.02895312 + y * (0.01787654 - y * 0.00420059))

      ans =
        0.39894228 +
          y *
            (-0.03988024 +
               y *
                 (-0.00362018 +
                    y * (0.00163801 + y * (-0.01031555 + y * ans))))

      sign = if x < 0, do: -1, else: 1
      sign * (:math.exp(ax) / :math.sqrt(ax) * ans)
    end
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution,
  for: PrismaticMonteCarlo.Distributions.VonMises do
  alias PrismaticMonteCarlo.Distributions.VonMises

  def sample(dist, _params), do: VonMises.sample(dist)
  def sample_n(dist, n, _params), do: VonMises.sample_n(dist, n)
  def pdf(dist, x, _params), do: VonMises.pdf(dist, x)
  def cdf(dist, x, _params), do: VonMises.cdf(dist, x)
  def quantile(dist, p, _params), do: VonMises.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: VonMises.mean(dist),
      variance: VonMises.variance(dist),
      std_dev: :math.sqrt(VonMises.variance(dist)),
      skewness: 0.0,
      kurtosis: nil,
      mode: VonMises.mode(dist),
      median: VonMises.mean(dist),
      entropy: VonMises.entropy(dist),
      support: VonMises.support(dist)
    }
  end

  def validate_params(dist, _params), do: VonMises.validate(dist)
end
