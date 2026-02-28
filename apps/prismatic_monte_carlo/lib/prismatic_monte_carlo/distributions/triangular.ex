defmodule PrismaticMonteCarlo.Distributions.Triangular do
  @moduledoc """
  Triangular distribution implementation.

  The triangular distribution is a continuous probability distribution with
  a probability density function shaped like a triangle. It is commonly used
  in business simulations and project management when only limited sample
  data is available.

  ## Mathematical Definition

  **Parameters:**
  - `a` - Lower bound (minimum)
  - `b` - Upper bound (maximum), b > a
  - `c` - Mode (peak), a <= c <= b

  **PDF:**
  ```
  For a <= x <= c:
    f(x) = 2(x - a) / ((b - a)(c - a))

  For c < x <= b:
    f(x) = 2(b - x) / ((b - a)(b - c))

  For x < a or x > b:
    f(x) = 0
  ```

  **CDF:**
  ```
  For x < a:
    F(x) = 0

  For a <= x <= c:
    F(x) = (x - a)^2 / ((b - a)(c - a))

  For c < x <= b:
    F(x) = 1 - (b - x)^2 / ((b - a)(b - c))

  For x > b:
    F(x) = 1
  ```

  **Mean:**
  ```
  E[X] = (a + b + c) / 3
  ```

  **Variance:**
  ```
  Var(X) = (a^2 + b^2 + c^2 - ab - ac - bc) / 18
  ```

  **Quantile (Inverse CDF):**
  ```
  For 0 <= p <= F(c):
    Q(p) = a + sqrt(p * (b - a) * (c - a))

  For F(c) < p <= 1:
    Q(p) = b - sqrt((1 - p) * (b - a) * (b - c))
  ```

  ## Properties

  - Simple, intuitive parameterization (min, max, most likely)
  - Support: [a, b]
  - Can be symmetric (c = (a+b)/2) or skewed

  ## Usage

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> Triangular.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 7.0)
      iex> mean = Triangular.mean(dist)
      iex> Float.round(mean, 4)
      5.6667

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      iex> variance = Triangular.variance(dist)
      iex> Float.round(variance, 4)
      1.0556

  ## Applications

  - Project time estimation (PERT analysis)
  - Business risk modeling
  - Expert elicitation when only min, max, most likely are known
  - Monte Carlo simulations for decision analysis
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:a, :b, :c]
  defstruct [:a, :b, :c]

  @typedoc "Triangular distribution struct"
  @type t :: %__MODULE__{
          a: float(),
          b: float(),
          c: float()
        }

  @doc """
  Creates a new triangular distribution.

  ## Parameters

  - `a` - Lower bound (minimum)
  - `b` - Upper bound (maximum)
  - `c` - Mode (most likely value)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> {dist.a, dist.b, dist.c}
      {0.0, 10.0, 5.0}

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 2.0)
      iex> {dist.a, dist.b, dist.c}
      {1.0, 6.0, 2.0}

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      iex> {dist.a, dist.b, dist.c}
      {-5.0, 5.0, 0.0}
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    a = Keyword.fetch!(opts, :a)
    b = Keyword.fetch!(opts, :b)
    c = Keyword.fetch!(opts, :c)
    %__MODULE__{a: a / 1, b: b / 1, c: c / 1}
  end

  @doc """
  Validates the distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.validate(Triangular.new(a: 0.0, b: 10.0, c: 5.0))
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.validate(%PrismaticMonteCarlo.Distributions.Triangular{a: 10.0, b: 5.0, c: 7.0})
      {:error, :a_must_be_less_than_b}

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.validate(%PrismaticMonteCarlo.Distributions.Triangular{a: 0.0, b: 10.0, c: 15.0})
      {:error, :c_must_be_between_a_and_b}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{a: a, b: b, c: c}) do
    cond do
      a >= b -> {:error, :a_must_be_less_than_b}
      c < a or c > b -> {:error, :c_must_be_between_a_and_b}
      true -> :ok
    end
  end

  @doc """
  Generates a single sample from the triangular distribution.

  Uses the inverse transform method with the closed-form quantile function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> sample = Triangular.sample(dist)
      iex> sample >= 0.0 and sample <= 10.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      iex> samples = for _ <- 1..1000, do: Triangular.sample(dist)
      iex> Enum.all?(samples, fn s -> s >= 1.0 and s <= 6.0 end)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      iex> sample = Triangular.sample(dist)
      iex> sample >= -5.0 and sample <= 5.0
      true
  """
  @impl true
  @spec sample(t()) :: float()
  def sample(%__MODULE__{a: a, b: b, c: c}) do
    u = :rand.uniform()
    fc = (c - a) / (b - a)

    if u < fc do
      a + :math.sqrt(u * (b - a) * (c - a))
    else
      b - :math.sqrt((1 - u) * (b - a) * (b - c))
    end
  end

  @doc """
  Generates n samples from the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> samples = Triangular.sample_n(dist, 100)
      iex> length(samples)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      iex> samples = Triangular.sample_n(dist, 1000)
      iex> Enum.all?(samples, fn s -> s >= 1.0 and s <= 6.0 end)
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      iex> samples = Triangular.sample_n(dist, 50)
      iex> length(samples) == 50
      true
  """
  @impl true
  @spec sample_n(t(), pos_integer()) :: [float()]
  def sample_n(%__MODULE__{} = dist, n) when n > 0 do
    for _ <- 1..n, do: sample(dist)
  end

  @doc """
  Computes the probability density function (PDF).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> pdf = Triangular.pdf(dist, 5.0)
      iex> Float.round(pdf, 4)
      0.2

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> pdf = Triangular.pdf(dist, 0.0)
      iex> pdf
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> pdf = Triangular.pdf(dist, 15.0)
      iex> pdf
      0.0
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  def pdf(%__MODULE__{a: a, b: b}, x) when x < a or x > b, do: 0.0

  def pdf(%__MODULE__{a: a, b: b, c: c}, x) when x <= c do
    2 * (x - a) / ((b - a) * (c - a))
  end

  def pdf(%__MODULE__{a: a, b: b, c: c}, x) do
    2 * (b - x) / ((b - a) * (b - c))
  end

  @doc """
  Computes the cumulative distribution function (CDF).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> cdf = Triangular.cdf(dist, 5.0)
      iex> Float.round(cdf, 4)
      0.5

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> cdf = Triangular.cdf(dist, 0.0)
      iex> cdf
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> cdf = Triangular.cdf(dist, 10.0)
      iex> cdf
      1.0
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{a: a}, x) when x < a, do: 0.0
  def cdf(%__MODULE__{b: b}, x) when x > b, do: 1.0

  def cdf(%__MODULE__{a: a, b: b, c: c}, x) when x <= c do
    (x - a) * (x - a) / ((b - a) * (c - a))
  end

  def cdf(%__MODULE__{a: a, b: b, c: c}, x) do
    1 - (b - x) * (b - x) / ((b - a) * (b - c))
  end

  @doc """
  Computes the quantile function (inverse CDF).

  Uses closed-form solution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> q = Triangular.quantile(dist, 0.5)
      iex> Float.round(q, 4)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> q = Triangular.quantile(dist, 0.0)
      iex> q
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> q = Triangular.quantile(dist, 1.0)
      iex> q
      10.0
  """
  @impl true
  @spec quantile(t(), float()) :: float()
  def quantile(%__MODULE__{a: a}, p) when p == 0.0, do: a
  def quantile(%__MODULE__{b: b}, p) when p == 1.0, do: b

  def quantile(%__MODULE__{a: a, b: b, c: c}, p) when p >= 0 and p <= 1 do
    fc = (c - a) / (b - a)

    if p < fc do
      a + :math.sqrt(p * (b - a) * (c - a))
    else
      b - :math.sqrt((1 - p) * (b - a) * (b - c))
    end
  end

  @doc """
  Returns the mean of the distribution.

  E[X] = (a + b + c) / 3

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> Triangular.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 7.0)
      iex> mean = Triangular.mean(dist)
      iex> Float.round(mean, 4)
      5.6667

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 2.0)
      iex> mean = Triangular.mean(dist)
      iex> Float.round(mean, 4)
      3.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{a: a, b: b, c: c}) do
    (a + b + c) / 3
  end

  @doc """
  Returns the variance of the distribution.

  Var(X) = (a^2 + b^2 + c^2 - ab - ac - bc) / 18

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> variance = Triangular.variance(dist)
      iex> Float.round(variance, 4)
      4.1667

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      iex> variance = Triangular.variance(dist)
      iex> Float.round(variance, 4)
      1.0556

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 12.0, c: 6.0)
      iex> variance = Triangular.variance(dist)
      iex> Float.round(variance, 4)
      6.0
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{a: a, b: b, c: c}) do
    (a * a + b * b + c * c - a * b - a * c - b * c) / 18
  end

  @doc """
  Returns the skewness of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> skewness = Triangular.skewness(dist)
      iex> abs(skewness) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 2.0)
      iex> skewness = Triangular.skewness(dist)
      iex> skewness > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 8.0)
      iex> skewness = Triangular.skewness(dist)
      iex> skewness < 0
      true
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{a: a, b: b, c: c}) do
    numerator = @sqrt_2 * (a + b - 2 * c) * (2 * a - b - c) * (a - 2 * b + c)
    denominator = 5 * :math.pow(a * a + b * b + c * c - a * b - a * c - b * c, 1.5)
    numerator / denominator
  end

  @doc """
  Returns the excess kurtosis of the distribution.

  Kurtosis is always -3/5 = -0.6 for any triangular distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> kurtosis = Triangular.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      -0.6

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 1.0, b: 6.0, c: 2.0)
      iex> kurtosis = Triangular.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      -0.6

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      iex> kurtosis = Triangular.kurtosis(dist)
      iex> Float.round(kurtosis, 4)
      -0.6
  """
  @impl true
  @spec kurtosis(t()) :: float()
  def kurtosis(%__MODULE__{}), do: -3 / 5

  @doc """
  Returns the mode of the distribution.

  The mode is always c (by definition).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.mode(Triangular.new(a: 0.0, b: 10.0, c: 5.0))
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.mode(Triangular.new(a: 1.0, b: 6.0, c: 2.0))
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.mode(Triangular.new(a: -5.0, b: 5.0, c: 3.0))
      3.0
  """
  @impl true
  @spec mode(t()) :: float()
  def mode(%__MODULE__{c: c}), do: c

  @doc """
  Returns the median of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> median = Triangular.median(dist)
      iex> Float.round(median, 4)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 7.0)
      iex> median = Triangular.median(dist)
      iex> median > 5.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 3.0)
      iex> median = Triangular.median(dist)
      iex> median < 5.0
      true
  """
  @impl true
  @spec median(t()) :: float()
  def median(%__MODULE__{a: a, b: b, c: c}) do
    if c >= (a + b) / 2 do
      a + :math.sqrt((b - a) * (c - a) / 2)
    else
      b - :math.sqrt((b - a) * (b - c) / 2)
    end
  end

  @doc """
  Returns the entropy of the distribution.

  H(X) = 1/2 + ln((b - a) / 2)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      iex> entropy = Triangular.entropy(dist)
      iex> entropy > 1.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 2.0, c: 1.0)
      iex> entropy = Triangular.entropy(dist)
      iex> entropy > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> dist = Triangular.new(a: 0.0, b: 100.0, c: 50.0)
      iex> entropy = Triangular.entropy(dist)
      iex> entropy > 3.0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{a: a, b: b}) do
    0.5 + :math.log((b - a) / 2)
  end

  @doc """
  Returns the support of the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.support(Triangular.new(a: 0.0, b: 10.0, c: 5.0))
      {0.0, 10.0}

      iex> alias PrismaticMonteCarlo.Distributions.Triangular
      iex> Triangular.support(Triangular.new(a: -5.0, b: 5.0, c: 0.0))
      {-5.0, 5.0}
  """
  @impl true
  @spec support(t()) :: {float(), float()}
  def support(%__MODULE__{a: a, b: b}), do: {a, b}
end
