defmodule PrismaticCore.MonteCarlo.Distributions.Normal do
  @moduledoc """
  # Normal Distribution (Gaussian)

  The normal distribution is the most fundamental continuous probability distribution
  in statistics, characterized by its symmetric bell-shaped curve.

  ## Mathematical Definition

  The probability density function (PDF) is:

  $$f(x) = \\frac{1}{\\sigma\\sqrt{2\\pi}} e^{-\\frac{(x-\\mu)^2}{2\\sigma^2}}$$

  where:
  - $\\mu$ is the mean (location parameter)
  - $\\sigma$ is the standard deviation (scale parameter)

  ## Parameters

  - `mean` ($\\mu$): Location parameter, center of the distribution. Default: 0.0
  - `std` ($\\sigma$): Scale parameter, must be > 0. Default: 1.0

  ## Properties

  | Property | Value |
  |----------|-------|
  | Mean | $\\mu$ |
  | Variance | $\\sigma^2$ |
  | Skewness | 0 |
  | Kurtosis | 0 (excess) |
  | Entropy | $\\frac{1}{2}\\log(2\\pi e \\sigma^2)$ |
  | Support | $(-\\infty, +\\infty)$ |

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.validate(%{mean: 100, std: 15})
      :ok

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.mean(%{mean: 100, std: 15})
      100.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.variance(%{mean: 100, std: 15})
      225.0

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> abs(Normal.pdf(100, %{mean: 100, std: 15}) - 0.02659615) < 0.0001
      true

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.cdf(100, %{mean: 100, std: 15})
      0.5

  ## Applications

  - **Central Limit Theorem**: Sum of many independent random variables
  - **Measurement errors**: Scientific and engineering measurements
  - **Stock returns**: Short-term log returns (approximately)
  - **IQ scores**: Standardized psychological testing
  - **Heights and weights**: Biological measurements
  """

  use PrismaticCore.MonteCarlo.Distribution
  alias PrismaticCore.MonteCarlo.Distribution

  @typedoc "Normal distribution parameters"
  @type t :: %{mean: float(), std: float()} | %__MODULE__{}

  defstruct mean: 0.0, std: 1.0

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @impl true
  @spec sample(t()) :: float()
  @doc """
  Executes sample.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample(%{})
    result
  """
  def sample(params) do
    mean = get_mean(params)
    std = get_std(params)
    box_muller() * std + mean
  end

  @impl true
  @spec sample_n(non_neg_integer(), t()) :: [float()]
  @doc """
  Executes sample n.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample_n(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample_n(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.sample_n(arg_3, %{})
    result
  """
  def sample_n(n, params) when is_integer(n) and n >= 0 do
    mean = get_mean(params)
    std = get_std(params)

    # Generate pairs using Box-Muller for efficiency
    pairs = div(n + 1, 2)

    samples =
      for _ <- 1..pairs do
        {z1, z2} = box_muller_pair()
        [z1 * std + mean, z2 * std + mean]
      end
      |> List.flatten()

    Enum.take(samples, n)
  end

  @impl true
  @spec pdf(float(), t()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.pdf(arg_3, %{})
    result
  """
  def pdf(x, params) do
    mean = get_mean(params)
    std = get_std(params)

    z = (x - mean) / std
    :math.exp(-0.5 * z * z) / (std * @sqrt_2pi)
  end

  @impl true
  @spec log_pdf(float(), t()) :: float()
  @doc """
  Executes log pdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.log_pdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.log_pdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.log_pdf(arg_3, %{})
    result
  """
  def log_pdf(x, params) do
    mean = get_mean(params)
    std = get_std(params)

    z = (x - mean) / std
    -0.5 * z * z - :math.log(std) - @log_sqrt_2pi
  end

  @impl true
  @spec cdf(float(), t()) :: float()
  @doc """
  Executes cdf.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.cdf(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.cdf(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.cdf(arg_3, %{})
    result
  """
  def cdf(x, params) do
    mean = get_mean(params)
    std = get_std(params)

    z = (x - mean) / std
    Distribution.standard_normal_cdf(z)
  end

  @impl true
  @spec quantile(float(), t()) :: float()
  @doc """
  Executes quantile.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.quantile(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.quantile(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.quantile(arg_3, %{})
    result
  """
  def quantile(p, params) when p >= 0 and p <= 1 do
    mean = get_mean(params)
    std = get_std(params)

    z = Distribution.standard_normal_quantile(p)
    z * std + mean
  end

  @impl true
  @spec mean(t()) :: float()
  def mean(params), do: get_mean(params) * 1.0

  @impl true
  @spec variance(t()) :: float()
  @doc """
  Executes variance.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.variance(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.variance(%{})
    result
  """
  def variance(params) do
    std = get_std(params)
    std * std
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, String.t()}
  @doc """
  Executes validate.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.validate(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.validate(%{})
    result
  """
  def validate(params) do
    std = get_std(params)

    cond do
      not is_number(get_mean(params)) ->
        {:error, "mean must be a number"}

      not is_number(std) ->
        {:error, "std must be a number"}

      std <= 0 ->
        {:error, "std must be positive (got #{std})"}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Returns the skewness of the normal distribution.

  The normal distribution has zero skewness (perfectly symmetric).
  """
  @impl true
  @spec skewness(t()) :: float()
  @doc """
  Executes skewness.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.skewness(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.skewness(%{})
    result
  """
  def skewness(_params), do: 0.0

  @doc """
  Returns the excess kurtosis of the normal distribution.

  The normal distribution has zero excess kurtosis by definition.
  """
  @impl true
  @spec kurtosis(t()) :: float()
  @doc """
  Executes kurtosis.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.kurtosis(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.kurtosis(%{})
    result
  """
  def kurtosis(_params), do: 0.0

  @doc """
  Returns the mode of the normal distribution.

  The mode equals the mean for a normal distribution.
  """
  @impl true
  @spec mode(t()) :: float()
  @doc """
  Executes mode.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.mode(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.mode(%{})
    result
  """
  def mode(params), do: get_mean(params) * 1.0

  @doc """
  Returns the entropy of the normal distribution.

  $$H = \\frac{1}{2}\\log(2\\pi e \\sigma^2)$$
  """
  @impl true
  @spec entropy(t()) :: float()
  @doc """
  Executes entropy.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.entropy(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.entropy(%{})
    result
  """
  def entropy(params) do
    std = get_std(params)
    0.5 * :math.log(2 * :math.pi() * :math.exp(1) * std * std)
  end

  @doc """
  Returns the support of the normal distribution.

  The normal distribution is defined on the entire real line.
  """
  @impl true
  @spec support(t()) :: {:neg_infinity, :infinity}
  @doc """
  Executes support.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.support(%{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.support(%{})
    result
  """
  def support(_params), do: {:neg_infinity, :infinity}

  # ===========================================================================
  # Additional Functions
  # ===========================================================================

  @doc """
  Creates a standard normal distribution (mean=0, std=1).

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.standard()
      %PrismaticCore.MonteCarlo.Distributions.Normal{mean: 0.0, std: 1.0}
  """
  @spec standard() :: %__MODULE__{}
  def standard, do: %__MODULE__{mean: 0.0, std: 1.0}

  @doc """
  Creates a new normal distribution with the given parameters.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> Normal.new(100, 15)
      %PrismaticCore.MonteCarlo.Distributions.Normal{mean: 100, std: 15}
  """
  @spec new(float(), float()) :: %__MODULE__{}
  def new(mean, std) when std > 0 do
    %__MODULE__{mean: mean, std: std}
  end

  @doc """
  Computes the z-score for a given value.

  $$z = \\frac{x - \\mu}{\\sigma}$$
  """
  @spec z_score(float(), t()) :: float()
  @doc """
  Executes z score.

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.z_score(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.z_score(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Distributions.Normal.z_score(arg_3, %{})
    result
  """
  def z_score(x, params) do
    (x - get_mean(params)) / get_std(params)
  end

  @doc """
  Computes the confidence interval for a given confidence level.

  ## Examples

      iex> alias PrismaticCore.MonteCarlo.Distributions.Normal
      iex> {lower, upper} = Normal.confidence_interval(%{mean: 100, std: 15}, 0.95)
      iex> abs(lower - 70.6) < 0.1 and abs(upper - 129.4) < 0.1
      true
  """
  @spec confidence_interval(t(), float()) :: {float(), float()}
  def confidence_interval(params, level \\ 0.95) when level > 0 and level < 1 do
    alpha = (1 - level) / 2
    lower = quantile(alpha, params)
    upper = quantile(1 - alpha, params)
    {lower, upper}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  # Box-Muller transform for standard normal
  defp box_muller do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)
  end

  # Box-Muller transform returning both values
  defp box_muller_pair do
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    r = :math.sqrt(-2 * :math.log(u1))
    theta = 2 * :math.pi() * u2
    {r * :math.cos(theta), r * :math.sin(theta)}
  end

  # Parameter extraction
  defp get_mean(%{mean: mean}), do: mean
  defp get_mean(_), do: 0.0

  defp get_std(%{std: std}), do: std
  defp get_std(_), do: 1.0
end
