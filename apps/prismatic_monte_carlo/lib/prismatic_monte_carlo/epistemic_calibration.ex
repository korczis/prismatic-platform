defmodule PrismaticMonteCarlo.EpistemicCalibration do
  @moduledoc """
  Epistemic Calibration module for QEVE (Quantum Epistemic Verification Engine).

  Provides Monte Carlo-based confidence calibration for epistemic beliefs,
  uncertainty propagation through belief networks, and Bayesian updating
  with evidence.

  ## Features

  - **Confidence Calibration**: Monte Carlo simulation for belief confidence
  - **Uncertainty Propagation**: Propagate uncertainty through belief networks
  - **Bayesian Updating**: Update prior beliefs with new evidence
  - **Epistemic Risk Assessment**: Portfolio-level risk metrics for beliefs

  ## Integration

  This module integrates with:
  - `PrismaticNabla` for epistemic state management
  - `PrismaticLean` for formal verification
  - `Prismatic3NL` for natural language belief extraction
  """

  alias PrismaticMonteCarlo.Distributions.{Normal, Beta}

  @type belief_id :: String.t()
  @type confidence :: float()
  @type evidence_source :: %{
          source: String.t(),
          strength: float(),
          independence: boolean()
        }

  @type belief_data :: %{
          belief_id: belief_id(),
          prior_confidence: confidence(),
          evidence: [evidence_source()]
        }

  @type calibration_result :: %{
          calibrated_confidence: confidence(),
          confidence_interval: {float(), float()},
          bayesian_update: map() | nil,
          simulation_metrics: %{
            iterations: pos_integer(),
            convergence: boolean(),
            monte_carlo_error: float()
          }
        }

  @type belief_network :: %{
          beliefs: [%{id: belief_id(), confidence: confidence(), dependencies: [belief_id()]}],
          relationships: [%{from: belief_id(), to: belief_id(), strength: float()}]
        }

  @type propagation_result :: %{
          propagated_confidences: %{belief_id() => confidence()},
          network_coherence: float()
        }

  @type prior_belief :: %{
          confidence: confidence(),
          distribution: :beta | :normal,
          params: map()
        }

  @type evidence :: [%{observation: :positive | :negative | :neutral, likelihood: float()}]

  @type posterior_result :: %{
          posterior_confidence: confidence(),
          posterior_distribution: :beta | :normal,
          posterior_params: map(),
          posterior_variance: float(),
          evidence_strength: float(),
          effective_sample_size: float()
        }

  @type portfolio_belief :: %{
          belief: String.t(),
          confidence: confidence(),
          criticality: :high | :medium | :low
        }

  @type risk_assessment :: %{
          portfolio_confidence: float(),
          portfolio_variance: float(),
          var_95: float(),
          expected_shortfall_95: float(),
          risk_contributions: %{String.t() => float()},
          simulation_quality: %{
            iterations: pos_integer(),
            monte_carlo_error: float()
          }
        }

  @default_iterations 10_000
  @default_confidence_level 0.95
  @convergence_threshold 0.001

  # ============================================================================
  # Confidence Calibration
  # ============================================================================

  @doc """
  Calibrates belief confidence using Monte Carlo simulation.

  Takes a belief with prior confidence and evidence sources, and returns
  a calibrated confidence with uncertainty bounds.

  ## Options

  - `:iterations` - Number of Monte Carlo iterations (default: 10,000)
  - `:confidence_level` - Confidence level for interval (default: 0.95)

  ## Examples

      iex> belief_data = %{
      ...>   belief_id: "entity_exists",
      ...>   prior_confidence: 0.75,
      ...>   evidence: [%{source: "database", strength: 0.85, independence: true}]
      ...> }
      iex> {:ok, result} = EpistemicCalibration.calibrate_confidence(belief_data)
      iex> result.calibrated_confidence >= 0.0 and result.calibrated_confidence <= 1.0
      true
  """
  @spec calibrate_confidence(belief_data(), keyword()) ::
          {:ok, calibration_result()} | {:error, term()}
  def calibrate_confidence(belief_data, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    confidence_level = Keyword.get(opts, :confidence_level, @default_confidence_level)

    prior = belief_data.prior_confidence
    evidence = belief_data.evidence

    # Generate Monte Carlo samples
    samples = generate_calibration_samples(prior, evidence, iterations)

    # Calculate statistics
    mean_confidence = Enum.sum(samples) / length(samples)
    sorted_samples = Enum.sort(samples)

    # Calculate confidence interval
    alpha = 1.0 - confidence_level
    lower_idx = round(alpha / 2 * iterations)
    upper_idx = round((1 - alpha / 2) * iterations)

    lower_bound = Enum.at(sorted_samples, max(0, lower_idx))
    upper_bound = Enum.at(sorted_samples, min(iterations - 1, upper_idx))

    # Calculate Monte Carlo error (standard error of mean)
    variance = calculate_variance(samples, mean_confidence)
    mc_error = :math.sqrt(variance / iterations)

    # Check convergence
    converged = mc_error < @convergence_threshold

    # Bayesian update if evidence present
    bayesian_update =
      if Enum.empty?(evidence) do
        nil
      else
        calculate_bayesian_update(prior, evidence)
      end

    {:ok,
     %{
       calibrated_confidence: Float.round(mean_confidence, 4),
       confidence_interval: {Float.round(lower_bound, 4), Float.round(upper_bound, 4)},
       bayesian_update: bayesian_update,
       simulation_metrics: %{
         iterations: iterations,
         convergence: converged,
         monte_carlo_error: Float.round(mc_error, 6)
       }
     }}
  end

  # ============================================================================
  # Uncertainty Propagation
  # ============================================================================

  @doc """
  Propagates uncertainty through a belief network.

  Given a network of beliefs with dependencies, propagates uncertainty
  from root beliefs to dependent beliefs.

  ## Examples

      iex> network = %{
      ...>   beliefs: [
      ...>     %{id: "root", confidence: 0.9, dependencies: []},
      ...>     %{id: "child", confidence: 0.8, dependencies: ["root"]}
      ...>   ],
      ...>   relationships: [%{from: "root", to: "child", strength: 0.9}]
      ...> }
      iex> {:ok, result} = EpistemicCalibration.propagate_uncertainty(network)
      iex> Map.has_key?(result.propagated_confidences, "root")
      true
  """
  @spec propagate_uncertainty(belief_network(), keyword()) ::
          {:ok, propagation_result()} | {:error, term()}
  def propagate_uncertainty(network, opts \\ []) do
    _iterations = Keyword.get(opts, :iterations, @default_iterations)

    beliefs = network.beliefs
    relationships = network.relationships

    # Build dependency graph
    relationship_map = build_relationship_map(relationships)

    # Topologically sort beliefs (roots first)
    sorted_beliefs = topological_sort(beliefs)

    # Propagate confidences
    propagated =
      Enum.reduce(sorted_beliefs, %{}, fn belief, acc ->
        propagated_conf = calculate_propagated_confidence(belief, acc, relationship_map)
        Map.put(acc, belief.id, propagated_conf)
      end)

    # Calculate network coherence
    coherence = calculate_network_coherence(propagated, relationships)

    {:ok,
     %{
       propagated_confidences: propagated,
       network_coherence: Float.round(coherence, 4)
     }}
  end

  # ============================================================================
  # Bayesian Update
  # ============================================================================

  @doc """
  Updates a prior belief with new evidence using Bayesian inference.

  ## Examples

      iex> prior = %{confidence: 0.6, distribution: :beta, params: %{alpha: 6, beta: 4}}
      iex> evidence = [%{observation: :positive, likelihood: 0.85}]
      iex> {:ok, posterior} = EpistemicCalibration.bayesian_update(prior, evidence)
      iex> posterior.posterior_confidence > prior.confidence
      true
  """
  @spec bayesian_update(prior_belief(), evidence(), keyword()) ::
          {:ok, posterior_result()} | {:error, term()}
  def bayesian_update(prior_belief, evidence, _opts \\ []) do
    case prior_belief.distribution do
      :beta ->
        update_beta_prior(prior_belief, evidence)

      :normal ->
        update_normal_prior(prior_belief, evidence)

      _ ->
        {:error, :unsupported_distribution}
    end
  end

  # ============================================================================
  # Epistemic Risk Assessment
  # ============================================================================

  @doc """
  Assesses epistemic risk for a portfolio of beliefs.

  Calculates portfolio-level risk metrics including VaR and expected shortfall.

  ## Options

  - `:iterations` - Number of Monte Carlo iterations (default: 10,000)

  ## Examples

      iex> portfolio = [
      ...>   %{belief: "entity_exists", confidence: 0.9, criticality: :high},
      ...>   %{belief: "entity_solvent", confidence: 0.75, criticality: :medium}
      ...> ]
      iex> {:ok, assessment} = EpistemicCalibration.assess_epistemic_risk(portfolio)
      iex> assessment.var_95 <= assessment.portfolio_confidence
      true
  """
  @spec assess_epistemic_risk([portfolio_belief()], keyword()) ::
          {:ok, risk_assessment()} | {:error, term()}
  def assess_epistemic_risk(portfolio, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    # Generate portfolio samples
    samples = generate_portfolio_samples(portfolio, iterations)

    # Calculate statistics
    mean_conf = Enum.sum(samples) / length(samples)
    variance = calculate_variance(samples, mean_conf)

    # Calculate VaR and ES
    sorted_samples = Enum.sort(samples)
    var_idx = round(0.05 * iterations)
    var_95 = Enum.at(sorted_samples, max(0, var_idx))

    # Expected Shortfall (average of worst 5%)
    worst_samples = Enum.take(sorted_samples, max(1, var_idx))
    es_95 = Enum.sum(worst_samples) / length(worst_samples)

    # Calculate risk contributions
    risk_contributions = calculate_risk_contributions(portfolio, mean_conf)

    # Monte Carlo error
    mc_error = :math.sqrt(variance / iterations)

    {:ok,
     %{
       portfolio_confidence: Float.round(mean_conf, 4),
       portfolio_variance: Float.round(variance, 6),
       var_95: Float.round(var_95, 4),
       expected_shortfall_95: Float.round(es_95, 4),
       risk_contributions: risk_contributions,
       simulation_quality: %{
         iterations: iterations,
         monte_carlo_error: Float.round(mc_error, 6)
       }
     }}
  end

  # ============================================================================
  # Streaming Calibration
  # ============================================================================

  @doc """
  Starts a streaming confidence calibration session.

  Returns a stream ID that can be used to receive updates.
  """
  @spec start_confidence_stream(map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Starts confidence stream given config.

    iex> PrismaticMonteCarlo.EpistemicCalibration.start_confidence_stream(%{})
    result

    iex> PrismaticMonteCarlo.EpistemicCalibration.start_confidence_stream(%{})
    result

    iex> PrismaticMonteCarlo.EpistemicCalibration.start_confidence_stream(%{})
    result
  """
  def start_confidence_stream(config) do
    stream_id = "epistemic_stream_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

    # In a full implementation, this would start a GenServer or use ETS
    # For now, return the stream ID
    case validate_stream_config(config) do
      :ok -> {:ok, stream_id}
      error -> error
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp generate_calibration_samples(prior, evidence, iterations) do
    # Calculate effective evidence strength
    evidence_strength = calculate_evidence_strength(evidence)

    # Generate beta distribution parameters from prior and evidence
    alpha = prior * 10 + evidence_strength * 5
    beta_param = (1 - prior) * 10 + (1 - evidence_strength) * 5

    # Sample from beta distribution
    beta_dist = Beta.new(alpha, beta_param)

    Enum.map(1..iterations, fn _ ->
      sample = Beta.sample(beta_dist)
      # Clamp to [0, 1]
      max(0.0, min(1.0, sample))
    end)
  end

  defp calculate_evidence_strength(evidence) do
    if Enum.empty?(evidence) do
      0.5
    else
      # Weight by independence
      weighted_sum =
        Enum.reduce(evidence, 0.0, fn ev, acc ->
          weight = if ev.independence, do: 1.0, else: 0.7
          acc + ev.strength * weight
        end)

      total_weight =
        Enum.reduce(evidence, 0.0, fn ev, acc ->
          acc + if ev.independence, do: 1.0, else: 0.7
        end)

      weighted_sum / total_weight
    end
  end

  defp calculate_variance(samples, mean) do
    sum_sq_diff =
      Enum.reduce(samples, 0.0, fn x, acc ->
        acc + (x - mean) * (x - mean)
      end)

    sum_sq_diff / length(samples)
  end

  defp calculate_bayesian_update(prior, evidence) do
    strength = calculate_evidence_strength(evidence)

    %{
      prior: prior,
      evidence_strength: strength,
      posterior: prior * 0.5 + strength * 0.5
    }
  end

  defp build_relationship_map(relationships) do
    Enum.reduce(relationships, %{}, fn rel, acc ->
      Map.update(acc, rel.to, [{rel.from, rel.strength}], fn existing ->
        [{rel.from, rel.strength} | existing]
      end)
    end)
  end

  defp topological_sort(beliefs) do
    # Simple sort: beliefs with no dependencies first
    Enum.sort_by(beliefs, fn b -> length(b.dependencies) end)
  end

  defp calculate_propagated_confidence(belief, propagated_so_far, relationship_map) do
    base_confidence = belief.confidence

    # Get incoming relationships
    incoming = Map.get(relationship_map, belief.id, [])

    if Enum.empty?(incoming) do
      base_confidence
    else
      # Multiply by parent confidences weighted by relationship strength
      reduction_factor =
        Enum.reduce(incoming, 1.0, fn {parent_id, strength}, acc ->
          parent_conf = Map.get(propagated_so_far, parent_id, 1.0)
          acc * (parent_conf * strength + (1 - strength))
        end)

      base_confidence * reduction_factor
    end
  end

  defp calculate_network_coherence(propagated, relationships) do
    if Enum.empty?(relationships) do
      1.0
    else
      # Average relationship satisfaction
      satisfactions =
        Enum.map(relationships, fn rel ->
          from_conf = Map.get(propagated, rel.from, 0.5)
          to_conf = Map.get(propagated, rel.to, 0.5)

          # Expected: to_conf <= from_conf * strength + epsilon
          expected_max = from_conf * rel.strength + 0.1

          if to_conf <= expected_max do
            1.0
          else
            expected_max / to_conf
          end
        end)

      Enum.sum(satisfactions) / length(satisfactions)
    end
  end

  defp update_beta_prior(prior_belief, evidence) do
    params = prior_belief.params
    alpha = params.alpha
    beta_param = params.beta

    # Count positive and negative observations
    {pos_count, neg_count} =
      Enum.reduce(evidence, {0, 0}, fn ev, {pos, neg} ->
        case ev.observation do
          :positive -> {pos + ev.likelihood, neg}
          :negative -> {pos, neg + ev.likelihood}
          :neutral -> {pos + ev.likelihood * 0.5, neg + ev.likelihood * 0.5}
        end
      end)

    # Update parameters
    new_alpha = alpha + pos_count
    new_beta = beta_param + neg_count

    # Calculate posterior statistics
    posterior_mean = new_alpha / (new_alpha + new_beta)

    posterior_var =
      new_alpha * new_beta / ((new_alpha + new_beta) ** 2 * (new_alpha + new_beta + 1))

    {:ok,
     %{
       posterior_confidence: Float.round(posterior_mean, 4),
       posterior_distribution: :beta,
       posterior_params: %{alpha: new_alpha, beta: new_beta},
       posterior_variance: Float.round(posterior_var, 6),
       evidence_strength: Float.round((pos_count - neg_count) / max(1, pos_count + neg_count), 4),
       effective_sample_size: Float.round(new_alpha + new_beta, 2)
     }}
  end

  defp update_normal_prior(prior_belief, evidence) do
    params = prior_belief.params
    prior_mean = Map.get(params, :mean, prior_belief.confidence)
    prior_var = Map.get(params, :variance, 0.1)

    # Simplified normal-normal conjugate update
    n = length(evidence)

    if n == 0 do
      {:ok,
       %{
         posterior_confidence: prior_mean,
         posterior_distribution: :normal,
         posterior_params: params,
         posterior_variance: prior_var,
         evidence_strength: 0.0,
         effective_sample_size: 0.0
       }}
    else
      # Calculate evidence mean
      evidence_sum =
        Enum.reduce(evidence, 0.0, fn ev, acc ->
          case ev.observation do
            :positive -> acc + ev.likelihood
            :negative -> acc + (1 - ev.likelihood)
            :neutral -> acc + 0.5
          end
        end)

      evidence_mean = evidence_sum / n
      likelihood_var = 0.1

      # Posterior parameters
      posterior_var = 1.0 / (1.0 / prior_var + n / likelihood_var)

      posterior_mean =
        posterior_var * (prior_mean / prior_var + n * evidence_mean / likelihood_var)

      {:ok,
       %{
         posterior_confidence: Float.round(max(0, min(1, posterior_mean)), 4),
         posterior_distribution: :normal,
         posterior_params: %{mean: posterior_mean, variance: posterior_var},
         posterior_variance: Float.round(posterior_var, 6),
         evidence_strength: Float.round(evidence_mean - 0.5, 4),
         effective_sample_size: Float.round(n * 1.0, 2)
       }}
    end
  end

  defp generate_portfolio_samples(portfolio, iterations) do
    # Generate correlated samples for each belief
    Enum.map(1..iterations, fn _ ->
      # Weighted average of belief confidences with noise
      weighted_sum =
        Enum.reduce(portfolio, 0.0, fn belief, acc ->
          weight = criticality_weight(belief.criticality)
          noise = Normal.sample(Normal.new(0, 0.05))
          sample = max(0, min(1, belief.confidence + noise))
          acc + sample * weight
        end)

      total_weight =
        Enum.reduce(portfolio, 0.0, fn belief, acc ->
          acc + criticality_weight(belief.criticality)
        end)

      weighted_sum / total_weight
    end)
  end

  defp criticality_weight(:high), do: 3.0
  defp criticality_weight(:medium), do: 2.0
  defp criticality_weight(:low), do: 1.0

  defp calculate_risk_contributions(portfolio, portfolio_mean) do
    Map.new(portfolio, fn belief ->
      # Marginal contribution to risk
      weight = criticality_weight(belief.criticality)
      deviation = abs(belief.confidence - portfolio_mean)
      contribution = deviation * weight

      {belief.belief, Float.round(contribution, 4)}
    end)
  end

  defp validate_stream_config(config) do
    required_keys = [:belief_id, :initial_confidence]

    missing = Enum.filter(required_keys, fn k -> not Map.has_key?(config, k) end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_config_keys, missing}}
    end
  end
end
