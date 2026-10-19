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
  Kullback-Leibler divergence `KL(dist1 || dist2)`, in nats, from closed forms.

  Computed exactly, never estimated from samples:

  * same family: normal, log-normal, exponential, gamma, beta and uniform
  * exponential against gamma, in either order (an exponential is a gamma of shape 1)

  The divergence is infinite when `dist1` puts mass where `dist2` has none: a uniform
  whose interval is not inside the other's, or any pair whose supports are not nested
  that way (a normal against anything but a normal). That result is
  `{:ok, :infinity}`, never a large finite number.

  Pairs with a finite divergence but no closed form implemented here (for example two
  different truncated normals, or a uniform against a normal) return
  `{:error, {:unsupported_pair, type1, type2}}` rather than an estimate; a caller must
  handle that result, it is not a number. A distribution compared with itself is
  `{:ok, 0.0}` whether or not its family has a closed form, since `KL(p || p) = 0`
  exactly; the families above still evaluate their formula for it. A distribution
  with non-positive scale parameters, or a uniform with `max <= min`, returns
  `{:error, {:invalid_distribution, dist}}`. Valid parameters so extreme that the
  closed form leaves the float range (a standard deviation of `1.0e-200`, whose
  square underflows to zero) return `{:error, {:not_representable, dist1, dist2}}`
  rather than raising.

      iex> alias Prismatic.EvoStats.BayesianGenetics
      iex> {:ok, kl} =
      ...>   BayesianGenetics.kl_divergence(
      ...>     {:normal, %{mean: 0.0, std: 1.0}},
      ...>     {:normal, %{mean: 1.0, std: 1.0}}
      ...>   )
      iex> Float.round(kl, 6)
      0.5

      iex> Prismatic.EvoStats.BayesianGenetics.kl_divergence(
      ...>   {:uniform, %{min: 0.0, max: 2.0}},
      ...>   {:uniform, %{min: 1.0, max: 3.0}}
      ...> )
      {:ok, :infinity}

      iex> truncated = {:truncated_normal, %{mean: 0.0, std: 1.0, bounds: {-1.0, 1.0}}}
      iex> Prismatic.EvoStats.BayesianGenetics.kl_divergence(truncated, truncated)
      {:ok, 0.0}
  """
  @spec kl_divergence(distribution(), distribution()) ::
          {:ok, float() | :infinity}
          | {:error,
             {:unsupported_pair, atom(), atom()}
             | {:invalid_distribution, term()}
             | {:not_representable, distribution(), distribution()}}
  def kl_divergence(dist1, dist2) do
    cond do
      not valid_parameters?(dist1) -> {:error, {:invalid_distribution, dist1}}
      not valid_parameters?(dist2) -> {:error, {:invalid_distribution, dist2}}
      true -> evaluate_closed_form(dist1, dist2)
    end
  end

  # Float underflow to 0.0 followed by a division or :math.log/1, and float overflow,
  # raise ArithmeticError. For valid parameters that only happens at extreme
  # magnitudes, where the divergence has no float value; it is reported, not raised.
  defp evaluate_closed_form(dist1, dist2) do
    closed_form_kl(as_gamma(dist1, dist2), as_gamma(dist2, dist1))
  rescue
    _overflow in [ArithmeticError] -> {:error, {:not_representable, dist1, dist2}}
  end

  # An exponential paired with a gamma is compared as a gamma of shape 1.
  defp as_gamma({:exponential, %{rate: rate}}, {:gamma, _}),
    do: {:gamma, %{shape: 1.0, scale: 1.0 / rate}}

  defp as_gamma(dist, _other), do: dist

  defp closed_form_kl({:normal, %{mean: m1, std: s1}}, {:normal, %{mean: m2, std: s2}}),
    do: {:ok, gaussian_kl(m1, s1, m2, s2)}

  # A log-normal is a normal in log space, and KL is invariant under that bijection.
  defp closed_form_kl({:log_normal, %{mu: m1, sigma: s1}}, {:log_normal, %{mu: m2, sigma: s2}}),
    do: {:ok, gaussian_kl(m1, s1, m2, s2)}

  defp closed_form_kl({:exponential, %{rate: r1}}, {:exponential, %{rate: r2}}),
    do: {:ok, :math.log(r1 / r2) + r2 / r1 - 1.0}

  defp closed_form_kl({:gamma, %{shape: k1, scale: t1}}, {:gamma, %{shape: k2, scale: t2}}) do
    kl =
      (k1 - k2) * digamma(k1) - log_gamma(k1) + log_gamma(k2) + k2 * :math.log(t2 / t1) +
        k1 * (t1 - t2) / t2

    {:ok, kl}
  end

  defp closed_form_kl({:beta, %{alpha: a1, beta: b1}}, {:beta, %{alpha: a2, beta: b2}}) do
    kl =
      log_beta(a2, b2) - log_beta(a1, b1) + (a1 - a2) * digamma(a1) + (b1 - b2) * digamma(b1) +
        (a2 - a1 + b2 - b1) * digamma(a1 + b1)

    {:ok, kl}
  end

  defp closed_form_kl({:uniform, p1} = d1, {:uniform, p2} = d2) do
    if support_within?(support(d1), support(d2)) do
      {:ok, :math.log((p2.max - p2.min) / (p1.max - p1.min))}
    else
      {:ok, :infinity}
    end
  end

  # KL(p || p) = 0 for every distribution, so a pair of equal distributions needs no
  # closed form. `==` rather than a repeated pattern variable, so that integer and
  # float spellings of one parameter (0 and 0.0) are the same distribution. Only
  # families without a formula reach this clause; the clauses above still evaluate
  # theirs for an identical pair, which is what the self-divergence tests exercise.
  defp closed_form_kl(d1, d2) when d1 == d2, do: {:ok, 0.0}

  defp closed_form_kl({type1, _} = d1, {type2, _} = d2) do
    if support_within?(support(d1), support(d2)) do
      {:error, {:unsupported_pair, type1, type2}}
    else
      {:ok, :infinity}
    end
  end

  defp gaussian_kl(m1, s1, m2, s2) do
    :math.log(s2 / s1) + (s1 * s1 + (m1 - m2) * (m1 - m2)) / (2.0 * s2 * s2) - 0.5
  end

  # Every parameter must be a number: nil and other atoms compare greater than every
  # number in Erlang, so `nil > 0` is true and a bare comparison would let them pass.
  defp valid_parameters?({:normal, %{mean: m, std: s}}) when is_number(m) and is_number(s),
    do: s > 0

  defp valid_parameters?({:truncated_normal, %{mean: m, std: s, bounds: {lo, hi}}})
       when is_number(m) and is_number(s) and is_number(lo) and is_number(hi),
       do: s > 0 and lo < hi

  defp valid_parameters?({:uniform, %{min: a, max: b}}) when is_number(a) and is_number(b),
    do: b > a

  defp valid_parameters?({:log_normal, %{mu: m, sigma: s}}) when is_number(m) and is_number(s),
    do: s > 0

  defp valid_parameters?({:beta, %{alpha: a, beta: b}}) when is_number(a) and is_number(b),
    do: a > 0 and b > 0

  defp valid_parameters?({:exponential, %{rate: r}}) when is_number(r), do: r > 0

  defp valid_parameters?({:gamma, %{shape: k, scale: t}}) when is_number(k) and is_number(t),
    do: k > 0 and t > 0

  defp valid_parameters?(_), do: false

  # Support as {lower, upper}; :unbounded marks an infinite end. Kept apart from
  # numbers because an atom compares greater than every number in Erlang.
  defp support({:normal, _}), do: {:unbounded, :unbounded}
  defp support({:truncated_normal, %{bounds: {lo, hi}}}), do: {lo, hi}
  defp support({:uniform, %{min: a, max: b}}), do: {a, b}
  defp support({:log_normal, _}), do: {0.0, :unbounded}
  defp support({:beta, _}), do: {0.0, 1.0}
  defp support({:exponential, _}), do: {0.0, :unbounded}
  defp support({:gamma, _}), do: {0.0, :unbounded}

  defp support_within?({lo1, hi1}, {lo2, hi2}),
    do: lower_within?(lo1, lo2) and upper_within?(hi1, hi2)

  defp lower_within?(_lo1, :unbounded), do: true
  defp lower_within?(:unbounded, _lo2), do: false
  defp lower_within?(lo1, lo2), do: lo1 >= lo2

  defp upper_within?(_hi1, :unbounded), do: true
  defp upper_within?(:unbounded, _hi2), do: false
  defp upper_within?(hi1, hi2), do: hi1 <= hi2

  defp log_beta(a, b), do: log_gamma(a) + log_gamma(b) - log_gamma(a + b)

  # Lanczos approximation (g = 7, n = 9), accurate to about 15 significant digits.
  @lanczos_coefficients [
    0.99999999999980993,
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7
  ]

  defp log_gamma(x) when x < 0.5 do
    # Reflection: Gamma(x) Gamma(1 - x) = pi / sin(pi x); sin(pi x) > 0 for 0 < x < 0.5
    :math.log(:math.pi() / :math.sin(:math.pi() * x)) - log_gamma(1.0 - x)
  end

  defp log_gamma(x) do
    [c0 | rest] = @lanczos_coefficients
    z = x - 1.0

    series =
      rest
      |> Enum.with_index(1)
      |> Enum.reduce(c0, fn {c, i}, acc -> acc + c / (z + i) end)

    t = z + 7.5
    0.5 * :math.log(2.0 * :math.pi()) + (z + 0.5) * :math.log(t) - t + :math.log(series)
  end

  # Recurrence up to x >= 10, then the asymptotic series (truncation error < 1e-10).
  defp digamma(x) when x < 10.0, do: digamma(x + 1.0) - 1.0 / x

  defp digamma(x) do
    inv = 1.0 / x
    inv2 = inv * inv

    :math.log(x) - 0.5 * inv - inv2 * (1.0 / 12.0 - inv2 * (1.0 / 120.0 - inv2 / 252.0))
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
