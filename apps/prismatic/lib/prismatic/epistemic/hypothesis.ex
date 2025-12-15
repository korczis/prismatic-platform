defmodule Prismatic.Epistemic.Hypothesis do
  @moduledoc """
  HYPOTHESIS TYPE SYSTEM - PHASE 2 ALPINE TASK GRAPH
  ===================================================

  Implements interpretation layer without collapsing to truth.

  ## Core Principle

  A hypothesis is NOT truth - it is a possible interpretation of evidence
  that may be supported, weakened, or refuted by additional evidence.

  ## Key Properties

  1. **Supporting Evidence** - Evidence that increases confidence
  2. **Contradicting Evidence** - Evidence that decreases confidence
  3. **Confidence Decay** - Confidence decreases over time without reinforcement
  4. **Observer Context** - Different observers interpret differently
  5. **Counterfactuals** - Conditions that would invalidate the hypothesis

  ## Charter Compliance

  Implements INV-002 (Hypothesis Counterfactual Requirement):
  - All hypotheses MUST include counterfactual conditions
  - No hypothesis can be asserted as fact

  ## Usage

      alias Prismatic.Epistemic.Hypothesis

      # Create hypothesis with evidence
      {:ok, hyp} = Hypothesis.new(%{
        claim: "Subject has technical expertise in Elixir",
        observer_model: :recruiter,
        supporting_evidence: ["ev_123", "ev_456"],
        contradicting_evidence: ["ev_789"],
        initial_confidence: 0.7,
        counterfactuals: [
          "Would be invalidated if code samples show beginner patterns",
          "Would be weakened if no recent Elixir activity"
        ]
      })

      # Multiple observers can have different hypotheses about same evidence
      {:ok, hyp_investor} = Hypothesis.new(%{
        claim: "Subject has technical expertise in Elixir",
        observer_model: :investor,
        supporting_evidence: ["ev_123", "ev_456"],
        initial_confidence: 0.5,  # Investor weights this differently
        ...
      })
  """

  require Logger

  alias Prismatic.Epistemic.ObserverModels

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  # 2% per day base decay
  @confidence_decay_rate 0.02
  @min_confidence 0.0
  @max_confidence 1.0
  @default_confidence_spread 0.15

  # ============================================================================
  # HYPOTHESIS STRUCT
  # ============================================================================

  @enforce_keys [:id, :claim, :observer_model, :confidence_range, :counterfactuals, :created_at]
  defstruct [
    # Identity
    :id,
    :claim,

    # Observer Context
    :observer_model,
    :observer_weights,

    # Evidence
    :supporting_evidence,
    :contradicting_evidence,
    :evidence_strength_map,

    # Confidence
    :confidence_range,
    :initial_confidence,
    :current_confidence,
    :confidence_history,

    # Decay
    :last_reinforced_at,
    :decay_rate,
    :decay_applied_at,

    # Counterfactuals (REQUIRED by INV-002)
    :counterfactuals,
    :invalidation_conditions,

    # Status
    :status,
    :status_history,

    # Metadata
    :created_at,
    :updated_at,
    :version,
    :metadata
  ]

  @type confidence_range :: {float(), float()}
  @type status :: :proposed | :supported | :weakened | :refuted | :undecidable | :decayed

  @type t :: %__MODULE__{
          id: String.t(),
          claim: String.t(),
          observer_model: atom(),
          observer_weights: map() | nil,
          supporting_evidence: [String.t()],
          contradicting_evidence: [String.t()],
          evidence_strength_map: map() | nil,
          confidence_range: confidence_range(),
          initial_confidence: float(),
          current_confidence: float(),
          confidence_history: [map()] | nil,
          last_reinforced_at: DateTime.t() | nil,
          decay_rate: float(),
          decay_applied_at: DateTime.t() | nil,
          counterfactuals: [String.t()],
          invalidation_conditions: [map()] | nil,
          status: status(),
          status_history: [map()] | nil,
          created_at: DateTime.t(),
          updated_at: DateTime.t() | nil,
          version: String.t(),
          metadata: map()
        }

  # ============================================================================
  # CREATION
  # ============================================================================

  @doc """
  Creates a new hypothesis with validation.

  ## Required Fields

  - `:claim` - The hypothesis statement
  - `:observer_model` - Observer perspective (atom)
  - `:counterfactuals` - List of invalidation conditions (REQUIRED)

  ## Optional Fields

  - `:supporting_evidence` - List of evidence IDs supporting this hypothesis
  - `:contradicting_evidence` - List of evidence IDs contradicting this hypothesis
  - `:initial_confidence` - Starting confidence (default 0.5)
  - `:decay_rate` - Custom decay rate (default #{@confidence_decay_rate})

  ## Returns

  - `{:ok, hypothesis}` on success
  - `{:error, :missing_counterfactuals}` if no counterfactuals provided
  - `{:error, :invalid_confidence}` if confidence out of range
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) when is_map(attrs) do
    with :ok <- validate_counterfactuals(attrs),
         :ok <- validate_confidence(attrs),
         :ok <- validate_claim(attrs) do
      create_hypothesis(attrs)
    end
  end

  defp create_hypothesis(attrs) do
    now = DateTime.utc_now()
    initial_confidence = Map.get(attrs, :initial_confidence, 0.5)
    spread = Map.get(attrs, :confidence_spread, @default_confidence_spread)

    observer_model = Map.fetch!(attrs, :observer_model)
    observer_weights = ObserverModels.get_weights(observer_model)

    hypothesis = %__MODULE__{
      id: Map.get(attrs, :id, generate_id()),
      claim: Map.fetch!(attrs, :claim),
      observer_model: observer_model,
      observer_weights: observer_weights,
      supporting_evidence: Map.get(attrs, :supporting_evidence, []),
      contradicting_evidence: Map.get(attrs, :contradicting_evidence, []),
      evidence_strength_map: Map.get(attrs, :evidence_strength_map, %{}),
      confidence_range: calculate_confidence_range(initial_confidence, spread),
      initial_confidence: initial_confidence,
      current_confidence: initial_confidence,
      confidence_history: [%{confidence: initial_confidence, timestamp: now, reason: :initial}],
      last_reinforced_at: now,
      decay_rate: Map.get(attrs, :decay_rate, @confidence_decay_rate),
      decay_applied_at: nil,
      counterfactuals: Map.fetch!(attrs, :counterfactuals),
      invalidation_conditions: Map.get(attrs, :invalidation_conditions, []),
      status: :proposed,
      status_history: [%{status: :proposed, timestamp: now, reason: :created}],
      created_at: now,
      updated_at: now,
      version: "1.0.0",
      metadata: Map.get(attrs, :metadata, %{})
    }

    {:ok, hypothesis}
  rescue
    KeyError -> {:error, :missing_required_field}
  end

  # ============================================================================
  # EVIDENCE OPERATIONS
  # ============================================================================

  @doc """
  Adds supporting evidence to the hypothesis, increasing confidence.

  The confidence increase is weighted by the observer model.
  """
  @spec add_supporting_evidence(t(), String.t(), map()) :: {:ok, t()}
  def add_supporting_evidence(%__MODULE__{} = hypothesis, evidence_id, opts \\ %{}) do
    strength = Map.get(opts, :strength, 1.0)
    weighted_strength = apply_observer_weight(hypothesis, :supporting, strength)

    # Base 10% increase per strong evidence
    confidence_delta = weighted_strength * 0.1
    new_confidence = min(@max_confidence, hypothesis.current_confidence + confidence_delta)

    updated = %{
      hypothesis
      | supporting_evidence: [evidence_id | hypothesis.supporting_evidence] |> Enum.uniq(),
        evidence_strength_map:
          Map.put(hypothesis.evidence_strength_map, evidence_id, %{
            type: :supporting,
            strength: strength,
            weighted_strength: weighted_strength,
            added_at: DateTime.utc_now()
          }),
        current_confidence: new_confidence,
        confidence_range: calculate_confidence_range(new_confidence, @default_confidence_spread),
        confidence_history: [
          %{
            confidence: new_confidence,
            timestamp: DateTime.utc_now(),
            reason: {:evidence_added, evidence_id}
          }
          | hypothesis.confidence_history
        ],
        last_reinforced_at: DateTime.utc_now(),
        status: update_status(hypothesis.status, new_confidence),
        updated_at: DateTime.utc_now()
    }

    {:ok, updated}
  end

  @doc """
  Adds contradicting evidence to the hypothesis, decreasing confidence.

  The confidence decrease is weighted by the observer model.
  """
  @spec add_contradicting_evidence(t(), String.t(), map()) :: {:ok, t()}
  def add_contradicting_evidence(%__MODULE__{} = hypothesis, evidence_id, opts \\ %{}) do
    strength = Map.get(opts, :strength, 1.0)
    weighted_strength = apply_observer_weight(hypothesis, :contradicting, strength)

    # Contradictions have stronger effect
    confidence_delta = weighted_strength * 0.15
    new_confidence = max(@min_confidence, hypothesis.current_confidence - confidence_delta)

    updated = %{
      hypothesis
      | contradicting_evidence: [evidence_id | hypothesis.contradicting_evidence] |> Enum.uniq(),
        evidence_strength_map:
          Map.put(hypothesis.evidence_strength_map, evidence_id, %{
            type: :contradicting,
            strength: strength,
            weighted_strength: weighted_strength,
            added_at: DateTime.utc_now()
          }),
        current_confidence: new_confidence,
        confidence_range: calculate_confidence_range(new_confidence, @default_confidence_spread),
        confidence_history: [
          %{
            confidence: new_confidence,
            timestamp: DateTime.utc_now(),
            reason: {:contradiction_added, evidence_id}
          }
          | hypothesis.confidence_history
        ],
        status: update_status(hypothesis.status, new_confidence),
        updated_at: DateTime.utc_now()
    }

    {:ok, updated}
  end

  # ============================================================================
  # CONFIDENCE DECAY
  # ============================================================================

  @doc """
  Applies time-based confidence decay.

  Hypotheses that are not reinforced with new evidence decay over time.
  This implements INV-004 (Confidence Decay).
  """
  @spec apply_decay(t()) :: t()
  def apply_decay(%__MODULE__{} = hypothesis) do
    now = DateTime.utc_now()
    days_since = DateTime.diff(now, hypothesis.last_reinforced_at, :day)

    if days_since > 0 do
      decay_factor = :math.pow(1 - hypothesis.decay_rate, days_since)
      decayed_confidence = hypothesis.current_confidence * decay_factor

      # Widen the confidence range as uncertainty grows
      # 1% spread increase per day
      spread_increase = days_since * 0.01
      new_spread = min(0.4, @default_confidence_spread + spread_increase)

      new_status = if decayed_confidence < 0.3, do: :decayed, else: hypothesis.status

      %{
        hypothesis
        | current_confidence: decayed_confidence,
          confidence_range: calculate_confidence_range(decayed_confidence, new_spread),
          decay_applied_at: now,
          status: new_status,
          confidence_history: [
            %{confidence: decayed_confidence, timestamp: now, reason: {:decay, days_since}}
            | hypothesis.confidence_history
          ]
      }
    else
      hypothesis
    end
  end

  # ============================================================================
  # STATUS MANAGEMENT
  # ============================================================================

  @doc """
  Explicitly refutes the hypothesis with a reason.
  """
  @spec refute(t(), String.t()) :: {:ok, t()}
  def refute(%__MODULE__{} = hypothesis, reason) do
    now = DateTime.utc_now()

    updated = %{
      hypothesis
      | status: :refuted,
        current_confidence: 0.0,
        confidence_range: {0.0, 0.1},
        status_history: [
          %{status: :refuted, timestamp: now, reason: reason}
          | hypothesis.status_history
        ],
        updated_at: now
    }

    {:ok, updated}
  end

  @doc """
  Marks hypothesis as undecidable due to conflicting or insufficient evidence.
  """
  @spec mark_undecidable(t(), String.t()) :: {:ok, t()}
  def mark_undecidable(%__MODULE__{} = hypothesis, reason) do
    now = DateTime.utc_now()

    updated = %{
      hypothesis
      | status: :undecidable,
        # Wide uncertainty range
        confidence_range: {0.3, 0.7},
        status_history: [
          %{status: :undecidable, timestamp: now, reason: reason}
          | hypothesis.status_history
        ],
        updated_at: now
    }

    {:ok, updated}
  end

  # ============================================================================
  # COUNTERFACTUAL ANALYSIS
  # ============================================================================

  @doc """
  Checks if any invalidation condition is met.
  """
  @spec check_invalidation(t(), map()) :: {:invalidated, String.t()} | :valid
  def check_invalidation(%__MODULE__{} = hypothesis, context) do
    Enum.find_value(hypothesis.invalidation_conditions, :valid, fn condition ->
      if evaluate_condition(condition, context) do
        {:invalidated, condition.description}
      else
        nil
      end
    end)
  end

  @doc """
  Returns human-readable counterfactual statement.
  """
  @spec to_counterfactual_statement(t()) :: String.t()
  def to_counterfactual_statement(%__MODULE__{} = hypothesis) do
    counterfactual_list =
      hypothesis.counterfactuals
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {cf, idx} -> "  #{idx}. #{cf}" end)

    """
    HYPOTHESIS (#{hypothesis.status |> to_string() |> String.upcase()})
    ==========

    Claim: #{hypothesis.claim}
    Observer: #{hypothesis.observer_model}
    Confidence: #{format_confidence(hypothesis.confidence_range)}

    Supporting Evidence: #{length(hypothesis.supporting_evidence)} items
    Contradicting Evidence: #{length(hypothesis.contradicting_evidence)} items

    THIS HYPOTHESIS WOULD BE INVALIDATED IF:
    #{counterfactual_list}

    IMPORTANT: This is a hypothesis, not a verified fact.
    Different observers may reach different conclusions from the same evidence.
    """
  end

  # ============================================================================
  # OBSERVER-WEIGHTED OPERATIONS
  # ============================================================================

  @doc """
  Re-evaluates the hypothesis from a different observer's perspective.

  Returns a NEW hypothesis with different confidence based on the observer's weights.
  """
  @spec reinterpret_for_observer(t(), atom()) :: {:ok, t()}
  def reinterpret_for_observer(%__MODULE__{} = hypothesis, new_observer) do
    new_weights = ObserverModels.get_weights(new_observer)

    # Recalculate confidence based on new observer weights
    supporting_strength =
      calculate_weighted_evidence_strength(
        hypothesis.evidence_strength_map,
        :supporting,
        new_weights
      )

    contradicting_strength =
      calculate_weighted_evidence_strength(
        hypothesis.evidence_strength_map,
        :contradicting,
        new_weights
      )

    # Net confidence calculation
    base_confidence = 0.5
    net_strength = supporting_strength - contradicting_strength

    new_confidence =
      max(@min_confidence, min(@max_confidence, base_confidence + net_strength * 0.3))

    new_hypothesis = %{
      hypothesis
      | # New ID for reinterpreted hypothesis
        id: generate_id(),
        observer_model: new_observer,
        observer_weights: new_weights,
        current_confidence: new_confidence,
        confidence_range: calculate_confidence_range(new_confidence, @default_confidence_spread),
        status: update_status(:proposed, new_confidence),
        confidence_history: [
          %{
            confidence: new_confidence,
            timestamp: DateTime.utc_now(),
            reason: {:reinterpreted, new_observer}
          }
        ],
        created_at: DateTime.utc_now(),
        metadata: Map.put(hypothesis.metadata, :reinterpreted_from, hypothesis.id)
    }

    {:ok, new_hypothesis}
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp validate_counterfactuals(%{counterfactuals: cfs}) when is_list(cfs) and length(cfs) > 0,
    do: :ok

  defp validate_counterfactuals(_), do: {:error, :missing_counterfactuals}

  defp validate_confidence(%{initial_confidence: conf})
       when is_float(conf) and conf >= 0.0 and conf <= 1.0, do: :ok

  defp validate_confidence(%{initial_confidence: _}), do: {:error, :invalid_confidence}
  # Optional field
  defp validate_confidence(_), do: :ok

  defp validate_claim(%{claim: claim}) when is_binary(claim) and byte_size(claim) > 0, do: :ok
  defp validate_claim(_), do: {:error, :invalid_claim}

  defp generate_id do
    "hyp_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defp calculate_confidence_range(confidence, spread) do
    low = max(@min_confidence, confidence - spread)
    high = min(@max_confidence, confidence + spread)
    {Float.round(low, 3), Float.round(high, 3)}
  end

  defp apply_observer_weight(%{observer_weights: nil}, _type, strength), do: strength

  defp apply_observer_weight(%{observer_weights: weights}, type, strength) do
    weight = Map.get(weights, type, 1.0)
    strength * weight
  end

  defp update_status(_current, confidence) when confidence >= 0.7, do: :supported
  defp update_status(_current, confidence) when confidence <= 0.3, do: :weakened
  defp update_status(current, _confidence), do: current

  defp calculate_weighted_evidence_strength(evidence_map, type, weights) do
    evidence_map
    |> Enum.filter(fn {_id, info} -> info.type == type end)
    |> Enum.map(fn {_id, info} ->
      type_weight = Map.get(weights, type, 1.0)
      info.strength * type_weight
    end)
    |> Enum.sum()
  end

  defp evaluate_condition(condition, context) do
    # Simple condition evaluation
    case condition do
      %{field: field, operator: :equals, value: expected} ->
        Map.get(context, field) == expected

      %{field: field, operator: :greater_than, value: threshold} ->
        Map.get(context, field, 0) > threshold

      %{field: field, operator: :less_than, value: threshold} ->
        Map.get(context, field, 0) < threshold

      %{field: field, operator: :contains, value: substring} ->
        String.contains?(to_string(Map.get(context, field, "")), substring)

      _ ->
        false
    end
  end

  defp format_confidence({low, high}) do
    "#{Float.round(low * 100, 1)}% - #{Float.round(high * 100, 1)}%"
  end
end
