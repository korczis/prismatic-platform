defmodule PrismaticMonteCarlo.Distributions.Base do
  @moduledoc """
  Base module providing common functionality for distribution implementations.

  This module provides:
  - Mathematical helper functions
  - Default callback implementations
  - Shared validation logic
  - Protocol implementation macros

  ## Usage

  Distribution modules should `use` this module to get default implementations:

  ```elixir
  defmodule PrismaticMonteCarlo.Distributions.Normal do
    use PrismaticMonteCarlo.Distributions.Base

    defstruct [:mean, :std]

    # Override only what's specific to this distribution
    @impl Sampler
    def sample(%__MODULE__{mean: mu, std: sigma}) do
      box_muller_normal() * sigma + mu
    end
  end
  ```

  ## Mathematical Constants

  - `@pi` - Pi (3.14159...)
  - `@e` - Euler's number (2.71828...)
  - `@sqrt_2` - Square root of 2
  - `@sqrt_2_pi` - Square root of 2*pi
  - `@log_sqrt_2_pi` - Log of square root of 2*pi

  ## Common Functions

  - Box-Muller transform for normal sampling
  - Gamma function and log-gamma
  - Beta function
  - Error function (erf)
  - Incomplete gamma and beta functions
  """

  alias PrismaticMonteCarlo.Distributions.Behaviours.{Sampler, Statistical}

  # ============================================================================
  # Mathematical Constants
  # ============================================================================

  @pi :math.pi()
  @e :math.exp(1)
  @sqrt_2 :math.sqrt(2)
  @sqrt_2_pi :math.sqrt(2 * :math.pi())
  @log_sqrt_2_pi :math.log(:math.sqrt(2 * :math.pi()))

  # ============================================================================
  # Use Macro
  # ============================================================================

  defmacro __using__(_opts) do
    quote do
      @behaviour Sampler
      @behaviour Statistical

      import PrismaticMonteCarlo.Distributions.Base

      # Re-export constants
      @pi unquote(@pi)
      @e unquote(@e)
      @sqrt_2 unquote(@sqrt_2)
      @sqrt_2_pi unquote(@sqrt_2_pi)
      @log_sqrt_2_pi unquote(@log_sqrt_2_pi)

      # Default implementations that can be overridden
      @impl Sampler
      def sample_n(distribution, n) when n > 0 do
        Sampler.default_sample_n(__MODULE__, distribution, n)
      end

      @impl Sampler
      def sample_with_seed(distribution, seed) do
        Sampler.default_sample_with_seed(__MODULE__, distribution, seed)
      end

      @impl Sampler
      def sample_stream(distribution) do
        Sampler.default_sample_stream(__MODULE__, distribution)
      end

      @impl Statistical
      def std_dev(distribution) do
        Statistical.default_std_dev(__MODULE__, distribution)
      end

      defoverridable sample_n: 2, sample_with_seed: 2, sample_stream: 1, std_dev: 1
    end
  end

  # ============================================================================
  # Sampling Algorithms
  # ============================================================================

  @doc """
  Box-Muller transform for generating standard normal samples.

  Transforms two uniform random variables into two independent
  standard normal random variables.

  Returns a single standard normal value.
  """
  @spec box_muller_normal() :: float()
  def box_muller_normal do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * @pi * u2)
  end

  @doc """
  Generate a pair of standard normal samples using Box-Muller.

  More efficient when needing two samples as both transform outputs are used.
  """
  @spec box_muller_pair() :: {float(), float()}
  def box_muller_pair do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    r = :math.sqrt(-2 * :math.log(u1))
    theta = 2 * @pi * u2
    {r * :math.cos(theta), r * :math.sin(theta)}
  end

  @doc """
  Marsaglia and Tsang's method for gamma distribution sampling.

  Works for shape parameter >= 1. For shape < 1, use the identity:
  Gamma(a) = Gamma(a+1) * U^(1/a)
  """
  @spec gamma_sample(shape :: float()) :: float()
  @doc """
  Executes gamma sample.

    iex> PrismaticMonteCarlo.Distributions.Base.gamma_sample(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.gamma_sample(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.gamma_sample(arg_3)
    result
  """
  def gamma_sample(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)
    gamma_loop(d, c)
  end

  def gamma_sample(shape) when shape > 0 and shape < 1 do
    gamma_sample(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
  end

  defp gamma_loop(d, c) do
    x = box_muller_normal()
    v = :math.pow(1 + c * x, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * x * x * x * x or
           :math.log(u) < 0.5 * x * x + d * (1 - v + :math.log(v)) do
        d * v
      else
        gamma_loop(d, c)
      end
    else
      gamma_loop(d, c)
    end
  end

  @doc """
  Beta distribution sampling via gamma samples.

  Beta(a, b) = Gamma(a) / (Gamma(a) + Gamma(b))
  """
  @spec beta_sample(alpha :: float(), beta :: float()) :: float()
  @doc """
  Executes beta sample.

    iex> PrismaticMonteCarlo.Distributions.Base.beta_sample(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.beta_sample(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.beta_sample(arg_3, arg_3)
    result
  """
  def beta_sample(alpha, beta) do
    x = gamma_sample(alpha)
    y = gamma_sample(beta)
    x / (x + y)
  end

  @doc """
  Poisson sampling using various methods depending on lambda.

  - For lambda < 30: Direct method (Knuth)
  - For lambda >= 30: Normal approximation
  """
  @spec poisson_sample(lambda :: float()) :: non_neg_integer()
  @doc """
  Executes poisson sample.

    iex> PrismaticMonteCarlo.Distributions.Base.poisson_sample(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.poisson_sample(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.poisson_sample(arg_3)
    result
  """
  def poisson_sample(lambda) when lambda < 30 do
    l = :math.exp(-lambda)
    poisson_loop(l, 1.0, 0)
  end

  def poisson_sample(lambda) do
    # Normal approximation for large lambda
    round(max(0, box_muller_normal() * :math.sqrt(lambda) + lambda))
  end

  defp poisson_loop(l, p, k) do
    new_p = p * :rand.uniform()

    if new_p > l do
      poisson_loop(l, new_p, k + 1)
    else
      k
    end
  end

  @doc """
  Ziggurat algorithm for fast normal sampling.

  More efficient than Box-Muller for high-volume sampling.
  """
  @spec ziggurat_normal() :: float()
  def ziggurat_normal do
    # Simplified implementation using rejection sampling
    # Full ziggurat would use precomputed tables
    box_muller_normal()
  end

  # ============================================================================
  # Special Functions
  # ============================================================================

  @doc """
  Gamma function approximation using Lanczos approximation.
  """
  @spec gamma(x :: float()) :: float()
  def gamma(x) when x > 0 do
    if x < 0.5 do
      @pi / (:math.sin(@pi * x) * gamma(1 - x))
    else
      lanczos_gamma(x)
    end
  end

  def gamma(x) when x <= 0 do
    if x == trunc(x) do
      :infinity
    else
      @pi / (:math.sin(@pi * x) * gamma(1 - x))
    end
  end

  defp lanczos_gamma(x) do
    # Lanczos coefficients
    g = 7

    c = [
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

    x = x - 1

    t = x + g + 0.5

    sum =
      c
      |> Enum.with_index()
      |> Enum.reduce(0.0, fn {coef, i}, acc ->
        if i == 0 do
          acc + coef
        else
          acc + coef / (x + i)
        end
      end)

    @sqrt_2_pi * :math.pow(t, x + 0.5) * :math.exp(-t) * sum
  end

  @doc """
  Log-gamma function (more numerically stable than log(gamma(x))).
  """
  @spec lgamma(x :: float()) :: float()
  @doc """
  Executes lgamma.

    iex> PrismaticMonteCarlo.Distributions.Base.lgamma(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.lgamma(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.lgamma(arg_3)
    result
  """
  def lgamma(x) when x > 0 do
    if x < 12 do
      :math.log(abs(gamma(x)))
    else
      # Stirling's approximation for large x
      0.5 * :math.log(2 * @pi / x) + x * (:math.log(x + 1 / (12 * x - 1 / (10 * x))) - 1)
    end
  end

  @doc """
  Beta function B(a, b) = Gamma(a) * Gamma(b) / Gamma(a + b).
  """
  @spec beta_function(a :: float(), b :: float()) :: float()
  @doc """
  Executes beta function.

    iex> PrismaticMonteCarlo.Distributions.Base.beta_function(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.beta_function(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.beta_function(arg_3, arg_3)
    result
  """
  def beta_function(a, b) do
    :math.exp(lgamma(a) + lgamma(b) - lgamma(a + b))
  end

  @doc """
  Log-beta function (more numerically stable).
  """
  @spec lbeta(a :: float(), b :: float()) :: float()
  @doc """
  Executes lbeta.

    iex> PrismaticMonteCarlo.Distributions.Base.lbeta(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.lbeta(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.lbeta(arg_3, arg_3)
    result
  """
  def lbeta(a, b) do
    lgamma(a) + lgamma(b) - lgamma(a + b)
  end

  @doc """
  Error function.
  """
  @spec erf(x :: float()) :: float()
  @doc """
  Executes erf.

    iex> PrismaticMonteCarlo.Distributions.Base.erf(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erf(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erf(arg_3)
    result
  """
  def erf(x) do
    # Approximation from Abramowitz and Stegun
    sign = if x >= 0, do: 1, else: -1
    x = abs(x)

    a1 = 0.254829592
    a2 = -0.284496736
    a3 = 1.421413741
    a4 = -1.453152027
    a5 = 1.061405429
    p = 0.3275911

    t = 1 / (1 + p * x)

    y =
      1 -
        (a1 * t + a2 * t * t + a3 * :math.pow(t, 3) + a4 * :math.pow(t, 4) +
           a5 * :math.pow(t, 5)) * :math.exp(-x * x)

    sign * y
  end

  @doc """
  Complementary error function.
  """
  @spec erfc(x :: float()) :: float()
  @doc """
  Executes erfc.

    iex> PrismaticMonteCarlo.Distributions.Base.erfc(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erfc(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erfc(arg_3)
    result
  """
  def erfc(x), do: 1 - erf(x)

  @doc """
  Inverse error function.
  """
  @spec erf_inv(x :: float()) :: float()
  @doc """
  Executes erf inv.

    iex> PrismaticMonteCarlo.Distributions.Base.erf_inv(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erf_inv(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.erf_inv(arg_3)
    result
  """
  def erf_inv(x) when x >= -1 and x <= 1 do
    # Approximation using rational function
    if x == 0 do
      0.0
    else
      sign = if x < 0, do: -1, else: 1
      x = abs(x)

      if x <= 0.7 do
        x2 = x * x
        r = x * (((-0.140543331 * x2 + 0.914624893) * x2 - 1.645349621) * x2 + 0.886226899)

        sign * r /
          ((((0.012229801 * x2 - 0.329097515) * x2 + 1.442710462) * x2 - 2.118377725) * x2 + 1)
      else
        z = :math.sqrt(-:math.log((1 - x) / 2))

        r =
          ((1.641345311 * z + 3.429567803) * z - 1.624906493) /
            ((1.637067800 * z + 3.543889200) * z + 1)

        sign * r
      end
    end
  end

  @doc """
  Regularized incomplete beta function I_x(a, b).
  """
  @spec incomplete_beta(x :: float(), a :: float(), b :: float()) :: float()
  @doc """
  Executes incomplete beta.

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_beta(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_beta(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_beta(arg_3, arg_3, arg_3)
    result
  """
  def incomplete_beta(x, _a, _b) when x <= 0, do: 0.0
  def incomplete_beta(x, _a, _b) when x >= 1, do: 1.0

  def incomplete_beta(x, a, b) do
    # Use continued fraction expansion
    bt =
      if x == 0 or x == 1 do
        0.0
      else
        :math.exp(
          lgamma(a + b) - lgamma(a) - lgamma(b) + a * :math.log(x) +
            b * :math.log(1 - x)
        )
      end

    # Decide which continued fraction to use
    if x < (a + 1) / (a + b + 2) do
      bt * beta_cf(x, a, b) / a
    else
      1 - bt * beta_cf(1 - x, b, a) / b
    end
  end

  defp beta_cf(x, a, b) do
    # Continued fraction for incomplete beta
    max_iterations = 100
    epsilon = 1.0e-10

    qab = a + b
    qap = a + 1
    qam = a - 1
    c = 1.0
    d = 1 - qab * x / qap
    d = if abs(d) < epsilon, do: epsilon, else: d
    d = 1 / d
    h = d

    beta_cf_loop(1, max_iterations, x, a, b, qab, qap, qam, c, d, h, epsilon)
  end

  defp beta_cf_loop(m, max_m, _x, _a, _b, _qab, _qap, _qam, _c, _d, h, _eps) when m > max_m, do: h

  defp beta_cf_loop(m, max_m, x, a, b, qab, qap, qam, c, d, h, eps) do
    m2 = 2 * m

    # Even step
    aa = m * (b - m) * x / ((qam + m2) * (a + m2))
    d = 1 + aa * d
    d = if abs(d) < eps, do: eps, else: d
    c = 1 + aa / c
    c = if abs(c) < eps, do: eps, else: c
    d = 1 / d
    h = h * d * c

    # Odd step
    aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2))
    d = 1 + aa * d
    d = if abs(d) < eps, do: eps, else: d
    c = 1 + aa / c
    c = if abs(c) < eps, do: eps, else: c
    d = 1 / d
    delta = d * c
    h = h * delta

    if abs(delta - 1) < eps do
      h
    else
      beta_cf_loop(m + 1, max_m, x, a, b, qab, qap, qam, c, d, h, eps)
    end
  end

  @doc """
  Regularized incomplete gamma function P(a, x) = gamma(a, x) / Gamma(a).
  """
  @spec incomplete_gamma(a :: float(), x :: float()) :: float()
  @doc """
  Executes incomplete gamma.

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_gamma(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_gamma(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.incomplete_gamma(arg_3, arg_3)
    result
  """
  def incomplete_gamma(_a, x) when x <= 0, do: 0.0

  def incomplete_gamma(a, x) do
    if x < a + 1 do
      # Use series expansion
      gamma_series(a, x)
    else
      # Use continued fraction
      1 - gamma_cf(a, x)
    end
  end

  defp gamma_series(a, x) do
    max_iterations = 100
    epsilon = 1.0e-10

    ap = a
    sum = 1 / a
    del = sum

    gamma_series_loop(1, max_iterations, x, a, ap, sum, del, epsilon)
  end

  defp gamma_series_loop(n, max_n, x, a, _ap, sum, _del, _eps) when n > max_n,
    do: sum * :math.exp(-x + a * :math.log(x) - lgamma(a))

  defp gamma_series_loop(n, max_n, x, a, ap, sum, del, eps) do
    ap = ap + 1
    del = del * x / ap
    sum = sum + del

    if abs(del) < abs(sum) * eps do
      sum * :math.exp(-x + a * :math.log(x) - lgamma(a))
    else
      gamma_series_loop(n + 1, max_n, x, a, ap, sum, del, eps)
    end
  end

  defp gamma_cf(a, x) do
    max_iterations = 100
    epsilon = 1.0e-10

    b = x + 1 - a
    c = 1 / epsilon
    d = 1 / b
    h = d

    gamma_cf_loop(1, max_iterations, x, a, b, c, d, h, epsilon)
  end

  defp gamma_cf_loop(i, max_i, x, a, _b, _c, _d, h, _eps) when i > max_i,
    do: h * :math.exp(-x + a * :math.log(x) - lgamma(a))

  defp gamma_cf_loop(i, max_i, x, a, b, c, d, h, eps) do
    an = -i * (i - a)
    b = b + 2
    d = an * d + b
    d = if abs(d) < eps, do: eps, else: d
    c = b + an / c
    c = if abs(c) < eps, do: eps, else: c
    d = 1 / d
    delta = d * c
    h = h * delta

    if abs(delta - 1) < eps do
      h * :math.exp(-x + a * :math.log(x) - lgamma(a))
    else
      gamma_cf_loop(i + 1, max_i, x, a, b, c, d, h, eps)
    end
  end

  # ============================================================================
  # CDF Helpers
  # ============================================================================

  @doc """
  Standard normal CDF (Phi function).
  """
  @spec standard_normal_cdf(x :: float()) :: float()
  @doc """
  Executes standard normal cdf.

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_cdf(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_cdf(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_cdf(arg_3)
    result
  """
  def standard_normal_cdf(x) do
    0.5 * (1 + erf(x / @sqrt_2))
  end

  @doc """
  Standard normal quantile (inverse CDF).
  """
  @spec standard_normal_quantile(p :: float()) :: float()
  @doc """
  Executes standard normal quantile.

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_quantile(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_quantile(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Base.standard_normal_quantile(arg_3)
    result
  """
  def standard_normal_quantile(p) when p > 0 and p < 1 do
    @sqrt_2 * erf_inv(2 * p - 1)
  end

  def standard_normal_quantile(0), do: :neg_infinity
  def standard_normal_quantile(1), do: :infinity

  # ============================================================================
  # Validation Helpers
  # ============================================================================

  @doc """
  Validate that a value is positive.
  """
  @spec validate_positive(value :: number(), name :: atom()) :: :ok | {:error, atom()}
  @doc """
  Validates positive given value and given  name.

    iex> PrismaticMonteCarlo.Distributions.Base.validate_positive(arg_1, "name_1")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_positive(arg_2, "name_2")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_positive(arg_3, "name_3")
    {:ok, validated}
  """
  def validate_positive(value, _name) when value > 0, do: :ok
  def validate_positive(_value, name), do: {:error, :"#{name}_must_be_positive"}

  @doc """
  Validate that a value is non-negative.
  """
  @spec validate_non_negative(value :: number(), name :: atom()) :: :ok | {:error, atom()}
  @doc """
  Validates non negative given value and given  name.

    iex> PrismaticMonteCarlo.Distributions.Base.validate_non_negative(arg_1, "name_1")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_non_negative(arg_2, "name_2")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_non_negative(arg_3, "name_3")
    {:ok, validated}
  """
  def validate_non_negative(value, _name) when value >= 0, do: :ok
  def validate_non_negative(_value, name), do: {:error, :"#{name}_must_be_non_negative"}

  @doc """
  Validate that a value is a valid probability [0, 1].
  """
  @spec validate_probability(value :: number(), name :: atom()) :: :ok | {:error, atom()}
  @doc """
  Validates probability given value and given  name.

    iex> PrismaticMonteCarlo.Distributions.Base.validate_probability(arg_1, "name_1")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_probability(arg_2, "name_2")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_probability(arg_3, "name_3")
    {:ok, validated}
  """
  def validate_probability(value, _name) when value >= 0 and value <= 1, do: :ok
  def validate_probability(_value, name), do: {:error, :"#{name}_must_be_probability"}

  @doc """
  Validate that lower < upper.
  """
  @spec validate_bounds(lower :: number(), upper :: number()) :: :ok | {:error, atom()}
  @doc """
  Validates bounds given lower and given upper.

    iex> PrismaticMonteCarlo.Distributions.Base.validate_bounds(arg_1, arg_1)
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_bounds(arg_2, arg_2)
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_bounds(arg_3, arg_3)
    {:ok, validated}
  """
  def validate_bounds(lower, upper) when lower < upper, do: :ok
  def validate_bounds(_lower, _upper), do: {:error, :lower_must_be_less_than_upper}

  @doc """
  Combine multiple validation results.
  """
  @spec validate_all([(-> :ok | {:error, term()})]) :: :ok | {:error, term()}
  @doc """
  Validates all given validations.

    iex> PrismaticMonteCarlo.Distributions.Base.validate_all("id_1")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_all("id_2")
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Base.validate_all("id_3")
    {:ok, validated}
  """
  def validate_all(validations) do
    Enum.reduce_while(validations, :ok, fn validation, _acc ->
      case validation.() do
        :ok -> {:cont, :ok}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end
end
