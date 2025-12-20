defmodule PrismaticCore.MonteCarlo.Distributions.Exponential do
  @moduledoc """
  # Exponential Distribution

  The exponential distribution models the time between events in a Poisson process,
  or more generally, processes with a constant failure rate (memoryless property).

  ## Mathematical Definition

  The probability density function (PDF) is:

  $$f(x; \\lambda) = \\lambda e^{-\\lambda x}$$ for $x \\geq 0$

  Alternatively parameterized by scale $\\beta = 1/\\lambda$:

  $$f(x; \\beta) = \\frac{1}{\\beta} e^{-x/\\beta}$$

  ## Parameters

  - `rate` ($\\lambda$): Rate parameter, must be > 0. Default: 1.0
  - `scale` ($\\beta = 1/\\lambda$): Alternative scale parameter

  Note: If both are provided, `rate` takes precedence.

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $1/\\lambda$ |
  | Variance | $1/\\lambda^2$ |
  | Skewness | 2 |
  | Kurtosis | 6 (excess) |
  | Entropy | $1 - \\log(\\lambda)$ |
  | Support | $[0, +\\infty)$ |
  | Mode | 0 |

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.validate(%{rate: 0.5})
      :ok

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.mean(%{rate: 0.5})
      2.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.variance(%{rate: 0.5})
      4.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.pdf(0, %{rate: 1.0})
      1.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> abs(Exponential.cdf(1, %{rate: 1.0}) - 0.6321) < 0.001
      true

  ## Applications

  - **Reliability engineering**: Time to failure of components
  - **Queueing theory**: Inter-arrival times
  - **Radioactive decay**: Time between decay events
  - **Survival analysis**: Time to event
  - **Memoryless processes**: Any process without memory
  """

  use PrismaticCore.MonteCarlo.Distribution

  @typedoc "Exponential distribution parameters"
  @type t :: %{rate: float()} | %{scale: float()} | %__MODULE__{}

  defstruct rate: 1.0

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @impl true
  @spec sample(t()) :: float()
  def sample(params) do
    rate = get_rate(params)
    -:math.log(1 - :rand.uniform()) / rate
  end

  @impl true
  @spec sample_n(non_neg_integer(), t()) :: [float()]
  def sample_n(n, params) when is_integer(n) and n >= 0 do
    rate = get_rate(params)

    for _ <- 1..n do
      -:math.log(1 - :rand.uniform()) / rate
    end
  end

  @impl true
  @spec pdf(float(), t()) :: float()
  def pdf(x, params) when x >= 0 do
    rate = get_rate(params)
    rate * :math.exp(-rate * x)
  end

  def pdf(_x, _params), do: 0.0

  @impl true
  @spec log_pdf(float(), t()) :: float()
  def log_pdf(x, params) when x >= 0 do
    rate = get_rate(params)
    :math.log(rate) - rate * x
  end

  def log_pdf(_x, _params), do: :neg_infinity

  @impl true
  @spec cdf(float(), t()) :: float()
  def cdf(x, params) when x >= 0 do
    rate = get_rate(params)
    1 - :math.exp(-rate * x)
  end

  def cdf(_x, _params), do: 0.0

  @impl true
  @spec quantile(float(), t()) :: float()
  def quantile(p, params) when p >= 0 and p < 1 do
    rate = get_rate(params)
    -:math.log(1 - p) / rate
  end

  def quantile(1.0, _params), do: :infinity

  @impl true
  @spec mean(t()) :: float()
  def mean(params) do
    1.0 / get_rate(params)
  end

  @impl true
  @spec variance(t()) :: float()
  def variance(params) do
    rate = get_rate(params)
    1.0 / (rate * rate)
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(params) do
    rate = get_rate(params)

    cond do
      not is_number(rate) ->
        {:error, "rate must be a number"}

      rate <= 0 ->
        {:error, "rate must be positive (got #{rate})"}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Returns the skewness of the exponential distribution.

  Always equals 2.
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(_params), do: 2.0

  @doc """
  Returns the excess kurtosis of the exponential distribution.

  Always equals 6.
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(_params), do: 6.0

  @doc """
  Returns the mode of the exponential distribution.

  Always equals 0.
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(_params), do: 0.0

  @doc """
  Returns the entropy of the exponential distribution.

  $$H = 1 - \\log(\\lambda)$$
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(params) do
    rate = get_rate(params)
    1 - :math.log(rate)
  end

  @doc """
  Returns the support of the exponential distribution.
  """
  @impl true
  @spec support(t()) :: {float(), :infinity}
  def support(_params), do: {0.0, :infinity}

  # ===========================================================================
  # Additional Functions
  # ===========================================================================

  @doc """
  Creates a standard exponential distribution (rate=1).

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.standard()
      %PrismaticCore.MonteCarlo.Distributions.Exponential{rate: 1.0}
  """
  @spec standard() :: %__MODULE__{}
  def standard, do: %__MODULE__{rate: 1.0}

  @doc """
  Creates a new exponential distribution with the given rate.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.new(0.5)
      %PrismaticCore.MonteCarlo.Distributions.Exponential{rate: 0.5}
  """
  @spec new(float()) :: %__MODULE__{}
  def new(rate) when rate > 0 do
    %__MODULE__{rate: rate}
  end

  @doc """
  Creates an exponential distribution from the scale (mean) parameter.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Exponential
      iex> Exponential.from_scale(2.0)
      %PrismaticCore.MonteCarlo.Distributions.Exponential{rate: 0.5}
  """
  @spec from_scale(float()) :: %__MODULE__{}
  def from_scale(scale) when scale > 0 do
    %__MODULE__{rate: 1.0 / scale}
  end

  @doc """
  Computes the survival function S(x) = 1 - F(x) = P(X > x).

  Also known as the reliability function or complementary CDF.
  """
  @spec survival(float(), t()) :: float()
  def survival(x, params) when x >= 0 do
    rate = get_rate(params)
    :math.exp(-rate * x)
  end

  def survival(_x, _params), do: 1.0

  @doc """
  Computes the hazard function h(x) = f(x) / S(x).

  For the exponential distribution, this is constant (memoryless property).
  """
  @spec hazard(float(), t()) :: float()
  def hazard(_x, params), do: get_rate(params)

  @doc """
  Computes the median of the distribution.

  $$\\text{median} = \\frac{\\log(2)}{\\lambda}$$
  """
  @spec median(t()) :: float()
  def median(params) do
    :math.log(2) / get_rate(params)
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp get_rate(%{rate: rate}), do: rate
  defp get_rate(%{scale: scale}) when scale > 0, do: 1.0 / scale
  defp get_rate(_), do: 1.0
end
