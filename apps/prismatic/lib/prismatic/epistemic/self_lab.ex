defmodule Prismatic.Epistemic.SelfLab do
  @moduledoc """
  SELF LAB - PHASE 4 ALPINE TASK GRAPH
  =====================================

  Self as calibration standard.

  ## Core Principle

  Self-analysis has special epistemic status:
  1. Explicit consent required
  2. Identity claims are ALWAYS hypotheses (never verified identity)
  3. Calibration feedback loop: correct/misleading/false
  4. Self is the standard for calibration accuracy

  ## SelfEntity

  The SelfEntity represents the analyzed subject with:
  - Explicit scope limitations
  - Consent tracking
  - Special handling rules
  - Calibration history

  ## Calibration Loop

  The system learns from self-feedback:
  1. Generate hypothesis about self
  2. User provides feedback (correct/misleading/false)
  3. System adjusts confidence calibration
  4. Future hypotheses benefit from improved calibration

  ## Usage

      alias Prismatic.Epistemic.SelfLab

      # Initialize self entity with consent
      {:ok, self_entity} = SelfLab.initialize_self(%{
        identifier: "user@example.com",
        consent_scope: [:professional, :public_social],
        consent_timestamp: DateTime.utc_now()
      })

      # Generate self-hypothesis (always marked as hypothesis)
      {:ok, hypothesis} = SelfLab.generate_self_hypothesis(self_entity, evidence)

      # User provides calibration feedback
      {:ok, updated_calibration} = SelfLab.record_feedback(hypothesis.id, :correct)

      # Get calibration score
      score = SelfLab.get_calibration_score()
      # => 0.87 (87% of predictions at stated confidence are accurate)
  """

  require Logger

  alias Prismatic.Epistemic.Hypothesis

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  @calibration_window_days 90
  @min_feedback_for_calibration 10
  @default_calibration_buckets [0.2, 0.4, 0.6, 0.8, 1.0]

  # ============================================================================
  # SELF ENTITY
  # ============================================================================

  defmodule SelfEntity do
    @moduledoc """
    Represents the self-analysis subject with special scope and consent.
    """

    @enforce_keys [:id, :identifier, :consent_scope, :consent_timestamp]
    defstruct [
      :id,
      :identifier,
      :identifier_type,
      :consent_scope,
      :consent_timestamp,
      :consent_expiry,
      :consent_withdrawn_at,
      :analysis_history,
      :calibration_history,
      :metadata
    ]

    @type consent_scope ::
            :professional | :public_social | :private | :financial | :medical | :legal
    @type t :: %__MODULE__{
            id: String.t(),
            identifier: String.t(),
            identifier_type: atom() | nil,
            consent_scope: [consent_scope()],
            consent_timestamp: DateTime.t(),
            consent_expiry: DateTime.t() | nil,
            consent_withdrawn_at: DateTime.t() | nil,
            analysis_history: [map()] | nil,
            calibration_history: [map()] | nil,
            metadata: map() | nil
          }
  end

  # ============================================================================
  # CALIBRATION RECORD
  # ============================================================================

  defmodule CalibrationRecord do
    @moduledoc "Records hypothesis outcome for calibration."

    @enforce_keys [:hypothesis_id, :predicted_confidence, :feedback, :recorded_at]
    defstruct [
      :hypothesis_id,
      :hypothesis_claim,
      :predicted_confidence,
      :confidence_bucket,
      :feedback,
      :feedback_notes,
      :recorded_at,
      :observer_model
    ]

    @type feedback :: :correct | :misleading | false | :partially_correct | :cannot_verify
    @type t :: %__MODULE__{
            hypothesis_id: String.t(),
            hypothesis_claim: String.t() | nil,
            predicted_confidence: float(),
            confidence_bucket: float(),
            feedback: feedback(),
            feedback_notes: String.t() | nil,
            recorded_at: DateTime.t(),
            observer_model: atom() | nil
          }
  end

  # ============================================================================
  # SELF ENTITY MANAGEMENT
  # ============================================================================

  @doc """
  Initializes a self entity with explicit consent.

  ## Required Fields

  - `:identifier` - The self identifier (email, name, etc.)
  - `:consent_scope` - List of analysis scopes consented to

  ## Returns

  - `{:ok, self_entity}` on success
  - `{:error, :missing_consent}` if consent not provided
  """
  @spec initialize_self(map()) :: {:ok, SelfEntity.t()} | {:error, term()}
  def initialize_self(attrs) when is_map(attrs) do
    with :ok <- validate_consent(attrs) do
      now = DateTime.utc_now()

      entity = %SelfEntity{
        id: generate_id("self"),
        identifier: Map.fetch!(attrs, :identifier),
        identifier_type: Map.get(attrs, :identifier_type, :email),
        consent_scope: Map.fetch!(attrs, :consent_scope),
        consent_timestamp: Map.get(attrs, :consent_timestamp, now),
        consent_expiry: Map.get(attrs, :consent_expiry),
        consent_withdrawn_at: nil,
        analysis_history: [],
        calibration_history: [],
        metadata: Map.get(attrs, :metadata, %{})
      }

      Logger.info(
        "SelfEntity initialized: #{entity.identifier}, scope: #{inspect(entity.consent_scope)}"
      )

      {:ok, entity}
    end
  rescue
    KeyError -> {:error, :missing_required_field}
  end

  defp validate_consent(%{consent_scope: scope}) when is_list(scope) and length(scope) > 0,
    do: :ok

  defp validate_consent(_), do: {:error, :missing_consent}

  @doc """
  Withdraws consent for self analysis.
  """
  @spec withdraw_consent(SelfEntity.t()) :: {:ok, SelfEntity.t()}
  def withdraw_consent(%SelfEntity{} = entity) do
    updated = %{entity | consent_withdrawn_at: DateTime.utc_now(), consent_scope: []}

    Logger.info("Consent withdrawn for SelfEntity: #{entity.identifier}")
    {:ok, updated}
  end

  @doc """
  Checks if analysis is within consent scope.
  """
  @spec within_consent_scope?(SelfEntity.t(), atom()) :: boolean()
  def within_consent_scope?(%SelfEntity{} = entity, scope) do
    is_nil(entity.consent_withdrawn_at) and
      scope in entity.consent_scope and
      (is_nil(entity.consent_expiry) or
         DateTime.compare(DateTime.utc_now(), entity.consent_expiry) == :lt)
  end

  # ============================================================================
  # SELF HYPOTHESIS GENERATION
  # ============================================================================

  @doc """
  Generates a hypothesis about self.

  CRITICAL: Self hypotheses are ALWAYS hypotheses, never verified identity claims.
  They are marked as IdentityHypothesis and include special self-consent metadata.

  ## Returns

  - `{:ok, hypothesis}` - Hypothesis about self (NOT identity claim)
  - `{:error, :consent_required}` - Analysis outside consent scope
  - `{:error, :consent_withdrawn}` - Consent has been withdrawn
  """
  @spec generate_self_hypothesis(SelfEntity.t(), map(), keyword()) ::
          {:ok, Hypothesis.t()} | {:error, term()}
  def generate_self_hypothesis(%SelfEntity{} = entity, evidence, opts \\ []) do
    analysis_scope = Keyword.get(opts, :scope, :professional)

    cond do
      not is_nil(entity.consent_withdrawn_at) ->
        {:error, :consent_withdrawn}

      not within_consent_scope?(entity, analysis_scope) ->
        {:error, :consent_required}

      true ->
        create_self_hypothesis(entity, evidence, analysis_scope, opts)
    end
  end

  defp create_self_hypothesis(entity, evidence, scope, opts) do
    observer_model = Keyword.get(opts, :observer_model, :general_public)
    claim = Keyword.get(opts, :claim, "Self-perception hypothesis")

    # Extract evidence IDs
    supporting = Map.get(evidence, :supporting, [])
    contradicting = Map.get(evidence, :contradicting, [])

    # Calculate initial confidence based on evidence
    initial_confidence = calculate_self_confidence(supporting, contradicting)

    # Generate hypothesis with self-specific metadata
    Hypothesis.new(%{
      claim: claim,
      observer_model: observer_model,
      supporting_evidence: supporting,
      contradicting_evidence: contradicting,
      initial_confidence: initial_confidence,
      counterfactuals: generate_self_counterfactuals(claim, scope),
      metadata: %{
        is_self_hypothesis: true,
        self_entity_id: entity.id,
        consent_scope: scope,
        consent_timestamp: entity.consent_timestamp,
        disclaimer: "This is a HYPOTHESIS about self-perception, NOT a verified identity claim."
      }
    })
  end

  defp calculate_self_confidence(supporting, contradicting) do
    support_weight = length(supporting) * 0.1
    contradict_weight = length(contradicting) * 0.15

    base = 0.5
    raw = base + support_weight - contradict_weight

    # Clamp to valid range
    max(0.1, min(0.9, raw))
  end

  defp generate_self_counterfactuals(_claim, scope) do
    base_counterfactuals = [
      "Would be invalidated if user provides contradicting feedback",
      "Would be weakened if additional evidence conflicts with claim",
      "Would become undecidable if consent is withdrawn"
    ]

    scope_specific =
      case scope do
        :professional ->
          ["Would be invalidated if employment records contradict claim"]

        :public_social ->
          ["Would be weakened if public posts contradict stated position"]

        :financial ->
          ["Would be invalidated if financial records show different pattern"]

        _ ->
          []
      end

    base_counterfactuals ++ scope_specific
  end

  # ============================================================================
  # CALIBRATION FEEDBACK LOOP
  # ============================================================================

  @doc """
  Records user feedback on a hypothesis for calibration.

  ## Feedback Types

  - `:correct` - Hypothesis accurately represented reality
  - `:misleading` - Hypothesis was technically true but gave wrong impression
  - `:false` - Hypothesis was incorrect
  - `:partially_correct` - Some aspects correct, others not
  - `:cannot_verify` - User cannot determine accuracy

  ## Returns

  Updated calibration state with new feedback incorporated.
  """
  @spec record_feedback(String.t(), CalibrationRecord.feedback(), keyword()) ::
          {:ok, CalibrationRecord.t()}
  def record_feedback(hypothesis_id, feedback, opts \\ []) do
    predicted_confidence = Keyword.get(opts, :confidence, 0.5)
    claim = Keyword.get(opts, :claim)
    notes = Keyword.get(opts, :notes)
    observer_model = Keyword.get(opts, :observer_model)

    record = %CalibrationRecord{
      hypothesis_id: hypothesis_id,
      hypothesis_claim: claim,
      predicted_confidence: predicted_confidence,
      confidence_bucket: bucket_confidence(predicted_confidence),
      feedback: feedback,
      feedback_notes: notes,
      recorded_at: DateTime.utc_now(),
      observer_model: observer_model
    }

    # Store in ETS (in production, this would go to database)
    store_calibration_record(record)

    Logger.info(
      "Calibration feedback recorded: #{hypothesis_id} -> #{feedback} (confidence: #{predicted_confidence})"
    )

    {:ok, record}
  end

  @doc """
  Gets the overall calibration score.

  Calibration score measures how well stated confidence matches actual accuracy.
  Perfect calibration = 1.0 (hypotheses at 70% confidence are correct 70% of the time).
  """
  @spec get_calibration_score(keyword()) :: float()
  def get_calibration_score(opts \\ []) do
    records = get_calibration_records(opts)

    if length(records) < @min_feedback_for_calibration do
      # Not enough data, return neutral
      0.5
    else
      calculate_calibration_score(records)
    end
  end

  @doc """
  Gets detailed calibration metrics by confidence bucket.

  Returns accuracy at each confidence level, showing where the system
  is well-calibrated vs. overconfident/underconfident.
  """
  @spec get_calibration_breakdown(keyword()) :: map()
  def get_calibration_breakdown(opts \\ []) do
    records = get_calibration_records(opts)

    if length(records) < @min_feedback_for_calibration do
      %{
        status: :insufficient_data,
        records_count: length(records),
        required: @min_feedback_for_calibration
      }
    else
      buckets =
        records
        |> Enum.group_by(& &1.confidence_bucket)
        |> Enum.map(fn {bucket, bucket_records} ->
          correct_count =
            Enum.count(bucket_records, &(&1.feedback in [:correct, :partially_correct]))

          total = length(bucket_records)
          actual_accuracy = correct_count / total

          {bucket,
           %{
             predicted_confidence: bucket,
             actual_accuracy: Float.round(actual_accuracy, 3),
             sample_size: total,
             calibration_error: Float.round(abs(bucket - actual_accuracy), 3),
             status: calibration_status(bucket, actual_accuracy)
           }}
        end)
        |> Map.new()

      overall_score = calculate_calibration_score(records)

      %{
        status: :complete,
        overall_score: Float.round(overall_score, 3),
        by_bucket: buckets,
        records_count: length(records),
        window_days: @calibration_window_days
      }
    end
  end

  # ============================================================================
  # IDENTITY HYPOTHESIS HANDLING
  # ============================================================================

  @doc """
  Converts any identity claim to an IdentityHypothesis.

  This ensures that even if the system somehow produces an identity
  assertion, it is converted to a hypothesis.
  """
  @spec to_identity_hypothesis(map()) :: {:ok, map()}
  def to_identity_hypothesis(claim) when is_map(claim) do
    hypothesis = %{
      type: :identity_hypothesis,
      original_claim: claim,
      disclaimer: "IDENTITY HYPOTHESIS - NOT VERIFIED IDENTITY",
      confidence_range: extract_or_default_confidence(claim),
      counterfactuals: [
        "Would be invalidated if documents contradict claim",
        "Would be invalidated if subject denies identity",
        "Would be weakened if multiple identities match pattern"
      ],
      requires_verification: true,
      verification_methods: [
        :government_id,
        :biometric,
        :knowledge_based,
        :social_proof
      ],
      converted_at: DateTime.utc_now()
    }

    {:ok, hypothesis}
  end

  defp extract_or_default_confidence(claim) do
    confidence = Map.get(claim, :confidence) || Map.get(claim, :score) || 0.5
    spread = 0.2
    {max(0.0, confidence - spread), min(1.0, confidence + spread)}
  end

  # ============================================================================
  # CALIBRATION UI SUPPORT
  # ============================================================================

  @doc """
  Generates calibration UI data structure.

  Used by LiveView or API to render calibration feedback interface.
  """
  @spec calibration_ui_state(String.t(), Hypothesis.t()) :: map()
  def calibration_ui_state(self_entity_id, %Hypothesis{} = hypothesis) do
    %{
      hypothesis_id: hypothesis.id,
      self_entity_id: self_entity_id,
      claim: hypothesis.claim,
      confidence: hypothesis.current_confidence,
      confidence_display: format_confidence(hypothesis.confidence_range),
      observer_model: hypothesis.observer_model,
      feedback_options: [
        %{value: :correct, label: "Correct", description: "This accurately represents reality"},
        %{
          value: :misleading,
          label: "Misleading",
          description: "Technically true but gives wrong impression"
        },
        %{value: false, label: "False", description: "This is incorrect"},
        %{
          value: :partially_correct,
          label: "Partially Correct",
          description: "Some aspects are correct"
        },
        %{
          value: :cannot_verify,
          label: "Cannot Verify",
          description: "I cannot determine accuracy"
        }
      ],
      counterfactuals: hypothesis.counterfactuals,
      created_at: hypothesis.created_at,
      is_self_hypothesis: Map.get(hypothesis.metadata, :is_self_hypothesis, false)
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp generate_id(prefix) do
    "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defp bucket_confidence(confidence) do
    Enum.find(@default_calibration_buckets, fn bucket ->
      confidence <= bucket
    end) || 1.0
  end

  defp store_calibration_record(record) do
    # In production, this would go to database
    # For now, we use process dictionary as simple storage
    records = Process.get(:calibration_records, [])
    Process.put(:calibration_records, [record | records])
    :ok
  end

  defp get_calibration_records(opts) do
    records = Process.get(:calibration_records, [])
    window_days = Keyword.get(opts, :window_days, @calibration_window_days)
    observer_model = Keyword.get(opts, :observer_model)

    cutoff = DateTime.add(DateTime.utc_now(), -window_days, :day)

    records
    |> Enum.filter(fn r ->
      DateTime.compare(r.recorded_at, cutoff) == :gt and
        (is_nil(observer_model) or r.observer_model == observer_model)
    end)
  end

  defp calculate_calibration_score(records) do
    # Brier score calculation (lower is better, we invert for intuition)
    # Score = 1 - mean((predicted - actual)^2)

    scores =
      Enum.map(records, fn record ->
        actual = if record.feedback in [:correct, :partially_correct], do: 1.0, else: 0.0
        :math.pow(record.predicted_confidence - actual, 2)
      end)

    mean_squared_error = Enum.sum(scores) / length(scores)
    1.0 - mean_squared_error
  end

  defp calibration_status(predicted, actual) do
    diff = actual - predicted

    cond do
      abs(diff) < 0.1 -> :well_calibrated
      diff > 0.1 -> :underconfident
      diff < -0.1 -> :overconfident
      true -> :uncertain
    end
  end

  defp format_confidence({low, high}) do
    "#{Float.round(low * 100, 1)}% - #{Float.round(high * 100, 1)}%"
  end
end
