defmodule PrismaticNabla.Contradiction do
  @moduledoc """
  # Level 2: Contradiction Handler - First-Class Conflict Objects

  Implements first-class contradiction objects for the NABLA epistemic framework.
  Contradictions are preserved as valuable evidence per Axiom 2, never averaged away.

  ## Overview

  The Contradiction module treats conflicts between hypotheses or signals as
  first-class epistemic objects. Unlike systems that hide or average away
  conflicts, NABLA recognizes that contradictions reveal complexity and
  uncertainty that must be preserved for accurate reasoning.

  ## CRITICAL DESIGN PRINCIPLE (AXIOM 2)

  ```
  +-------------------------------------------------------------+
  |  CONTRADICTION IS EVIDENCE.                                  |
  |                                                              |
  |  Contradictions are NEVER:                                   |
  |  - Averaged away                                             |
  |  - Hidden or suppressed                                      |
  |  - Forced to resolve prematurely                             |
  |                                                              |
  |  Contradictions ARE:                                         |
  |  - First-class epistemic objects                             |
  |  - Evidence of world complexity                              |
  |  - Signals for investigation                                 |
  +-------------------------------------------------------------+
  ```

  ## Contradiction Types

  | Type | Pattern | Example | Severity Weight |
  |------|---------|---------|-----------------|
  | **:direct** | A vs NOT A | "X is true" vs "X is false" | 1.0 |
  | **:indirect** | A implies B, B conflicts C | A->B, B contradicts C | 0.8 |
  | **:temporal** | A was true, now NOT A | "X was A at t1, X is NOT A at t2" | 0.6 |

  ## Resolution Strategies

  | Strategy | Behavior | When Used |
  |----------|----------|-----------|
  | **:preserve** | Keep contradiction as evidence | Default, low severity |
  | **:investigate** | Flag for deeper analysis | Medium severity |
  | **:escalate** | Require human/external review | High severity, critical |

  ## Usage Example

      # Detect contradiction between two hypotheses
      iex> h1 = %Hypothesis{type: :existence, subject: "user_123", ...}
      iex> h2 = %Hypothesis{type: :existence, subject: "user_123", ...}
      iex> Contradiction.detect(h1, h2)
      {:contradiction, %Contradiction{type: :direct, severity: 0.85, ...}}

      # Create a contradiction object directly
      iex> {:ok, c} = Contradiction.create(:direct, h1, h2)
      iex> c.type
      :direct

      # Calculate severity
      iex> Contradiction.severity(c)
      0.85

      # Convert to evidence signal
      iex> signal = Contradiction.to_evidence(c)
      iex> signal.modality
      :contradiction

  ## Cross-References

  - `PrismaticNabla.Axioms` - Axiom 2 (Contradiction is Evidence)
  - `PrismaticNabla.Hypothesis` - Hypothesis structure for detection
  - `PrismaticNabla.Levels.ContradictionDetection` - Level 4 detection processing
  - `PrismaticNabla.TrinityGate` - Uses contradiction density in Layer 2
  - `PrismaticNabla.Confidence` - Contradiction affects confidence scoring

  ## Design Rationale

  Contradictions as first-class objects enable:

  1. **Tracking** - Every contradiction has an ID, timestamp, provenance
  2. **Analysis** - Severity scoring drives resolution strategy
  3. **Evidence** - Contradictions convert to signals for further reasoning
  4. **Auditability** - Full history of detected conflicts

  See: NABLA-Infinity Architecture Specification, Section 2.1 (Epistemic Conflict Resolution)
  """

  alias PrismaticNabla.Hypothesis

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  # Valid contradiction types - exhaustive list
  @types [:direct, :indirect, :temporal]

  # Resolution strategies ordered by escalation level
  @strategies [:preserve, :investigate, :escalate]

  # Severity thresholds for resolution strategy selection
  @investigate_threshold 0.5
  @escalate_threshold 0.8

  # Type weights for severity calculation
  @type_weights %{
    direct: 1.0,
    indirect: 0.8,
    temporal: 0.6
  }

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Valid contradiction type classification.

  - `:direct` - A vs NOT A (logical negation)
  - `:indirect` - A implies B, B conflicts with C (inference chain conflict)
  - `:temporal` - A was true, now NOT A (state change over time)
  """
  @type contradiction_type :: :direct | :indirect | :temporal

  @typedoc """
  Resolution strategy for handling contradictions.

  - `:preserve` - Default strategy, keep as epistemic evidence
  - `:investigate` - Flag for deeper analysis before proceeding
  - `:escalate` - Require external review (high severity)
  """
  @type resolution_strategy :: :preserve | :investigate | :escalate

  @typedoc """
  A first-class contradiction object representing epistemic conflict.

  ## Fields

  - `id` - Unique identifier (format: "ctr-{16 hex chars}")
  - `type` - Classification of contradiction type
  - `source_a` - First conflicting element (hypothesis, signal, or ID)
  - `source_b` - Second conflicting element (hypothesis, signal, or ID)
  - `severity` - Severity score (0.0-1.0)
  - `confidence_a` - Confidence of source_a (0.0-1.0)
  - `confidence_b` - Confidence of source_b (0.0-1.0)
  - `description` - Human-readable description of the conflict
  - `resolution` - Current resolution strategy
  - `metadata` - Additional context (inference chain, timestamps, etc.)
  - `created_at` - Detection timestamp
  """
  @type t :: %__MODULE__{
          id: String.t(),
          type: contradiction_type(),
          source_a: term(),
          source_b: term(),
          severity: float(),
          confidence_a: float(),
          confidence_b: float(),
          description: String.t(),
          resolution: resolution_strategy(),
          metadata: map(),
          created_at: DateTime.t()
        }

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @enforce_keys [:id, :type, :source_a, :source_b]
  defstruct [
    :id,
    :type,
    :source_a,
    :source_b,
    severity: 0.0,
    confidence_a: 0.5,
    confidence_b: 0.5,
    description: "",
    resolution: :preserve,
    metadata: %{},
    created_at: nil
  ]

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns all valid contradiction types.

  ## Returns

  List of atoms: `[:direct, :indirect, :temporal]`

  ## Example

      iex> Contradiction.types()
      [:direct, :indirect, :temporal]
  """
  @spec types() :: [contradiction_type()]
  def types, do: @types

  @doc """
  Returns all valid resolution strategies in order of escalation.

  ## Returns

  List of atoms: `[:preserve, :investigate, :escalate]`

  ## Example

      iex> Contradiction.strategies()
      [:preserve, :investigate, :escalate]
  """
  @spec strategies() :: [resolution_strategy()]
  def strategies, do: @strategies

  @doc """
  Detects contradiction between two hypotheses or signals.

  Analyzes the relationship between two epistemic objects to determine
  if they contradict each other and, if so, what type of contradiction.

  ## Parameters

  - `source_a` - First hypothesis or signal (map with :subject, :type, :content)
  - `source_b` - Second hypothesis or signal (map with :subject, :type, :content)

  ## Returns

  - `{:contradiction, %Contradiction{}}` - Contradiction detected
  - `:no_contradiction` - Sources are consistent
  - `{:error, reason}` - Invalid inputs

  ## Examples

      # Direct contradiction detected
      iex> h1 = %{subject: "X", content: %{value: true}}
      iex> h2 = %{subject: "X", content: %{value: false}}
      iex> {:contradiction, c} = Contradiction.detect(h1, h2)
      iex> c.type
      :direct

      # No contradiction
      iex> h1 = %{subject: "X", content: %{value: true}}
      iex> h2 = %{subject: "Y", content: %{value: true}}
      iex> Contradiction.detect(h1, h2)
      :no_contradiction
  """
  @spec detect(map() | Hypothesis.t(), map() | Hypothesis.t()) ::
          {:contradiction, t()} | :no_contradiction | {:error, term()}
  def detect(source_a, source_b) do
    cond do
      direct_contradiction?(source_a, source_b) ->
        {:ok, contradiction} = create(:direct, source_a, source_b)
        {:contradiction, contradiction}

      indirect_contradiction?(source_a, source_b) ->
        {:ok, contradiction} = create(:indirect, source_a, source_b)
        {:contradiction, contradiction}

      temporal_contradiction?(source_a, source_b) ->
        {:ok, contradiction} = create(:temporal, source_a, source_b)
        {:contradiction, contradiction}

      true ->
        :no_contradiction
    end
  end

  @doc """
  Creates a new contradiction object.

  Creates a first-class contradiction with automatic severity calculation
  and resolution strategy assignment.

  ## Parameters

  - `type` - One of: `:direct`, `:indirect`, `:temporal`
  - `source_a` - First conflicting element
  - `source_b` - Second conflicting element
  - `opts` - Optional keyword list:
    - `:description` - Human-readable description
    - `:metadata` - Additional context map

  ## Returns

  - `{:ok, %Contradiction{}}` - Valid contradiction created
  - `{:error, {:invalid_type, type}}` - Type not in allowed list

  ## Examples

      # Create direct contradiction
      iex> {:ok, c} = Contradiction.create(:direct, h1, h2)
      iex> c.type
      :direct

      # With description
      iex> {:ok, c} = Contradiction.create(:temporal, h1, h2, description: "State changed")
      iex> c.description
      "State changed"
  """
  @spec create(contradiction_type(), term(), term(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def create(type, source_a, source_b, opts \\ []) do
    with :ok <- validate_type(type) do
      confidence_a = extract_confidence(source_a)
      confidence_b = extract_confidence(source_b)

      now = DateTime.utc_now()

      contradiction = %__MODULE__{
        id: generate_id(),
        type: type,
        source_a: normalize_source(source_a),
        source_b: normalize_source(source_b),
        confidence_a: confidence_a,
        confidence_b: confidence_b,
        severity: calculate_severity_score(type, confidence_a, confidence_b),
        description:
          Keyword.get(opts, :description, generate_description(type, source_a, source_b)),
        metadata: Keyword.get(opts, :metadata, %{}),
        created_at: now
      }

      # Assign resolution strategy based on severity
      contradiction = %{contradiction | resolution: resolution_strategy(contradiction)}

      {:ok, contradiction}
    end
  end

  @doc """
  Calculates the severity score of a contradiction.

  Severity is calculated as:
  ```
  severity = confidence_a * confidence_b * type_weight
  ```

  Higher confidence in both sources indicates a more severe contradiction.

  ## Parameters

  - `contradiction` - The contradiction to score

  ## Returns

  Float between 0.0 and 1.0 representing severity.

  ## Examples

      iex> c = %Contradiction{type: :direct, confidence_a: 0.9, confidence_b: 0.9, ...}
      iex> Contradiction.severity(c)
      0.81

      iex> c = %Contradiction{type: :temporal, confidence_a: 0.8, confidence_b: 0.7, ...}
      iex> Contradiction.severity(c)
      0.336
  """
  @spec severity(t()) :: float()
  def severity(%__MODULE__{} = contradiction) do
    contradiction.severity
  end

  def severity(%__MODULE__{type: type, confidence_a: conf_a, confidence_b: conf_b}) do
    calculate_severity_score(type, conf_a, conf_b)
  end

  @doc """
  Determines the appropriate resolution strategy for a contradiction.

  Strategy is selected based on severity thresholds:
  - severity >= 0.8 -> :escalate (requires external review)
  - severity >= 0.5 -> :investigate (needs deeper analysis)
  - severity < 0.5 -> :preserve (keep as evidence)

  ## Parameters

  - `contradiction` - The contradiction to analyze

  ## Returns

  One of: `:preserve`, `:investigate`, `:escalate`

  ## Examples

      iex> c = %Contradiction{severity: 0.85, ...}
      iex> Contradiction.resolution_strategy(c)
      :escalate

      iex> c = %Contradiction{severity: 0.6, ...}
      iex> Contradiction.resolution_strategy(c)
      :investigate

      iex> c = %Contradiction{severity: 0.3, ...}
      iex> Contradiction.resolution_strategy(c)
      :preserve
  """
  @spec resolution_strategy(t()) :: resolution_strategy()
  def resolution_strategy(%__MODULE__{severity: severity}) do
    cond do
      severity >= @escalate_threshold -> :escalate
      severity >= @investigate_threshold -> :investigate
      true -> :preserve
    end
  end

  @doc """
  Converts a contradiction to an evidence signal.

  Per Axiom 2, contradictions are evidence. This function creates a signal
  from a contradiction that can be used in further epistemic processing.

  ## Parameters

  - `contradiction` - The contradiction to convert

  ## Returns

  A signal map with:
  - `:modality` - Always `:contradiction`
  - `:content` - Contradiction details
  - `:confidence` - Based on contradiction severity
  - `:source` - Reference to original contradiction
  - `:provenance` - Contradiction detection origin
  - `:timestamp` - Detection time

  ## Examples

      iex> c = %Contradiction{id: "ctr-abc123", type: :direct, severity: 0.8, ...}
      iex> signal = Contradiction.to_evidence(c)
      iex> signal.modality
      :contradiction
      iex> signal.confidence
      0.8
  """
  @spec to_evidence(t()) :: map()
  def to_evidence(%__MODULE__{} = contradiction) do
    %{
      modality: :contradiction,
      content: %{
        contradiction_id: contradiction.id,
        contradiction_type: contradiction.type,
        severity: contradiction.severity,
        source_a: contradiction.source_a,
        source_b: contradiction.source_b,
        description: contradiction.description
      },
      confidence: contradiction.severity,
      source: contradiction.id,
      provenance: %{
        origin: :contradiction_detection,
        module: __MODULE__,
        version: "1.0.0"
      },
      timestamp: contradiction.created_at,
      resolution_strategy: contradiction.resolution,
      metadata:
        Map.merge(contradiction.metadata, %{
          converted_at: DateTime.utc_now(),
          axiom_reference: :contradiction_evidence
        })
    }
  end

  @doc """
  Updates the resolution strategy of a contradiction.

  Allows manual override of the automatic strategy assignment.
  Strategies can only be escalated, not de-escalated (preserve -> investigate -> escalate).

  ## Parameters

  - `contradiction` - The contradiction to update
  - `new_strategy` - The new resolution strategy

  ## Returns

  - `{:ok, %Contradiction{}}` - Strategy updated
  - `{:error, :invalid_deescalation}` - Cannot de-escalate
  - `{:error, {:invalid_strategy, strategy}}` - Invalid strategy

  ## Examples

      iex> {:ok, c} = Contradiction.update_resolution(c, :investigate)
      iex> c.resolution
      :investigate

      # Cannot de-escalate
      iex> c = %Contradiction{resolution: :escalate, ...}
      iex> Contradiction.update_resolution(c, :preserve)
      {:error, :invalid_deescalation}
  """
  @spec update_resolution(t(), resolution_strategy()) ::
          {:ok, t()} | {:error, term()}
  def update_resolution(%__MODULE__{} = contradiction, new_strategy) do
    with :ok <- validate_strategy(new_strategy),
         :ok <- validate_escalation(contradiction.resolution, new_strategy) do
      {:ok, %{contradiction | resolution: new_strategy}}
    end
  end

  @doc """
  Checks if a contradiction is critical (requires immediate attention).

  Critical contradictions have:
  - Severity >= 0.8 OR
  - Resolution strategy is :escalate OR
  - Type is :direct with both confidences >= 0.7

  ## Parameters

  - `contradiction` - The contradiction to check

  ## Returns

  Boolean indicating if contradiction is critical.

  ## Examples

      iex> c = %Contradiction{severity: 0.85, resolution: :escalate, ...}
      iex> Contradiction.critical?(c)
      true

      iex> c = %Contradiction{severity: 0.3, resolution: :preserve, ...}
      iex> Contradiction.critical?(c)
      false
  """
  @spec critical?(t()) :: boolean()
  def critical?(%__MODULE__{} = contradiction) do
    contradiction.severity >= @escalate_threshold or
      contradiction.resolution == :escalate or
      (contradiction.type == :direct and
         contradiction.confidence_a >= 0.7 and
         contradiction.confidence_b >= 0.7)
  end

  # ===========================================================================
  # Private: Contradiction Detection Logic
  # ===========================================================================
  # Each detection function checks for a specific type of contradiction
  # between two epistemic objects (hypotheses or signals).
  # ===========================================================================

  # Direct contradiction: A vs NOT A
  # Same subject, same predicate, opposite values
  defp direct_contradiction?(source_a, source_b) do
    subject_a = extract_subject(source_a)
    subject_b = extract_subject(source_b)
    content_a = extract_content(source_a)
    content_b = extract_content(source_b)

    same_subject = subject_a != nil and subject_a == subject_b

    opposite_values =
      cond do
        Map.get(content_a, :value) == true and Map.get(content_b, :value) == false -> true
        Map.get(content_a, :value) == false and Map.get(content_b, :value) == true -> true
        negated_statements?(content_a, content_b) -> true
        true -> false
      end

    same_subject and opposite_values
  end

  # Indirect contradiction: A implies B, B conflicts with C
  # Detected via inference chain in metadata
  defp indirect_contradiction?(source_a, source_b) do
    meta_a = extract_metadata(source_a)
    meta_b = extract_metadata(source_b)

    # Check if there's an inference chain that creates conflict
    implies_a = Map.get(meta_a, :implies, [])
    implies_b = Map.get(meta_b, :implies, [])
    conflicts_with_a = Map.get(meta_a, :conflicts_with, [])
    conflicts_with_b = Map.get(meta_b, :conflicts_with, [])

    # A implies something that B conflicts with, or vice versa
    Enum.any?(implies_a, fn implied -> implied in conflicts_with_b end) or
      Enum.any?(implies_b, fn implied -> implied in conflicts_with_a end)
  end

  # Temporal contradiction: A was true at t1, NOT A is true at t2
  # Same subject, different values, different timestamps
  defp temporal_contradiction?(source_a, source_b) do
    subject_a = extract_subject(source_a)
    subject_b = extract_subject(source_b)
    content_a = extract_content(source_a)
    content_b = extract_content(source_b)
    timestamp_a = extract_timestamp(source_a)
    timestamp_b = extract_timestamp(source_b)

    same_subject = subject_a != nil and subject_a == subject_b
    different_values = Map.get(content_a, :value) != Map.get(content_b, :value)

    different_timestamps =
      if timestamp_a && timestamp_b do
        DateTime.diff(timestamp_a, timestamp_b, :second) != 0
      else
        false
      end

    same_subject and different_values and different_timestamps
  end

  # Check for negated statement patterns (e.g., "X is true" vs "X is not true")
  defp negated_statements?(content_a, content_b) do
    statement_a = Map.get(content_a, :statement, "") |> to_string() |> String.downcase()
    statement_b = Map.get(content_b, :statement, "") |> to_string() |> String.downcase()

    (String.contains?(statement_a, "not ") and
       String.replace(statement_a, "not ", "") == statement_b) or
      (String.contains?(statement_b, "not ") and
         String.replace(statement_b, "not ", "") == statement_a)
  end

  # ===========================================================================
  # Private: Extraction Helpers
  # ===========================================================================

  defp extract_subject(%Hypothesis{subject: subject}), do: subject
  defp extract_subject(%{subject: subject}), do: subject
  defp extract_subject(%{content: %{subject: subject}}), do: subject
  defp extract_subject(_), do: nil

  defp extract_content(%Hypothesis{} = h), do: Map.get(h, :content, %{})
  defp extract_content(%{content: content}) when is_map(content), do: content
  defp extract_content(source) when is_map(source), do: source
  defp extract_content(_), do: %{}

  defp extract_confidence(%Hypothesis{confidence: conf}), do: conf
  defp extract_confidence(%{confidence: conf}) when is_float(conf), do: conf
  defp extract_confidence(_), do: 0.5

  defp extract_timestamp(%{created_at: ts}), do: ts
  defp extract_timestamp(%{timestamp: ts}), do: ts
  defp extract_timestamp(%{updated_at: ts}), do: ts
  defp extract_timestamp(_), do: nil

  defp extract_metadata(%{metadata: meta}) when is_map(meta), do: meta
  defp extract_metadata(_), do: %{}

  defp normalize_source(%Hypothesis{id: id}), do: id
  defp normalize_source(%{id: id}), do: id
  defp normalize_source(source), do: source

  # ===========================================================================
  # Private: Severity Calculation
  # ===========================================================================

  defp calculate_severity_score(type, confidence_a, confidence_b) do
    type_weight = Map.get(@type_weights, type, 0.5)
    confidence_product = confidence_a * confidence_b

    Float.round(confidence_product * type_weight, 3)
  end

  # ===========================================================================
  # Private: Description Generation
  # ===========================================================================

  defp generate_description(:direct, source_a, source_b) do
    subject = extract_subject(source_a) || extract_subject(source_b) || "unknown"
    "Direct logical contradiction on subject '#{subject}'"
  end

  defp generate_description(:indirect, _source_a, _source_b) do
    "Indirect contradiction via inference chain conflict"
  end

  defp generate_description(:temporal, source_a, source_b) do
    subject = extract_subject(source_a) || extract_subject(source_b) || "unknown"
    "Temporal contradiction: state of '#{subject}' changed over time"
  end

  # ===========================================================================
  # Private: Validation
  # ===========================================================================

  defp validate_type(type) when type in @types, do: :ok
  defp validate_type(type), do: {:error, {:invalid_type, type}}

  defp validate_strategy(strategy) when strategy in @strategies, do: :ok
  defp validate_strategy(strategy), do: {:error, {:invalid_strategy, strategy}}

  defp validate_escalation(current, new) do
    current_idx = Enum.find_index(@strategies, &(&1 == current))
    new_idx = Enum.find_index(@strategies, &(&1 == new))

    if new_idx >= current_idx do
      :ok
    else
      {:error, :invalid_deescalation}
    end
  end

  # ===========================================================================
  # Private: ID Generation
  # ===========================================================================

  defp generate_id do
    "ctr-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
