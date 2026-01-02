defmodule PrismaticCore.MonteCarlo.Distributions.Uniform do
  @moduledoc """
  # Continuous Uniform Distribution

  The uniform distribution represents equal probability for all values within
  a given interval [a, b]. It is the simplest continuous probability distribution.

  ## Mathematical Definition

  The probability density function (PDF) is:

  $$f(x) = \\begin{cases}
    \\frac{1}{b-a} & \\text{for } a \\leq x \\leq b \\\\
    0 & \\text{otherwise}
  \\end{cases}$$

  ## Parameters

  - `min` ($a$): Lower bound of the interval. Default: 0.0
  - `max` ($b$): Upper bound of the interval, must be > min. Default: 1.0

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $\\frac{a+b}{2}$ |
  | Variance | $\\frac{(b-a)^2}{12}$ |
  | Skewness | 0 |
  | Kurtosis | $-\\frac{6}{5}$ (excess) |
  | Entropy | $\\log(b-a)$ |
  | Support | $[a, b]$ |

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.validate(%{min: 0, max: 10})
      :ok

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.mean(%{min: 0, max: 10})
      5.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.variance(%{min: 0, max: 12})
      12.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.pdf(5, %{min: 0, max: 10})
      0.1

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.cdf(5, %{min: 0, max: 10})
      0.5

  ## Applications

  - **Random number generation**: Base for all other distributions
  - **Simulation**: When all outcomes are equally likely
  - **Prior distributions**: Non-informative priors in Bayesian analysis
  - **Round-off errors**: Modeling quantization effects
  """

  use PrismaticCore.MonteCarlo.Distribution

  @typedoc "Uniform distribution parameters"
  @type t :: %{min: float(), max: float()} | %__MODULE__{}

  defstruct min: 0.0, max: 1.0

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @impl true
  @spec sample(t()) :: float()
  @doc """
  Executes sample.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample(%{})
    result
  """
  def sample(params) do
    min = get_min(params)
    max = get_max(params)
    min + :rand.uniform() * (max - min)
  end

  @impl true
  @spec sample_n(non_neg_integer(), t()) :: [float()]
  @doc """
  Executes sample n.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample_n(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample_n(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.sample_n(arg_3, %{})
    result
  """
  def sample_n(n, params) when is_integer(n) and n >= 0 do
    min = get_min(params)
    range = get_max(params) - min

    for _ <- 1..n do
      min + :rand.uniform() * range
    end
  end

  @impl true
  @spec pdf(float(), t()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.pdf(arg_3, %{})
    result
  """
  def pdf(x, params) do
    min = get_min(params)
    max = get_max(params)

    if x >= min and x <= max do
      1.0 / (max - min)
    else
      0.0
    end
  end

  @impl true
  @spec log_pdf(float(), t()) :: float()
  @doc """
  Executes log pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.log_pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.log_pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.log_pdf(arg_3, %{})
    result
  """
  def log_pdf(x, params) do
    min = get_min(params)
    max = get_max(params)

    if x >= min and x <= max do
      -:math.log(max - min)
    else
      :neg_infinity
    end
  end

  @impl true
  @spec cdf(float(), t()) :: float()
  @doc """
  Executes cdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.cdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.cdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.cdf(arg_3, %{})
    result
  """
  def cdf(x, params) do
    min = get_min(params)
    max = get_max(params)

    cond do
      x < min -> 0.0
      x > max -> 1.0
      true -> (x - min) / (max - min)
    end
  end

  @impl true
  @spec quantile(float(), t()) :: float()
  @doc """
  Executes quantile.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.quantile(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.quantile(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.quantile(arg_3, %{})
    result
  """
  def quantile(p, params) when p >= 0 and p <= 1 do
    min = get_min(params)
    max = get_max(params)
    min + p * (max - min)
  end

  @impl true
  @spec mean(t()) :: float()
  @doc """
  Executes mean.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mean(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mean(%{})
    result
  """
  def mean(params) do
    min = get_min(params)
    max = get_max(params)
    (min + max) / 2
  end

  @impl true
  @spec variance(t()) :: float()
  @doc """
  Executes variance.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.variance(%{})
    result
  """
  def variance(params) do
    min = get_min(params)
    max = get_max(params)
    range = max - min
    range * range / 12
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, String.t()}
  @doc """
  Executes validate.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.validate(%{})
    result
  """
  def validate(params) do
    min = get_min(params)
    max = get_max(params)

    cond do
      not is_number(min) ->
        {:error, "min must be a number"}

      not is_number(max) ->
        {:error, "max must be a number"}

      max <= min ->
        {:error, "max (#{max}) must be greater than min (#{min})"}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Returns the skewness of the uniform distribution.

  The uniform distribution has zero skewness (perfectly symmetric).
  """
  @impl true
  @spec skewness(t()) :: float()
  @doc """
  Executes skewness.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.skewness(%{})
    result
  """
  def skewness(_params), do: 0.0

  @doc """
  Returns the excess kurtosis of the uniform distribution.

  $$\\gamma_2 = -\\frac{6}{5} = -1.2$$
  """
  @impl true
  @spec kurtosis(t()) :: float()
  @doc """
  Executes kurtosis.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.kurtosis(%{})
    result
  """
  def kurtosis(_params), do: -1.2

  @doc """
  Returns the mode of the uniform distribution.

  Any value in [a, b] is a mode since all have equal probability.
  Returns the midpoint by convention.
  """
  @impl true
  @spec mode(t()) :: float()
  @doc """
  Executes mode.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.mode(%{})
    result
  """
  def mode(params), do: mean(params)

  @doc """
  Returns the entropy of the uniform distribution.

  $$H = \\log(b-a)$$
  """
  @impl true
  @spec entropy(t()) :: float()
  @doc """
  Executes entropy.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.entropy(%{})
    result
  """
  def entropy(params) do
    min = get_min(params)
    max = get_max(params)
    :math.log(max - min)
  end

  @doc """
  Returns the support of the uniform distribution.
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  @doc """
  Executes support.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.support(%{})
    result
  """
  def support(params) do
    {get_min(params), get_max(params)}
  end

  # ===========================================================================
  # Additional Functions
  # ===========================================================================

  @doc """
  Creates a standard uniform distribution on [0, 1].

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.standard()
      %PrismaticCore.MonteCarlo.Distributions.Uniform{min: 0.0, max: 1.0}
  """
  @spec standard() :: %__MODULE__{}
  def standard, do: %__MODULE__{min: 0.0, max: 1.0}

  @doc """
  Creates a new uniform distribution with the given bounds.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Uniform
      iex> Uniform.new(0, 100)
      %PrismaticCore.MonteCarlo.Distributions.Uniform{min: 0, max: 100}
  """
  @spec new(float(), float()) :: %__MODULE__{}
  def new(min, max) when max > min do
    %__MODULE__{min: min, max: max}
  end

  @doc """
  Returns the range (width) of the distribution.
  """
  @spec range(t()) :: float()
  @doc """
  Executes range.

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.range(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.range(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Uniform.range(%{})
    result
  """
  def range(params) do
    get_max(params) - get_min(params)
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp get_min(%{min: min}), do: min
  defp get_min(_), do: 0.0

  defp get_max(%{max: max}), do: max
  defp get_max(_), do: 1.0
end
