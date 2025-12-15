defmodule Prismatic.Epistemic.SelfDeep.Types do
  @moduledoc """
  SELF-DEEP EPISTEMIC TYPE DEFINITIONS
  =====================================

  Core type definitions for Self-Deep Digital Footprint Analysis integrated
  with Trinity Bridge (KUZU, PROLOG, LEAN).

  ## Epistemic Framework

  This module enforces strict epistemic boundaries between:

  1. **OBSERVATION Layer** (KUZU) - What IS observable
     - ContentArtifact: Verifiable digital content (posts, profiles, documents)
     - Metadata: Factual attributes (timestamps, platforms, identifiers)
     - WeakSignal: Indicators requiring interpretation

  2. **INTERPRETATION Layer** (PROLOG) - Hypotheses about perception
     - PerceptionHypothesis: How external observers might perceive
     - ReputationHypothesis: Possible reputation scenarios
     - RoleHypothesis: Inferred roles and positions

  3. **VALIDATION Layer** (LEAN) - Invariant enforcement
     - ObservationInterpretationBoundary: Cannot cross layers
     - HypothesisCounterfactual: All interpretations are conditional
     - EvidenceProvenance: Full traceability required

  ## Key Invariants

  - **I1**: Observation claims MUST NOT contain interpretive language
  - **I2**: Interpretation claims MUST be marked as hypotheses
  - **I3**: All claims MUST have provenance and confidence bounds
  - **I4**: Cross-layer assertions REQUIRE explicit bridge justification

  ## Usage

      alias Prismatic.Epistemic.SelfDeep.Types

      # Create observable content artifact
      {:ok, artifact} = Types.ContentArtifact.new(%{
        platform: :linkedin,
        content_type: :profile,
        raw_content: %{title: "CEO at TechCorp"},
        observed_at: DateTime.utc_now()
      })

      # Create perception hypothesis
      {:ok, hypothesis} = Types.PerceptionHypothesis.new(%{
        observer_model: :potential_investor,
        perceived_attributes: [:leadership, :tech_expertise],
        confidence_range: {0.6, 0.8},
        evidence_ids: [artifact.id]
      })
  """

  # ===========================================================================
  # COMMON TYPES
  # ===========================================================================

  @type confidence :: float()
  @type confidence_range :: {float(), float()}
  @type node_id :: String.t()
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
          | :metadata
          | :other

  @type signal_strength :: :strong | :moderate | :weak | :very_weak

  @type observer_model ::
          :recruiter
          | :investor
          | :journalist
          | :competitor
          | :regulator
          | :partner
          | :customer
          | :employee
          | :law_enforcement
          | :general_public
          | :academic

  @type epistemic_layer :: :observation | :interpretation | :validation

  @type hypothesis_status :: :proposed | :supported | :weakened | :refuted | :undecidable

  # ===========================================================================
  # OBSERVATION LAYER SCHEMAS (KUZU)
  # ===========================================================================

  defmodule ContentArtifact do
    @moduledoc """
    Observable digital content artifact.

    Represents a verifiable piece of digital content that EXISTS on a platform.
    This is pure OBSERVATION - no interpretation of meaning or perception.

    ## Fields

    - `id` - Unique identifier
    - `platform` - Source platform (linkedin, twitter, etc.)
    - `content_type` - Type of content (profile, post, etc.)
    - `raw_content` - Unprocessed content data
    - `url` - Optional URL reference
    - `observed_at` - Timestamp of observation
    - `observer_agent` - Agent that captured this content
    - `hash` - Content hash for integrity verification
    - `metadata` - Additional metadata

    ## Invariants

    - Content MUST be raw/uninterpreted
    - observed_at MUST be accurate
    - hash MUST match raw_content
    """

    @enforce_keys [:id, :platform, :content_type, :raw_content, :observed_at]
    defstruct [
      :id,
      :platform,
      :content_type,
      :raw_content,
      :url,
      :observed_at,
      :observer_agent,
      :hash,
      :metadata,
      epistemic_layer: :observation,
      version: "1.0.0"
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            platform: Prismatic.Epistemic.SelfDeep.Types.platform(),
            content_type: Prismatic.Epistemic.SelfDeep.Types.content_type(),
            raw_content: map(),
            url: String.t() | nil,
            observed_at: DateTime.t(),
            observer_agent: atom() | nil,
            hash: String.t() | nil,
            metadata: map() | nil,
            epistemic_layer: :observation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      id = Map.get(attrs, :id, generate_id("ca"))
      raw_content = Map.fetch!(attrs, :raw_content)

      artifact = %__MODULE__{
        id: id,
        platform: Map.fetch!(attrs, :platform),
        content_type: Map.fetch!(attrs, :content_type),
        raw_content: raw_content,
        url: Map.get(attrs, :url),
        observed_at: Map.fetch!(attrs, :observed_at),
        observer_agent: Map.get(attrs, :observer_agent),
        hash: compute_hash(raw_content),
        metadata: Map.get(attrs, :metadata, %{})
      }

      case validate(artifact) do
        :ok -> {:ok, artifact}
        {:error, _} = error -> error
      end
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    @spec validate(t()) :: :ok | {:error, [String.t()]}
    def validate(%__MODULE__{} = artifact) do
      errors = []
      errors = if is_nil(artifact.id), do: ["id required" | errors], else: errors
      errors = if is_nil(artifact.platform), do: ["platform required" | errors], else: errors

      errors =
        if is_nil(artifact.raw_content), do: ["raw_content required" | errors], else: errors

      errors =
        if is_nil(artifact.observed_at), do: ["observed_at required" | errors], else: errors

      if errors == [], do: :ok, else: {:error, errors}
    end

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"

    defp compute_hash(content),
      do: :crypto.hash(:sha256, :erlang.term_to_binary(content)) |> Base.encode16(case: :lower)
  end

  defmodule Metadata do
    @moduledoc """
    Observable metadata attributes.

    Represents factual, verifiable metadata about content or entities.
    Pure OBSERVATION - no interpretation.

    ## Fields

    - `id` - Unique identifier
    - `artifact_id` - Reference to parent ContentArtifact
    - `attribute_type` - Type of metadata (timestamp, identifier, etc.)
    - `attribute_key` - Metadata key
    - `attribute_value` - Raw metadata value
    - `verified` - Whether independently verified
    - `verification_source` - Source of verification

    ## Invariants

    - Values MUST be factual/verifiable
    - No interpretive attributes allowed
    """

    @enforce_keys [:id, :artifact_id, :attribute_type, :attribute_key, :attribute_value]
    defstruct [
      :id,
      :artifact_id,
      :attribute_type,
      :attribute_key,
      :attribute_value,
      :verified,
      :verification_source,
      :observed_at,
      epistemic_layer: :observation,
      version: "1.0.0"
    ]

    @type attribute_type ::
            :timestamp
            | :identifier
            | :location
            | :quantity
            | :reference
            | :platform_specific
            | :other

    @type t :: %__MODULE__{
            id: String.t(),
            artifact_id: String.t(),
            attribute_type: attribute_type(),
            attribute_key: String.t(),
            attribute_value: term(),
            verified: boolean() | nil,
            verification_source: String.t() | nil,
            observed_at: DateTime.t() | nil,
            epistemic_layer: :observation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      metadata = %__MODULE__{
        id: Map.get(attrs, :id, generate_id("md")),
        artifact_id: Map.fetch!(attrs, :artifact_id),
        attribute_type: Map.fetch!(attrs, :attribute_type),
        attribute_key: Map.fetch!(attrs, :attribute_key),
        attribute_value: Map.fetch!(attrs, :attribute_value),
        verified: Map.get(attrs, :verified, false),
        verification_source: Map.get(attrs, :verification_source),
        observed_at: Map.get(attrs, :observed_at, DateTime.utc_now())
      }

      {:ok, metadata}
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defmodule WeakSignal do
    @moduledoc """
    Observable weak signal indicator.

    Represents an observable pattern or indicator that REQUIRES INTERPRETATION
    to derive meaning. Marks the boundary between observation and interpretation.

    ## Fields

    - `id` - Unique identifier
    - `source_artifact_ids` - Evidence artifacts
    - `signal_type` - Type of signal detected
    - `signal_pattern` - Pattern description
    - `signal_strength` - Strength indicator
    - `requires_interpretation` - Always true for weak signals
    - `potential_meanings` - List of possible interpretations (NOT assertions)

    ## Invariants

    - MUST NOT assert meaning directly
    - potential_meanings are HYPOTHESES, not facts
    - Always requires downstream interpretation
    """

    @enforce_keys [:id, :source_artifact_ids, :signal_type, :signal_pattern]
    defstruct [
      :id,
      :source_artifact_ids,
      :signal_type,
      :signal_pattern,
      :signal_strength,
      :potential_meanings,
      :detected_at,
      :detector_agent,
      requires_interpretation: true,
      epistemic_layer: :observation,
      version: "1.0.0"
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

    @type t :: %__MODULE__{
            id: String.t(),
            source_artifact_ids: [String.t()],
            signal_type: signal_type(),
            signal_pattern: map(),
            signal_strength: Prismatic.Epistemic.SelfDeep.Types.signal_strength() | nil,
            potential_meanings: [String.t()] | nil,
            detected_at: DateTime.t() | nil,
            detector_agent: atom() | nil,
            requires_interpretation: true,
            epistemic_layer: :observation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      signal = %__MODULE__{
        id: Map.get(attrs, :id, generate_id("ws")),
        source_artifact_ids: Map.fetch!(attrs, :source_artifact_ids),
        signal_type: Map.fetch!(attrs, :signal_type),
        signal_pattern: Map.fetch!(attrs, :signal_pattern),
        signal_strength: Map.get(attrs, :signal_strength, :moderate),
        potential_meanings: Map.get(attrs, :potential_meanings, []),
        detected_at: Map.get(attrs, :detected_at, DateTime.utc_now()),
        detector_agent: Map.get(attrs, :detector_agent)
      }

      {:ok, signal}
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  # ===========================================================================
  # INTERPRETATION LAYER SCHEMAS (PROLOG)
  # ===========================================================================

  defmodule PerceptionHypothesis do
    @moduledoc """
    Hypothesis about external perception.

    Represents a HYPOTHESIS about how an external observer might perceive
    the subject's digital footprint. This is INTERPRETATION, not fact.

    ## Observer Models

    Different observer types perceive the same evidence differently:
    - :recruiter - Focus on skills, experience, professionalism
    - :investor - Focus on track record, network, credibility
    - :journalist - Focus on newsworthy patterns, inconsistencies
    - :competitor - Focus on strategy, capabilities, weaknesses
    - :regulator - Focus on compliance, legal obligations

    ## Fields

    - `id` - Unique identifier
    - `observer_model` - Type of observer perspective
    - `perceived_attributes` - What this observer would likely perceive
    - `confidence_range` - Lower and upper confidence bounds
    - `evidence_ids` - Supporting observation IDs
    - `reasoning_chain` - Logic chain from evidence to perception
    - `counterfactual_conditions` - Conditions that would change this perception
    - `status` - Hypothesis status

    ## Invariants

    - MUST be marked as hypothesis
    - MUST have confidence RANGE (not point estimate)
    - MUST reference observation-layer evidence
    - MUST include counterfactual conditions
    """

    @enforce_keys [:id, :observer_model, :perceived_attributes, :confidence_range, :evidence_ids]
    defstruct [
      :id,
      :observer_model,
      :perceived_attributes,
      :confidence_range,
      :evidence_ids,
      :reasoning_chain,
      :counterfactual_conditions,
      :generated_at,
      :generator_agent,
      status: :proposed,
      epistemic_layer: :interpretation,
      version: "1.0.0"
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            observer_model: Prismatic.Epistemic.SelfDeep.Types.observer_model(),
            perceived_attributes: [atom()],
            confidence_range: Prismatic.Epistemic.SelfDeep.Types.confidence_range(),
            evidence_ids: [String.t()],
            reasoning_chain: [map()] | nil,
            counterfactual_conditions: [String.t()] | nil,
            generated_at: DateTime.t() | nil,
            generator_agent: atom() | nil,
            status: Prismatic.Epistemic.SelfDeep.Types.hypothesis_status(),
            epistemic_layer: :interpretation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      confidence_range = Map.fetch!(attrs, :confidence_range)

      unless valid_confidence_range?(confidence_range) do
        raise ArgumentError, "Invalid confidence range"
      end

      hypothesis = %__MODULE__{
        id: Map.get(attrs, :id, generate_id("ph")),
        observer_model: Map.fetch!(attrs, :observer_model),
        perceived_attributes: Map.fetch!(attrs, :perceived_attributes),
        confidence_range: confidence_range,
        evidence_ids: Map.fetch!(attrs, :evidence_ids),
        reasoning_chain: Map.get(attrs, :reasoning_chain, []),
        counterfactual_conditions: Map.get(attrs, :counterfactual_conditions, []),
        generated_at: Map.get(attrs, :generated_at, DateTime.utc_now()),
        generator_agent: Map.get(attrs, :generator_agent),
        status: Map.get(attrs, :status, :proposed)
      }

      {:ok, hypothesis}
    rescue
      KeyError -> {:error, :missing_required_field}
      ArgumentError -> {:error, :invalid_confidence_range}
    end

    defp valid_confidence_range?({low, high}) when is_float(low) and is_float(high) do
      low >= 0.0 and low <= 1.0 and high >= 0.0 and high <= 1.0 and low <= high
    end

    defp valid_confidence_range?(_), do: false

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defmodule ReputationHypothesis do
    @moduledoc """
    Hypothesis about reputation in a specific domain.

    Represents a HYPOTHESIS about the subject's reputation within a
    particular context or domain. This is counterfactual reasoning.

    ## Fields

    - `id` - Unique identifier
    - `domain` - Reputation domain (professional, social, legal, etc.)
    - `reputation_dimensions` - Aspects of reputation being assessed
    - `supporting_evidence` - Evidence supporting positive reputation
    - `challenging_evidence` - Evidence challenging reputation
    - `confidence_range` - Confidence bounds
    - `temporal_dynamics` - How reputation has changed over time
    - `counterfactual_scenarios` - Alternative reputation scenarios

    ## Invariants

    - MUST include both supporting AND challenging evidence
    - MUST be domain-specific
    - MUST include temporal dynamics if available
    """

    @enforce_keys [:id, :domain, :reputation_dimensions, :confidence_range]
    defstruct [
      :id,
      :domain,
      :reputation_dimensions,
      :supporting_evidence,
      :challenging_evidence,
      :confidence_range,
      :temporal_dynamics,
      :counterfactual_scenarios,
      :generated_at,
      status: :proposed,
      epistemic_layer: :interpretation,
      version: "1.0.0"
    ]

    @type domain ::
            :professional
            | :academic
            | :social
            | :legal
            | :financial
            | :political
            | :technical
            | :creative
            | :other

    @type t :: %__MODULE__{
            id: String.t(),
            domain: domain(),
            reputation_dimensions: map(),
            supporting_evidence: [String.t()] | nil,
            challenging_evidence: [String.t()] | nil,
            confidence_range: Prismatic.Epistemic.SelfDeep.Types.confidence_range(),
            temporal_dynamics: map() | nil,
            counterfactual_scenarios: [map()] | nil,
            generated_at: DateTime.t() | nil,
            status: Prismatic.Epistemic.SelfDeep.Types.hypothesis_status(),
            epistemic_layer: :interpretation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      hypothesis = %__MODULE__{
        id: Map.get(attrs, :id, generate_id("rh")),
        domain: Map.fetch!(attrs, :domain),
        reputation_dimensions: Map.fetch!(attrs, :reputation_dimensions),
        supporting_evidence: Map.get(attrs, :supporting_evidence, []),
        challenging_evidence: Map.get(attrs, :challenging_evidence, []),
        confidence_range: Map.fetch!(attrs, :confidence_range),
        temporal_dynamics: Map.get(attrs, :temporal_dynamics),
        counterfactual_scenarios: Map.get(attrs, :counterfactual_scenarios, []),
        generated_at: Map.get(attrs, :generated_at, DateTime.utc_now()),
        status: Map.get(attrs, :status, :proposed)
      }

      {:ok, hypothesis}
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defmodule RoleHypothesis do
    @moduledoc """
    Hypothesis about inferred role or position.

    Represents a HYPOTHESIS about the subject's role within organizations,
    networks, or social structures. Derived from observable evidence but
    requires interpretation.

    ## Fields

    - `id` - Unique identifier
    - `role_type` - Type of role (formal_position, informal_influence, etc.)
    - `context` - Context in which role is hypothesized
    - `evidence_ids` - Supporting observations
    - `confidence_range` - Confidence bounds
    - `role_attributes` - Specific role characteristics
    - `alternative_interpretations` - Other possible role interpretations

    ## Invariants

    - MUST distinguish formal vs. informal roles
    - MUST include alternative interpretations
    - MUST NOT assert role as fact
    """

    @enforce_keys [:id, :role_type, :context, :evidence_ids, :confidence_range]
    defstruct [
      :id,
      :role_type,
      :context,
      :evidence_ids,
      :confidence_range,
      :role_attributes,
      :alternative_interpretations,
      :temporal_validity,
      :generated_at,
      status: :proposed,
      epistemic_layer: :interpretation,
      version: "1.0.0"
    ]

    @type role_type ::
            :formal_position
            | :informal_influence
            | :network_node
            | :decision_maker
            | :subject_matter_expert
            | :gatekeeper
            | :connector
            | :other

    @type t :: %__MODULE__{
            id: String.t(),
            role_type: role_type(),
            context: map(),
            evidence_ids: [String.t()],
            confidence_range: Prismatic.Epistemic.SelfDeep.Types.confidence_range(),
            role_attributes: map() | nil,
            alternative_interpretations: [map()] | nil,
            temporal_validity: map() | nil,
            generated_at: DateTime.t() | nil,
            status: Prismatic.Epistemic.SelfDeep.Types.hypothesis_status(),
            epistemic_layer: :interpretation,
            version: String.t()
          }

    @spec new(map()) :: {:ok, t()} | {:error, term()}
    def new(attrs) when is_map(attrs) do
      hypothesis = %__MODULE__{
        id: Map.get(attrs, :id, generate_id("roleh")),
        role_type: Map.fetch!(attrs, :role_type),
        context: Map.fetch!(attrs, :context),
        evidence_ids: Map.fetch!(attrs, :evidence_ids),
        confidence_range: Map.fetch!(attrs, :confidence_range),
        role_attributes: Map.get(attrs, :role_attributes, %{}),
        alternative_interpretations: Map.get(attrs, :alternative_interpretations, []),
        temporal_validity: Map.get(attrs, :temporal_validity),
        generated_at: Map.get(attrs, :generated_at, DateTime.utc_now()),
        status: Map.get(attrs, :status, :proposed)
      }

      {:ok, hypothesis}
    rescue
      KeyError -> {:error, :missing_required_field}
    end

    defp generate_id(prefix),
      do: "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  # ===========================================================================
  # VALIDATION LAYER SCHEMAS (LEAN)
  # ===========================================================================

  defmodule EpistemicInvariant do
    @moduledoc """
    Epistemic invariant definition for LEAN validation.

    Defines invariants that MUST hold across the Self-Deep analysis pipeline.
    These are enforced by the LEAN formal verification layer.

    ## Core Invariants

    1. **ObservationInterpretationBoundary**
       - Observation nodes MUST NOT contain interpretive claims
       - Interpretation nodes MUST reference observation evidence

    2. **HypothesisCounterfactual**
       - All hypotheses MUST include counterfactual conditions
       - No hypothesis can be asserted as fact

    3. **EvidenceProvenance**
       - All claims MUST trace to observable evidence
       - Provenance chain MUST be unbroken

    4. **ConfidenceBounds**
       - Interpretations MUST use ranges, not point estimates
       - Aggregation MUST preserve uncertainty

    ## Fields

    - `id` - Invariant identifier
    - `name` - Human-readable name
    - `description` - Full description
    - `lean4_predicate` - Lean4 predicate definition
    - `violation_severity` - Severity if violated
    """

    @enforce_keys [:id, :name, :lean4_predicate]
    defstruct [
      :id,
      :name,
      :description,
      :lean4_predicate,
      :violation_severity,
      :applies_to_layers,
      version: "1.0.0"
    ]

    @type severity :: :critical | :error | :warning | :info

    @type t :: %__MODULE__{
            id: String.t(),
            name: String.t(),
            description: String.t() | nil,
            lean4_predicate: String.t(),
            violation_severity: severity() | nil,
            applies_to_layers: [Prismatic.Epistemic.SelfDeep.Types.epistemic_layer()] | nil,
            version: String.t()
          }

    @doc """
    Returns the core Self-Deep epistemic invariants.
    """
    @spec core_invariants() :: [t()]
    def core_invariants do
      [
        %__MODULE__{
          id: "inv_observation_interpretation_boundary",
          name: "ObservationInterpretationBoundary",
          description: "Observation layer MUST NOT contain interpretive claims",
          lean4_predicate: """
          def observation_interpretation_boundary (node : EpistemicNode) : Prop :=
            node.layer = .observation →
            ¬contains_interpretive_language node.content
          """,
          violation_severity: :critical,
          applies_to_layers: [:observation, :interpretation]
        },
        %__MODULE__{
          id: "inv_hypothesis_counterfactual",
          name: "HypothesisCounterfactual",
          description: "All hypotheses MUST include counterfactual conditions",
          lean4_predicate: """
          def hypothesis_counterfactual (h : Hypothesis) : Prop :=
            h.counterfactual_conditions.length > 0 ∧
            ¬is_asserted_as_fact h
          """,
          violation_severity: :critical,
          applies_to_layers: [:interpretation]
        },
        %__MODULE__{
          id: "inv_evidence_provenance",
          name: "EvidenceProvenance",
          description: "All claims MUST trace to observable evidence",
          lean4_predicate: """
          def evidence_provenance (claim : Claim) : Prop :=
            ∃ (evidence : List ObservationNode),
              evidence.length > 0 ∧
              traces_to claim evidence ∧
              all_observable evidence
          """,
          violation_severity: :error,
          applies_to_layers: [:observation, :interpretation, :validation]
        },
        %__MODULE__{
          id: "inv_confidence_bounds",
          name: "ConfidenceBounds",
          description: "Interpretations MUST use confidence ranges, not point estimates",
          lean4_predicate: """
          def confidence_bounds (node : InterpretationNode) : Prop :=
            node.confidence_range.low ≤ node.confidence_range.high ∧
            node.confidence_range.low ≥ 0.0 ∧
            node.confidence_range.high ≤ 1.0
          """,
          violation_severity: :error,
          applies_to_layers: [:interpretation]
        }
      ]
    end
  end

  # ===========================================================================
  # OBSERVER MODEL
  # ===========================================================================

  defmodule ObserverModel do
    @moduledoc """
    Observer model for counterfactual perception simulation.

    Models how different types of external observers would perceive and
    interpret the subject's digital footprint.

    ## Usage

        model = ObserverModel.get(:recruiter)
        {:ok, perception} = ObserverModel.simulate_perception(model, artifacts)
    """

    @enforce_keys [:type, :attention_focus, :interpretation_bias]
    defstruct [
      :type,
      :attention_focus,
      :interpretation_bias,
      :trust_factors,
      :red_flags,
      :positive_signals,
      :context_sensitivity
    ]

    @type t :: %__MODULE__{
            type: Prismatic.Epistemic.SelfDeep.Types.observer_model(),
            attention_focus: [atom()],
            interpretation_bias: map(),
            trust_factors: [atom()] | nil,
            red_flags: [atom()] | nil,
            positive_signals: [atom()] | nil,
            context_sensitivity: float() | nil
          }

    @doc """
    Returns predefined observer model for given type.
    """
    @spec get(Prismatic.Epistemic.SelfDeep.Types.observer_model()) :: t()
    def get(:recruiter) do
      %__MODULE__{
        type: :recruiter,
        attention_focus: [:skills, :experience, :education, :recommendations, :career_progression],
        interpretation_bias: %{
          weight_recent_experience: 0.8,
          weight_education: 0.5,
          weight_endorsements: 0.6
        },
        trust_factors: [:verified_employment, :mutual_connections, :detailed_descriptions],
        red_flags: [
          :employment_gaps,
          :inconsistent_dates,
          :vague_descriptions,
          :no_recommendations
        ],
        positive_signals: [
          :promotions,
          :increasing_responsibility,
          :diverse_skills,
          :industry_recognition
        ],
        context_sensitivity: 0.7
      }
    end

    def get(:investor) do
      %__MODULE__{
        type: :investor,
        attention_focus: [
          :track_record,
          :network,
          :domain_expertise,
          :previous_exits,
          :board_positions
        ],
        interpretation_bias: %{
          weight_exits: 0.9,
          weight_network: 0.8,
          weight_media_presence: 0.6
        },
        trust_factors: [:verifiable_exits, :known_investors, :published_work],
        red_flags: [:failed_ventures, :legal_issues, :reputation_controversies],
        positive_signals: [:successful_exits, :thought_leadership, :strong_network],
        context_sensitivity: 0.8
      }
    end

    def get(:journalist) do
      %__MODULE__{
        type: :journalist,
        attention_focus: [
          :inconsistencies,
          :patterns,
          :public_statements,
          :connections,
          :timeline
        ],
        interpretation_bias: %{
          weight_inconsistencies: 0.9,
          weight_public_record: 0.8,
          weight_anonymous_sources: 0.3
        },
        trust_factors: [:official_records, :multiple_sources, :documented_evidence],
        red_flags: [:contradictions, :hidden_connections, :timeline_gaps],
        positive_signals: [:transparency, :consistent_narrative, :verified_claims],
        context_sensitivity: 0.9
      }
    end

    def get(:competitor) do
      %__MODULE__{
        type: :competitor,
        attention_focus: [
          :strategy,
          :capabilities,
          :weaknesses,
          :key_personnel,
          :client_relationships
        ],
        interpretation_bias: %{
          weight_technical_capabilities: 0.8,
          weight_market_position: 0.7,
          weight_partnerships: 0.6
        },
        trust_factors: [:public_announcements, :patent_filings, :job_postings],
        red_flags: [:talent_departures, :client_losses, :negative_reviews],
        positive_signals: [:new_hires, :expansion, :innovation],
        context_sensitivity: 0.6
      }
    end

    def get(:regulator) do
      %__MODULE__{
        type: :regulator,
        attention_focus: [:compliance, :disclosures, :legal_history, :licenses, :certifications],
        interpretation_bias: %{
          weight_violations: 0.95,
          weight_compliance_history: 0.9,
          weight_voluntary_disclosures: 0.7
        },
        trust_factors: [:official_filings, :audit_reports, :certifications],
        red_flags: [:unreported_incidents, :compliance_gaps, :missing_licenses],
        positive_signals: [:proactive_compliance, :transparency, :clean_record],
        context_sensitivity: 0.95
      }
    end

    def get(:general_public) do
      %__MODULE__{
        type: :general_public,
        attention_focus: [:social_presence, :reviews, :media_coverage, :first_impressions],
        interpretation_bias: %{
          weight_first_impression: 0.7,
          weight_recent_news: 0.8,
          weight_social_proof: 0.6
        },
        trust_factors: [:recognizable_brands, :media_coverage, :social_proof],
        red_flags: [:negative_news, :controversy, :poor_reviews],
        positive_signals: [:positive_coverage, :community_involvement, :authenticity],
        context_sensitivity: 0.4
      }
    end

    def get(type) do
      %__MODULE__{
        type: type,
        attention_focus: [:general],
        interpretation_bias: %{},
        trust_factors: [],
        red_flags: [],
        positive_signals: [],
        context_sensitivity: 0.5
      }
    end
  end
end
