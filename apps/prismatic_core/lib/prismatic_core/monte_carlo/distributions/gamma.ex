defmodule PrismaticCore.MonteCarlo.Distributions.Gamma do
  @moduledoc """
  # Gamma Distribution

  The gamma distribution is a two-parameter family of continuous probability
  distributions, used extensively in Bayesian statistics, queuing theory,
  and reliability analysis.

  ## Mathematical Definition

  The probability density function (PDF) is:

  $$f(x; k, \\theta) = \\frac{x^{k-1} e^{-x/\\theta}}{\\theta^k \\Gamma(k)}$$

  Alternatively using shape-rate parameterization:

  $$f(x; \\alpha, \\beta) = \\frac{\\beta^\\alpha x^{\\alpha-1} e^{-\\beta x}}{\\Gamma(\\alpha)}$$

  ## Parameters

  - `shape` ($k$ or $\\alpha$): Shape parameter, must be > 0. Default: 2.0
  - `scale` ($\\theta = 1/\\beta$): Scale parameter, must be > 0. Default: 1.0
  - `rate` ($\\beta = 1/\\theta$): Alternative rate parameter

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $k\\theta = \\alpha/\\beta$ |
  | Variance | $k\\theta^2 = \\alpha/\\beta^2$ |
  | Skewness | $2/\\sqrt{k}$ |
  | Kurtosis | $6/k$ (excess) |
  | Mode | $(k-1)\\theta$ for $k \\geq 1$ |
  | Support | $(0, +\\infty)$ |

  ## Special Cases

  - $k = 1$: Exponential distribution
  - $k = n/2, \\theta = 2$: Chi-squared with n degrees of freedom
  - Integer $k$: Erlang distribution

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Gamma
      iex> Gamma.validate(%{shape: 2, scale: 1})
      :ok

      iex> alias PrismaticCore.MonteCarlo.Distributions.Gamma
      iex> Gamma.mean(%{shape: 2, scale: 3})
      6.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Gamma
      iex> Gamma.variance(%{shape: 2, scale: 3})
      18.0

  ## Applications

  - **Bayesian statistics**: Conjugate prior for exponential/Poisson
  - **Waiting times**: Sum of exponential waiting times
  - **Rainfall modeling**: Amount of precipitation
  - **Insurance claims**: Size of claims
  - **Reliability**: Time to failure analysis
  """

  use PrismaticCore.MonteCarlo.Distribution
  alias PrismaticCore.MonteCarlo.Distribution

  @typedoc "Gamma distribution parameters"
  @type t :: %{shape: float(), scale: float()} | %{shape: float(), rate: float()} | %__MODULE__{}

  defstruct shape: 2.0, scale: 1.0

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @impl true
  @spec sample(t()) :: float()
  @doc """
  Executes sample.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample(%{})
    result
  """
  def sample(params) do
    shape = get_shape(params)
    scale = get_scale(params)

    sample_gamma_internal(shape) * scale
  end

  @impl true
  @spec sample_n(non_neg_integer(), t()) :: [float()]
  @doc """
  Executes sample n.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample_n(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample_n(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.sample_n(arg_3, %{})
    result
  """
  def sample_n(n, params) when is_integer(n) and n >= 0 do
    shape = get_shape(params)
    scale = get_scale(params)

    for _ <- 1..n do
      sample_gamma_internal(shape) * scale
    end
  end

  @impl true
  @spec pdf(float(), t()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.pdf(arg_3, %{})
    result
  """
  def pdf(x, _params) when x <= 0, do: 0.0

  def pdf(x, params) do
    shape = get_shape(params)
    scale = get_scale(params)

    # Use log for numerical stability
    log_pdf_val = (shape - 1) * :math.log(x) - x / scale - shape * :math.log(scale) - Distribution.log_gamma(shape)
    :math.exp(log_pdf_val)
  end

  @impl true
  @spec log_pdf(float(), t()) :: float()
  @doc """
  Executes log pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.log_pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.log_pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.log_pdf(arg_3, %{})
    result
  """
  def log_pdf(x, _params) when x <= 0, do: :neg_infinity

  def log_pdf(x, params) do
    shape = get_shape(params)
    scale = get_scale(params)

    (shape - 1) * :math.log(x) - x / scale - shape * :math.log(scale) - Distribution.log_gamma(shape)
  end

  @impl true
  @spec cdf(float(), t()) :: float()
  @doc """
  Executes cdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cdf(arg_3, %{})
    result
  """
  def cdf(x, _params) when x <= 0, do: 0.0

  def cdf(x, params) do
    shape = get_shape(params)
    scale = get_scale(params)

    Distribution.incomplete_gamma(shape, x / scale)
  end

  @impl true
  @spec quantile(float(), t()) :: float()
  @doc """
  Executes quantile.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.quantile(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.quantile(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.quantile(arg_3, %{})
    result
  """
  def quantile(p, _params) when p <= 0, do: 0.0
  def quantile(p, _params) when p >= 1, do: :infinity

  def quantile(p, params) do
    shape = get_shape(params)
    scale = get_scale(params)

    # Newton-Raphson for inverse gamma CDF
    inverse_gamma_cdf(p, shape) * scale
  end

  @impl true
  @spec mean(t()) :: float()
  @doc """
  Executes mean.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mean(%{})
    result
  """
  def mean(params) do
    get_shape(params) * get_scale(params)
  end

  @impl true
  @spec variance(t()) :: float()
  @doc """
  Executes variance.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.variance(%{})
    result
  """
  def variance(params) do
    shape = get_shape(params)
    scale = get_scale(params)
    shape * scale * scale
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, String.t()}
  @doc """
  Executes validate.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.validate(%{})
    result
  """
  def validate(params) do
    shape = get_shape(params)
    scale = get_scale(params)

    cond do
      not is_number(shape) ->
        {:error, "shape must be a number"}

      not is_number(scale) ->
        {:error, "scale must be a number"}

      shape <= 0 ->
        {:error, "shape must be positive (got #{shape})"}

      scale <= 0 ->
        {:error, "scale must be positive (got #{scale})"}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Returns the skewness of the gamma distribution.

  $$\\gamma_1 = \\frac{2}{\\sqrt{k}}$$
  """
  @impl true
  @spec skewness(t()) :: float()
  @doc """
  Executes skewness.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.skewness(%{})
    result
  """
  def skewness(params) do
    shape = get_shape(params)
    2 / :math.sqrt(shape)
  end

  @doc """
  Returns the excess kurtosis of the gamma distribution.

  $$\\gamma_2 = \\frac{6}{k}$$
  """
  @impl true
  @spec kurtosis(t()) :: float()
  @doc """
  Executes kurtosis.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.kurtosis(%{})
    result
  """
  def kurtosis(params) do
    6 / get_shape(params)
  end

  @doc """
  Returns the mode of the gamma distribution.

  $$(k-1)\\theta$$ for $k \\geq 1$, 0 otherwise
  """
  @impl true
  @spec mode(t()) :: float()
  @doc """
  Executes mode.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.mode(%{})
    result
  """
  def mode(params) do
    shape = get_shape(params)
    scale = get_scale(params)

    if shape >= 1 do
      (shape - 1) * scale
    else
      0.0
    end
  end

  @doc """
  Returns the entropy of the gamma distribution.

  $$H = k + \\log(\\theta) + \\log(\\Gamma(k)) + (1-k)\\psi(k)$$
  """
  @impl true
  @spec entropy(t()) :: float()
  @doc """
  Executes entropy.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.entropy(%{})
    result
  """
  def entropy(params) do
    shape = get_shape(params)
    scale = get_scale(params)

    shape + :math.log(scale) + Distribution.log_gamma(shape) + (1 - shape) * digamma(shape)
  end

  @doc """
  Returns the support of the gamma distribution.
  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  @doc """
  Executes support.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.support(%{})
    result
  """
  def support(_params), do: {0.0, :infinity}

  # ===========================================================================
  # Additional Functions
  # ===========================================================================

  @doc """
  Creates a new gamma distribution with the given parameters.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Gamma
      iex> Gamma.new(2, 3)
      %PrismaticCore.MonteCarlo.Distributions.Gamma{shape: 2, scale: 3}
  """
  @spec new(float(), float()) :: %__MODULE__{}
  def new(shape, scale) when shape > 0 and scale > 0 do
    %__MODULE__{shape: shape, scale: scale}
  end

  @doc """
  Creates a gamma distribution from shape and rate parameters.
  """
  @spec from_shape_rate(float(), float()) :: %__MODULE__{}
  @doc """
  Creates from shape rate given shape and given rate.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.from_shape_rate(arg_1, arg_1)
    created_value

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.from_shape_rate(arg_2, arg_2)
    created_value

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.from_shape_rate(arg_3, arg_3)
    created_value
  """
  def from_shape_rate(shape, rate) when shape > 0 and rate > 0 do
    %__MODULE__{shape: shape, scale: 1.0 / rate}
  end

  @doc """
  Creates an exponential distribution as a special case of gamma (shape=1).
  """
  @spec exponential(float()) :: %__MODULE__{}
  @doc """
  Executes exponential.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.exponential(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.exponential(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.exponential(arg_3)
    result
  """
  def exponential(scale) when scale > 0 do
    %__MODULE__{shape: 1.0, scale: scale}
  end

  @doc """
  Creates a chi-squared distribution as a special case of gamma.

  Chi-squared(df) = Gamma(df/2, 2)
  """
  @spec chi_squared(pos_integer()) :: %__MODULE__{}
  @doc """
  Executes chi squared.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.chi_squared(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.chi_squared(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.chi_squared(arg_3)
    result
  """
  def chi_squared(df) when is_integer(df) and df > 0 do
    %__MODULE__{shape: df / 2, scale: 2.0}
  end

  @doc """
  Creates an Erlang distribution (gamma with integer shape).
  """
  @spec erlang(pos_integer(), float()) :: %__MODULE__{}
  @doc """
  Executes erlang.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.erlang(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.erlang(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.erlang(arg_3, arg_3)
    result
  """
  def erlang(shape, scale) when is_integer(shape) and shape > 0 and scale > 0 do
    %__MODULE__{shape: shape * 1.0, scale: scale}
  end

  @doc """
  Computes the rate parameter (1/scale).
  """
  @spec rate(t()) :: float()
  def rate(params), do: 1.0 / get_scale(params)

  @doc """
  Computes the coefficient of variation (std/mean).
  """
  @spec cv(t()) :: float()
  @doc """
  Executes cv.

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cv(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cv(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Gamma.cv(%{})
    result
  """
  def cv(params) do
    1.0 / :math.sqrt(get_shape(params))
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  # Gamma sampler using Marsaglia and Tsang's method
  defp sample_gamma_internal(shape) when shape >= 1 do
    d = shape - 1 / 3
    c = 1 / :math.sqrt(9 * d)
    loop_gamma(d, c)
  end

  defp sample_gamma_internal(shape) when shape < 1 do
    sample_gamma_internal(shape + 1) * :math.pow(:rand.uniform(), 1 / shape)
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

  # Newton-Raphson for inverse gamma CDF
  defp inverse_gamma_cdf(p, shape) do
    # Initial guess
    x0 = shape

    newton_raphson_gamma(x0, p, shape, 0, 50)
  end

  defp newton_raphson_gamma(x, p, shape, iter, max_iter) when iter < max_iter do
    f = Distribution.incomplete_gamma(shape, x) - p

    if abs(f) < 1.0e-10 do
      x
    else
      # PDF at x (gamma PDF with scale=1)
      f_prime =
        :math.pow(x, shape - 1) * :math.exp(-x) / Distribution.gamma(shape)

      x_new = x - f / max(f_prime, 1.0e-10)
      x_new = max(0.001, x_new)

      newton_raphson_gamma(x_new, p, shape, iter + 1, max_iter)
    end
  end

  defp newton_raphson_gamma(x, _p, _shape, _iter, _max_iter), do: x

  # Digamma function
  defp digamma(x) when x > 0 do
    if x < 6 do
      digamma(x + 1) - 1 / x
    else
      x2 = x * x
      x4 = x2 * x2
      x6 = x4 * x2

      :math.log(x) - 1 / (2 * x) - 1 / (12 * x2) + 1 / (120 * x4) - 1 / (252 * x6)
    end
  end

  defp get_shape(%{shape: shape}), do: shape
  defp get_shape(_), do: 2.0

  defp get_scale(%{scale: scale}), do: scale
  defp get_scale(%{rate: rate}) when rate > 0, do: 1.0 / rate
  defp get_scale(_), do: 1.0
end
