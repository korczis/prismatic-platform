defmodule PrismaticNabla.Evidence do
  @moduledoc """
  # Level 2: Evidence Accumulation System

  Tracks supporting and weakening evidence for hypotheses with weighted scoring
  based on source reliability and temporal recency.

  ## Overview

  Evidence is the foundation of epistemic reasoning. This module implements
  a principled approach to evidence management that respects NABLA axioms:

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  EVIDENCE ACCUMULATION PRINCIPLES                               │
  │                                                                 │
  │  1. All evidence carries weight (no binary accept/reject)       │
  │  2. Source reliability modulates evidence strength              │
  │  3. Recent evidence outweighs stale evidence (time decay)       │
  │  4. Contradictory evidence is PRESERVED, not averaged away      │
  │  5. Aggregate scores reflect net epistemic support              │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Evidence Types

  | Type | Description | Weight Modifier |
  |------|-------------|-----------------|
  | `:supporting` | Confirms hypothesis | +1.0 (base) |
  | `:weakening` | Contradicts hypothesis | -1.0 (base) |
  | `:neutral` | Neither confirms nor contradicts | 0.0 |

  ## Weight Calculation

  Evidence weight is calculated as:

  ```
  weight = base_weight * source_reliability * recency_factor
  ```

  Where:
  - `base_weight` = +1.0 (supporting), -1.0 (weakening), 0.0 (neutral)
  - `source_reliability` = 0.0 to 1.0 (higher = more trusted source)
  - `recency_factor` = exponential decay based on evidence age

  ## Usage Examples

      # Create an evidence accumulator
      iex> {:ok, acc} = Evidence.new()
      iex> acc.evidence_items
      []

      # Add supporting evidence
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{
      ...>   content: "User activity detected",
      ...>   source: :system_logs,
      ...>   reliability: 0.9,
      ...>   timestamp: DateTime.utc_now()
      ...> })

      # Add weakening evidence
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{
      ...>   content: "IP geolocation mismatch",
      ...>   source: :geo_intel,
      ...>   reliability: 0.7,
      ...>   timestamp: DateTime.utc_now()
      ...> })

      # Calculate aggregate score
      iex> Evidence.aggregate(acc)
      %{score: 0.42, confidence: :medium, supporting: 1, weakening: 1, neutral: 0}

  ## Cross-References

  - `PrismaticNabla.Hypothesis` - Hypotheses accumulate evidence
  - `PrismaticNabla.Confidence` - Uses evidence for confidence scoring
  - `PrismaticNabla.Axioms` - Evidence must comply with axioms
  - `PrismaticNabla.TrinityGate` - Validates evidence quality
  - `PrismaticNabla.Levels.BeliefFormation` - Beliefs derived from evidence

  ## Design Rationale

  > "Evidence is not binary. A piece of evidence can strongly support,
  > weakly support, be neutral, weakly contradict, or strongly contradict
  > a hypothesis. The strength depends on source reliability and recency."

  See: NABLA-Infinity Architecture Specification, Section 2.1
  """

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  # Valid evidence types - exhaustive list
  @evidence_types [:supporting, :weakening, :neutral]

  # Time decay half-life in days (evidence loses half its weight after this period)
  @decay_half_life_days 30

  # Minimum weight threshold (prevents infinitesimal weights)
  @min_weight_threshold 0.01

  # Default source reliability when not specified
  @default_reliability 0.5

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Evidence type classification.

  - `:supporting` - Evidence that confirms or supports the hypothesis
  - `:weakening` - Evidence that contradicts or weakens the hypothesis
  - `:neutral` - Evidence that neither supports nor contradicts
  """
  @type evidence_type :: :supporting | :weakening | :neutral

  @typedoc """
  A single piece of evidence with metadata.

  ## Fields

  - `id` - Unique identifier (format: "ev-{16 hex chars}")
  - `type` - Evidence classification (:supporting, :weakening, :neutral)
  - `content` - The actual evidence data
  - `source` - Origin of the evidence (for provenance tracking)
  - `reliability` - Source reliability score (0.0-1.0)
  - `raw_weight` - Base weight before decay (-1.0 to 1.0)
  - `timestamp` - When the evidence was created
  - `metadata` - Additional contextual information
  """
  @type evidence_item :: %{
          id: String.t(),
          type: evidence_type(),
          content: term(),
          source: atom() | String.t(),
          reliability: float(),
          raw_weight: float(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @typedoc """
  Aggregate evidence result.

  ## Fields

  - `score` - Net evidence score after weighting (-1.0 to 1.0)
  - `normalized_score` - Score normalized to 0.0-1.0 range
  - `confidence` - Categorical confidence level
  - `supporting` - Count of supporting evidence items
  - `weakening` - Count of weakening evidence items
  - `neutral` - Count of neutral evidence items
  - `total_weight` - Sum of absolute weights (evidence volume)
  """
  @type aggregate_result :: %{
          score: float(),
          normalized_score: float(),
          confidence: :low | :medium | :high,
          supporting: non_neg_integer(),
          weakening: non_neg_integer(),
          neutral: non_neg_integer(),
          total_weight: float()
        }

  @typedoc """
  Evidence accumulator struct.

  ## Fields

  - `id` - Unique accumulator identifier
  - `hypothesis_id` - Associated hypothesis (if any)
  - `evidence_items` - List of accumulated evidence
  - `created_at` - Creation timestamp
  - `updated_at` - Last modification timestamp
  """
  @type t :: %__MODULE__{
          id: String.t(),
          hypothesis_id: String.t() | nil,
          evidence_items: [evidence_item()],
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  # ---------------------------------------------------------------------------
  # Struct Definition
  # ---------------------------------------------------------------------------

  @enforce_keys [:id]
  defstruct [
    :id,
    hypothesis_id: nil,
    evidence_items: [],
    created_at: nil,
    updated_at: nil
  ]

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Creates a new evidence accumulator.

  ## Options

  - `:hypothesis_id` - Optional associated hypothesis ID

  ## Returns

  - `{:ok, %Evidence{}}` - New empty evidence accumulator

  ## Examples

      iex> {:ok, acc} = Evidence.new()
      iex> acc.evidence_items
      []

      iex> {:ok, acc} = Evidence.new(hypothesis_id: "hyp-abc123")
      iex> acc.hypothesis_id
      "hyp-abc123"
  """
  @spec new(keyword()) :: {:ok, t()}
  def new(opts \\ []) do
    now = DateTime.utc_now()

    accumulator = %__MODULE__{
      id: generate_accumulator_id(),
      hypothesis_id: Keyword.get(opts, :hypothesis_id),
      evidence_items: [],
      created_at: now,
      updated_at: now
    }

    {:ok, accumulator}
  end

  @doc """
  Returns all valid evidence types.

  ## Returns

  List of atoms: `[:supporting, :weakening, :neutral]`

  ## Example

      iex> Evidence.types()
      [:supporting, :weakening, :neutral]
  """
  @spec types() :: [evidence_type()]
  def types, do: @evidence_types

  @doc """
  Adds evidence to an accumulator.

  Evidence is validated and weighted based on:
  - Type (supporting = +1.0, weakening = -1.0, neutral = 0.0)
  - Source reliability (0.0-1.0 multiplier)
  - Timestamp (for recency calculation)

  ## Parameters

  - `accumulator` - The evidence accumulator
  - `type` - Evidence type (:supporting, :weakening, :neutral)
  - `evidence` - Map containing evidence data:
    - `:content` - The evidence content (required)
    - `:source` - Evidence source identifier (required)
    - `:reliability` - Source reliability 0.0-1.0 (default: 0.5)
    - `:timestamp` - Evidence timestamp (default: now)
    - `:metadata` - Additional metadata (default: %{})

  ## Returns

  - `{:ok, updated_accumulator}` - Evidence added successfully
  - `{:error, :invalid_type}` - Type not in [:supporting, :weakening, :neutral]
  - `{:error, :content_required}` - Content not provided
  - `{:error, :source_required}` - Source not provided
  - `{:error, :invalid_reliability}` - Reliability not in 0.0-1.0 range

  ## Examples

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{
      ...>   content: "Transaction confirmed",
      ...>   source: :blockchain,
      ...>   reliability: 0.95
      ...> })
      iex> length(acc.evidence_items)
      1

      iex> Evidence.add_evidence(acc, :invalid, %{content: "x", source: :y})
      {:error, :invalid_type}
  """
  @spec add_evidence(t(), evidence_type(), map()) :: {:ok, t()} | {:error, atom()}
  def add_evidence(accumulator, type, evidence) do
    with :ok <- validate_type(type),
         :ok <- validate_content(evidence),
         :ok <- validate_source(evidence),
         :ok <- validate_reliability(evidence) do
      item = build_evidence_item(type, evidence)
      now = DateTime.utc_now()

      updated = %{
        accumulator
        | evidence_items: [item | accumulator.evidence_items],
          updated_at: now
      }

      {:ok, updated}
    end
  end

  @doc """
  Calculates the aggregate evidence score for an accumulator.

  Applies time decay and source reliability weighting to compute
  a net evidence score. The score reflects the balance between
  supporting and weakening evidence.

  ## Parameters

  - `accumulator` - The evidence accumulator to aggregate

  ## Returns

  A map containing:
  - `score` - Net score (-1.0 to 1.0, negative = more weakening)
  - `normalized_score` - Score shifted to 0.0-1.0 range
  - `confidence` - Categorical level (:low, :medium, :high)
  - `supporting` - Count of supporting items
  - `weakening` - Count of weakening items
  - `neutral` - Count of neutral items
  - `total_weight` - Sum of absolute weights

  ## Examples

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a, reliability: 0.9})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{content: "y", source: :b, reliability: 0.5})
      iex> result = Evidence.aggregate(acc)
      iex> result.supporting
      1
      iex> result.weakening
      1
  """
  @spec aggregate(t()) :: aggregate_result()
  def aggregate(%__MODULE__{evidence_items: items}) do
    now = DateTime.utc_now()

    # Calculate weighted scores with time decay
    weighted_items =
      Enum.map(items, fn item ->
        recency_factor = calculate_recency_factor(item.timestamp, now)
        effective_weight = item.raw_weight * item.reliability * recency_factor
        {item.type, effective_weight}
      end)

    # Sum weights
    total_score =
      weighted_items
      |> Enum.map(fn {_type, weight} -> weight end)
      |> Enum.sum()

    total_absolute_weight =
      weighted_items
      |> Enum.map(fn {_type, weight} -> abs(weight) end)
      |> Enum.sum()

    # Count by type
    type_counts = count_by_type(items)

    # Normalize score to 0.0-1.0 range
    # -1.0 -> 0.0, 0.0 -> 0.5, 1.0 -> 1.0
    normalized = (total_score + 1.0) / 2.0

    # Determine confidence based on evidence volume and agreement
    confidence = determine_confidence(total_absolute_weight, type_counts)

    %{
      score: Float.round(total_score, 4),
      normalized_score: Float.round(normalized, 4),
      confidence: confidence,
      supporting: Map.get(type_counts, :supporting, 0),
      weakening: Map.get(type_counts, :weakening, 0),
      neutral: Map.get(type_counts, :neutral, 0),
      total_weight: Float.round(total_absolute_weight, 4)
    }
  end

  @doc """
  Counts supporting evidence items in an accumulator.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Integer count of supporting evidence items.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "y", source: :b})
      iex> Evidence.supporting_count(acc)
      2
  """
  @spec supporting_count(t()) :: non_neg_integer()
  def supporting_count(%__MODULE__{evidence_items: items}) do
    Enum.count(items, fn item -> item.type == :supporting end)
  end

  @doc """
  Counts weakening evidence items in an accumulator.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Integer count of weakening evidence items.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{content: "x", source: :a})
      iex> Evidence.weakening_count(acc)
      1
  """
  @spec weakening_count(t()) :: non_neg_integer()
  def weakening_count(%__MODULE__{evidence_items: items}) do
    Enum.count(items, fn item -> item.type == :weakening end)
  end

  @doc """
  Counts neutral evidence items in an accumulator.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Integer count of neutral evidence items.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :neutral, %{content: "x", source: :a})
      iex> Evidence.neutral_count(acc)
      1
  """
  @spec neutral_count(t()) :: non_neg_integer()
  def neutral_count(%__MODULE__{evidence_items: items}) do
    Enum.count(items, fn item -> item.type == :neutral end)
  end

  @doc """
  Calculates the net evidence score (supporting - weakening).

  This is a simplified view of the evidence balance, using raw counts
  rather than weighted scores. For weighted analysis, use `aggregate/1`.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Integer representing net evidence (positive = more supporting).

  ## Examples

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "a", source: :x})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "b", source: :y})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{content: "c", source: :z})
      iex> Evidence.net_evidence(acc)
      1

      iex> {:ok, acc} = Evidence.new()
      iex> Evidence.net_evidence(acc)
      0
  """
  @spec net_evidence(t()) :: integer()
  def net_evidence(accumulator) do
    supporting_count(accumulator) - weakening_count(accumulator)
  end

  @doc """
  Returns the total count of all evidence items.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Integer count of all evidence items.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{content: "y", source: :b})
      iex> Evidence.total_count(acc)
      2
  """
  @spec total_count(t()) :: non_neg_integer()
  def total_count(%__MODULE__{evidence_items: items}) do
    length(items)
  end

  @doc """
  Calculates the weighted net score with time decay and reliability.

  Unlike `net_evidence/1` which uses simple counts, this function
  applies full weighting including source reliability and time decay.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  Float representing weighted net score (-1.0 to 1.0).

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a, reliability: 0.9})
      iex> weighted = Evidence.weighted_net(acc)
      iex> weighted > 0
      true
  """
  @spec weighted_net(t()) :: float()
  def weighted_net(accumulator) do
    aggregate(accumulator).score
  end

  @doc """
  Filters evidence items by type.

  ## Parameters

  - `accumulator` - The evidence accumulator
  - `type` - Evidence type to filter by

  ## Returns

  List of evidence items matching the specified type.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :weakening, %{content: "y", source: :b})
      iex> supporting = Evidence.filter_by_type(acc, :supporting)
      iex> length(supporting)
      1
  """
  @spec filter_by_type(t(), evidence_type()) :: [evidence_item()]
  def filter_by_type(%__MODULE__{evidence_items: items}, type) do
    Enum.filter(items, fn item -> item.type == type end)
  end

  @doc """
  Filters evidence items by source.

  ## Parameters

  - `accumulator` - The evidence accumulator
  - `source` - Source identifier to filter by

  ## Returns

  List of evidence items from the specified source.

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :blockchain})
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "y", source: :user_report})
      iex> blockchain_evidence = Evidence.filter_by_source(acc, :blockchain)
      iex> length(blockchain_evidence)
      1
  """
  @spec filter_by_source(t(), atom() | String.t()) :: [evidence_item()]
  def filter_by_source(%__MODULE__{evidence_items: items}, source) do
    Enum.filter(items, fn item -> item.source == source end)
  end

  @doc """
  Checks if the accumulator has sufficient evidence for analysis.

  Implements Axiom 1 (Signal Plurality) by requiring at least 2 pieces
  of evidence before meaningful analysis can occur.

  ## Parameters

  - `accumulator` - The evidence accumulator

  ## Returns

  - `true` if at least 2 evidence items exist
  - `false` otherwise

  ## Example

      iex> {:ok, acc} = Evidence.new()
      iex> Evidence.sufficient?(acc)
      false
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "x", source: :a})
      iex> Evidence.sufficient?(acc)
      false
      iex> {:ok, acc} = Evidence.add_evidence(acc, :supporting, %{content: "y", source: :b})
      iex> Evidence.sufficient?(acc)
      true
  """
  @spec sufficient?(t()) :: boolean()
  def sufficient?(%__MODULE__{evidence_items: items}) do
    length(items) >= 2
  end

  # ===========================================================================
  # Private: Validation Functions
  # ===========================================================================

  defp validate_type(type) when type in @evidence_types, do: :ok
  defp validate_type(_type), do: {:error, :invalid_type}

  defp validate_content(%{content: content}) when not is_nil(content), do: :ok
  defp validate_content(_), do: {:error, :content_required}

  defp validate_source(%{source: source}) when not is_nil(source), do: :ok
  defp validate_source(_), do: {:error, :source_required}

  defp validate_reliability(%{reliability: r}) when is_number(r) and r >= 0.0 and r <= 1.0 do
    :ok
  end

  defp validate_reliability(%{reliability: _}), do: {:error, :invalid_reliability}
  # No reliability specified - will use default
  defp validate_reliability(_), do: :ok

  # ===========================================================================
  # Private: Evidence Item Construction
  # ===========================================================================

  defp build_evidence_item(type, evidence) do
    now = DateTime.utc_now()

    %{
      id: generate_evidence_id(),
      type: type,
      content: Map.fetch!(evidence, :content),
      source: Map.fetch!(evidence, :source),
      reliability: Map.get(evidence, :reliability, @default_reliability),
      raw_weight: type_to_weight(type),
      timestamp: Map.get(evidence, :timestamp, now),
      metadata: Map.get(evidence, :metadata, %{})
    }
  end

  defp type_to_weight(:supporting), do: 1.0
  defp type_to_weight(:weakening), do: -1.0
  defp type_to_weight(:neutral), do: 0.0

  # ===========================================================================
  # Private: Time Decay Calculation
  # ===========================================================================

  # Calculates recency factor using exponential decay
  # Factor = 0.5 ^ (days_elapsed / half_life)
  defp calculate_recency_factor(evidence_timestamp, current_time) do
    days_elapsed = DateTime.diff(current_time, evidence_timestamp, :second) / 86_400.0
    decay = :math.pow(0.5, days_elapsed / @decay_half_life_days)
    max(decay, @min_weight_threshold)
  end

  # ===========================================================================
  # Private: Aggregation Helpers
  # ===========================================================================

  defp count_by_type(items) do
    Enum.reduce(items, %{supporting: 0, weakening: 0, neutral: 0}, fn item, counts ->
      Map.update(counts, item.type, 1, &(&1 + 1))
    end)
  end

  defp determine_confidence(total_weight, type_counts) do
    total_items =
      Map.get(type_counts, :supporting, 0) +
        Map.get(type_counts, :weakening, 0) +
        Map.get(type_counts, :neutral, 0)

    supporting = Map.get(type_counts, :supporting, 0)
    weakening = Map.get(type_counts, :weakening, 0)

    # Agreement ratio: how dominant is one side?
    agreement_ratio =
      if total_items > 0 do
        max(supporting, weakening) / total_items
      else
        0.0
      end

    cond do
      # High confidence: substantial evidence with strong agreement
      total_weight >= 2.0 and agreement_ratio >= 0.7 -> :high
      # Medium confidence: some evidence or moderate agreement
      total_weight >= 1.0 or agreement_ratio >= 0.5 -> :medium
      # Low confidence: insufficient or conflicting evidence
      true -> :low
    end
  end

  # ===========================================================================
  # Private: ID Generation
  # ===========================================================================

  defp generate_accumulator_id do
    "evacc-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_evidence_id do
    "ev-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
