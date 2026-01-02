defmodule PrismaticCore.MonteCarlo.Distributions.Beta do
  @moduledoc """
  # Beta Distribution

  The beta distribution is a continuous probability distribution defined on [0, 1],
  commonly used as a prior distribution for probabilities in Bayesian inference.

  ## Mathematical Definition

  The probability density function (PDF) is:

  $$f(x; \\alpha, \\beta) = \\frac{x^{\\alpha-1}(1-x)^{\\beta-1}}{B(\\alpha, \\beta)}$$

  where $B(\\alpha, \\beta) = \\frac{\\Gamma(\\alpha)\\Gamma(\\beta)}{\\Gamma(\\alpha+\\beta)}$
  is the beta function.

  ## Parameters

  - `alpha` ($\\alpha$): First shape parameter, must be > 0. Default: 2.0
  - `beta` ($\\beta$): Second shape parameter, must be > 0. Default: 2.0

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $\\frac{\\alpha}{\\alpha + \\beta}$ |
  | Variance | $\\frac{\\alpha\\beta}{(\\alpha+\\beta)^2(\\alpha+\\beta+1)}$ |
  | Mode | $\\frac{\\alpha-1}{\\alpha+\\beta-2}$ (for $\\alpha, \\beta > 1$) |
  | Support | $[0, 1]$ |

  ## Special Cases

  - $\\alpha = \\beta = 1$: Uniform distribution on [0, 1]
  - $\\alpha = \\beta$: Symmetric distribution
  - $\\alpha < 1, \\beta < 1$: U-shaped distribution
  - $\\alpha > 1, \\beta > 1$: Unimodal distribution
  - $\\alpha = 1$ or $\\beta = 1$: J-shaped distribution

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Beta
      iex> Beta.validate(%{alpha: 2, beta: 5})
      :ok

      iex> alias PrismaticCore.MonteCarlo.Distributions.Beta
      iex> abs(Beta.mean(%{alpha: 2, beta: 5}) - 0.2857) < 0.001
      true

      iex> alias PrismaticCore.MonteCarlo.Distributions.Beta
      iex> abs(Beta.variance(%{alpha: 2, beta: 5}) - 0.0255) < 0.001
      true

  ## Applications

  - **Bayesian inference**: Conjugate prior for Bernoulli/Binomial
  - **Proportion modeling**: Probabilities and percentages
  - **Project management**: PERT duration estimation
  - **A/B testing**: Posterior distribution for conversion rates
  """

  use PrismaticCore.MonteCarlo.Distribution
  alias PrismaticCore.MonteCarlo.Distribution

  @typedoc "Beta distribution parameters"
  @type t :: %{alpha: float(), beta: float()} | %__MODULE__{}

  defstruct alpha: 2.0, beta: 2.0

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @impl true
  @spec sample(t()) :: float()
  @doc """
  Executes sample.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample(%{})
    result
  """
  def sample(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)

    # Sample using gamma distribution ratio method
    x = sample_gamma(alpha)
    y = sample_gamma(beta)
    x / (x + y)
  end

  @impl true
  @spec sample_n(non_neg_integer(), t()) :: [float()]
  @doc """
  Executes sample n.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample_n(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample_n(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.sample_n(arg_3, %{})
    result
  """
  def sample_n(n, params) when is_integer(n) and n >= 0 do
    alpha = get_alpha(params)
    beta = get_beta(params)

    for _ <- 1..n do
      x = sample_gamma(alpha)
      y = sample_gamma(beta)
      x / (x + y)
    end
  end

  @impl true
  @spec pdf(float(), t()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.pdf(arg_3, %{})
    result
  """
  def pdf(x, params) when x >= 0 and x <= 1 do
    alpha = get_alpha(params)
    beta = get_beta(params)

    cond do
      x == 0 and alpha < 1 -> :infinity
      x == 1 and beta < 1 -> :infinity
      x == 0 and alpha >= 1 -> if alpha == 1, do: beta, else: 0.0
      x == 1 and beta >= 1 -> if beta == 1, do: alpha, else: 0.0
      true ->
        log_pdf_val = (alpha - 1) * :math.log(x) + (beta - 1) * :math.log(1 - x) - Distribution.log_beta(alpha, beta)
        :math.exp(log_pdf_val)
    end
  end

  def pdf(_x, _params), do: 0.0

  @impl true
  @spec log_pdf(float(), t()) :: float()
  @doc """
  Executes log pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.log_pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.log_pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.log_pdf(arg_3, %{})
    result
  """
  def log_pdf(x, params) when x > 0 and x < 1 do
    alpha = get_alpha(params)
    beta = get_beta(params)

    (alpha - 1) * :math.log(x) + (beta - 1) * :math.log(1 - x) - Distribution.log_beta(alpha, beta)
  end

  def log_pdf(x, _params) when x == 0 or x == 1, do: :neg_infinity
  def log_pdf(_x, _params), do: :neg_infinity

  @impl true
  @spec cdf(float(), t()) :: float()
  @doc """
  Executes cdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.cdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.cdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.cdf(arg_3, %{})
    result
  """
  def cdf(x, _params) when x <= 0, do: 0.0
  def cdf(x, _params) when x >= 1, do: 1.0

  def cdf(x, params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    Distribution.incomplete_beta(x, alpha, beta)
  end

  @impl true
  @spec quantile(float(), t()) :: float()
  @doc """
  Executes quantile.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.quantile(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.quantile(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.quantile(arg_3, %{})
    result
  """
  def quantile(p, _params) when p <= 0, do: 0.0
  def quantile(p, _params) when p >= 1, do: 1.0

  def quantile(p, params) do
    alpha = get_alpha(params)
    beta = get_beta(params)

    # Newton-Raphson method for inverse CDF
    inverse_beta_cdf(p, alpha, beta)
  end

  @impl true
  @spec mean(t()) :: float()
  @doc """
  Executes mean.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mean(%{})
    result
  """
  def mean(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    alpha / (alpha + beta)
  end

  @impl true
  @spec variance(t()) :: float()
  @doc """
  Executes variance.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.variance(%{})
    result
  """
  def variance(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    sum = alpha + beta
    (alpha * beta) / (sum * sum * (sum + 1))
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, String.t()}
  @doc """
  Executes validate.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.validate(%{})
    result
  """
  def validate(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)

    cond do
      not is_number(alpha) ->
        {:error, "alpha must be a number"}

      not is_number(beta) ->
        {:error, "beta must be a number"}

      alpha <= 0 ->
        {:error, "alpha must be positive (got #{alpha})"}

      beta <= 0 ->
        {:error, "beta must be positive (got #{beta})"}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Returns the skewness of the beta distribution.

  $$\\gamma_1 = \\frac{2(\\beta - \\alpha)\\sqrt{\\alpha + \\beta + 1}}{(\\alpha + \\beta + 2)\\sqrt{\\alpha\\beta}}$$
  """
  @impl true
  @spec skewness(t()) :: float()
  @doc """
  Executes skewness.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.skewness(%{})
    result
  """
  def skewness(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    sum = alpha + beta

    2 * (beta - alpha) * :math.sqrt(sum + 1) / ((sum + 2) * :math.sqrt(alpha * beta))
  end

  @doc """
  Returns the excess kurtosis of the beta distribution.
  """
  @impl true
  @spec kurtosis(t()) :: float()
  @doc """
  Executes kurtosis.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.kurtosis(%{})
    result
  """
  def kurtosis(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    sum = alpha + beta
    prod = alpha * beta
    diff = alpha - beta

    numerator = 6 * (diff * diff * (sum + 1) - prod * (sum + 2))
    denominator = prod * (sum + 2) * (sum + 3)
    numerator / denominator
  end

  @doc """
  Returns the mode of the beta distribution.

  Only defined when alpha > 1 and beta > 1.
  """
  @impl true
  @spec mode(t()) :: float() | :undefined
  @doc """
  Executes mode.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.mode(%{})
    result
  """
  def mode(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)

    cond do
      alpha > 1 and beta > 1 ->
        (alpha - 1) / (alpha + beta - 2)

      alpha <= 1 and beta <= 1 and alpha != beta ->
        :undefined

      alpha <= 1 and beta > 1 ->
        0.0

      alpha > 1 and beta <= 1 ->
        1.0

      true ->
        :undefined
    end
  end

  @doc """
  Returns the entropy of the beta distribution.

  $$H = \\log B(\\alpha, \\beta) - (\\alpha - 1)\\psi(\\alpha) - (\\beta - 1)\\psi(\\beta) + (\\alpha + \\beta - 2)\\psi(\\alpha + \\beta)$$
  """
  @impl true
  @spec entropy(t()) :: float()
  @doc """
  Executes entropy.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.entropy(%{})
    result
  """
  def entropy(params) do
    alpha = get_alpha(params)
    beta = get_beta(params)
    sum = alpha + beta

    Distribution.log_beta(alpha, beta) -
      (alpha - 1) * digamma(alpha) -
      (beta - 1) * digamma(beta) +
      (sum - 2) * digamma(sum)
  end

  @doc """
  Returns the support of the beta distribution.
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  @doc """
  Executes support.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.support(%{})
    result
  """
  def support(_params), do: {0.0, 1.0}

  # ===========================================================================
  # Additional Functions
  # ===========================================================================

  @doc """
  Creates a symmetric beta distribution (alpha = beta).

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Beta
      iex> Beta.symmetric(3)
      %PrismaticCore.MonteCarlo.Distributions.Beta{alpha: 3, beta: 3}
  """
  @spec symmetric(float()) :: %__MODULE__{}
  def symmetric(shape) when shape > 0 do
    %__MODULE__{alpha: shape, beta: shape}
  end

  @doc """
  Creates a new beta distribution with the given parameters.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Beta
      iex> Beta.new(2, 5)
      %PrismaticCore.MonteCarlo.Distributions.Beta{alpha: 2, beta: 5}
  """
  @spec new(float(), float()) :: %__MODULE__{}
  def new(alpha, beta) when alpha > 0 and beta > 0 do
    %__MODULE__{alpha: alpha, beta: beta}
  end

  @doc """
  Creates a beta distribution from mean and variance.

  Useful when you know the expected value and spread.
  """
  @spec from_mean_variance(float(), float()) :: {:ok, %__MODULE__{}} | {:error, String.t()}
  @doc """
  Creates from mean variance given mean and given variance.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.from_mean_variance(arg_1, arg_1)
    created_value

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.from_mean_variance(arg_2, arg_2)
    created_value

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.from_mean_variance(arg_3, arg_3)
    created_value
  """
  def from_mean_variance(mean, variance) when mean > 0 and mean < 1 and variance > 0 do
    # Check if variance is valid for the given mean
    max_variance = mean * (1 - mean)

    if variance >= max_variance do
      {:error, "variance must be less than mean * (1 - mean) = #{max_variance}"}
    else
      common = mean * (1 - mean) / variance - 1
      alpha = mean * common
      beta = (1 - mean) * common
      {:ok, %__MODULE__{alpha: alpha, beta: beta}}
    end
  end

  @doc """
  Computes the concentration (alpha + beta) of the distribution.

  Higher concentration means more peaked distribution.
  """
  @spec concentration(t()) :: float()
  @doc """
  Executes concentration.

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.concentration(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.concentration(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Beta.concentration(%{})
    result
  """
  def concentration(params) do
    get_alpha(params) + get_beta(params)
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  # Gamma distribution sampler (Marsaglia and Tsang's method)
  defp sample_gamma(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)
    loop_gamma(d, c)
  end

  defp sample_gamma(shape) when shape < 1 do
    sample_gamma(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
  end

  defp loop_gamma(d, c) do
    x = box_muller()
    v = :math.pow(1 + c * x, 3)

    if v > 0 do
      u = :rand.uniform()

      if u < 1 - 0.0331 * x * x * x * x or
           :math.log(u) < 0.5 * x * x + d * (1 - v + :math.log(v)) do
        d * v
      else
        loop_gamma(d, c)
      end
    else
      loop_gamma(d, c)
    end
  end

  defp box_muller do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
  end

  # Newton-Raphson for inverse beta CDF
  defp inverse_beta_cdf(p, alpha, beta) do
    # Initial guess using approximation
    x0 = initial_guess(p, alpha, beta)

    # Newton-Raphson iterations
    newton_raphson(x0, p, alpha, beta, 0, 50)
  end

  defp initial_guess(p, alpha, beta) do
    # Use normal approximation for initial guess
    mean = alpha / (alpha + beta)
    var = alpha * beta / ((alpha + beta) * (alpha + beta) * (alpha + beta + 1))
    std = :math.sqrt(var)

    z = Distribution.standard_normal_quantile(p)
    guess = mean + z * std

    # Clamp to valid range
    max(0.001, min(0.999, guess))
  end

  defp newton_raphson(x, p, alpha, beta, iter, max_iter) when iter < max_iter do
    f = Distribution.incomplete_beta(x, alpha, beta) - p

    if abs(f) < 1.0e-10 do
      x
    else
      # PDF at x
      f_prime =
        :math.pow(x, alpha - 1) * :math.pow(1 - x, beta - 1) /
          Distribution.beta(alpha, beta)

      x_new = x - f / f_prime
      x_new = max(0.001, min(0.999, x_new))

      newton_raphson(x_new, p, alpha, beta, iter + 1, max_iter)
    end
  end

  defp newton_raphson(x, _p, _alpha, _beta, _iter, _max_iter), do: x

  # Digamma function (psi function)
  defp digamma(x) when x > 0 do
    if x < 6 do
      digamma(x + 1) - 1 / x
    else
      # Asymptotic expansion
      x2 = x * x
      x4 = x2 * x2
      x6 = x4 * x2

      :math.log(x) - 1 / (2 * x) - 1 / (12 * x2) + 1 / (120 * x4) - 1 / (252 * x6)
    end
  end

  defp get_alpha(%{alpha: alpha}), do: alpha
  defp get_alpha(_), do: 2.0

  defp get_beta(%{beta: beta}), do: beta
  defp get_beta(_), do: 2.0
end
