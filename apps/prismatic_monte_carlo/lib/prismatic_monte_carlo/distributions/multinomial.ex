defmodule PrismaticMonteCarlo.Distributions.Multinomial do
  @moduledoc """
  Multinomial distribution implementation.

  The multinomial distribution is a generalization of the binomial distribution.
  It models the probability of counts for each of k different outcomes in n
  independent trials, where each trial has k possible outcomes with fixed
  probabilities.

  ## Mathematical Definition

  ### Parameters
  - `n` (trials): Number of trials (n >= 1)
  - `p` (probabilities): Vector of k probabilities [p_1, p_2, ..., p_k] where sum(p_i) = 1

  ### Probability Mass Function (PMF)

      P(X_1 = x_1, ..., X_k = x_k) = n! / (x_1! * ... * x_k!) * p_1^x_1 * ... * p_k^x_k

  where sum(x_i) = n

  ### Mean (for each component)

      E[X_i] = n * p_i

  ### Variance (for each component)

      Var(X_i) = n * p_i * (1 - p_i)

  ### Covariance

      Cov(X_i, X_j) = -n * p_i * p_j  (for i != j)

  ## Use Cases

  - Text analysis (document-term matrices)
  - Genetics (allele frequencies)
  - Polling and elections
  - Machine learning (softmax outputs)
  - Market basket analysis

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      iex> dist.trials
      10
      iex> dist.probabilities
      [0.2, 0.3, 0.5]

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 100, probabilities: [0.25, 0.25, 0.25, 0.25])
      iex> means = Multinomial.mean(dist)
      iex> length(means)
      4
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:trials, :probabilities]
  defstruct [:trials, :probabilities]

  @typedoc "Multinomial distribution struct"
  @type t :: %__MODULE__{
          trials: pos_integer(),
          probabilities: [float()]
        }

  @typedoc "Outcome vector (counts for each category)"
  @type outcome :: [non_neg_integer()]

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new multinomial distribution.

  ## Parameters

  - `trials` (n): Number of trials (positive integer)
  - `probabilities` (p): List of probabilities summing to 1

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> dist.trials
      10

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 100, probabilities: [0.1, 0.2, 0.3, 0.4])
      iex> length(dist.probabilities)
      4

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 50, probabilities: [1/3, 1/3, 1/3])
      iex> dist.trials
      50
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    trials = Keyword.fetch!(opts, :trials)
    probabilities = Keyword.fetch!(opts, :probabilities)

    %__MODULE__{
      trials: trials,
      probabilities: probabilities
    }
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the multinomial distribution.

  Returns a list of counts for each category.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> sample = Multinomial.sample(dist)
      iex> length(sample) == 2 and Enum.sum(sample) == 10
      true

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 100, probabilities: [0.25, 0.25, 0.25, 0.25])
      iex> sample = Multinomial.sample(dist)
      iex> Enum.sum(sample)
      100

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 50, probabilities: [0.1, 0.2, 0.3, 0.4])
      iex> sample = Multinomial.sample(dist)
      iex> Enum.all?(sample, &(&1 >= 0))
      true
  """
  @impl true
  @spec sample(t()) :: outcome()
  def sample(%__MODULE__{trials: n, probabilities: probs}) do
    # Build cumulative probabilities
    cumulative = build_cumulative(probs)

    # Generate n trials
    counts = List.duplicate(0, length(probs))

    Enum.reduce(1..n, counts, fn _, acc ->
      u = :rand.uniform()
      category = find_category(cumulative, u, 0)
      List.update_at(acc, category, &(&1 + 1))
    end)
  end

  defp build_cumulative(probs) do
    {cumulative, _} =
      Enum.map_reduce(probs, 0.0, fn p, acc ->
        new_acc = acc + p
        {new_acc, new_acc}
      end)

    cumulative
  end

  defp find_category([], _u, idx), do: idx - 1

  defp find_category([cum | rest], u, idx) do
    if u <= cum do
      idx
    else
      find_category(rest, u, idx + 1)
    end
  end

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Probability mass function (PMF) for the multinomial distribution.

  P(X = x) = n! / (x_1! * ... * x_k!) * prod(p_i^x_i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 3, probabilities: [0.5, 0.5])
      iex> pmf = Multinomial.pmf(dist, [1, 2])
      iex> abs(pmf - 0.375) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 4, probabilities: [0.25, 0.25, 0.25, 0.25])
      iex> pmf = Multinomial.pmf(dist, [1, 1, 1, 1])
      iex> pmf > 0.09 and pmf < 0.10
      true

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> Multinomial.pmf(dist, [3, 3])
      0.0
  """
  @spec pmf(t(), outcome()) :: float()
  def pmf(%__MODULE__{trials: n, probabilities: probs}, x) when is_list(x) do
    k = length(probs)

    cond do
      length(x) != k ->
        0.0

      Enum.sum(x) != n ->
        0.0

      Enum.any?(x, &(&1 < 0)) ->
        0.0

      true ->
        # Calculate log-PMF for numerical stability
        log_multinomial = lgamma(n + 1) - Enum.reduce(x, 0.0, &(lgamma(&1 + 1) + &2))

        log_prob =
          Enum.zip(probs, x)
          |> Enum.reduce(0.0, fn {p, xi}, acc ->
            if xi == 0 do
              acc
            else
              acc + xi * :math.log(p)
            end
          end)

        :math.exp(log_multinomial + log_prob)
    end
  end

  def pmf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Alias for pmf/2 - probability mass function.

  For multinomial, x should be a list of counts.
  """
  @impl true
  @spec pdf(t(), term()) :: float()
  @doc """
  Executes pdf.

    iex> PrismaticMonteCarlo.Distributions.Multinomial.pdf(match_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Multinomial.pdf(match_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Multinomial.pdf(match_3, arg_3)
    result
  """
  def pdf(%__MODULE__{} = dist, x) when is_list(x), do: pmf(dist, x)
  def pdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Cumulative distribution function is not well-defined for multinomial.

  Returns 0.0 as CDF is computationally infeasible for multivariate discrete distributions.
  Use simulation-based methods instead.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> Multinomial.cdf(dist, [5, 5])
      0.0
  """
  @impl true
  @spec cdf(t(), term()) :: float()
  def cdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Quantile function is not well-defined for multinomial distributions.

  Returns nil as the concept of quantile doesn't extend naturally to multivariate distributions.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> Multinomial.quantile(dist, 0.5)
      nil
  """
  @impl true
  @spec quantile(t(), float()) :: nil
  def quantile(%__MODULE__{}, _p), do: nil

  @doc """
  Mean vector of the multinomial distribution.

  E[X_i] = n * p_i

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      iex> Multinomial.mean(dist)
      [2.0, 3.0, 5.0]

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 100, probabilities: [0.5, 0.5])
      iex> Multinomial.mean(dist)
      [50.0, 50.0]

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 60, probabilities: [1/3, 1/3, 1/3])
      iex> means = Multinomial.mean(dist)
      iex> Enum.all?(means, &(abs(&1 - 20.0) < 0.001))
      true
  """
  @impl true
  @spec mean(t()) :: [float()]
  def mean(%__MODULE__{trials: n, probabilities: probs}) do
    Enum.map(probs, &(&1 * n))
  end

  @doc """
  Variance vector of the multinomial distribution (diagonal of covariance matrix).

  Var(X_i) = n * p_i * (1 - p_i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> vars = Multinomial.variance(dist)
      iex> Enum.all?(vars, &(abs(&1 - 2.5) < 0.001))
      true

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 100, probabilities: [0.2, 0.8])
      iex> [var1, var2] = Multinomial.variance(dist)
      iex> abs(var1 - 16.0) < 0.001 and abs(var2 - 16.0) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 50, probabilities: [0.25, 0.25, 0.25, 0.25])
      iex> vars = Multinomial.variance(dist)
      iex> Enum.all?(vars, &(abs(&1 - 9.375) < 0.001))
      true
  """
  @impl true
  @spec variance(t()) :: [float()]
  def variance(%__MODULE__{trials: n, probabilities: probs}) do
    Enum.map(probs, &(n * &1 * (1 - &1)))
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate multinomial distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.3, 0.3, 0.4])
      iex> Multinomial.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = %PrismaticMonteCarlo.Distributions.Multinomial{trials: 0, probabilities: [0.5, 0.5]}
      iex> Multinomial.validate(dist)
      {:error, :trials_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = %PrismaticMonteCarlo.Distributions.Multinomial{trials: 10, probabilities: [0.3, 0.3]}
      iex> Multinomial.validate(dist)
      {:error, :probabilities_must_sum_to_one}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{trials: n, probabilities: probs}) do
    prob_sum = Enum.sum(probs)

    cond do
      n <= 0 -> {:error, :trials_must_be_positive}
      length(probs) < 2 -> {:error, :need_at_least_two_categories}
      Enum.any?(probs, &(&1 < 0)) -> {:error, :probabilities_must_be_non_negative}
      Enum.any?(probs, &(&1 > 1)) -> {:error, :probabilities_must_not_exceed_one}
      abs(prob_sum - 1.0) > 1.0e-10 -> {:error, :probabilities_must_sum_to_one}
      true -> :ok
    end
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Covariance matrix of the multinomial distribution.

  Cov(X_i, X_j) = -n * p_i * p_j for i != j
  Cov(X_i, X_i) = Var(X_i) = n * p_i * (1 - p_i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> cov = Multinomial.covariance_matrix(dist)
      iex> length(cov) == 2 and length(hd(cov)) == 2
      true
  """
  @spec covariance_matrix(t()) :: [[float()]]
  def covariance_matrix(%__MODULE__{trials: n, probabilities: probs}) do
    k = length(probs)

    for i <- 0..(k - 1) do
      for j <- 0..(k - 1) do
        pi = Enum.at(probs, i)
        pj = Enum.at(probs, j)

        if i == j do
          n * pi * (1 - pi)
        else
          -n * pi * pj
        end
      end
    end
  end

  @doc """
  Number of categories (k) in the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      iex> Multinomial.categories(dist)
      3
  """
  @spec categories(t()) :: pos_integer()
  def categories(%__MODULE__{probabilities: probs}), do: length(probs)

  @doc """
  Entropy of the multinomial distribution (approximation).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> entropy = Multinomial.entropy(dist)
      iex> entropy > 0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{trials: n, probabilities: probs}) do
    # Approximate entropy using Stirling's approximation
    k = length(probs)

    base_entropy =
      Enum.reduce(probs, 0.0, fn p, acc ->
        if p > 0 do
          acc - p * :math.log(p)
        else
          acc
        end
      end)

    # Scale by n and add correction
    n * base_entropy + 0.5 * (k - 1) * :math.log(2 * :math.pi() * n / :math.exp(1))
  end

  @doc """
  Mode of the multinomial distribution.

  Returns the most likely outcome vector.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> mode = Multinomial.mode(dist)
      iex> Enum.sum(mode) == 10
      true
  """
  @impl true
  @spec mode(t()) :: outcome()
  def mode(%__MODULE__{trials: n, probabilities: probs}) do
    # Initial allocation based on floor(n * p_i)
    initial = Enum.map(probs, &floor(n * &1))
    remaining = n - Enum.sum(initial)

    if remaining == 0 do
      initial
    else
      # Allocate remaining based on fractional parts
      fractional_parts =
        probs
        |> Enum.with_index()
        |> Enum.map(fn {p, i} -> {n * p - floor(n * p), i} end)
        |> Enum.sort_by(&elem(&1, 0), :desc)
        |> Enum.take(remaining)
        |> Enum.map(&elem(&1, 1))

      Enum.reduce(fractional_parts, initial, fn idx, acc ->
        List.update_at(acc, idx, &(&1 + 1))
      end)
    end
  end

  @doc """
  Support description for the multinomial distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Multinomial
      iex> dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      iex> Multinomial.support(dist)
      {:multinomial, 10, 2}
  """
  @impl true
  @spec support(t()) :: {:multinomial, pos_integer(), pos_integer()}
  def support(%__MODULE__{trials: n, probabilities: probs}) do
    {:multinomial, n, length(probs)}
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution,
  for: PrismaticMonteCarlo.Distributions.Multinomial do
  alias PrismaticMonteCarlo.Distributions.Multinomial

  def sample(dist, _params), do: Multinomial.sample(dist)
  def sample_n(dist, n, _params), do: Multinomial.sample_n(dist, n)
  def pdf(dist, x, _params), do: Multinomial.pmf(dist, x)
  def cdf(dist, x, _params), do: Multinomial.cdf(dist, x)
  def quantile(dist, p, _params), do: Multinomial.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Multinomial.mean(dist),
      variance: Multinomial.variance(dist),
      std_dev: Enum.map(Multinomial.variance(dist), &:math.sqrt/1),
      skewness: nil,
      kurtosis: nil,
      mode: Multinomial.mode(dist),
      median: nil,
      entropy: Multinomial.entropy(dist),
      support: Multinomial.support(dist)
    }
  end

  def validate_params(dist, _params), do: Multinomial.validate(dist)
end
