defmodule PrismaticMonteCarlo.Distributions.Dirichlet do
  @moduledoc """
  Dirichlet distribution implementation.

  The Dirichlet distribution is a multivariate generalization of the Beta distribution.
  It is a distribution over probability vectors (points on the probability simplex),
  making it the conjugate prior for the multinomial distribution.

  ## Mathematical Definition

  ### Parameters
  - `alpha` (concentration): Vector of k concentration parameters [alpha_1, ..., alpha_k] where alpha_i > 0

  ### Probability Density Function (PDF)

      f(x_1, ..., x_k; alpha_1, ..., alpha_k) =
          (1 / B(alpha)) * prod(x_i^(alpha_i - 1))

  where B(alpha) = prod(Gamma(alpha_i)) / Gamma(sum(alpha_i))

  Domain: Probability simplex where sum(x_i) = 1 and x_i >= 0

  ### Mean

      E[X_i] = alpha_i / alpha_0

  where alpha_0 = sum(alpha_i)

  ### Variance

      Var(X_i) = alpha_i * (alpha_0 - alpha_i) / (alpha_0^2 * (alpha_0 + 1))

  ### Covariance

      Cov(X_i, X_j) = -alpha_i * alpha_j / (alpha_0^2 * (alpha_0 + 1))  (for i != j)

  ## Use Cases

  - Bayesian inference (prior for multinomial)
  - Topic modeling (LDA)
  - Document clustering
  - Allele frequency modeling
  - Mixture model priors

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      iex> length(dist.alpha)
      3

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [2.0, 2.0])
      iex> means = Dirichlet.mean(dist)
      iex> Enum.all?(means, &(abs(&1 - 0.5) < 0.001))
      true
  """

  use PrismaticMonteCarlo.Distributions.Base

  @enforce_keys [:alpha]
  defstruct [:alpha]

  @typedoc "Dirichlet distribution struct"
  @type t :: %__MODULE__{
          alpha: [float()]
        }

  @typedoc "Point on the probability simplex"
  @type simplex_point :: [float()]

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Create a new Dirichlet distribution.

  ## Parameters

  - `alpha`: Vector of concentration parameters (all positive)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> dist.alpha
      [1.0, 1.0]

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [0.5, 0.5, 0.5])
      iex> length(dist.alpha)
      3

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [10.0, 5.0, 2.0, 1.0])
      iex> length(dist.alpha)
      4
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    alpha = Keyword.fetch!(opts, :alpha)

    %__MODULE__{alpha: alpha}
  end

  # ============================================================================
  # Sampler Behaviour Implementation
  # ============================================================================

  @doc """
  Generate a single sample from the Dirichlet distribution.

  Uses the gamma distribution method: sample gamma(alpha_i, 1) for each component
  and normalize.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      iex> sample = Dirichlet.sample(dist)
      iex> length(sample) == 3 and abs(Enum.sum(sample) - 1.0) < 0.0001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [10.0, 10.0])
      iex> sample = Dirichlet.sample(dist)
      iex> Enum.all?(sample, &(&1 >= 0 and &1 <= 1))
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [0.5, 0.5])
      iex> samples = for _ <- 1..100, do: Dirichlet.sample(dist)
      iex> Enum.all?(samples, &(abs(Enum.sum(&1) - 1.0) < 0.0001))
      true
  """
  @impl true
  @spec sample(t()) :: simplex_point()
  def sample(%__MODULE__{alpha: alpha}) do
    # Sample from Gamma(alpha_i, 1) for each component
    gamma_samples = Enum.map(alpha, &gamma_sample/1)
    total = Enum.sum(gamma_samples)

    # Normalize to sum to 1
    Enum.map(gamma_samples, &(&1 / total))
  end

  # ============================================================================
  # Statistical Behaviour Implementation
  # ============================================================================

  @doc """
  Probability density function (PDF) for the Dirichlet distribution.

  f(x; alpha) = (1 / B(alpha)) * prod(x_i^(alpha_i - 1))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> pdf = Dirichlet.pdf(dist, [0.5, 0.5])
      iex> abs(pdf - 1.0) < 0.001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [2.0, 2.0])
      iex> pdf = Dirichlet.pdf(dist, [0.5, 0.5])
      iex> pdf > 1.4 and pdf < 1.6
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      iex> Dirichlet.pdf(dist, [0.5, 0.5])
      0.0
  """
  @impl true
  @spec pdf(t(), simplex_point()) :: float()
  def pdf(%__MODULE__{alpha: alpha}, x) when is_list(x) do
    k = length(alpha)

    cond do
      length(x) != k ->
        0.0

      not valid_simplex_point?(x) ->
        0.0

      true ->
        # Calculate log-PDF for numerical stability
        log_beta = log_multivariate_beta(alpha)

        log_prod =
          Enum.zip(alpha, x)
          |> Enum.reduce(0.0, fn {a, xi}, acc ->
            if xi <= 0 and a < 1 do
              # Handle boundary case
              :neg_infinity
            else
              acc + (a - 1) * :math.log(max(xi, 1.0e-300))
            end
          end)

        if log_prod == :neg_infinity do
          0.0
        else
          :math.exp(log_prod - log_beta)
        end
    end
  end

  def pdf(%__MODULE__{}, _x), do: 0.0

  defp valid_simplex_point?(x) do
    all_non_negative = Enum.all?(x, &(&1 >= 0))
    sums_to_one = abs(Enum.sum(x) - 1.0) < 1.0e-10
    all_non_negative and sums_to_one
  end

  @doc """
  Cumulative distribution function is not well-defined for Dirichlet.

  Returns 0.0 as CDF is computationally infeasible for multivariate continuous distributions.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> Dirichlet.cdf(dist, [0.5, 0.5])
      0.0
  """
  @impl true
  @spec cdf(t(), term()) :: float()
  def cdf(%__MODULE__{}, _x), do: 0.0

  @doc """
  Quantile function is not well-defined for Dirichlet distributions.

  Returns nil as the concept of quantile doesn't extend naturally to multivariate distributions.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> Dirichlet.quantile(dist, 0.5)
      nil
  """
  @impl true
  @spec quantile(t(), float()) :: nil
  def quantile(%__MODULE__{}, _p), do: nil

  @doc """
  Mean vector of the Dirichlet distribution.

  E[X_i] = alpha_i / alpha_0 where alpha_0 = sum(alpha_i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> Dirichlet.mean(dist)
      [0.5, 0.5]

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [2.0, 3.0, 5.0])
      iex> means = Dirichlet.mean(dist)
      iex> abs(Enum.sum(means) - 1.0) < 0.0001
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [10.0, 20.0, 30.0, 40.0])
      iex> [m1, m2, m3, m4] = Dirichlet.mean(dist)
      iex> abs(m1 - 0.1) < 0.001 and abs(m4 - 0.4) < 0.001
      true
  """
  @impl true
  @spec mean(t()) :: [float()]
  def mean(%__MODULE__{alpha: alpha}) do
    alpha_0 = Enum.sum(alpha)
    Enum.map(alpha, &(&1 / alpha_0))
  end

  @doc """
  Variance vector of the Dirichlet distribution (diagonal of covariance matrix).

  Var(X_i) = alpha_i * (alpha_0 - alpha_i) / (alpha_0^2 * (alpha_0 + 1))

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> vars = Dirichlet.variance(dist)
      iex> Enum.all?(vars, &(abs(&1 - 0.0833333) < 0.001))
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [10.0, 10.0])
      iex> vars = Dirichlet.variance(dist)
      iex> Enum.all?(vars, &(&1 < 0.02))
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [2.0, 2.0, 2.0])
      iex> vars = Dirichlet.variance(dist)
      iex> length(vars) == 3
      true
  """
  @impl true
  @spec variance(t()) :: [float()]
  def variance(%__MODULE__{alpha: alpha}) do
    alpha_0 = Enum.sum(alpha)
    denom = alpha_0 * alpha_0 * (alpha_0 + 1)

    Enum.map(alpha, fn ai ->
      ai * (alpha_0 - ai) / denom
    end)
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @doc """
  Validate Dirichlet distribution parameters.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 2.0, 3.0])
      iex> Dirichlet.validate(dist)
      :ok

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = %PrismaticMonteCarlo.Distributions.Dirichlet{alpha: [-1.0, 1.0]}
      iex> Dirichlet.validate(dist)
      {:error, :alpha_must_be_positive}

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = %PrismaticMonteCarlo.Distributions.Dirichlet{alpha: [1.0]}
      iex> Dirichlet.validate(dist)
      {:error, :need_at_least_two_dimensions}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{alpha: alpha}) do
    cond do
      length(alpha) < 2 -> {:error, :need_at_least_two_dimensions}
      Enum.any?(alpha, &(&1 <= 0)) -> {:error, :alpha_must_be_positive}
      true -> :ok
    end
  end

  # ============================================================================
  # Additional Statistical Functions
  # ============================================================================

  @doc """
  Covariance matrix of the Dirichlet distribution.

  Cov(X_i, X_j) = -alpha_i * alpha_j / (alpha_0^2 * (alpha_0 + 1)) for i != j
  Cov(X_i, X_i) = Var(X_i)

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> cov = Dirichlet.covariance_matrix(dist)
      iex> length(cov) == 2 and length(hd(cov)) == 2
      true
  """
  @spec covariance_matrix(t()) :: [[float()]]
  def covariance_matrix(%__MODULE__{alpha: alpha}) do
    k = length(alpha)
    alpha_0 = Enum.sum(alpha)
    denom = alpha_0 * alpha_0 * (alpha_0 + 1)

    for i <- 0..(k - 1) do
      for j <- 0..(k - 1) do
        ai = Enum.at(alpha, i)
        aj = Enum.at(alpha, j)

        if i == j do
          ai * (alpha_0 - ai) / denom
        else
          -ai * aj / denom
        end
      end
    end
  end

  @doc """
  Concentration parameter (alpha_0 = sum of alphas).

  Higher concentration leads to samples closer to the mean.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 2.0, 3.0])
      iex> Dirichlet.concentration(dist)
      6.0
  """
  @spec concentration(t()) :: float()
  def concentration(%__MODULE__{alpha: alpha}), do: Enum.sum(alpha)

  @doc """
  Number of dimensions (k) in the distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0, 1.0])
      iex> Dirichlet.dimensions(dist)
      4
  """
  @spec dimensions(t()) :: pos_integer()
  def dimensions(%__MODULE__{alpha: alpha}), do: length(alpha)

  @doc """
  Entropy of the Dirichlet distribution.

  H(X) = log(B(alpha)) - (k - alpha_0) * psi(alpha_0) - sum((alpha_i - 1) * psi(alpha_i))

  where psi is the digamma function.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0])
      iex> entropy = Dirichlet.entropy(dist)
      iex> entropy < 0
      true
  """
  @impl true
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{alpha: alpha}) do
    k = length(alpha)
    alpha_0 = Enum.sum(alpha)

    log_beta = log_multivariate_beta(alpha)
    psi_alpha_0 = digamma(alpha_0)

    sum_term =
      Enum.reduce(alpha, 0.0, fn ai, acc ->
        acc + (ai - 1) * digamma(ai)
      end)

    log_beta + (alpha_0 - k) * psi_alpha_0 - sum_term
  end

  @doc """
  Mode of the Dirichlet distribution.

  mode_i = (alpha_i - 1) / (alpha_0 - k) for alpha_i > 1

  Returns nil if any alpha_i <= 1 (mode is at boundary).

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [2.0, 3.0, 4.0])
      iex> mode = Dirichlet.mode(dist)
      iex> is_list(mode) and length(mode) == 3
      true

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [0.5, 0.5])
      iex> Dirichlet.mode(dist)
      nil
  """
  @impl true
  @spec mode(t()) :: simplex_point() | nil
  def mode(%__MODULE__{alpha: alpha}) do
    if Enum.any?(alpha, &(&1 <= 1)) do
      nil
    else
      k = length(alpha)
      alpha_0 = Enum.sum(alpha)
      denom = alpha_0 - k

      Enum.map(alpha, &((&1 - 1) / denom))
    end
  end

  @doc """
  Support description for the Dirichlet distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Distributions.Dirichlet
      iex> dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      iex> Dirichlet.support(dist)
      {:simplex, 3}
  """
  @impl true
  @spec support(t()) :: {:simplex, pos_integer()}
  def support(%__MODULE__{alpha: alpha}), do: {:simplex, length(alpha)}

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp log_multivariate_beta(alpha) do
    sum_lgamma = Enum.reduce(alpha, 0.0, &(:math.log(gamma(&1)) + &2))
    sum_alpha = Enum.sum(alpha)
    sum_lgamma - :math.log(gamma(sum_alpha))
  end

  # Digamma function approximation
  defp digamma(x) when x > 0 do
    if x < 6 do
      digamma(x + 1) - 1 / x
    else
      # Asymptotic expansion
      :math.log(x) - 1 / (2 * x) - 1 / (12 * x * x) + 1 / (120 * :math.pow(x, 4))
    end
  end
end

# Protocol implementation
defimpl PrismaticMonteCarlo.Distribution,
  for: PrismaticMonteCarlo.Distributions.Dirichlet do
  alias PrismaticMonteCarlo.Distributions.Dirichlet

  def sample(dist, _params), do: Dirichlet.sample(dist)
  def sample_n(dist, n, _params), do: Dirichlet.sample_n(dist, n)
  def pdf(dist, x, _params), do: Dirichlet.pdf(dist, x)
  def cdf(dist, x, _params), do: Dirichlet.cdf(dist, x)
  def quantile(dist, p, _params), do: Dirichlet.quantile(dist, p)

  def statistics(dist, _params) do
    %{
      mean: Dirichlet.mean(dist),
      variance: Dirichlet.variance(dist),
      std_dev: Enum.map(Dirichlet.variance(dist), &:math.sqrt/1),
      skewness: nil,
      kurtosis: nil,
      mode: Dirichlet.mode(dist),
      median: nil,
      entropy: Dirichlet.entropy(dist),
      support: Dirichlet.support(dist)
    }
  end

  def validate_params(dist, _params), do: Dirichlet.validate(dist)
end
