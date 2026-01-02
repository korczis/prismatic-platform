defmodule PrismaticMonteCarlo.Distributions.Hypergeometric do
  @moduledoc """
  Hypergeometric distribution implementation.

  The hypergeometric distribution describes the probability of k successes
  in n draws from a finite population of size N containing K success states,
  without replacement.

  ## Mathematical Definition

  ### Parameters
  - `N` (population_size): Total number of items in the population (N >= 0)
  - `K` (success_states): Number of success states in the population (0 <= K <= N)
  - `n` (draws): Number of draws (0 <= n <= N)

  ### Probability Mass Function (PMF)

      P(X = k) = C(K, k) * C(N - K, n - k) / C(N, n)

  where C(a, b) is the binomial coefficient "a choose b".

  Valid for: max(0, n + K - N) <= k <= min(K, n)

  ### Cumulative Distribution Function (CDF)

      F(x) = sum_{i=0}^{floor(x)} P(X = i)

  ### Mean

      E[X] = n * K / N

  ### Variance

      Var(X) = n * K * (N - K) * (N - n) / (N^2 * (N - 1))

  ## Use Cases

  - Quality control (sampling without replacement)
  - Card games (probability of drawing specific cards)
  - Ecological studies (capture-recapture)
  - Statistical hypothesis testing (Fisher's exact test)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> dist.population_size
      50
      iex> dist.success_states
      10
      iex> dist.draws
      5

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 20, success_states: 7, draws: 6)
      iex> Float.round(Hypergeometric.mean(dist), 4)
      2.1

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 30, draws: 10)
      iex> pmf = Hypergeometric.pmf(dist, 3)
      iex> pmf > 0.2 and pmf < 0.3
      true
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:population_size, :success_states, :draws]
  defstruct [:population_size, :success_states, :draws]

  @typedoc "Hypergeometric distribution struct"
  @type t :: %__MODULE__{
          population_size: non_neg_integer(),
          success_states: non_neg_integer(),
          draws: non_neg_integer()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new hypergeometric distribution.

  ## Parameters

  - `population_size` (N): Total population size (positive integer)
  - `success_states` (K): Number of success states (0 <= K <= N)
  - `draws` (n): Number of draws (0 <= n <= N)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 52, success_states: 13, draws: 5)
      iex> dist.population_size
      52

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 20, draws: 10)
      iex> dist.success_states
      20

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 30, success_states: 15, draws: 8)
      iex> dist.draws
      8
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    population_size = Keyword.fetch!(opts, :population_size)
    success_states = Keyword.fetch!(opts, :success_states)
    draws = Keyword.fetch!(opts, :draws)

    %__MODULE__{
      population_size: population_size,
      success_states: success_states,
      draws: draws
    }
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the hypergeometric distribution.

  Uses the inverse transform method with the PMF.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> sample = Hypergeometric.sample(dist)
      iex> is_integer(sample) and sample >= 0 and sample <= 5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 20, success_states: 10, draws: 5)
      iex> sample = Hypergeometric.sample(dist)
      iex> sample >= 0 and sample <= 5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 50, draws: 10)
      iex> samples = for _ <- 1..100, do: Hypergeometric.sample(dist)
      iex> Enum.all?(samples, &(is_integer(&1) and &1 >= 0 and &1 <= 10))
      true
  """
  @impl true
  @spec sample(t()) :: non_neg_integer()
  def sample(%__MODULE__{} = dist) do
    %{population_size: n_total, success_states: k_success, draws: n_draws} = dist

    # Simulation: draw without replacement
    simulate_draws(n_total, k_success, n_draws, 0)
  end

  defp simulate_draws(_n_total, _k_success, 0, successes), do: successes

  defp simulate_draws(n_total, k_success, n_remaining, successes) when n_total > 0 do
    # Probability of drawing a success
    prob = k_success / n_total
    drawn_success = :rand.uniform() < prob

    if drawn_success do
      simulate_draws(n_total - 1, k_success - 1, n_remaining - 1, successes + 1)
    else
      simulate_draws(n_total - 1, k_success, n_remaining - 1, successes)
    end
  end

  defp simulate_draws(_, _, _, successes), do: successes

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Probability mass function (PMF) for the hypergeometric distribution.

  P(X = k) = C(K, k) * C(N - K, n - k) / C(N, n)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> pmf = Hypergeometric.pmf(dist, 1)
      iex> pmf > 0.3 and pmf < 0.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 20, success_states: 5, draws: 3)
      iex> Hypergeometric.pmf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 10, success_states: 5, draws: 3)
      iex> total = Enum.sum(for k <- 0..3, do: Hypergeometric.pmf(dist, k))
      iex> abs(total - 1.0) < 0.0001
      true
  """
  @spec pmf(t(), integer()) :: float()
  def pmf(%__MODULE__{} = dist, k) when is_integer(k) do
    %{population_size: n_total, success_states: k_success, draws: n_draws} = dist

    min_k = max(0, n_draws + k_success - n_total)
    max_k = min(k_success, n_draws)

    if k < min_k or k > max_k do
      0.0
    else
      # Use log-binomials for numerical stability
      log_num =
        log_binomial(k_success, k) + log_binomial(n_total - k_success, n_draws - k)

      log_den = log_binomial(n_total, n_draws)

      :math.exp(log_num - log_den)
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

    iex> PrismaticMonteCarlo.Distributions.Hypergeometric.pdf(match_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Hypergeometric.pdf(match_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Hypergeometric.pdf(match_3, arg_3)
    result
  """
  def pdf(%__MODULE__{} = dist, x), do: pmf(dist, trunc(x))

  @doc """
  Cumulative distribution function (CDF) for the hypergeometric distribution.

  F(x) = P(X <= x) = sum_{k=0}^{floor(x)} P(X = k)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> cdf = Hypergeometric.cdf(dist, 2)
      iex> cdf > 0.5 and cdf < 1.0
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 20, success_states: 5, draws: 3)
      iex> Hypergeometric.cdf(dist, -1)
      0.0

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 30, success_states: 10, draws: 5)
      iex> cdf = Hypergeometric.cdf(dist, 10)
      iex> abs(cdf - 1.0) < 0.0001
      true
  """
  @impl true
  @spec cdf(t(), number()) :: float()
  def cdf(%__MODULE__{} = dist, x) do
    %{population_size: n_total, success_states: k_success, draws: n_draws} = dist

    min_k = max(0, n_draws + k_success - n_total)
    max_k = min(k_success, n_draws)
    floor_x = floor(x)

    cond do
      floor_x < min_k -> 0.0
      floor_x >= max_k -> 1.0
      true -> Enum.reduce(min_k..floor_x, 0.0, fn k, acc -> acc + pmf(dist, k) end)
    end
  end

  @doc """
  Quantile function (inverse CDF) for the hypergeometric distribution.

  Returns the smallest k such that P(X <= k) >= p.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> q = Hypergeometric.quantile(dist, 0.5)
      iex> is_integer(q) and q >= 0 and q <= 5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 30, draws: 10)
      iex> Hypergeometric.quantile(dist, 0.0)
      0

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 20, success_states: 10, draws: 5)
      iex> q = Hypergeometric.quantile(dist, 1.0)
      iex> q == 5
      true
  """
  @impl true
  @spec quantile(t(), float()) :: non_neg_integer()
  def quantile(%__MODULE__{} = dist, p) when p >= 0 and p <= 1 do
    %{population_size: n_total, success_states: k_success, draws: n_draws} = dist

    min_k = max(0, n_draws + k_success - n_total)
    max_k = min(k_success, n_draws)

    find_quantile(dist, p, min_k, max_k, 0.0)
  end

  defp find_quantile(_dist, _p, current, max_k, _cumulative) when current > max_k, do: max_k

  defp find_quantile(dist, p, current, max_k, cumulative) do
    new_cumulative = cumulative + pmf(dist, current)

    if new_cumulative >= p do
      current
    else
      find_quantile(dist, p, current + 1, max_k, new_cumulative)
    end
  end

  @doc """
  Mean of the hypergeometric distribution.

  E[X] = n * K / N

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> Hypergeometric.mean(dist)
      1.0

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 25, draws: 20)
      iex> Hypergeometric.mean(dist)
      5.0

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 200, success_states: 50, draws: 40)
      iex> Hypergeometric.mean(dist)
      10.0
  """
  @impl true
  @spec mean(t()) :: float()
  def mean(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    draws * k / n
  end

  @doc """
  Variance of the hypergeometric distribution.

  Var(X) = n * K * (N - K) * (N - n) / (N^2 * (N - 1))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> var = Hypergeometric.variance(dist)
      iex> var > 0.7 and var < 0.8
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 50, draws: 10)
      iex> var = Hypergeometric.variance(dist)
      iex> var > 2.0 and var < 2.5
      true

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 10, success_states: 5, draws: 5)
      iex> var = Hypergeometric.variance(dist)
      iex> var > 0.6 and var < 0.7
      true
  """
  @impl true
  @spec variance(t()) :: float()
  def variance(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    if n <= 1 do
      0.0
    else
      draws * k * (n - k) * (n - draws) / (n * n * (n - 1))
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate hypergeometric distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> Hypergeometric.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = %PrismaticMonteCarlo.Distributions.Hypergeometric{population_size: 10, success_states: 15, draws: 5}
      iex> Hypergeometric.validate(dist)
      {:error, :success_states_exceeds_population}

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = %PrismaticMonteCarlo.Distributions.Hypergeometric{population_size: 10, success_states: 5, draws: 15}
      iex> Hypergeometric.validate(dist)
      {:error, :draws_exceeds_population}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    cond do
      n < 0 -> {:error, :population_size_must_be_non_negative}
      k < 0 -> {:error, :success_states_must_be_non_negative}
      draws < 0 -> {:error, :draws_must_be_non_negative}
      k > n -> {:error, :success_states_exceeds_population}
      draws > n -> {:error, :draws_exceeds_population}
      true -> :ok
    end
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Mode of the hypergeometric distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> mode = Hypergeometric.mode(dist)
      iex> is_integer(mode)
      true
  """
  @impl true
  @spec mode(t()) :: non_neg_integer()
  def mode(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    floor((draws + 1) * (k + 1) / (n + 2))
  end

  @doc """
  Skewness of the hypergeometric distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 100, success_states: 50, draws: 20)
      iex> skew = Hypergeometric.skewness(dist)
      iex> is_float(skew)
      true
  """
  @impl true
  @spec skewness(t()) :: float()
  def skewness(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    if n <= 2 do
      0.0
    else
      num = (n - 2 * k) * :math.sqrt(n - 1) * (n - 2 * draws)
      den = :math.sqrt(draws * k * (n - k) * (n - draws)) * (n - 2)
      num / den
    end
  end

  @doc """
  Support of the hypergeometric distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Hypergeometric
      iex> dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      iex> {min_val, max_val} = Hypergeometric.support(dist)
      iex> min_val >= 0 and max_val <= 5
      true
  """
  @impl true
  @spec support(t()) :: {non_neg_integer(), non_neg_integer()}
  def support(%__MODULE__{population_size: n, success_states: k, draws: draws}) do
    min_k = max(0, draws + k - n)
    max_k = min(k, draws)
    {min_k, max_k}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp log_binomial(n, k) when k < 0 or k > n, do: :neg_infinity
  defp log_binomial(_n, 0), do: 0.0
  defp log_binomial(n, n), do: 0.0

  defp log_binomial(n, k) do
    lgamma(n + 1) - lgamma(k + 1) - lgamma(n - k + 1)
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution,
  for: PrismaticMonteCarlo.Distributions.Hypergeometric do
  alias PrismaticMonteCarlo.Distributions.Hypergeometric

  def sample(dist, _params), do: Hypergeometric.sample(dist)
  def sample_n(dist, n, _params), do: Hypergeometric.sample_n(dist, n)
  def pdf(dist, x, _params), do: Hypergeometric.pmf(dist, trunc(x))
  def cdf(dist, x, _params), do: Hypergeometric.cdf(dist, x)
  def quantile(dist, p, _params), do: Hypergeometric.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Hypergeometric.mean(dist),
      variance: Hypergeometric.variance(dist),
      std_dev: :math.sqrt(Hypergeometric.variance(dist)),
      skewness: Hypergeometric.skewness(dist),
      kurtosis: nil,
      mode: Hypergeometric.mode(dist),
      median: nil,
      entropy: nil,
      support: Hypergeometric.support(dist)
    }
  end

  def validate_params(dist, _params), do: Hypergeometric.validate(dist)
end
