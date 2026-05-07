# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Bayesian genetics — random sampling IS the inference algorithm.
defmodule Prismatic.EvoStats.BayesianGenetics do
  @moduledoc """
  Bayesian genetics with distribution-valued parameters for uncertainty quantification.

  Instead of optimizing point values, evolves probability distributions over parameters,
  enabling better uncertainty quantification and robust parameter estimation.

  ## Key Concepts

  - **Distribution Parameters**: Each parameter is a probability distribution
  - **Distribution Crossover**: Blends distributions via mixture or interpolation
  - **Distribution Mutation**: Adjusts distribution parameters (mean, variance)
  - **Uncertainty Propagation**: Tracks confidence through evolution

  ## Supported Distributions

  - Normal: `{:normal, %{mean: 0.15, std: 0.03}}`
  - Truncated Normal: `{:truncated_normal, %{mean: 0.08, std: 0.02, bounds: {0.0, 0.2}}}`
  - Uniform: `{:uniform, %{min: 0.01, max: 0.03}}`
  - Log-Normal: `{:log_normal, %{mu: 0.1, sigma: 0.2}}`
  - Beta: `{:beta, %{alpha: 2, beta: 5}}`

  ## Architecture

  Integrates with the existing genetics system by:
  1. Converting point parameters to distributions
  2. Sampling from distributions for fitness evaluation
  3. Evolving distribution parameters via genetic operators
  4. Providing uncertainty quantification for decisions
  """

  require Logger

  # Note: Individual alias removed as it was unused

  @type distribution ::
          {:normal, %{mean: float(), std: float()}}
          | {:truncated_normal, %{mean: float(), std: float(), bounds: {float(), float()}}}
          | {:uniform, %{min: float(), max: float()}}
          | {:log_normal, %{mu: float(), sigma: float()}}
          | {:beta, %{alpha: float(), beta: float()}}
          | {:exponential, %{rate: float()}}
          | {:gamma, %{shape: float(), scale: float()}}

  @type dist_individual :: %{
          id: String.t(),
          param_distributions: %{atom() => distribution()},
          # {mean, std, samples}
          fitness_distribution: {float(), float(), [float()]},
          generation: non_neg_integer(),
          confidence: float(),
          uncertainty: float()
        }

  @type bayesian_result :: %{
          best_distributions: %{atom() => distribution()},
          confidence_intervals: %{atom() => {float(), float()}},
          uncertainty_scores: %{atom() => float()},
          posterior_samples: %{atom() => [float()]},
          convergence_evidence: %{
            kl_divergence: float(),
            distribution_stability: float(),
            confidence_growth: float()
          }
        }

  # =============================================================================
  # Distribution Operations
  # =============================================================================

  @doc """
  Samples a value from a distribution.
  """
  @spec sample(distribution()) :: float()
  def sample({:normal, %{mean: mean, std: std}}) do
    mean + std * :rand.normal()
  end

  def sample({:truncated_normal, %{mean: mean, std: std, bounds: {lower, upper}}}) do
    value = mean + std * :rand.normal()
    max(lower, min(upper, value))
  end

  def sample({:uniform, %{min: min, max: max}}) do
    min + (max - min) * :rand.uniform()
  end

  def sample({:log_normal, %{mu: mu, sigma: sigma}}) do
    :math.exp(mu + sigma * :rand.normal())
  end

  def sample({:beta, %{alpha: alpha, beta: beta}}) do
    # Use rejection sampling for Beta distribution
    sample_beta(alpha, beta)
  end

  def sample({:exponential, %{rate: rate}}) do
    -:math.log(:rand.uniform()) / rate
  end

  def sample({:gamma, %{shape: shape, scale: scale}}) do
    sample_gamma(shape) * scale
  end

  @doc """
  Samples multiple values from a distribution.
  """
  @spec sample_n(distribution(), pos_integer()) :: [float()]
  def sample_n(distribution, n) do
    for _ <- 1..n, do: sample(distribution)
  end

  @doc """
  Gets the mean of a distribution.
  """
  @spec mean(distribution()) :: float()
  def mean({:normal, %{mean: mean}}), do: mean
  def mean({:truncated_normal, %{mean: mean}}), do: mean
  def mean({:uniform, %{min: min, max: max}}), do: (min + max) / 2.0
  def mean({:log_normal, %{mu: mu, sigma: sigma}}), do: :math.exp(mu + sigma * sigma / 2.0)
  def mean({:beta, %{alpha: alpha, beta: beta}}), do: alpha / (alpha + beta)
  def mean({:exponential, %{rate: rate}}), do: 1.0 / rate
  def mean({:gamma, %{shape: shape, scale: scale}}), do: shape * scale

  @doc """
  Gets the variance of a distribution.
  """
  @spec variance(distribution()) :: float()
  def variance({:normal, %{std: std}}), do: std * std
  def variance({:truncated_normal, %{std: std}}), do: std * std
  def variance({:uniform, %{min: min, max: max}}), do: (max - min) * (max - min) / 12.0

  def variance({:log_normal, %{sigma: sigma}}),
    do: (:math.exp(sigma * sigma) - 1.0) * :math.exp(2.0 * sigma * sigma)

  def variance({:beta, %{alpha: alpha, beta: beta}}),
    do: alpha * beta / ((alpha + beta) * (alpha + beta) * (alpha + beta + 1))

  def variance({:exponential, %{rate: rate}}), do: 1.0 / (rate * rate)
  def variance({:gamma, %{shape: shape, scale: scale}}), do: shape * scale * scale

  @doc """
  Gets confidence intervals for a distribution.
  """
  @spec confidence_interval(distribution(), float()) :: {float(), float()}
  def confidence_interval(distribution, confidence_level \\ 0.95) do
    samples = sample_n(distribution, 10_000)
    sorted = Enum.sort(samples)

    tail = (1.0 - confidence_level) / 2.0
    lower_idx = trunc(length(sorted) * tail)
    upper_idx = trunc(length(sorted) * (1.0 - tail)) - 1

    {Enum.at(sorted, lower_idx, 0.0), Enum.at(sorted, upper_idx, 0.0)}
  end

  @doc """
  Calculates KL divergence between two distributions (approximated via sampling).
  """
  @spec kl_divergence(distribution(), distribution()) :: float()
  def kl_divergence(dist1, dist2) do
    samples1 = sample_n(dist1, 5000)
    samples2 = sample_n(dist2, 5000)

    # Approximate KL divergence via histograms
    bins = 50
    {min_val, max_val} = {Enum.min(samples1 ++ samples2), Enum.max(samples1 ++ samples2)}
    bin_width = (max_val - min_val) / bins

    hist1 = histogram(samples1, min_val, bin_width, bins)
    hist2 = histogram(samples2, min_val, bin_width, bins)

    # Calculate KL divergence
    Enum.zip(hist1, hist2)
    |> Enum.reduce(0.0, fn {p, q}, acc ->
      if p > 0 and q > 0 do
        acc + p * :math.log(p / q)
      else
        acc
      end
    end)
  end

  # =============================================================================
  # Distribution-Aware Crossover
  # =============================================================================

  @doc """
  Performs crossover between two distribution individuals.

  Methods:
  - `:mixture` - Creates mixture distributions
  - `:interpolation` - Interpolates distribution parameters
  - `:sampling` - Samples and re-fits distributions
  """
  @spec crossover(dist_individual(), dist_individual(), atom()) ::
          {dist_individual(), dist_individual()}
  def crossover(parent1, parent2, method \\ :mixture) do
    case method do
      :mixture -> mixture_crossover(parent1, parent2)
      :interpolation -> interpolation_crossover(parent1, parent2)
      :sampling -> sampling_crossover(parent1, parent2)
    end
  end

  defp mixture_crossover(parent1, parent2) do
    # Create mixture distributions for each parameter
    child1_dists =
      Map.new(parent1.param_distributions, fn {key, dist1} ->
        dist2 = Map.get(parent2.param_distributions, key, dist1)
        # 70% parent1, 30% parent2
        mixed = create_mixture(dist1, dist2, 0.7)
        {key, mixed}
      end)

    child2_dists =
      Map.new(parent2.param_distributions, fn {key, dist2} ->
        dist1 = Map.get(parent1.param_distributions, key, dist2)
        # 70% parent2, 30% parent1
        mixed = create_mixture(dist2, dist1, 0.7)
        {key, mixed}
      end)

    child1 = %{
      id: "mixture-#{:rand.uniform(1_000_000)}",
      param_distributions: child1_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      confidence: (parent1.confidence + parent2.confidence) / 2.0,
      uncertainty: (parent1.uncertainty + parent2.uncertainty) / 2.0
    }

    child2 = %{
      id: "mixture-#{:rand.uniform(1_000_000)}",
      param_distributions: child2_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      confidence: (parent1.confidence + parent2.confidence) / 2.0,
      uncertainty: (parent1.uncertainty + parent2.uncertainty) / 2.0
    }

    {child1, child2}
  end

  defp interpolation_crossover(parent1, parent2) do
    # Interpolation factor
    alpha = :rand.uniform()

    child1_dists =
      Map.new(parent1.param_distributions, fn {key, dist1} ->
        dist2 = Map.get(parent2.param_distributions, key, dist1)
        interpolated = interpolate_distributions(dist1, dist2, alpha)
        {key, interpolated}
      end)

    child2_dists =
      Map.new(parent2.param_distributions, fn {key, dist2} ->
        dist1 = Map.get(parent1.param_distributions, key, dist2)
        interpolated = interpolate_distributions(dist2, dist1, 1.0 - alpha)
        {key, interpolated}
      end)

    child1 = %{
      id: "interp-#{:rand.uniform(1_000_000)}",
      param_distributions: child1_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      confidence: alpha * parent1.confidence + (1 - alpha) * parent2.confidence,
      uncertainty: alpha * parent1.uncertainty + (1 - alpha) * parent2.uncertainty
    }

    child2 = %{
      id: "interp-#{:rand.uniform(1_000_000)}",
      param_distributions: child2_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      confidence: (1 - alpha) * parent1.confidence + alpha * parent2.confidence,
      uncertainty: (1 - alpha) * parent1.uncertainty + alpha * parent2.uncertainty
    }

    {child1, child2}
  end

  defp sampling_crossover(parent1, parent2) do
    # Sample from parents and fit new distributions
    sample_size = 1000

    child1_dists =
      Map.new(parent1.param_distributions, fn {key, dist1} ->
        dist2 = Map.get(parent2.param_distributions, key, dist1)

        samples1 = sample_n(dist1, sample_size)
        samples2 = sample_n(dist2, sample_size)

        # Combine samples with bias toward parent1
        combined =
          Enum.take(samples1, div(sample_size * 7, 10)) ++
            Enum.take(samples2, div(sample_size * 3, 10))

        fitted = fit_distribution(combined, detect_distribution_type(dist1))
        {key, fitted}
      end)

    child2_dists =
      Map.new(parent2.param_distributions, fn {key, dist2} ->
        dist1 = Map.get(parent1.param_distributions, key, dist2)

        samples2 = sample_n(dist2, sample_size)
        samples1 = sample_n(dist1, sample_size)

        # Combine samples with bias toward parent2
        combined =
          Enum.take(samples2, div(sample_size * 7, 10)) ++
            Enum.take(samples1, div(sample_size * 3, 10))

        fitted = fit_distribution(combined, detect_distribution_type(dist2))
        {key, fitted}
      end)

    child1 = %{
      id: "sample-#{:rand.uniform(1_000_000)}",
      param_distributions: child1_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      # Reset confidence after sampling
      confidence: 0.5,
      # Higher uncertainty after recombination
      uncertainty: 0.8
    }

    child2 = %{
      id: "sample-#{:rand.uniform(1_000_000)}",
      param_distributions: child2_dists,
      fitness_distribution: {0.0, 0.0, []},
      generation: max(parent1.generation, parent2.generation) + 1,
      confidence: 0.5,
      uncertainty: 0.8
    }

    {child1, child2}
  end

  # =============================================================================
  # Distribution-Aware Mutation
  # =============================================================================

  @doc """
  Mutates distribution parameters.

  Methods:
  - `:parameter_shift` - Adjust distribution parameters
  - `:spread_change` - Change distribution variance
  - `:type_change` - Change distribution type
  """
  @spec mutate(dist_individual(), atom(), float()) :: dist_individual()
  def mutate(individual, method \\ :parameter_shift, mutation_rate \\ 0.1) do
    if :rand.uniform() < mutation_rate do
      apply_mutation(individual, method)
    else
      individual
    end
  end

  defp apply_mutation(individual, :parameter_shift) do
    mutated_dists =
      Map.new(individual.param_distributions, fn {key, dist} ->
        mutated = shift_distribution_parameters(dist)
        {key, mutated}
      end)

    %{
      individual
      | param_distributions: mutated_dists,
        # Increase uncertainty
        uncertainty: min(1.0, individual.uncertainty + 0.1)
    }
  end

  defp apply_mutation(individual, :spread_change) do
    mutated_dists =
      Map.new(individual.param_distributions, fn {key, dist} ->
        mutated = change_distribution_spread(dist)
        {key, mutated}
      end)

    %{individual | param_distributions: mutated_dists}
  end

  defp apply_mutation(individual, :type_change) do
    # Randomly select a parameter to change distribution type
    param_keys = Map.keys(individual.param_distributions)

    if Enum.empty?(param_keys) do
      individual
    else
      target_key = Enum.random(param_keys)
      current_dist = individual.param_distributions[target_key]

      # Sample from current distribution and fit to new type
      samples = sample_n(current_dist, 1000)
      new_type = random_distribution_type()
      new_dist = fit_distribution(samples, new_type)

      mutated_dists = Map.put(individual.param_distributions, target_key, new_dist)

      %{
        individual
        | param_distributions: mutated_dists,
          # Higher uncertainty for type change
          uncertainty: min(1.0, individual.uncertainty + 0.2)
      }
    end
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp create_mixture(dist1, dist2, weight) do
    # For simplicity, create a mixture via parameter interpolation
    # In practice, this could maintain explicit mixture distributions
    interpolate_distributions(dist1, dist2, weight)
  end

  defp interpolate_distributions({:normal, p1}, {:normal, p2}, alpha) do
    {:normal,
     %{
       mean: alpha * p1.mean + (1 - alpha) * p2.mean,
       std: alpha * p1.std + (1 - alpha) * p2.std
     }}
  end

  defp interpolate_distributions({:uniform, p1}, {:uniform, p2}, alpha) do
    {:uniform,
     %{
       min: alpha * p1.min + (1 - alpha) * p2.min,
       max: alpha * p1.max + (1 - alpha) * p2.max
     }}
  end

  defp interpolate_distributions(dist1, _dist2, _alpha) do
    # Fallback: if distributions don't match, return first one
    dist1
  end

  defp shift_distribution_parameters({:normal, params}) do
    shift = 0.1 * (:rand.uniform() - 0.5)

    {:normal,
     %{
       mean: params.mean + shift * params.std,
       std: max(0.001, params.std * (0.9 + 0.2 * :rand.uniform()))
     }}
  end

  defp shift_distribution_parameters({:uniform, params}) do
    range = params.max - params.min
    shift = 0.1 * (:rand.uniform() - 0.5) * range

    {:uniform,
     %{
       min: params.min + shift,
       max: params.max + shift
     }}
  end

  # Fallback
  defp shift_distribution_parameters(dist), do: dist

  defp change_distribution_spread({:normal, params}) do
    # 0.8 to 1.2
    factor = 0.8 + 0.4 * :rand.uniform()

    {:normal,
     %{
       mean: params.mean,
       std: max(0.001, params.std * factor)
     }}
  end

  defp change_distribution_spread({:uniform, params}) do
    center = (params.min + params.max) / 2.0
    range = params.max - params.min
    factor = 0.8 + 0.4 * :rand.uniform()
    new_range = range * factor

    {:uniform,
     %{
       min: center - new_range / 2.0,
       max: center + new_range / 2.0
     }}
  end

  # Fallback
  defp change_distribution_spread(dist), do: dist

  defp detect_distribution_type({type, _}), do: type

  defp random_distribution_type do
    Enum.random([:normal, :uniform, :log_normal, :beta])
  end

  defp fit_distribution(samples, :normal) do
    mean = Enum.sum(samples) / length(samples)
    variance = Enum.sum(Enum.map(samples, fn x -> (x - mean) * (x - mean) end)) / length(samples)
    std = :math.sqrt(max(0.0001, variance))

    {:normal, %{mean: mean, std: std}}
  end

  defp fit_distribution(samples, :uniform) do
    min_val = Enum.min(samples)
    max_val = Enum.max(samples)

    {:uniform, %{min: min_val, max: max_val}}
  end

  defp fit_distribution(samples, :log_normal) do
    # Fit to log of positive samples
    positive_samples = Enum.filter(samples, fn x -> x > 0 end)

    if Enum.empty?(positive_samples) do
      # Fallback
      {:normal, %{mean: 0.0, std: 1.0}}
    else
      log_samples = Enum.map(positive_samples, &:math.log/1)
      mu = Enum.sum(log_samples) / length(log_samples)

      variance =
        Enum.sum(Enum.map(log_samples, fn x -> (x - mu) * (x - mu) end)) / length(log_samples)

      sigma = :math.sqrt(max(0.0001, variance))

      {:log_normal, %{mu: mu, sigma: sigma}}
    end
  end

  # Fallback
  defp fit_distribution(samples, _), do: fit_distribution(samples, :normal)

  defp histogram(samples, min_val, bin_width, bins) do
    counts = List.duplicate(0, bins)

    samples
    |> Enum.reduce(counts, fn sample, acc ->
      bin = min(bins - 1, max(0, trunc((sample - min_val) / bin_width)))
      List.update_at(acc, bin, &(&1 + 1))
    end)
    # Normalize
    |> Enum.map(fn count -> count / length(samples) end)
  end

  # Distribution sampling helpers

  defp sample_beta(alpha, beta) when alpha > 0 and beta > 0 do
    # Simple rejection sampling (could be optimized)
    x = :rand.uniform()
    y = :rand.uniform()

    if y <= :math.pow(x, alpha - 1) * :math.pow(1 - x, beta - 1) do
      x
    else
      sample_beta(alpha, beta)
    end
  end

  defp sample_beta(alpha, beta) do
    # Fallback for invalid parameters
    min(1.0, max(0.0, alpha / (alpha + beta)))
  end

  defp sample_gamma(shape) when shape >= 1 do
    # Marsaglia and Tsang's method
    d = shape - 1.0 / 3.0
    c = 1.0 / :math.sqrt(9.0 * d)

    sample_gamma_loop(d, c)
  end

  defp sample_gamma(shape) do
    # For shape < 1, use gamma(shape + 1) * U^(1/shape)
    gamma_plus_one = sample_gamma(shape + 1.0)
    u = :rand.uniform()
    gamma_plus_one * :math.pow(u, 1.0 / shape)
  end

  defp sample_gamma_loop(d, c) do
    x = :rand.normal()
    v = 1.0 + c * x

    if v > 0 do
      v = v * v * v
      u = :rand.uniform()

      if u < 1.0 - 0.0331 * x * x * x * x or
           :math.log(u) < 0.5 * x * x + d * (1.0 - v + :math.log(v)) do
        d * v
      else
        sample_gamma_loop(d, c)
      end
    else
      sample_gamma_loop(d, c)
    end
  end
end
