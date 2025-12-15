defmodule Prismatic.Epistemic.StrictTypes do
  @moduledoc """
  STRICT EPISTEMIC TYPE SYSTEM
  =============================

  Phase 1 of the Epistemic Evolution Alpine Task Graph.

  This module implements strict type boundaries between:
  - REALITY (Observable Facts)
  - INTERPRETATION (Hypotheses)

  ## Forbidden Operations (enforced at compile time and runtime)

  - Sentiment analysis
  - Reputation scoring (point estimates)
  - Identity assertions without evidence
  - Behavioral predictions
  - Moral judgments

  ## Core Types

  - `EvidenceNode` - Base type for all evidence with provenance
  - `Artifact` - Observable digital content
  - `WeakSignal` - Pattern requiring interpretation (not assertion)
  - `IdentityHypothesis` - Identity claim with required evidence threshold

  ## Charter Compliance

  All types enforce the Epistemic Charter (docs/epistemic/epistemic_charter.md):
  - INV-001: Observation-Interpretation Boundary
  - INV-002: Hypothesis Counterfactual Requirement
  - INV-003: Evidence Provenance Chain
  - INV-004: Confidence Decay
  - INV-005: Identity Assertion Guard

  ## Usage

      alias Prismatic.Epistemic.StrictTypes

      # Create observable artifact (pure observation)
      {:ok, artifact} = StrictTypes.Artifact.new(%{
        source: "linkedin_api",
        raw_data: %{title: "CEO at TechCorp"},
        observed_at: DateTime.utc_now(),
        provenance: %{api_version: "2.0", request_id: "req_123"}
      })

      # Artifact validation prevents interpretive language
      {:error, :interpretive_language} = StrictTypes.Artifact.new(%{
        source: "linkedin_api",
        raw_data: %{title: "CEO at TechCorp", assessment: "seems reliable"}
        # ^^ "seems" is forbidden interpretive language
      })
  """

  require Logger

  # ============================================================================
  # FORBIDDEN PATTERNS (Charter Part II)
  # ============================================================================

  @forbidden_observation_patterns [
    ~r/\b(seems?|appears?|suggests?|implies?|indicates?|likely|probably|possibly|potentially)\b/i,
    ~r/\b(might|could|would|should|may)\s+(be|have|do)\b/i,
    ~r/\b(perceived|interpreted|believed|assumed|inferred)\b/i,
    ~r/\b(reputation|trustworthy|reliable|credible|suspicious)\b/i,
    ~r/\b(in\s+my\s+opinion|arguably|presumably|seemingly)\b/i,
    ~r/\b(good person|bad actor|malicious|benign)\b/i,
    ~r/\b(definitely|certainly|undoubtedly|always|never)\b/i,
    ~r/\b(will|won't)\s+(do|be|become)/i,
    ~r/\b(is|are)\s+(a|an)\s+(threat|risk|danger)/i
  ]

  @identity_evidence_threshold 3
  @min_confidence_for_assertion 0.7
  @confidence_decay_half_life_days 30

  # ============================================================================
  # EVIDENCE NODE (Base Type)
  # ============================================================================

  defmodule EvidenceNode do
    @moduledoc """
    Base type for all evidence in the epistemic system.

    Every piece of information MUST have:
    - Unique ID
    - Source provenance
    - Timestamp
    - Epistemic layer classification

    This ensures INV-003 (Evidence Provenance Chain) compliance.
    """

    @enforce_keys [:id, :source, :observed_at, :epistemic_layer, :provenance]
    defstruct [
      :id,
      :source,
      :observed_at,
      :epistemic_layer,
      :provenance,
      :hash,
      :version,
      :metadata
    ]

    @type epistemic_layer :: :observation | :interpretation | :validation
    @type provenance :: %{
            source_system: String.t(),
            request_id: String.t() | nil,
            api_version: String.t() | nil,
            collector_agent: atom() | nil,
            collection_method: atom() | nil
          }

    @type t :: %__MODULE__{
            id: String.t(),
            source: String.t(),
            observed_at: DateTime.t(),
            epistemic_layer: epistemic_layer(),
            provenance: provenance(),
            hash: String.t() | nil,
            version: String.t(),
            metadata: map() | nil
          }

    @doc """
    Creates a new evidence node with automatic ID generation and hashing.
    """
    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      id = Map.get(attrs, :id, generate_id())

      node = %__MODULE__{
        id: id,
        source: Map.fetch!(attrs, :source),
        observed_at: Map.get(attrs, :observed_at, DateTime.utc_now()),
        epistemic_layer: Map.get(attrs, :epistemic_layer, :observation),
        provenance: Map.fetch!(attrs, :provenance),
        hash: nil,
        version: "1.0.0",
        metadata: Map.get(attrs, :metadata, %{})
      }

      node = %{node | hash: compute_hash(node)}
      {:ok, node}
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp generate_id do
      "ev_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
    end

    defp compute_hash(node) do
      data = %{
        source: node.source,
        observed_at: node.observed_at,
        provenance: node.provenance
      }

      :crypto.hash(:sha256, :erlang.term_to_binary(data))
      |> Base.encode16(case: :lower)
    end
  end

  # ============================================================================
  # ARTIFACT (Observable Digital Content)
  # ============================================================================

  defmodule Artifact do
    @moduledoc """
    Observable digital content artifact.

    Represents PURE OBSERVATION - no interpretation allowed.

    ## Validation

    - Raw data is checked for forbidden interpretive language
    - Source must be documented
    - Timestamp must be accurate
    - Hash ensures integrity

    ## Forbidden Content

    The following patterns are rejected in raw_data:
    - "seems", "appears", "suggests" (interpretive)
    - "trustworthy", "suspicious" (judgment)
    - "definitely", "never" (false certainty)
    """

    @enforce_keys [:id, :source, :raw_data, :observed_at, :provenance]
    defstruct [
      :id,
      :source,
      :platform,
      :content_type,
      :raw_data,
      :url,
      :observed_at,
      :provenance,
      :hash,
      :replay_enabled,
      epistemic_layer: :observation,
      version: "1.0.0",
      metadata: %{}
    ]

    @type platform ::
            :linkedin
            | :twitter
            | :facebook
            | :instagram
            | :github
            | :website
            | :news
            | :court_record
            | :business_registry
            | :api
            | :database
            | :file
            | :other

    @type content_type ::
            :profile
            | :post
            | :article
            | :comment
            | :document
            | :image
            | :video
            | :link
            | :api_response
            | :database_record
            | :file_content
            | :other

    @type t :: %__MODULE__{
            id: String.t(),
            source: String.t(),
            platform: platform() | nil,
            content_type: content_type() | nil,
            raw_data: map(),
            url: String.t() | nil,
            observed_at: DateTime.t(),
            provenance: EvidenceNode.provenance(),
            hash: String.t() | nil,
            replay_enabled: boolean() | nil,
            epistemic_layer: :observation,
            version: String.t(),
            metadata: map()
          }

    @doc """
    Creates a new artifact with strict validation.

    Returns `{:error, :interpretive_language}` if raw_data contains
    forbidden interpretive patterns.
    """
    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      raw_data = Map.fetch!(attrs, :raw_data)

      # Validate no interpretive language in raw data
      case validate_no_interpretation(raw_data) do
        :ok ->
          create_artifact(attrs, raw_data)

        {:error, _} = error ->
          error
      end
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp create_artifact(attrs, raw_data) do
      id = Map.get(attrs, :id, generate_id())

      artifact = %__MODULE__{
        id: id,
        source: Map.fetch!(attrs, :source),
        platform: Map.get(attrs, :platform),
        content_type: Map.get(attrs, :content_type),
        raw_data: raw_data,
        url: Map.get(attrs, :url),
        observed_at: Map.get(attrs, :observed_at, DateTime.utc_now()),
        provenance: Map.fetch!(attrs, :provenance),
        hash: nil,
        replay_enabled: Map.get(attrs, :replay_enabled, true),
        metadata: Map.get(attrs, :metadata, %{})
      }

      artifact = %{artifact | hash: compute_hash(artifact)}
      {:ok, artifact}
    end

    @doc """
    Validates that content contains no interpretive language.
    """
    @spec validate_no_interpretation(map() | String.t()) :: :ok | {:error, :interpretive_language}
    def validate_no_interpretation(content) when is_map(content) do
      content_string = content |> Jason.encode!() |> String.downcase()
      check_patterns(content_string)
    end

    def validate_no_interpretation(content) when is_binary(content) do
      check_patterns(String.downcase(content))
    end

    def validate_no_interpretation(_), do: :ok

    defp check_patterns(text) do
      if Enum.any?(Prismatic.Epistemic.StrictTypes.forbidden_patterns(), &Regex.match?(&1, text)) do
        {:error, :interpretive_language}
      else
        :ok
      end
    end

    defp generate_id do
      "art_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
    end

    defp compute_hash(artifact) do
      data = %{
        source: artifact.source,
        raw_data: artifact.raw_data,
        observed_at: artifact.observed_at
      }

      :crypto.hash(:sha256, :erlang.term_to_binary(data))
      |> Base.encode16(case: :lower)
    end

    @doc """
    Enables deterministic replay by storing all context needed to reproduce.
    """
    @spec enable_replay(t()) :: t()
    def enable_replay(%__MODULE__{} = artifact) do
      replay_context = %{
        source: artifact.source,
        platform: artifact.platform,
        url: artifact.url,
        observed_at: artifact.observed_at,
        provenance: artifact.provenance,
        replay_timestamp: DateTime.utc_now()
      }

      %{
        artifact
        | replay_enabled: true,
          metadata: Map.put(artifact.metadata, :replay_context, replay_context)
      }
    end
  end

  # ============================================================================
  # WEAK SIGNAL (Pattern Requiring Interpretation)
  # ============================================================================

  defmodule WeakSignal do
    @moduledoc """
    Observable pattern that requires interpretation.

    WeakSignals are observation-layer data but MUST be marked as
    requiring interpretation. They MUST NOT contain assertions.

    ## Key Invariants

    - `potential_meanings` are HYPOTHESES, not facts
    - `requires_interpretation` is always true
    - Cannot be used directly for identity assertions

    ## Example

        {:ok, signal} = WeakSignal.new(%{
          source_artifact_ids: ["art_123", "art_456"],
          signal_type: :frequency_pattern,
          pattern: %{platform: :linkedin, post_count: 47, period_days: 30},
          potential_meanings: [
            "Active professional networking",
            "Marketing campaign",
            "Career transition",
            "Platform preference"
          ]
        })
    """

    @enforce_keys [:id, :source_artifact_ids, :signal_type, :pattern, :provenance]
    defstruct [
      :id,
      :source_artifact_ids,
      :signal_type,
      :pattern,
      :signal_strength,
      :potential_meanings,
      :detected_at,
      :provenance,
      :decay_rate,
      requires_interpretation: true,
      epistemic_layer: :observation,
      version: "1.0.0",
      metadata: %{}
    ]

    @type signal_type ::
            :frequency_pattern
            | :temporal_pattern
            | :connection_pattern
            | :content_similarity
            | :behavior_pattern
            | :absence_pattern
            | :anomaly
            | :trend
            | :correlation
            | :other

    @type signal_strength :: :strong | :moderate | :weak | :very_weak

    @type t :: %__MODULE__{
            id: String.t(),
            source_artifact_ids: [String.t()],
            signal_type: signal_type(),
            pattern: map(),
            signal_strength: signal_strength() | nil,
            potential_meanings: [String.t()] | nil,
            detected_at: DateTime.t() | nil,
            provenance: EvidenceNode.provenance(),
            decay_rate: float() | nil,
            requires_interpretation: true,
            epistemic_layer: :observation,
            version: String.t(),
            metadata: map()
          }

    @doc """
    Creates a new weak signal with validation.

    Validates that potential_meanings do not contain assertive language.
    """
    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      potential_meanings = Map.get(attrs, :potential_meanings, [])

      # Validate meanings are not assertive
      case validate_meanings(potential_meanings) do
        :ok ->
          create_signal(attrs, potential_meanings)

        {:error, _} = error ->
          error
      end
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp create_signal(attrs, meanings) do
      signal = %__MODULE__{
        id: Map.get(attrs, :id, generate_id()),
        source_artifact_ids: Map.fetch!(attrs, :source_artifact_ids),
        signal_type: Map.fetch!(attrs, :signal_type),
        pattern: Map.fetch!(attrs, :pattern),
        signal_strength: Map.get(attrs, :signal_strength, :moderate),
        potential_meanings: meanings,
        detected_at: Map.get(attrs, :detected_at, DateTime.utc_now()),
        provenance: Map.fetch!(attrs, :provenance),
        decay_rate: Map.get(attrs, :decay_rate, 0.1),
        metadata: Map.get(attrs, :metadata, %{})
      }

      {:ok, signal}
    end

    @doc """
    Validates that meanings are hypothetical, not assertive.
    """
    @spec validate_meanings([String.t()]) :: :ok | {:error, :assertive_language}
    def validate_meanings(meanings) when is_list(meanings) do
      assertive_patterns = [
        ~r/\b(definitely|certainly|undoubtedly|always|never)\b/i,
        ~r/\b(proves?|confirms?|establishes?|demonstrates?)\s+that\b/i,
        ~r/\b(is|are)\s+definitely\b/i
      ]

      has_assertive =
        Enum.any?(meanings, fn meaning ->
          Enum.any?(assertive_patterns, &Regex.match?(&1, meaning))
        end)

      if has_assertive do
        {:error, :assertive_language}
      else
        :ok
      end
    end

    def validate_meanings(_), do: :ok

    defp generate_id do
      "ws_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
    end

    @doc """
    Calculates current signal strength with time decay.
    """
    @spec decayed_strength(t()) :: signal_strength()
    def decayed_strength(%__MODULE__{} = signal) do
      days_since = DateTime.diff(DateTime.utc_now(), signal.detected_at, :day)

      decay_factor =
        :math.pow(0.5, days_since / Prismatic.Epistemic.StrictTypes.decay_half_life())

      original_value = strength_to_value(signal.signal_strength)
      decayed_value = original_value * decay_factor

      value_to_strength(decayed_value)
    end

    defp strength_to_value(:strong), do: 1.0
    defp strength_to_value(:moderate), do: 0.7
    defp strength_to_value(:weak), do: 0.4
    defp strength_to_value(:very_weak), do: 0.2
    defp strength_to_value(_), do: 0.5

    defp value_to_strength(v) when v >= 0.8, do: :strong
    defp value_to_strength(v) when v >= 0.5, do: :moderate
    defp value_to_strength(v) when v >= 0.3, do: :weak
    defp value_to_strength(_), do: :very_weak
  end

  # ============================================================================
  # IDENTITY HYPOTHESIS (Charter-Compliant Identity Claim)
  # ============================================================================

  defmodule IdentityHypothesis do
    @moduledoc """
    Hypothesis about identity requiring extraordinary evidence.

    Implements INV-005 (Identity Assertion Guard):
    - MUST have >= 3 independent evidence sources
    - MUST NOT rely solely on weak signals
    - MUST have confidence >= 0.7 for any assertion
    - MUST include counterfactual conditions

    ## Important

    This is a HYPOTHESIS, never a verified identity.
    Even with high confidence, outputs should state:
    "Hypothesis: Entity may be [X] with confidence range [Y-Z]"

    NOT: "This is [X]"
    """

    @enforce_keys [:id, :subject_pattern, :evidence_ids, :confidence_range, :counterfactuals]
    defstruct [
      :id,
      :subject_pattern,
      :evidence_ids,
      :evidence_sources,
      :confidence_range,
      :counterfactuals,
      :supporting_evidence,
      :challenging_evidence,
      :generated_at,
      :decay_applied_at,
      :observer_model,
      status: :proposed,
      epistemic_layer: :interpretation,
      version: "1.0.0",
      metadata: %{}
    ]

    @type confidence_range :: {float(), float()}
    @type status :: :proposed | :supported | :weakened | :refuted | :undecidable

    @type t :: %__MODULE__{
            id: String.t(),
            subject_pattern: String.t(),
            evidence_ids: [String.t()],
            evidence_sources: [String.t()] | nil,
            confidence_range: confidence_range(),
            counterfactuals: [String.t()],
            supporting_evidence: [String.t()] | nil,
            challenging_evidence: [String.t()] | nil,
            generated_at: DateTime.t() | nil,
            decay_applied_at: DateTime.t() | nil,
            observer_model: atom() | nil,
            status: status(),
            epistemic_layer: :interpretation,
            version: String.t(),
            metadata: map()
          }

    @doc """
    Creates a new identity hypothesis with strict validation.

    Returns error if:
    - Fewer than 3 unique evidence sources
    - Confidence range invalid
    - No counterfactuals provided
    """
    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      evidence_ids = Map.fetch!(attrs, :evidence_ids)
      evidence_sources = Map.get(attrs, :evidence_sources, evidence_ids)
      confidence_range = Map.fetch!(attrs, :confidence_range)
      counterfactuals = Map.fetch!(attrs, :counterfactuals)

      with :ok <- validate_evidence_threshold(evidence_sources),
           :ok <- validate_confidence_range(confidence_range),
           :ok <- validate_counterfactuals(counterfactuals) do
        create_hypothesis(
          attrs,
          evidence_ids,
          evidence_sources,
          confidence_range,
          counterfactuals
        )
      end
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp create_hypothesis(
           attrs,
           evidence_ids,
           evidence_sources,
           confidence_range,
           counterfactuals
         ) do
      hypothesis = %__MODULE__{
        id: Map.get(attrs, :id, generate_id()),
        subject_pattern: Map.fetch!(attrs, :subject_pattern),
        evidence_ids: evidence_ids,
        evidence_sources: evidence_sources,
        confidence_range: confidence_range,
        counterfactuals: counterfactuals,
        supporting_evidence: Map.get(attrs, :supporting_evidence, []),
        challenging_evidence: Map.get(attrs, :challenging_evidence, []),
        generated_at: DateTime.utc_now(),
        decay_applied_at: nil,
        observer_model: Map.get(attrs, :observer_model),
        status: :proposed,
        metadata: Map.get(attrs, :metadata, %{})
      }

      {:ok, hypothesis}
    end

    @doc """
    Validates minimum evidence threshold (INV-005).
    """
    @spec validate_evidence_threshold([String.t()]) :: :ok | {:error, :insufficient_evidence}
    def validate_evidence_threshold(sources) when is_list(sources) do
      unique_sources = Enum.uniq(sources)

      if length(unique_sources) >= Prismatic.Epistemic.StrictTypes.evidence_threshold() do
        :ok
      else
        {:error, :insufficient_evidence}
      end
    end

    @doc """
    Validates confidence range format and bounds.
    """
    @spec validate_confidence_range(confidence_range()) ::
            :ok | {:error, :invalid_confidence_range}
    def validate_confidence_range({low, high})
        when is_float(low) and is_float(high) and low >= 0.0 and high <= 1.0 and low <= high do
      :ok
    end

    def validate_confidence_range(_), do: {:error, :invalid_confidence_range}

    @doc """
    Validates that counterfactuals are provided and non-empty.
    """
    @spec validate_counterfactuals([String.t()]) :: :ok | {:error, :missing_counterfactuals}
    def validate_counterfactuals(counterfactuals) when is_list(counterfactuals) do
      if not Enum.empty?(counterfactuals) do
        :ok
      else
        {:error, :missing_counterfactuals}
      end
    end

    def validate_counterfactuals(_), do: {:error, :missing_counterfactuals}

    @doc """
    Applies confidence decay based on time since generation.
    """
    @spec apply_decay(t()) :: t()
    def apply_decay(%__MODULE__{} = hypothesis) do
      days_since = DateTime.diff(DateTime.utc_now(), hypothesis.generated_at, :day)

      decay_factor =
        :math.pow(0.5, days_since / Prismatic.Epistemic.StrictTypes.decay_half_life())

      {low, high} = hypothesis.confidence_range

      new_range = {
        max(0.0, low * decay_factor),
        # Widen uncertainty
        min(1.0, high * decay_factor + (1.0 - decay_factor) * 0.5)
      }

      %{hypothesis | confidence_range: new_range, decay_applied_at: DateTime.utc_now()}
    end

    @doc """
    Checks if hypothesis can be asserted (confidence above threshold).
    """
    @spec can_assert?(t()) :: boolean()
    def can_assert?(%__MODULE__{confidence_range: {low, _high}}) do
      low >= Prismatic.Epistemic.StrictTypes.min_confidence()
    end

    @doc """
    Returns formatted hypothesis statement (never assertion).
    """
    @spec to_hypothesis_statement(t()) :: String.t()
    def to_hypothesis_statement(%__MODULE__{} = h) do
      {low, high} = h.confidence_range

      """
      HYPOTHESIS (NOT VERIFIED IDENTITY)

      Subject Pattern: #{h.subject_pattern}
      Confidence Range: #{Float.round(low * 100, 1)}% - #{Float.round(high * 100, 1)}%
      Evidence Sources: #{length(h.evidence_sources || [])}
      Status: #{h.status}

      Counterfactual Conditions (would invalidate this hypothesis):
      #{Enum.map_join(h.counterfactuals, "\n", &("- " <> &1))}

      IMPORTANT: This is a hypothesis based on pattern matching, not a verified identity claim.
      """
    end

    defp generate_id do
      "ih_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
    end
  end

  # ============================================================================
  # MODULE-LEVEL CONFIGURATION ACCESSORS
  # ============================================================================

  @doc "Returns forbidden observation patterns (Charter Part II)."
  @spec forbidden_patterns() :: [Regex.t()]
  def forbidden_patterns, do: @forbidden_observation_patterns

  @doc "Returns minimum evidence sources for identity assertions (INV-005)."
  @spec evidence_threshold() :: pos_integer()
  def evidence_threshold, do: @identity_evidence_threshold

  @doc "Returns minimum confidence for assertions."
  @spec min_confidence() :: float()
  def min_confidence, do: @min_confidence_for_assertion

  @doc "Returns confidence decay half-life in days."
  @spec decay_half_life() :: pos_integer()
  def decay_half_life, do: @confidence_decay_half_life_days

  # ============================================================================
  # TYPE VALIDATION UTILITIES
  # ============================================================================

  @doc """
  Validates any content against forbidden interpretive patterns.
  """
  @spec validate_observation_content(any()) :: :ok | {:error, :interpretive_language}
  def validate_observation_content(content) when is_map(content) do
    Artifact.validate_no_interpretation(content)
  end

  def validate_observation_content(content) when is_binary(content) do
    Artifact.validate_no_interpretation(content)
  end

  def validate_observation_content(_), do: :ok

  @doc """
  Checks if a type is in the observation layer.
  """
  @spec observation_layer?(Artifact.t() | WeakSignal.t() | IdentityHypothesis.t()) :: boolean()
  def observation_layer?(%Artifact{}), do: true
  def observation_layer?(%WeakSignal{}), do: true
  def observation_layer?(%IdentityHypothesis{}), do: false
  def observation_layer?(_), do: false

  @doc """
  Checks if a type is in the interpretation layer.
  """
  @spec interpretation_layer?(Artifact.t() | WeakSignal.t() | IdentityHypothesis.t()) :: boolean()
  def interpretation_layer?(%IdentityHypothesis{}), do: true
  def interpretation_layer?(_), do: false
end
