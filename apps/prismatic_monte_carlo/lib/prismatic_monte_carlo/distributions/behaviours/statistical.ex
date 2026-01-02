defmodule PrismaticMonteCarlo.Distributions.Behaviours.Statistical do
  @moduledoc """
  Behavior defining statistical analysis methods for distributions.

  This behavior provides a contract for computing probability functions,
  distribution statistics, and analytical properties. Implementations
  should provide closed-form solutions where available.

  ## Callbacks

  Required:
  - `pdf/2` - Probability density/mass function
  - `cdf/2` - Cumulative distribution function
  - `mean/1` - Expected value
  - `variance/1` - Variance

  Optional (with defaults):
  - `quantile/2` - Inverse CDF
  - `std_dev/1` - Standard deviation (sqrt of variance)
  - `skewness/1` - Third standardized moment
  - `kurtosis/1` - Excess kurtosis
  - `mode/1` - Most likely value
  - `median/1` - Median value
  - `entropy/1` - Shannon entropy
  - `support/1` - Support interval
  - `moment/2` - Raw moments
  - `central_moment/2` - Central moments
  - `mgf/2` - Moment generating function
  - `characteristic_fn/2` - Characteristic function

  ## Implementation Guidelines

  1. Use closed-form analytical solutions when available
  2. Fall back to numerical methods only when necessary
  3. Document precision and numerical stability considerations
  4. Handle edge cases (e.g., parameters at boundaries)

  ## Example

  ```elixir
  defmodule Exponential do
    @behaviour PrismaticMonteCarlo.Distributions.Behaviours.Statistical

    defstruct [:lambda]

    @impl true
    def pdf(%__MODULE__{lambda: l}, x) when x >= 0, do: l * :math.exp(-l * x)
    def pdf(_, _), do: 0.0

    @impl true
    def cdf(%__MODULE__{lambda: l}, x) when x >= 0, do: 1 - :math.exp(-l * x)
    def cdf(_, _), do: 0.0

    @impl true
    def mean(%__MODULE__{lambda: l}), do: 1 / l

    @impl true
    def variance(%__MODULE__{lambda: l}), do: 1 / (l * l)
  end
  ```
  """

  @typedoc "Distribution struct"
  @type distribution :: struct()

  @typedoc "Point in the distribution's domain"
  @type point :: number()

  @typedoc "Probability in [0, 1]"
  @type probability :: float()

  @typedoc "Moment order"
  @type order :: pos_integer()

  @typedoc "Complex number (for characteristic function)"
  @type complex :: {float(), float()} | float()

  # ============================================================================
  # Required Callbacks
  # ============================================================================

  @doc """
  Probability density function (continuous) or probability mass function (discrete).

  For continuous distributions: f(x) such that P(a < X < b) = integral of f from a to b.
  For discrete distributions: P(X = x).

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - Point at which to evaluate

  ## Returns

  The probability density/mass at x (non-negative).
  """
  @callback pdf(distribution(), point()) :: float()

  @doc """
  Cumulative distribution function.

  F(x) = P(X <= x)

  ## Parameters

  - `distribution` - The distribution struct
  - `x` - Point at which to evaluate

  ## Returns

  The cumulative probability at x (in [0, 1]).
  """
  @callback cdf(distribution(), point()) :: probability()

  @doc """
  Expected value (first moment about origin).

  E[X] = integral of x * f(x) dx (continuous)
       = sum of x * P(X = x) (discrete)

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The mean value of the distribution.
  """
  @callback mean(distribution()) :: float()

  @doc """
  Variance (second central moment).

  Var(X) = E[(X - mu)^2] = E[X^2] - (E[X])^2

  ## Parameters

  - `distribution` - The distribution struct

  ## Returns

  The variance of the distribution (non-negative).
  """
  @callback variance(distribution()) :: float()

  # ============================================================================
  # Optional Callbacks
  # ============================================================================

  @doc """
  Quantile function (inverse CDF).

  Q(p) = inf{x : F(x) >= p}

  ## Parameters

  - `distribution` - The distribution struct
  - `p` - Probability in [0, 1]

  ## Returns

  The quantile value corresponding to probability p.
  """
  @callback quantile(distribution(), probability()) :: point()

  @doc """
  Standard deviation.

  sqrt(Var(X))
  """
  @callback std_dev(distribution()) :: float()

  @doc """
  Skewness (third standardized moment).

  gamma_1 = E[((X - mu) / sigma)^3]
  """
  @callback skewness(distribution()) :: float()

  @doc """
  Excess kurtosis (fourth standardized moment minus 3).

  gamma_2 = E[((X - mu) / sigma)^4] - 3

  Note: Normal distribution has excess kurtosis = 0.
  """
  @callback kurtosis(distribution()) :: float()

  @doc """
  Mode (most likely value).

  argmax f(x)

  Returns nil for distributions without a unique mode.
  """
  @callback mode(distribution()) :: point() | nil

  @doc """
  Median (50th percentile).

  x such that F(x) = 0.5
  """
  @callback median(distribution()) :: point()

  @doc """
  Shannon entropy.

  H(X) = -integral of f(x) * log(f(x)) dx (continuous)
       = -sum of p(x) * log(p(x)) (discrete)
  """
  @callback entropy(distribution()) :: float()

  @doc """
  Support of the distribution.

  The interval [a, b] where f(x) > 0.
  Uses :neg_infinity and :infinity for unbounded support.
  """
  @callback support(distribution()) :: {point() | :neg_infinity, point() | :infinity}

  @doc """
  Raw moment of order k.

  E[X^k]
  """
  @callback moment(distribution(), order()) :: float()

  @doc """
  Central moment of order k.

  E[(X - mu)^k]
  """
  @callback central_moment(distribution(), order()) :: float()

  @doc """
  Moment generating function.

  M(t) = E[e^(tX)]

  Only defined for distributions where this expectation exists.
  """
  @callback mgf(distribution(), t :: float()) :: float() | :undefined

  @doc """
  Characteristic function.

  phi(t) = E[e^(itX)]

  Returns complex number as {real, imaginary} tuple.
  """
  @callback characteristic_fn(distribution(), t :: float()) :: complex()

  @optional_callbacks [
    quantile: 2,
    std_dev: 1,
    skewness: 1,
    kurtosis: 1,
    mode: 1,
    median: 1,
    entropy: 1,
    support: 1,
    moment: 2,
    central_moment: 2,
    mgf: 2,
    characteristic_fn: 2
  ]

  # ============================================================================
  # Default Implementation Helpers
  # ============================================================================

  @doc """
  Default std_dev implementation.
  """
  @spec default_std_dev(module(), distribution()) :: float()
  @doc """
  Executes default std dev.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_std_dev(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_std_dev(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_std_dev(arg_3, arg_3)
    result
  """
  def default_std_dev(module, distribution) do
    :math.sqrt(module.variance(distribution))
  end

  @doc """
  Default quantile implementation using bisection search.

  This is a numerical fallback when closed-form is unavailable.
  """
  @spec default_quantile(module(), distribution(), probability(), keyword()) :: point()
  @doc """
  Executes default quantile.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_quantile(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def default_quantile(module, distribution, p, opts \\ []) do
    tolerance = Keyword.get(opts, :tolerance, 1.0e-10)
    max_iterations = Keyword.get(opts, :max_iterations, 100)

    {lower, upper} = Keyword.get(opts, :bounds, {-1000.0, 1000.0})

    bisect(module, distribution, p, lower, upper, tolerance, max_iterations)
  end

  defp bisect(_module, _distribution, _p, lower, upper, _tolerance, 0) do
    (lower + upper) / 2
  end

  defp bisect(module, distribution, p, lower, upper, tolerance, iterations) do
    mid = (lower + upper) / 2
    cdf_mid = module.cdf(distribution, mid)

    cond do
      abs(cdf_mid - p) < tolerance ->
        mid

      cdf_mid < p ->
        bisect(module, distribution, p, mid, upper, tolerance, iterations - 1)

      true ->
        bisect(module, distribution, p, lower, mid, tolerance, iterations - 1)
    end
  end

  @doc """
  Default central moment implementation using raw moments.
  """
  @spec default_central_moment(module(), distribution(), order()) :: float()
  @doc """
  Executes default central moment.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_central_moment(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_central_moment(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_central_moment(arg_3, arg_3, arg_3)
    result
  """
  def default_central_moment(module, distribution, k) do
    mu = module.mean(distribution)

    # Use binomial expansion: E[(X-mu)^k] = sum C(k,j) * (-mu)^(k-j) * E[X^j]
    0..k
    |> Enum.reduce(0.0, fn j, acc ->
      binomial = binomial_coefficient(k, j)
      raw_moment = module.moment(distribution, j)
      acc + binomial * :math.pow(-mu, k - j) * raw_moment
    end)
  end

  @doc """
  Default skewness implementation.
  """
  @spec default_skewness(module(), distribution()) :: float()
  @doc """
  Executes default skewness.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_skewness(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_skewness(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_skewness(arg_3, arg_3)
    result
  """
  def default_skewness(module, distribution) do
    mu3 = default_central_moment(module, distribution, 3)
    sigma = default_std_dev(module, distribution)
    mu3 / :math.pow(sigma, 3)
  end

  @doc """
  Default kurtosis implementation.
  """
  @spec default_kurtosis(module(), distribution()) :: float()
  @doc """
  Executes default kurtosis.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_kurtosis(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_kurtosis(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.default_kurtosis(arg_3, arg_3)
    result
  """
  def default_kurtosis(module, distribution) do
    mu4 = default_central_moment(module, distribution, 4)
    sigma = default_std_dev(module, distribution)
    mu4 / :math.pow(sigma, 4) - 3
  end

  @doc """
  Numerical entropy estimation using Monte Carlo integration.
  """
  @spec numerical_entropy(module(), distribution(), keyword()) :: float()
  @doc """
  Executes numerical entropy.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.numerical_entropy(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.numerical_entropy(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Statistical.numerical_entropy(arg_3, arg_3, arg_3)
    result
  """
  def numerical_entropy(module, distribution, opts \\ []) do
    samples = Keyword.get(opts, :samples, 10_000)
    {lower, upper} = module.support(distribution)

    # Handle infinite support
    effective_lower = if lower == :neg_infinity, do: -100.0, else: lower
    effective_upper = if upper == :infinity, do: 100.0, else: upper

    # Monte Carlo integration
    sum =
      for _ <- 1..samples, reduce: 0.0 do
        acc ->
          x = effective_lower + :rand.uniform() * (effective_upper - effective_lower)
          pdf_val = module.pdf(distribution, x)

          if pdf_val > 0 do
            acc - pdf_val * :math.log(pdf_val)
          else
            acc
          end
      end

    (effective_upper - effective_lower) * sum / samples
  end

  # Binomial coefficient
  defp binomial_coefficient(n, k) when k < 0 or k > n, do: 0

  defp binomial_coefficient(n, k) do
    k = min(k, n - k)

    1..k
    |> Enum.reduce(1, fn i, acc ->
      acc * (n - i + 1) / i
    end)
    |> round()
  end
end
