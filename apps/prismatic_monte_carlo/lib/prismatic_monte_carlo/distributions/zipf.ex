defmodule PrismaticMonteCarlo.Distributions.Zipf do
  @moduledoc """
  Zipf distribution implementation.

  The Zipf distribution (also known as the zeta distribution or discrete Pareto
  distribution) is a discrete power-law probability distribution. It is named
  after the linguist George Kingsley Zipf, who observed that word frequencies
  in natural languages follow this pattern.

  ## Mathematical Definition

  ### Parameters
  - `s` (exponent): The exponent parameter, s > 1
  - `n` (optional, support): Maximum value (if finite support), default is infinity

  ### Probability Mass Function (PMF)

  For infinite support (zeta distribution):

      P(X = k) = 1 / (k^s * zeta(s))

  where zeta(s) is the Riemann zeta function.

  For finite support (Zipf distribution):

      P(X = k) = 1 / (k^s * H_{n,s})

  where H_{n,s} = sum_{i=1}^n (1/i^s) is the generalized harmonic number.

  Domain: k in {1, 2, 3, ...} (or {1, 2, ..., n} for finite support)

  ### Mean

  For s > 2:

      E[X] = zeta(s-1) / zeta(s)

  For finite support:

      E[X] = H_{n,s-1} / H_{n,s}

  ### Variance

  For s > 3:

      Var(X) = zeta(s-2) / zeta(s) - (zeta(s-1) / zeta(s))^2

  ## Use Cases

  - Word frequency in natural language (Zipf's law)
  - City population rankings
  - Website popularity
  - Income distribution (related to Pareto)
  - Citation networks
  - File size distributions

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> dist.s
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 1.5, n: 100)
      iex> dist.n
      100
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:s]
  defstruct [:s, :n]

  @typedoc "Zipf distribution struct"
  @type t :: %__MODULE__{
          s: float(),
          n: pos_integer() | nil
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Zipf distribution.

  ## Parameters

  - `s`: The exponent parameter (s > 1 for convergence with infinite support)
  - `n`: Optional maximum value for finite support (default: nil for infinite)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> dist.s
      2.0

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 1.5, n: 1000)
      iex> dist.n
      1000

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 3.0)
      iex> dist.n
      nil
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    s = Keyword.fetch!(opts, :s)
    n = Keyword.get(opts, :n, nil)

    %__MODULE__{
      s: s,
      n: n
    }
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Zipf distribution.

  Uses rejection sampling for efficient generation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 100)
      iex> sample = Zipf.sample(dist)
      iex> sample >= 1 and sample <= 100
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> sample = Zipf.sample(dist)
      iex> sample >= 1
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 1.5, n: 50)
      iex> samples = for _ <- 1..100, do: Zipf.sample(dist)
      iex> Enum.all?(samples, &(&1 >= 1 and &1 <= 50))
      true
  """
  @impl true
  @spec sample(t()) :: pos_integer()
  def sample(%__MODULE__{s: s, n: n}) do
    # Use rejection sampling with inverse transform
    max_k = n || 10_000

    if n do
      sample_finite(s, n)
    else
      sample_infinite(s, max_k)
    end
  end

  defp sample_finite(s, n) do
    # Build CDF table for finite support
    h_n_s = harmonic_generalized(n, s)
    u = :rand.uniform()

    find_k_finite(s, h_n_s, u, 1, 0.0, n)
  end

  defp find_k_finite(_s, _h_n_s, _u, k, _cumulative, max_k) when k > max_k, do: max_k

  defp find_k_finite(s, h_n_s, u, k, cumulative, max_k) do
    new_cumulative = cumulative + 1 / (:math.pow(k, s) * h_n_s)

    if u <= new_cumulative do
      k
    else
      find_k_finite(s, h_n_s, u, k + 1, new_cumulative, max_k)
    end
  end

  defp sample_infinite(s, max_k) do
    # For infinite support, use inverse transform with zeta function
    zeta_s = riemann_zeta(s)
    u = :rand.uniform()

    find_k_infinite(s, zeta_s, u, 1, 0.0, max_k)
  end

  defp find_k_infinite(_s, _zeta_s, _u, k, _cumulative, max_k) when k > max_k, do: max_k

  defp find_k_infinite(s, zeta_s, u, k, cumulative, max_k) do
    new_cumulative = cumulative + 1 / (:math.pow(k, s) * zeta_s)

    if u <= new_cumulative do
      k
    else
      find_k_infinite(s, zeta_s, u, k + 1, new_cumulative, max_k)
    end
  end

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Probability mass function (PMF) for the Zipf distribution.

  P(X = k) = 1 / (k^s * H_{n,s})  for finite support
  P(X = k) = 1 / (k^s * zeta(s)) for infinite support

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> pmf = Zipf.pmf(dist, 1)
      iex> pmf > 0.6 and pmf < 0.7
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> Zipf.pmf(dist, 0)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> total = Enum.sum(for k <- 1..10, do: Zipf.pmf(dist, k))
      iex> abs(total - 1.0) < 0.0001
      true
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{s: s, n: n}, k) when is_integer(k) and k >= 1 do
    cond do
      n && k > n ->
        0.0

      n ->
        # Finite support
        h_n_s = harmonic_generalized(n, s)
        1 / (:math.pow(k, s) * h_n_s)

      true ->
        # Infinite support
        zeta_s = riemann_zeta(s)
        1 / (:math.pow(k, s) * zeta_s)
    end
  end

  def pmf(%__MODULE__{}, _k), do: 0.0

  @doc """
  Alias for pmf/2 - probability mass function.
  """
  @impl true
  @spec pdf(t(), number()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Zipf.pdf(match_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Zipf.pdf(match_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Zipf.pdf(match_3, arg_3)
    result
  """
  def pdf(%__MODULE__{} = dist, x), do: pmf(dist, trunc(x))

  @doc """
  Cumulative distribution function (CDF) for the Zipf distribution.

  F(x) = sum_{k=1}^{floor(x)} P(X = k)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> cdf = Zipf.cdf(dist, 1)
      iex> cdf > 0.6
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> Zipf.cdf(dist, 0)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> cdf = Zipf.cdf(dist, 10)
      iex> abs(cdf - 1.0) < 0.0001
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{s: s, n: n} = _dist, x) do
    floor_x = floor(x)

    cond do
      floor_x < 1 ->
        0.0

      n && floor_x >= n ->
        1.0

      true ->
        normalizer = if n, do: harmonic_generalized(n, s), else: riemann_zeta(s)
        h_x_s = harmonic_generalized(floor_x, s)
        h_x_s / normalizer
    end
  end

  @doc """
  Quantile function (inverse CDF) for the Zipf distribution.

  Returns the smallest k such that P(X <= k) >= p.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 100)
      iex> q = Zipf.quantile(dist, 0.5)
      iex> q >= 1
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> Zipf.quantile(dist, 0.0)
      1

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> Zipf.quantile(dist, 1.0)
      10
  """
  @impl true
  @spec quantile(t(), float()) :: pos_integer()
  def quantile(%__MODULE__{s: s, n: n} = _dist, p) when p >= 0 and p <= 1 do
    max_k = n || 10_000
    normalizer = if n, do: harmonic_generalized(n, s), else: riemann_zeta(s)

    if p == 0.0 do
      1
    else
      find_quantile(s, normalizer, p, 1, 0.0, max_k)
    end
  end

  defp find_quantile(_s, _normalizer, _p, k, _cumulative, max_k) when k > max_k, do: max_k

  defp find_quantile(s, normalizer, p, k, cumulative, max_k) do
    new_cumulative = cumulative + 1 / (:math.pow(k, s) * normalizer)

    if new_cumulative >= p do
      k
    else
      find_quantile(s, normalizer, p, k + 1, new_cumulative, max_k)
    end
  end

  @doc """
  Mean of the Zipf distribution.

  For finite support: E[X] = H_{n,s-1} / H_{n,s}
  For infinite support (s > 2): E[X] = zeta(s-1) / zeta(s)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> mean = Zipf.mean(dist)
      iex> mean > 1.0 and mean < 3.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 3.0)
      iex> mean = Zipf.mean(dist)
      iex> mean > 1.0 and mean < 2.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 1.5)
      iex> mean = Zipf.mean(dist)
      iex> mean == :infinity or mean > 100
      true
  """
  @impl true
  @spec mean(t()) :: float() | :infinity
  def mean(%__MODULE__{s: s, n: n}) do
    if n do
      # Finite support
      h_n_s = harmonic_generalized(n, s)
      h_n_s_minus_1 = harmonic_generalized(n, s - 1)
      h_n_s_minus_1 / h_n_s
    else
      # Infinite support - only defined for s > 2
      if s > 2 do
        riemann_zeta(s - 1) / riemann_zeta(s)
      else
        :infinity
      end
    end
  end

  @doc """
  Variance of the Zipf distribution.

  For finite support: Var(X) = H_{n,s-2}/H_{n,s} - (H_{n,s-1}/H_{n,s})^2
  For infinite support (s > 3): Var(X) = zeta(s-2)/zeta(s) - (zeta(s-1)/zeta(s))^2

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 10)
      iex> var = Zipf.variance(dist)
      iex> var > 0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 4.0)
      iex> var = Zipf.variance(dist)
      iex> var > 0 and var < 1
      true

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.5)
      iex> var = Zipf.variance(dist)
      iex> var == :infinity or var > 100
      true
  """
  @impl true
  @spec variance(t()) :: float() | :infinity
  def variance(%__MODULE__{s: s, n: n}) do
    if n do
      # Finite support
      h_n_s = harmonic_generalized(n, s)
      h_n_s_minus_1 = harmonic_generalized(n, s - 1)
      h_n_s_minus_2 = harmonic_generalized(n, s - 2)

      h_n_s_minus_2 / h_n_s - :math.pow(h_n_s_minus_1 / h_n_s, 2)
    else
      # Infinite support - only defined for s > 3
      if s > 3 do
        zeta_s = riemann_zeta(s)
        zeta_s_minus_1 = riemann_zeta(s - 1)
        zeta_s_minus_2 = riemann_zeta(s - 2)

        zeta_s_minus_2 / zeta_s - :math.pow(zeta_s_minus_1 / zeta_s, 2)
      else
        :infinity
      end
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate Zipf distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> Zipf.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = %PrismaticMonteCarlo.Distributions.Zipf{s: 0.5, n: nil}
      iex> Zipf.validate(dist)
      {:error, :s_must_be_greater_than_one_for_infinite_support}

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = %PrismaticMonteCarlo.Distributions.Zipf{s: 2.0, n: 0}
      iex> Zipf.validate(dist)
      {:error, :n_must_be_positive}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{s: s, n: n}) do
    cond do
      s <= 0 -> {:error, :s_must_be_positive}
      n && n <= 0 -> {:error, :n_must_be_positive}
      !n && s <= 1 -> {:error, :s_must_be_greater_than_one_for_infinite_support}
      true -> :ok
    end
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Mode of the Zipf distribution (always 1).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> Zipf.mode(dist)
      1
  """
  @impl true
  @spec mode(t()) :: pos_integer()
  def mode(%__MODULE__{}), do: 1

  @doc """
  Entropy of the Zipf distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 100)
      iex> entropy = Zipf.entropy(dist)
      iex> entropy > 0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{s: s, n: n}) do
    max_k = n || 1000
    normalizer = if n, do: harmonic_generalized(n, s), else: riemann_zeta(s)

    -Enum.reduce(1..max_k, 0.0, fn k, acc ->
      p_k = 1 / (:math.pow(k, s) * normalizer)

      if p_k > 0 do
        acc + p_k * :math.log(p_k)
      else
        acc
      end
    end)
  end

  @doc """
  Support of the Zipf distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0, n: 100)
      iex> Zipf.support(dist)
      {1, 100}

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 2.0)
      iex> Zipf.support(dist)
      {1, :infinity}
  """
  @impl true
  @spec support(t()) :: {pos_integer(), pos_integer() | :infinity}
  def support(%__MODULE__{n: n}) do
    {1, n || :infinity}
  end

  @doc """
  Skewness of the Zipf distribution (approximation).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Zipf
      iex> dist = Zipf.new(s: 4.0, n: 100)
      iex> skew = Zipf.skewness(dist)
      iex> skew > 0
      true
  """
  @impl true
  @spec skewness(t()) :: float() | :infinity
  def skewness(%__MODULE__{s: s, n: n}) do
    if n do
      # Numerical calculation for finite support
      h_n_s = harmonic_generalized(n, s)
      mu = mean(%__MODULE__{s: s, n: n})
      var = variance(%__MODULE__{s: s, n: n})
      sigma = :math.sqrt(var)

      third_moment =
        Enum.reduce(1..n, 0.0, fn k, acc ->
          p_k = 1 / (:math.pow(k, s) * h_n_s)
          acc + p_k * :math.pow((k - mu) / sigma, 3)
        end)

      third_moment
    else
      if s > 4 do
        # Only defined for s > 4 for infinite support
        zeta_s = riemann_zeta(s)
        mu = mean(%__MODULE__{s: s, n: nil})
        var = variance(%__MODULE__{s: s, n: nil})
        sigma = :math.sqrt(var)

        # Approximate using finite sum
        Enum.reduce(1..1000, 0.0, fn k, acc ->
          p_k = 1 / (:math.pow(k, s) * zeta_s)
          acc + p_k * :math.pow((k - mu) / sigma, 3)
        end)
      else
        :infinity
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  # Generalized harmonic number H_{n,s} = sum_{k=1}^n 1/k^s
  defp harmonic_generalized(n, s) do
    Enum.reduce(1..n, 0.0, fn k, acc ->
      acc + 1 / :math.pow(k, s)
    end)
  end

  # Riemann zeta function approximation for s > 1
  defp riemann_zeta(s) when s > 1 do
    # Use series expansion with Euler-Maclaurin correction
    n = 100
    sum = Enum.reduce(1..n, 0.0, fn k, acc -> acc + 1 / :math.pow(k, s) end)

    # Add tail approximation
    sum + 1 / ((s - 1) * :math.pow(n, s - 1)) + 0.5 / :math.pow(n, s)
  end

  defp riemann_zeta(_s), do: :infinity
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution,
  for: PrismaticMonteCarlo.Distributions.Zipf do
  alias PrismaticMonteCarlo.Distributions.Zipf

  def sample(dist, _params), do: Zipf.sample(dist)
  def sample_n(dist, n, _params), do: Zipf.sample_n(dist, n)
  def pdf(dist, x, _params), do: Zipf.pmf(dist, trunc(x))
  def cdf(dist, x, _params), do: Zipf.cdf(dist, x)
  def quantile(dist, p, _params), do: Zipf.quantile(dist, p)

  def statistics(dist, _params) do
    mean_val = Zipf.mean(dist)
    var_val = Zipf.variance(dist)

    std_dev_val =
      case var_val do
        :infinity -> :infinity
        v -> :math.sqrt(v)
      end

    %{
      mean: mean_val,
      variance: var_val,
      std_dev: std_dev_val,
      skewness: nil,
      kurtosis: nil,
      mode: Zipf.mode(dist),
      median: nil,
      entropy: Zipf.entropy(dist),
      support: Zipf.support(dist)
    }
  end

  def validate_params(dist, _params), do: Zipf.validate(dist)
end
