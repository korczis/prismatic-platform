defmodule PrismaticCore.MonteCarlo.Distribution do
  @moduledoc """
  # Distribution Behavior

  Defines the standard interface for statistical probability distributions in the
  Prismatic Monte Carlo framework. All distribution implementations must adhere
  to this behavior to ensure consistent API across the platform.

  ## Mathematical Foundation

  A probability distribution is characterized by its probability density function
  (PDF) for continuous distributions or probability mass function (PMF) for
  discrete distributions, along with its cumulative distribution function (CDF).

  ## Required Callbacks

  Every distribution must implement:

  - `sample/1` - Generate a single random sample
  - `sample_n/2` - Generate n random samples (optimized batch)
  - `pdf/2` or `pmf/2` - Probability density/mass function
  - `cdf/2` - Cumulative distribution function
  - `quantile/2` - Inverse CDF (percent point function)
  - `mean/1` - Distribution mean (expected value)
  - `variance/1` - Distribution variance
  - `validate/1` - Parameter validation

  ## Optional Callbacks

  - `log_pdf/2` - Log probability density (for numerical stability)
  - `entropy/1` - Shannon entropy
  - `skewness/1` - Third standardized moment
  - `kurtosis/1` - Fourth standardized moment (excess)
  - `mode/1` - Most likely value
  - `support/1` - Support interval

  ## Usage

      defmodule MyDistribution do
        @behaviour PrismaticCore.MonteCarlo.Distribution
        use PrismaticCore.MonteCarlo.Distribution

        @impl true
        def sample(params), do: # implementation

        @impl true
        def pdf(x, params), do: # implementation

        # ... other callbacks
      end

  ## Example Distribution Struct

      %Normal{
        mean: 0.0,
        std: 1.0
      }

  """

  @typedoc "Distribution parameters as a map or struct"
  @type params :: map() | struct()

  @typedoc "Sample value (float for continuous, integer for discrete)"
  @type sample_value :: number()

  @typedoc "Probability value (0 to 1 for CDF, non-negative for PDF)"
  @type probability :: float()

  @typedoc "Statistical properties map"
  @type statistics :: %{
          mean: float(),
          variance: float(),
          std_dev: float(),
          skewness: float() | nil,
          kurtosis: float() | nil,
          mode: float() | nil,
          entropy: float() | nil
        }

  @typedoc "Distribution support (interval or set)"
  @type support :: {float() | :neg_infinity, float() | :infinity} | [number()]

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, String.t()}

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Generates a single random sample from the distribution.

  ## Parameters

  - `params` - Distribution parameters

  ## Returns

  A random sample from the distribution.

  ## Example

      iex> Normal.sample(%{mean: 0, std: 1})
      0.342...
  """
  @callback sample(params()) :: sample_value()

  @doc """
  Generates n random samples from the distribution.

  Implementations should optimize for batch generation where possible
  (e.g., vectorized operations, precomputed transformations).

  ## Parameters

  - `n` - Number of samples to generate
  - `params` - Distribution parameters

  ## Returns

  List of n random samples.

  ## Example

      iex> Normal.sample_n(1000, %{mean: 0, std: 1})
      [0.342, -1.23, ...]
  """
  @callback sample_n(non_neg_integer(), params()) :: [sample_value()]

  @doc """
  Computes the probability density function (PDF) at point x.

  For continuous distributions, this is the probability density.
  For discrete distributions, implement `pmf/2` instead.

  ## Mathematical Definition

  For a continuous random variable X with PDF f(x):

  $$f(x) = \\frac{d}{dx} F(x)$$

  where F(x) is the CDF.

  ## Parameters

  - `x` - Point at which to evaluate the PDF
  - `params` - Distribution parameters

  ## Returns

  The probability density at x (non-negative float).

  ## Example

      iex> Normal.pdf(0, %{mean: 0, std: 1})
      0.3989422804014327
  """
  @callback pdf(sample_value(), params()) :: probability()

  @doc """
  Computes the cumulative distribution function (CDF) at point x.

  ## Mathematical Definition

  $$F(x) = P(X \\leq x) = \\int_{-\\infty}^{x} f(t) dt$$

  ## Parameters

  - `x` - Point at which to evaluate the CDF
  - `params` - Distribution parameters

  ## Returns

  The probability P(X <= x), a value in [0, 1].

  ## Example

      iex> Normal.cdf(0, %{mean: 0, std: 1})
      0.5
  """
  @callback cdf(sample_value(), params()) :: probability()

  @doc """
  Computes the quantile (inverse CDF) at probability p.

  Also known as the percent point function (REDACTED) or inverse CDF.

  ## Mathematical Definition

  $$Q(p) = F^{-1}(p) = \\inf\\{x : F(x) \\geq p\\}$$

  ## Parameters

  - `p` - Probability value in [0, 1]
  - `params` - Distribution parameters

  ## Returns

  The value x such that CDF(x) = p.

  ## Example

      iex> Normal.quantile(0.975, %{mean: 0, std: 1})
      1.959963984540054
  """
  @callback quantile(probability(), params()) :: sample_value()

  @doc """
  Computes the mean (expected value) of the distribution.

  ## Mathematical Definition

  $$\\mu = E[X] = \\int_{-\\infty}^{\\infty} x f(x) dx$$

  ## Parameters

  - `params` - Distribution parameters

  ## Returns

  The expected value of the distribution.
  """
  @callback mean(params()) :: float()

  @doc """
  Computes the variance of the distribution.

  ## Mathematical Definition

  $$\\sigma^2 = Var(X) = E[(X - \\mu)^2] = E[X^2] - (E[X])^2$$

  ## Parameters

  - `params` - Distribution parameters

  ## Returns

  The variance of the distribution.
  """
  @callback variance(params()) :: float()

  @doc """
  Validates the distribution parameters.

  ## Parameters

  - `params` - Distribution parameters to validate

  ## Returns

  - `:ok` if parameters are valid
  - `{:error, reason}` if parameters are invalid
  """
  @callback validate(params()) :: validation_result()

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Computes the log probability density function.

  More numerically stable than `log(pdf(x))` for extreme values.
  """
  @callback log_pdf(sample_value(), params()) :: float()

  @doc """
  Computes the probability mass function for discrete distributions.

  Use this instead of `pdf/2` for discrete distributions.
  """
  @callback pmf(sample_value(), params()) :: probability()

  @doc """
  Computes the Shannon entropy of the distribution.

  ## Mathematical Definition

  $$H(X) = -E[\\log f(X)] = -\\int f(x) \\log f(x) dx$$
  """
  @callback entropy(params()) :: float()

  @doc """
  Computes the skewness (third standardized moment).

  ## Mathematical Definition

  $$\\gamma_1 = E\\left[\\left(\\frac{X - \\mu}{\\sigma}\\right)^3\\right]$$
  """
  @callback skewness(params()) :: float()

  @doc """
  Computes the excess kurtosis (fourth standardized moment minus 3).

  ## Mathematical Definition

  $$\\gamma_2 = E\\left[\\left(\\frac{X - \\mu}{\\sigma}\\right)^4\\right] - 3$$
  """
  @callback kurtosis(params()) :: float()

  @doc """
  Returns the mode (most likely value) of the distribution.
  """
  @callback mode(params()) :: sample_value() | [sample_value()]

  @doc """
  Returns the support of the distribution.

  ## Returns

  A tuple `{lower, upper}` for continuous distributions or a list for discrete.
  Use `:neg_infinity` and `:infinity` for unbounded support.
  """
  @callback support(params()) :: support()

  @optional_callbacks [
    log_pdf: 2,
    pmf: 2,
    entropy: 1,
    skewness: 1,
    kurtosis: 1,
    mode: 1,
    support: 1
  ]

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Provides default implementations and utilities for distribution modules.

  ## Usage

      defmodule MyDistribution do
        use PrismaticCore.MonteCarlo.Distribution

        # Now has access to:
        # - Default log_pdf implementation
        # - Default sample_n implementation
        # - statistics/1 helper
        # - Common mathematical constants
      end
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticCore.MonteCarlo.Distribution

      # Import common mathematical functions
      import :math, only: [pi: 0, sqrt: 1, log: 1, exp: 1, pow: 2, erf: 1]

      # Constants
      @sqrt_2 :math.sqrt(2)
      @sqrt_2pi :math.sqrt(2 * :math.pi())
      @log_sqrt_2pi :math.log(:math.sqrt(2 * :math.pi()))
      @euler_gamma 0.5772156649015329

      # Default implementations

      @doc """
      Default log_pdf implementation using log(pdf(x)).
      Override for better numerical stability.
      """
      def log_pdf(x, params) do
        pdf_val = pdf(x, params)
        if pdf_val > 0, do: :math.log(pdf_val), else: :neg_infinity
      end

      @doc """
      Default sample_n implementation using repeated sampling.
      Override for optimized batch generation.
      """
      def sample_n(n, params) when is_integer(n) and n >= 0 do
        for _ <- 1..n, do: sample(params)
      end

      @doc """
      Computes comprehensive statistical properties.
      """
      def statistics(params) do
        base = %{
          mean: mean(params),
          variance: variance(params),
          std_dev: :math.sqrt(variance(params))
        }

        # Add optional statistics if implemented
        base
        |> maybe_add(:skewness, params)
        |> maybe_add(:kurtosis, params)
        |> maybe_add(:mode, params)
        |> maybe_add(:entropy, params)
      end

      defp maybe_add(stats, key, params) do
        try do
          Map.put(stats, key, apply(__MODULE__, key, [params]))
        rescue
          _ -> Map.put(stats, key, nil)
        end
      end

      # Allow overriding
      defoverridable log_pdf: 2, sample_n: 2
    end
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  @doc """
  Standard normal CDF using error function approximation.

  ## Mathematical Definition

  $$\\Phi(x) = \\frac{1}{2}\\left[1 + \\text{erf}\\left(\\frac{x}{\\sqrt{2}}\\right)\\right]$$
  """
  @spec standard_normal_cdf(float()) :: float()
  @doc """
  Executes standard normal cdf.

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_cdf(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_cdf(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_cdf(arg_3)
    result
  """
  def standard_normal_cdf(x) do
    0.5 * (1 + :math.erf(x / :math.sqrt(2)))
  end

  @doc """
  Standard normal quantile (inverse CDF) using rational approximation.

  Uses the Abramowitz and Stegun approximation for high accuracy.
  """
  @spec standard_normal_quantile(float()) :: float()
  @doc """
  Executes standard normal quantile.

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_quantile(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_quantile(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.standard_normal_quantile(arg_3)
    result
  """
  def standard_normal_quantile(p) when p > 0 and p < 1 do
    # Use reflection for p > 0.5
    if p > 0.5 do
      -standard_normal_quantile(1 - p)
    else
      # Rational approximation coefficients
      a = [
        -3.969683028665376e1,
        2.209460984245205e2,
        -2.759285104469687e2,
        1.383577518672690e2,
        -3.066479806614716e1,
        2.506628277459239e0
      ]

      b = [
        -5.447609879822406e1,
        1.615858368580409e2,
        -1.556989798598866e2,
        6.680131188771972e1,
        -1.328068155288572e1
      ]

      c = [
        -7.784894002430293e-3,
        -3.223964580411365e-1,
        -2.400758277161838e0,
        -2.549732539343734e0,
        4.374664141464968e0,
        2.938163982698783e0
      ]

      d = [
        7.784695709041462e-3,
        3.224671290700398e-1,
        2.445134137142996e0,
        3.754408661907416e0
      ]

      p_low = 0.02425
      p_high = 1 - p_low

      cond do
        p < p_low ->
          # Lower tail
          q = :math.sqrt(-2 * :math.log(p))

          (((((Enum.at(c, 0) * q + Enum.at(c, 1)) * q + Enum.at(c, 2)) * q + Enum.at(c, 3)) * q +
              Enum.at(c, 4)) * q + Enum.at(c, 5)) /
            ((((Enum.at(d, 0) * q + Enum.at(d, 1)) * q + Enum.at(d, 2)) * q + Enum.at(d, 3)) * q +
               1)

        p <= p_high ->
          # Central region
          q = p - 0.5
          r = q * q

          (((((Enum.at(a, 0) * r + Enum.at(a, 1)) * r + Enum.at(a, 2)) * r + Enum.at(a, 3)) * r +
              Enum.at(a, 4)) * r + Enum.at(a, 5)) *
            q /
            (((((Enum.at(b, 0) * r + Enum.at(b, 1)) * r + Enum.at(b, 2)) * r + Enum.at(b, 3)) * r +
                Enum.at(b, 4)) * r + 1)

        true ->
          # Upper tail (should be handled by reflection above)
          -standard_normal_quantile(1 - p)
      end
    end
  end

  def standard_normal_quantile(p) when p == 0.0, do: :neg_infinity
  def standard_normal_quantile(p) when p == 1.0, do: :infinity

  @doc """
  Gamma function using Lanczos approximation.

  Accurate to about 15 significant digits.
  """
  @spec gamma(float()) :: float()
  @doc """
  Executes gamma.

    iex> PrismaticCore.MonteCarlo.Distribution.gamma(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.gamma(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.gamma(arg_3)
    result
  """
  def gamma(x) when x > 0 do
    lanczos_gamma(x)
  end

  def gamma(x) when x < 0 do
    # Reflection formula: Gamma(x) * Gamma(1-x) = pi / sin(pi*x)
    :math.pi() / (:math.sin(:math.pi() * x) * lanczos_gamma(1 - x))
  end

  defp lanczos_gamma(x) do
    # Lanczos coefficients for g=7, n=9
    g = 7
    n = 9

    coeffs = [
      0.99999999999980993,
      676.5203681218851,
      -1259.1392167224028,
      771.32342877765313,
      -176.61502916214059,
      12.507343278686905,
      -0.13857109526572012,
      9.9843695780195716e-6,
      1.5056327351493116e-7
    ]

    if x < 0.5 do
      :math.pi() / (:math.sin(:math.pi() * x) * lanczos_gamma(1 - x))
    else
      x = x - 1
      y = Enum.at(coeffs, 0)

      y =
        Enum.reduce(1..(n - 1), y, fn i, acc ->
          acc + Enum.at(coeffs, i) / (x + i)
        end)

      t = x + g + 0.5
      :math.sqrt(2 * :math.pi()) * :math.pow(t, x + 0.5) * :math.exp(-t) * y
    end
  end

  @doc """
  Log gamma function for numerical stability.
  """
  @spec log_gamma(float()) :: float()
  @doc """
  Executes log gamma.

    iex> PrismaticCore.MonteCarlo.Distribution.log_gamma(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.log_gamma(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.log_gamma(arg_3)
    result
  """
  def log_gamma(x) when x > 0 do
    :math.log(gamma(x))
  end

  @doc """
  Beta function: B(a,b) = Gamma(a) * Gamma(b) / Gamma(a+b)
  """
  @spec beta(float(), float()) :: float()
  @doc """
  Executes beta.

    iex> PrismaticCore.MonteCarlo.Distribution.beta(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.beta(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.beta(arg_3, arg_3)
    result
  """
  def beta(a, b) when a > 0 and b > 0 do
    gamma(a) * gamma(b) / gamma(a + b)
  end

  @doc """
  Log beta function for numerical stability.
  """
  @spec log_beta(float(), float()) :: float()
  @doc """
  Executes log beta.

    iex> PrismaticCore.MonteCarlo.Distribution.log_beta(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.log_beta(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.log_beta(arg_3, arg_3)
    result
  """
  def log_beta(a, b) when a > 0 and b > 0 do
    log_gamma(a) + log_gamma(b) - log_gamma(a + b)
  end

  @doc """
  Incomplete beta function ratio using continued fraction.

  I_x(a,b) = B(x;a,b) / B(a,b)
  """
  @spec incomplete_beta(float(), float(), float()) :: float()
  @doc """
  Executes incomplete beta.

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_beta(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_beta(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_beta(arg_3, arg_3, arg_3)
    result
  """
  def incomplete_beta(x, a, b) when x >= 0 and x <= 1 and a > 0 and b > 0 do
    cond do
      x == 0 -> 0.0
      x == 1 -> 1.0
      x < (a + 1) / (a + b + 2) -> beta_cf(x, a, b) * :math.pow(x, a) * :math.pow(1 - x, b) / (a * beta(a, b))
      true -> 1 - incomplete_beta(1 - x, b, a)
    end
  end

  defp beta_cf(x, a, b) do
    # Lentz's algorithm for continued fraction
    max_iterations = 100
    epsilon = 1.0e-14

    qab = a + b
    qap = a + 1
    qam = a - 1

    c = 1.0
    d = 1 - qab * x / qap
    d = if abs(d) < epsilon, do: epsilon, else: d
    d = 1 / d
    h = d

    Enum.reduce_while(1..max_iterations, {c, d, h}, fn m, {c, d, h} ->
      m2 = 2 * m

      # Even step
      aa = m * (b - m) * x / ((qam + m2) * (a + m2))
      d = 1 + aa * d
      d = if abs(d) < epsilon, do: epsilon, else: d
      c = 1 + aa / c
      c = if abs(c) < epsilon, do: epsilon, else: c
      d = 1 / d
      h = h * d * c

      # Odd step
      aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2))
      d = 1 + aa * d
      d = if abs(d) < epsilon, do: epsilon, else: d
      c = 1 + aa / c
      c = if abs(c) < epsilon, do: epsilon, else: c
      d = 1 / d
      del = d * c
      h = h * del

      if abs(del - 1) < epsilon do
        {:halt, {c, d, h}}
      else
        {:cont, {c, d, h}}
      end
    end)
    |> elem(2)
  end

  @doc """
  Incomplete gamma function ratio P(a,x) = gamma(a,x) / Gamma(a)
  """
  @spec incomplete_gamma(float(), float()) :: float()
  @doc """
  Executes incomplete gamma.

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_gamma(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_gamma(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distribution.incomplete_gamma(arg_3, arg_3)
    result
  """
  def incomplete_gamma(a, x) when a > 0 and x >= 0 do
    cond do
      x == 0 -> 0.0
      x < a + 1 -> gamma_series(a, x)
      true -> 1 - gamma_cf(a, x)
    end
  end

  defp gamma_series(a, x) do
    max_iterations = 100
    epsilon = 1.0e-14

    ap = a
    sum = 1 / a
    del = sum

    result =
      Enum.reduce_while(1..max_iterations, {ap, sum, del}, fn _, {ap, sum, del} ->
        ap = ap + 1
        del = del * x / ap
        sum = sum + del

        if abs(del) < abs(sum) * epsilon do
          {:halt, {ap, sum, del}}
        else
          {:cont, {ap, sum, del}}
        end
      end)

    sum = elem(result, 1)
    sum * :math.exp(-x + a * :math.log(x) - log_gamma(a))
  end

  defp gamma_cf(a, x) do
    max_iterations = 100
    epsilon = 1.0e-14

    b = x + 1 - a
    c = 1 / epsilon
    d = 1 / b
    h = d

    result =
      Enum.reduce_while(1..max_iterations, {b, c, d, h}, fn i, {b, c, d, h} ->
        an = -i * (i - a)
        b = b + 2
        d = an * d + b
        d = if abs(d) < epsilon, do: epsilon, else: d
        c = b + an / c
        c = if abs(c) < epsilon, do: epsilon, else: c
        d = 1 / d
        del = d * c
        h = h * del

        if abs(del - 1) < epsilon do
          {:halt, {b, c, d, h}}
        else
          {:cont, {b, c, d, h}}
        end
      end)

    h = elem(result, 3)
    :math.exp(-x + a * :math.log(x) - log_gamma(a)) * h
  end
end
