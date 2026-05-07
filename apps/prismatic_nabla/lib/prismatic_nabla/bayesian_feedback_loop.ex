defmodule PrismaticNabla.BayesianFeedbackLoop do
  @moduledoc """
  # Bayesian Feedback Loop for IR Processing

  Implements proper Bayesian updating (prior → posterior via likelihood) for the
  IR/PVM pipeline, enabling continuous learning and confidence refinement.

  ## Overview

  This module provides a principled Bayesian framework for updating beliefs based
  on new evidence from IR processing. Unlike simple confidence scoring, this system:

  - Maintains explicit prior distributions over hypotheses
  - Computes likelihoods from IR evidence
  - Updates posteriors using Bayes' theorem
  - Supports multiple evidence sources with varying reliability
  - Enables evidence decay and temporal weighting

  ## Mathematical Foundation

  ```
  P(H|E) = P(E|H) × P(H) / P(E)
  ```

  Where:
  - P(H|E) = Posterior probability of hypothesis given evidence
  - P(E|H) = Likelihood of evidence given hypothesis is true
  - P(H) = Prior probability of hypothesis
  - P(E) = Marginal probability of evidence (normalizing constant)

  ## Integration Points

  - **EpistemicIR** - Receives IR nodes as evidence for Bayesian updates
  - **NABLA Confidence** - Feeds updated posteriors back to confidence scoring
  - **UnifiedEpistemicStore** - Persists belief distributions across sessions
  - **Lean4 Validation** - Mathematical proofs provide certainty anchors

  ## Usage Example

  ```elixir
  alias PrismaticNabla.BayesianFeedbackLoop, as: BFL

  # Initialize hypothesis with prior
  {:ok, state} = BFL.init_hypothesis("company_exists", prior: 0.5)

  # Update with IR evidence
  evidence = %{source: :kuzu, confidence: 0.9, supports: true}
  {:ok, state} = BFL.update_with_evidence(state, evidence)

  # Get posterior belief
  posterior = BFL.get_posterior(state)
  # => 0.857 (updated from prior via Bayesian inference)

  # Multiple evidence updates
  evidence_batch = [
    %{source: :prolog, confidence: 0.85, supports: true},
    %{source: :osint, confidence: 0.7, supports: true}
  ]
  {:ok, state} = BFL.batch_update(state, evidence_batch)
  ```

  ## Source Reliability Priors

  Different evidence sources have different default reliabilities:

  | Source        | Default Reliability | Description                    |
  |---------------|---------------------|--------------------------------|
  | `:lean4`      | 0.99                | Mathematical proofs            |
  | `:kuzu`       | 0.90                | Graph structure validation     |
  | `:prolog`     | 0.85                | Logical inference              |
  | `:osint`      | 0.70                | Open source intelligence       |
  | `:llm`        | 0.65                | LLM reasoning                  |
  | `:user_input` | 0.50                | User-provided claims           |
  """

  require Logger
  alias PrismaticNabla.Types.EpistemicState

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Hypothesis identifier"
  @type hypothesis_id :: String.t()

  @typedoc "Probability value (0.0 to 1.0)"
  @type probability :: float()

  @typedoc "Evidence source type"
  @type evidence_source ::
          :lean4 | :kuzu | :prolog | :osint | :llm | :user_input | :epistemic_ir | atom()

  @typedoc "Evidence observation"
  @type evidence :: %{
          required(:source) => evidence_source(),
          optional(:confidence) => probability(),
          optional(:supports) => boolean(),
          optional(:timestamp) => DateTime.t(),
          optional(:metadata) => map()
        }

  @typedoc "Bayesian belief state for a single hypothesis"
  @type belief_state :: %{
          hypothesis_id: hypothesis_id(),
          prior: probability(),
          posterior: probability(),
          likelihood_history: [likelihood_entry()],
          evidence_count: non_neg_integer(),
          last_updated: DateTime.t(),
          created_at: DateTime.t(),
          metadata: map()
        }

  @typedoc "Likelihood entry in history"
  @type likelihood_entry :: %{
          source: evidence_source(),
          likelihood: probability(),
          supports: boolean(),
          timestamp: DateTime.t()
        }

  @typedoc "Multi-hypothesis belief state"
  @type belief_network :: %{
          hypotheses: %{hypothesis_id() => belief_state()},
          source_reliability: %{evidence_source() => probability()},
          temporal_decay_rate: float(),
          evidence_count: non_neg_integer(),
          metadata: map()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  # Default source reliabilities (prior beliefs about source accuracy)
  @default_source_reliability %{
    lean4: 0.99,
    kuzu: 0.90,
    prolog: 0.85,
    osint: 0.70,
    llm: 0.65,
    user_input: 0.50,
    epistemic_ir: 0.75,
    default: 0.60
  }

  # Default prior probability for new hypotheses (skeptical default)
  @default_prior 0.5

  # Temporal decay rate (per day) for old evidence
  @default_temporal_decay_rate 0.02

  # Minimum probability (avoid log(0) issues)
  @epsilon 0.001

  # Maximum probability (avoid log(1) issues)
  @max_prob 0.999

  # ===========================================================================
  # Public API - Initialization
  # ===========================================================================

  @doc """
  Initializes a new belief network for Bayesian inference.

  ## Options

  - `:source_reliability` - Custom source reliability map (merged with defaults)
  - `:temporal_decay_rate` - Evidence decay rate per day (default: 0.02)
  - `:metadata` - Additional metadata to store

  ## Examples

      {:ok, network} = BayesianFeedbackLoop.init_network()

      {:ok, network} = BayesianFeedbackLoop.init_network(
        source_reliability: %{custom_source: 0.8},
        temporal_decay_rate: 0.01
      )
  """
  @spec init_network(keyword()) :: {:ok, belief_network()}
  def init_network(opts \\ []) do
    custom_reliability = Keyword.get(opts, :source_reliability, %{})
    decay_rate = Keyword.get(opts, :temporal_decay_rate, @default_temporal_decay_rate)
    metadata = Keyword.get(opts, :metadata, %{})

    network = %{
      hypotheses: %{},
      source_reliability: Map.merge(@default_source_reliability, custom_reliability),
      temporal_decay_rate: decay_rate,
      evidence_count: 0,
      metadata: metadata
    }

    {:ok, network}
  end

  @doc """
  Adds a new hypothesis to the belief network.

  ## Options

  - `:prior` - Initial prior probability (default: 0.5)
  - `:metadata` - Additional metadata

  ## Examples

      {:ok, network} = BayesianFeedbackLoop.add_hypothesis(network, "company_exists")

      {:ok, network} = BayesianFeedbackLoop.add_hypothesis(
        network,
        "person_employed",
        prior: 0.3,
        metadata: %{entity: "John Doe"}
      )
  """
  @spec add_hypothesis(belief_network(), hypothesis_id(), keyword()) ::
          {:ok, belief_network()} | {:error, term()}
  def add_hypothesis(network, hypothesis_id, opts \\ []) do
    prior = Keyword.get(opts, :prior, @default_prior)
    metadata = Keyword.get(opts, :metadata, %{})

    if Map.has_key?(network.hypotheses, hypothesis_id) do
      {:error, :hypothesis_already_exists}
    else
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      belief_state = %{
        hypothesis_id: hypothesis_id,
        prior: clamp_probability(prior),
        posterior: clamp_probability(prior),
        likelihood_history: [],
        evidence_count: 0,
        last_updated: now,
        created_at: now,
        metadata: metadata
      }

      updated_network = put_in(network, [:hypotheses, hypothesis_id], belief_state)
      {:ok, updated_network}
    end
  end

  # ===========================================================================
  # Public API - Evidence Updates
  # ===========================================================================

  @doc """
  Updates a hypothesis posterior with new evidence using Bayes' theorem.

  The update follows:
  ```
  posterior = P(H|E) = P(E|H) × P(H) / P(E)
  ```

  Where:
  - P(E|H) is computed from evidence confidence and source reliability
  - P(H) is the current posterior (iterative updating)
  - P(E) is computed as marginal probability

  ## Evidence Map

  - `:source` (required) - Evidence source type
  - `:confidence` (optional) - Evidence strength (default: from source reliability)
  - `:supports` (optional) - Whether evidence supports hypothesis (default: true)
  - `:timestamp` (optional) - Evidence timestamp (default: now)

  ## Examples

      evidence = %{source: :kuzu, confidence: 0.9, supports: true}
      {:ok, network} = BayesianFeedbackLoop.update_with_evidence(network, "company_exists", evidence)

      # Contradicting evidence
      {:ok, network} = BayesianFeedbackLoop.update_with_evidence(
        network,
        "company_exists",
        %{source: :osint, confidence: 0.7, supports: false}
      )
  """
  @spec update_with_evidence(belief_network(), hypothesis_id(), evidence()) ::
          {:ok, belief_network()} | {:error, term()}
  def update_with_evidence(network, hypothesis_id, evidence) do
    with {:ok, belief_state} <- get_belief_state(network, hypothesis_id),
         {:ok, likelihood} <- compute_likelihood(network, evidence),
         {:ok, updated_state} <- apply_bayesian_update(belief_state, likelihood, evidence) do
      updated_network =
        network
        |> put_in([:hypotheses, hypothesis_id], updated_state)
        |> update_in([:evidence_count], &(&1 + 1))

      emit_update_telemetry(hypothesis_id, updated_state, evidence)

      {:ok, updated_network}
    end
  end

  @doc """
  Performs batch update with multiple evidence observations.

  Evidence observations are applied sequentially in order.

  ## Examples

      evidence_batch = [
        %{source: :kuzu, confidence: 0.9, supports: true},
        %{source: :prolog, confidence: 0.85, supports: true},
        %{source: :osint, confidence: 0.6, supports: false}
      ]
      {:ok, network} = BayesianFeedbackLoop.batch_update(network, "hypothesis_1", evidence_batch)
  """
  @spec batch_update(belief_network(), hypothesis_id(), [evidence()]) ::
          {:ok, belief_network()} | {:error, term()}
  def batch_update(network, hypothesis_id, evidence_list) do
    Enum.reduce_while(evidence_list, {:ok, network}, fn evidence, {:ok, acc_network} ->
      case update_with_evidence(acc_network, hypothesis_id, evidence) do
        {:ok, updated} -> {:cont, {:ok, updated}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  @doc """
  Updates hypothesis with EpistemicIR node as evidence.

  Converts IR node properties into Bayesian evidence format:
  - IR confidence → evidence confidence
  - IR status → supports flag (validated=true, refuted=false)
  - IR provenance → evidence source

  ## Examples

      ir_node = %{type: :evidence, status: :validated, confidence: 0.9, provenance: :kuzu}
      {:ok, network} = BayesianFeedbackLoop.update_from_ir(network, "hypothesis_1", ir_node)
  """
  @spec update_from_ir(belief_network(), hypothesis_id(), map()) ::
          {:ok, belief_network()} | {:error, term()}
  def update_from_ir(network, hypothesis_id, ir_node) when is_map(ir_node) do
    evidence = ir_to_evidence(ir_node)
    update_with_evidence(network, hypothesis_id, evidence)
  end

  # ===========================================================================
  # Public API - Queries
  # ===========================================================================

  @doc """
  Gets the current posterior probability for a hypothesis.
  """
  @spec get_posterior(belief_network(), hypothesis_id()) ::
          {:ok, probability()} | {:error, term()}
  def get_posterior(network, hypothesis_id) do
    case Map.get(network.hypotheses, hypothesis_id) do
      nil -> {:error, :hypothesis_not_found}
      state -> {:ok, state.posterior}
    end
  end

  @doc """
  Gets the full belief state for a hypothesis.
  """
  @spec get_belief_state(belief_network(), hypothesis_id()) ::
          {:ok, belief_state()} | {:error, term()}
  def get_belief_state(network, hypothesis_id) do
    case Map.get(network.hypotheses, hypothesis_id) do
      nil -> {:error, :hypothesis_not_found}
      state -> {:ok, state}
    end
  end

  @doc """
  Computes posterior odds ratio: P(H|E) / P(¬H|E).

  Values > 1 indicate hypothesis is more likely true than false.
  Values < 1 indicate hypothesis is more likely false than true.
  """
  @spec get_odds_ratio(belief_network(), hypothesis_id()) ::
          {:ok, float()} | {:error, term()}
  def get_odds_ratio(network, hypothesis_id) do
    with {:ok, state} <- get_belief_state(network, hypothesis_id) do
      p = state.posterior
      odds = p / (1 - p)
      {:ok, Float.round(odds, 4)}
    end
  end

  @doc """
  Computes log-odds (logit) for numerical stability.

  log(P(H|E) / P(¬H|E))
  """
  @spec get_log_odds(belief_network(), hypothesis_id()) ::
          {:ok, float()} | {:error, term()}
  def get_log_odds(network, hypothesis_id) do
    with {:ok, state} <- get_belief_state(network, hypothesis_id) do
      p = clamp_probability(state.posterior)
      log_odds = :math.log(p / (1 - p))
      {:ok, Float.round(log_odds, 4)}
    end
  end

  @doc """
  Gets evidence strength summary for a hypothesis.

  Returns aggregate statistics about evidence quality and distribution.
  """
  @spec get_evidence_summary(belief_network(), hypothesis_id()) ::
          {:ok, map()} | {:error, term()}
  def get_evidence_summary(network, hypothesis_id) do
    with {:ok, state} <- get_belief_state(network, hypothesis_id) do
      history = state.likelihood_history

      summary = %{
        total_evidence: length(history),
        supporting_evidence: Enum.count(history, & &1.supports),
        contradicting_evidence: Enum.count(history, &(not &1.supports)),
        sources: history |> Enum.map(& &1.source) |> Enum.frequencies(),
        avg_likelihood: avg_likelihood(history),
        prior: state.prior,
        posterior: state.posterior,
        belief_change: state.posterior - state.prior,
        last_updated: state.last_updated
      }

      {:ok, summary}
    end
  end

  @doc """
  Lists all hypotheses ranked by posterior probability.
  """
  @spec rank_hypotheses(belief_network()) :: [{hypothesis_id(), probability()}]
  def rank_hypotheses(network) do
    network.hypotheses
    |> Enum.map(fn {id, state} -> {id, state.posterior} end)
    |> Enum.sort_by(fn {_id, posterior} -> posterior end, :desc)
  end

  # ===========================================================================
  # Public API - Temporal Decay
  # ===========================================================================

  @doc """
  Applies temporal decay to evidence, reducing certainty over time.

  Older evidence has less weight in the posterior calculation.
  This prevents stale evidence from dominating current beliefs.

  ## Options

  - `:reference_time` - Time to compute decay from (default: now)
  """
  @spec apply_temporal_decay(belief_network(), hypothesis_id(), keyword()) ::
          {:ok, belief_network()} | {:error, term()}
  def apply_temporal_decay(network, hypothesis_id, opts \\ []) do
    reference_time = Keyword.get(opts, :reference_time, DateTime.utc_now())

    with {:ok, state} <- get_belief_state(network, hypothesis_id) do
      decay_rate = network.temporal_decay_rate

      # Apply decay to each likelihood in history
      decayed_history =
        Enum.map(state.likelihood_history, fn entry ->
          days_old = DateTime.diff(reference_time, entry.timestamp, :second) / 86_400
          decay_factor = :math.exp(-decay_rate * days_old)

          # Decay pushes likelihood toward 0.5 (uncertainty)
          decayed_likelihood = 0.5 + (entry.likelihood - 0.5) * decay_factor

          %{entry | likelihood: decayed_likelihood}
        end)

      # Recompute posterior from decayed likelihoods
      new_posterior = recompute_posterior(state.prior, decayed_history)

      updated_state = %{
        state
        | likelihood_history: decayed_history,
          posterior: new_posterior,
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      updated_network = put_in(network, [:hypotheses, hypothesis_id], updated_state)
      {:ok, updated_network}
    end
  end

  # ===========================================================================
  # Public API - Integration with EpistemicState
  # ===========================================================================

  @doc """
  Creates Bayesian beliefs from an EpistemicState.

  Converts NABLA beliefs into Bayesian hypotheses for formal reasoning.
  """
  @spec from_epistemic_state(EpistemicState.t()) :: {:ok, belief_network()} | {:error, term()}
  def from_epistemic_state(%EpistemicState{} = state) do
    {:ok, network} = init_network()

    # Convert beliefs to hypotheses
    network =
      Enum.reduce(state.beliefs, network, fn {belief_id, belief}, acc_network ->
        prior = Map.get(belief, :confidence, 0.5)

        case add_hypothesis(acc_network, belief_id, prior: prior, metadata: belief) do
          {:ok, updated} -> updated
          {:error, _} -> acc_network
        end
      end)

    {:ok, network}
  end

  @doc """
  Merges Bayesian posteriors back into an EpistemicState.

  Updates belief confidences based on Bayesian reasoning results.
  """
  @spec to_epistemic_state_updates(belief_network()) :: %{String.t() => probability()}
  def to_epistemic_state_updates(network) do
    network.hypotheses
    |> Enum.map(fn {hypothesis_id, state} ->
      {hypothesis_id, state.posterior}
    end)
    |> Map.new()
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp compute_likelihood(network, evidence) do
    source = Map.get(evidence, :source, :default)
    source_reliability = get_source_reliability(network, source)
    evidence_confidence = Map.get(evidence, :confidence, source_reliability)
    supports = Map.get(evidence, :supports, true)

    # Likelihood = P(E|H) if supports, P(E|¬H) if contradicts
    # Combine source reliability with evidence confidence
    combined = source_reliability * evidence_confidence

    likelihood =
      if supports do
        # Evidence supports hypothesis: high likelihood if true
        combined
      else
        # Evidence contradicts hypothesis: low likelihood if true
        1 - combined
      end

    {:ok, clamp_probability(likelihood)}
  end

  defp apply_bayesian_update(belief_state, likelihood, evidence) do
    current_posterior = belief_state.posterior
    supports = Map.get(evidence, :supports, true)

    # Bayes' theorem update
    # P(H|E) = P(E|H) × P(H) / P(E)
    # Where P(E) = P(E|H)×P(H) + P(E|¬H)×P(¬H)

    p_h = current_posterior
    p_not_h = 1 - p_h

    # P(E|H) and P(E|¬H)
    # The likelihood is already computed based on whether evidence supports or contradicts.
    # - If supports: likelihood is high (evidence expected if H true)
    # - If contradicts: likelihood is low (evidence unexpected if H true)
    # So use likelihood directly as P(E|H)
    p_e_given_h = likelihood

    # P(E|¬H) is always the complement of P(E|H)
    # - Supporting evidence: likely if H true (high likelihood) → unlikely if H false (low P(E|¬H))
    # - Contradicting evidence: unlikely if H true (low likelihood) → likely if H false (high P(E|¬H))
    p_e_given_not_h = 1 - likelihood
    _ = supports

    # Marginal probability P(E)
    p_e = p_e_given_h * p_h + p_e_given_not_h * p_not_h

    # Posterior update
    new_posterior =
      if p_e > 0 do
        clamp_probability(p_e_given_h * p_h / p_e)
      else
        current_posterior
      end

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    timestamp = Map.get(evidence, :timestamp, now)

    likelihood_entry = %{
      source: Map.get(evidence, :source, :unknown),
      likelihood: likelihood,
      supports: supports,
      timestamp: timestamp
    }

    updated_state = %{
      belief_state
      | posterior: new_posterior,
        likelihood_history: [likelihood_entry | belief_state.likelihood_history],
        evidence_count: belief_state.evidence_count + 1,
        last_updated: now
    }

    {:ok, updated_state}
  end

  defp recompute_posterior(prior, likelihood_history) do
    # Sequential Bayesian update from scratch
    # Note: likelihood_history entries already have likelihood computed
    # based on whether evidence supports or contradicts
    Enum.reduce(likelihood_history, prior, fn entry, current_p ->
      p_h = current_p
      p_not_h = 1 - p_h

      # Likelihood is already encoded to account for support/contradiction
      p_e_given_h = entry.likelihood
      p_e_given_not_h = 1 - entry.likelihood
      p_e = p_e_given_h * p_h + p_e_given_not_h * p_not_h

      if p_e > 0 do
        clamp_probability(p_e_given_h * p_h / p_e)
      else
        current_p
      end
    end)
  end

  defp get_source_reliability(network, source) do
    Map.get(network.source_reliability, source) ||
      Map.get(network.source_reliability, :default) ||
      0.6
  end

  defp ir_to_evidence(ir_node) do
    source =
      case Map.get(ir_node, :provenance) do
        nil -> :epistemic_ir
        prov when is_atom(prov) -> prov
        prov when is_binary(prov) -> String.to_existing_atom(prov)
      end

    supports =
      case Map.get(ir_node, :status) do
        :validated -> true
        :refuted -> false
        _ -> true
      end

    %{
      source: source,
      confidence: Map.get(ir_node, :confidence, 0.5),
      supports: supports,
      timestamp: Map.get(ir_node, :timestamp, DateTime.utc_now()),
      metadata: Map.get(ir_node, :metadata, %{})
    }
  end

  defp clamp_probability(p) when p < @epsilon, do: @epsilon
  defp clamp_probability(p) when p > @max_prob, do: @max_prob
  defp clamp_probability(p), do: p

  defp avg_likelihood([]), do: 0.5

  defp avg_likelihood(history) do
    Enum.sum(Enum.map(history, & &1.likelihood)) / length(history)
  end

  defp emit_update_telemetry(hypothesis_id, state, evidence) do
    :telemetry.execute(
      [:prismatic_nabla, :bayesian, :update],
      %{
        posterior: state.posterior,
        prior: state.prior,
        evidence_count: state.evidence_count
      },
      %{
        hypothesis_id: hypothesis_id,
        source: Map.get(evidence, :source),
        supports: Map.get(evidence, :supports, true)
      }
    )
  rescue
    # Telemetry failures should not break updates
    _ -> :ok
  end
end
