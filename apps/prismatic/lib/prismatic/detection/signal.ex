defmodule Prismatic.Detection.Signal do
  @moduledoc """
  Canonical DetectionResult/Signal struct for OSINT detection engine.

  This is the standardized signal format that enables uniform detection across
  all OSINT investigation types (email, domain, IP, phone, etc.).

  ## Architecture

  Signals represent detection events from the Detection Engine, providing:

  - **Standardized scoring** - 0.0-1.0 confidence range
  - **Categorical classification** - Threat, anomaly, pattern, correlation, indicator
  - **Severity levels** - Low, medium, high, critical
  - **Evidence tracking** - Multiple evidence items with sources
  - **Metadata extensibility** - Domain-specific data in flexible map

  ## Integration

  Signals integrate with SessionContext via `detection_state` JSONB field:

  ```elixir
  # Add signal to investigation session
  {:ok, ctx} = SessionContext.add_signal(ctx, Signal.to_map(signal))

  # Query signals from detection_state
  signals = ctx.detection_state["signals"]
  ```

  ## Signal Types

  **Category Types**:
  - `:threat` - Active security threats (breach, malware, phishing)
  - `:anomaly` - Unusual patterns requiring investigation
  - `:pattern` - Behavioral patterns (e.g., access patterns)
  - `:correlation` - Relationships between entities
  - `:indicator` - Intelligence indicators (IOC)

  **Severity Levels**:
  - `:low` - Informational, no immediate action
  - `:medium` - Monitor, potential concern
  - `:high` - Investigate, likely threat
  - `:critical` - Immediate action required

  ## Usage Examples

      # Create breach detection signal
      signal = Signal.new(
        score: 0.95,
        category: :threat,
        severity: :critical,
        labels: [:breach, :email, :haveibeenpwned],
        source: "haveibeenpwned_api",
        evidence: [
          %{
            type: "breach",
            name: "LinkedIn 2021",
            records_exposed: 700_000_000,
            data_classes: ["emails", "passwords", "names"]
          }
        ],
        metadata: %{
          email: "user@example.com",
          breach_date: "2021-06-22",
          verified: true
        }
      )

      # Create anomaly detection signal
      signal = Signal.new(
        score: 0.72,
        category: :anomaly,
        severity: :medium,
        labels: [:dns, :subdomain, :unusual_pattern],
        source: "dns_analyzer",
        evidence: [
          %{
            type: "dns_record",
            record_type: "A",
            subdomain: "suspicious-login.example.com",
            ip: "192.0.2.1",
            created_recently: true
          }
        ]
      )

      # Validate signal
      case Signal.validate(signal) do
        {:ok, signal} -> # Signal is valid
        {:error, reason} -> # Validation failed
      end

  ## Evidence Structure

  Evidence items should be maps with at minimum:
  - `type` - Evidence type (string or atom)
  - Additional domain-specific fields

  Example evidence types:
  - Breach: `type`, `name`, `records_exposed`, `data_classes`
  - DNS: `type`, `record_type`, `ip`, `subdomain`
  - Registry: `type`, `source`, `entity_name`, `registration_date`
  - Reputation: `type`, `score`, `reputation_source`, `reason`

  ## Type Safety

  All struct fields are validated:
  - Score must be float between 0.0 and 1.0
  - Category must be valid category type
  - Severity must be valid severity level
  - Labels must be list of atoms
  - Evidence must be list of maps
  - Source must be non-empty string

  ## Performance

  - Struct creation: <1μs
  - Validation: <10μs
  - Serialization: <100μs (via Jason)
  - Storage: Efficient JSONB in PostgreSQL via SessionContext
  """

  @enforce_keys [:id, :score, :category, :severity, :source, :created_at]
  defstruct [
    :id,
    :score,
    :category,
    :severity,
    :source,
    :created_at,
    labels: [],
    evidence: [],
    metadata: %{}
  ]

  @type severity :: :low | :medium | :high | :critical
  @type category :: :threat | :anomaly | :pattern | :correlation | :indicator

  @type evidence_item :: %{
          required(:type) => String.t() | atom(),
          optional(atom()) => any()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          score: float(),
          labels: [atom()],
          category: category(),
          severity: severity(),
          evidence: [evidence_item()],
          source: String.t(),
          metadata: map(),
          created_at: DateTime.t()
        }

  @doc """
  Creates a new detection signal with required fields.

  ## Parameters

  - `:score` (required) - Confidence score between 0.0 and 1.0
  - `:category` (required) - Signal category (`:threat`, `:anomaly`, `:pattern`, `:correlation`, `:indicator`)
  - `:severity` (required) - Severity level (`:low`, `:medium`, `:high`, `:critical`)
  - `:source` (required) - Signal source identifier (e.g., "haveibeenpwned_api", "dns_analyzer")
  - `:labels` (optional) - List of atom labels for categorization
  - `:evidence` (optional) - List of evidence maps
  - `:metadata` (optional) - Additional metadata map

  ## Returns

  - `{:ok, %Signal{}}` - Valid signal struct
  - `{:error, reason}` - Validation error

  ## Examples

      iex> Signal.new(score: 0.95, category: :threat, severity: :high, source: "test")
      {:ok, %Signal{score: 0.95, category: :threat, severity: :high, source: "test"}}

      iex> Signal.new(score: 1.5, category: :threat, severity: :high, source: "test")
      {:error, "score must be between 0.0 and 1.0"}

      iex> Signal.new(score: 0.8, category: :invalid, severity: :high, source: "test")
      {:error, "invalid category: :invalid"}

  """
  @spec new(keyword()) :: {:ok, t()} | {:error, String.t()}
  def new(opts) when is_list(opts) do
    signal = %__MODULE__{
      id: Keyword.get(opts, :id, generate_id()),
      score: Keyword.fetch!(opts, :score),
      category: Keyword.fetch!(opts, :category),
      severity: Keyword.fetch!(opts, :severity),
      source: Keyword.fetch!(opts, :source),
      labels: Keyword.get(opts, :labels, []),
      evidence: Keyword.get(opts, :evidence, []),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: Keyword.get(opts, :created_at, DateTime.utc_now() |> DateTime.truncate(:second))
    }

    validate(signal)
  rescue
    KeyError -> {:error, "missing required field"}
  end

  @doc """
  Creates a new signal, raising on validation errors.

  Same as `new/1` but raises `ArgumentError` on validation failure.

  ## Examples

      iex> Signal.new!(score: 0.95, category: :threat, severity: :high, source: "test")
      %Signal{score: 0.95, category: :threat, severity: :high, source: "test"}

      iex> Signal.new!(score: 1.5, category: :threat, severity: :high, source: "test")
      ** (ArgumentError) score must be between 0.0 and 1.0

  """
  @spec new!(keyword()) :: t() | no_return()
  def new!(opts) when is_list(opts) do
    case new(opts) do
      {:ok, signal} -> signal
      {:error, reason} -> raise ArgumentError, reason
    end
  end

  @doc """
  Validates a signal struct.

  Checks:
  - Score is float between 0.0 and 1.0
  - Category is valid category type
  - Severity is valid severity level
  - Labels are all atoms
  - Evidence items are all maps with :type key
  - Source is non-empty string

  ## Examples

      iex> signal = %Signal{...}
      iex> Signal.validate(signal)
      {:ok, %Signal{...}}

      iex> invalid_signal = %Signal{score: 1.5, ...}
      iex> Signal.validate(invalid_signal)
      {:error, "score must be between 0.0 and 1.0"}

  """
  @spec validate(t()) :: {:ok, t()} | {:error, String.t()}
  def validate(%__MODULE__{} = signal) do
    with :ok <- validate_score(signal.score),
         :ok <- validate_category(signal.category),
         :ok <- validate_severity(signal.severity),
         :ok <- validate_labels(signal.labels),
         :ok <- validate_evidence(signal.evidence),
         :ok <- validate_source(signal.source) do
      {:ok, signal}
    end
  end

  @doc """
  Converts signal to map for JSON serialization or SessionContext storage.

  ## Examples

      iex> signal = Signal.new!(score: 0.95, category: :threat, severity: :high, source: "test")
      iex> Signal.to_map(signal)
      %{
        id: "...",
        score: 0.95,
        category: :threat,
        severity: :high,
        source: "test",
        labels: [],
        evidence: [],
        metadata: %{},
        created_at: ~U[2025-11-14 10:30:00Z]
      }

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = signal) do
    %{
      id: signal.id,
      score: signal.score,
      category: signal.category,
      severity: signal.severity,
      source: signal.source,
      labels: signal.labels,
      evidence: signal.evidence,
      metadata: signal.metadata,
      created_at: signal.created_at
    }
  end

  @doc """
  Converts map (e.g., from SessionContext) back to Signal struct.

  ## Examples

      iex> map = %{score: 0.95, category: :threat, severity: :high, source: "test"}
      iex> Signal.from_map(map)
      {:ok, %Signal{score: 0.95, category: :threat, severity: :high, source: "test"}}

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, String.t()}
  def from_map(map) when is_map(map) do
    # Convert string keys to atoms if needed
    normalized_map =
      map
      |> normalize_keys()
      |> normalize_types()

    new(
      id: Map.get(normalized_map, :id),
      score: Map.fetch!(normalized_map, :score),
      category: Map.fetch!(normalized_map, :category),
      severity: Map.fetch!(normalized_map, :severity),
      source: Map.fetch!(normalized_map, :source),
      labels: Map.get(normalized_map, :labels, []),
      evidence: Map.get(normalized_map, :evidence, []),
      metadata: Map.get(normalized_map, :metadata, %{}),
      created_at: Map.get(normalized_map, :created_at)
    )
  rescue
    KeyError -> {:error, "missing required field in map"}
  end

  # Private functions

  @spec generate_id() :: String.t()
  defp generate_id do
    "signal_" <> (:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower))
  end

  @spec validate_score(any()) :: :ok | {:error, String.t()}
  defp validate_score(score) when is_float(score) and score >= 0.0 and score <= 1.0, do: :ok

  defp validate_score(score) when is_integer(score),
    do: {:error, "score must be float, got integer"}

  defp validate_score(_), do: {:error, "score must be between 0.0 and 1.0"}

  @spec validate_category(any()) :: :ok | {:error, String.t()}
  defp validate_category(category)
       when category in [:threat, :anomaly, :pattern, :correlation, :indicator], do: :ok

  defp validate_category(category), do: {:error, "invalid category: #{inspect(category)}"}

  @spec validate_severity(any()) :: :ok | {:error, String.t()}
  defp validate_severity(severity) when severity in [:low, :medium, :high, :critical], do: :ok
  defp validate_severity(severity), do: {:error, "invalid severity: #{inspect(severity)}"}

  @spec validate_labels(any()) :: :ok | {:error, String.t()}
  defp validate_labels(labels) when is_list(labels) do
    if Enum.all?(labels, &is_atom/1) do
      :ok
    else
      {:error, "all labels must be atoms"}
    end
  end

  defp validate_labels(_), do: {:error, "labels must be a list"}

  @spec validate_evidence(any()) :: :ok | {:error, String.t()}
  defp validate_evidence(evidence) when is_list(evidence) do
    if Enum.all?(evidence, &valid_evidence_item?/1) do
      :ok
    else
      {:error, "all evidence items must be maps with :type key"}
    end
  end

  defp validate_evidence(_), do: {:error, "evidence must be a list"}

  @spec valid_evidence_item?(any()) :: boolean()
  defp valid_evidence_item?(item) when is_map(item) do
    Map.has_key?(item, :type) or Map.has_key?(item, "type")
  end

  defp valid_evidence_item?(_), do: false

  @spec validate_source(any()) :: :ok | {:error, String.t()}
  defp validate_source(source) when is_binary(source) and byte_size(source) > 0, do: :ok
  defp validate_source(_), do: {:error, "source must be non-empty string"}

  @spec normalize_keys(map()) :: map()
  defp normalize_keys(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        {String.to_existing_atom(key), value}

      {key, value} ->
        {key, value}
    end)
  rescue
    ArgumentError -> map
  end

  @spec normalize_types(map()) :: map()
  defp normalize_types(map) do
    map
    |> normalize_enum_field(:category, [:threat, :anomaly, :pattern, :correlation, :indicator])
    |> normalize_enum_field(:severity, [:low, :medium, :high, :critical])
    |> normalize_labels()
    |> normalize_datetime()
  end

  @spec normalize_enum_field(map(), atom(), [atom()]) :: map()
  defp normalize_enum_field(map, field, valid_values) do
    case Map.get(map, field) do
      value when is_binary(value) ->
        atom_value = String.to_existing_atom(value)

        if atom_value in valid_values do
          Map.put(map, field, atom_value)
        else
          map
        end

      _ ->
        map
    end
  rescue
    ArgumentError -> map
  end

  @spec normalize_labels(map()) :: map()
  defp normalize_labels(map) do
    case Map.get(map, :labels, []) do
      labels when is_list(labels) ->
        atom_labels =
          Enum.map(labels, fn
            label when is_binary(label) -> String.to_existing_atom(label)
            label when is_atom(label) -> label
          end)

        Map.put(map, :labels, atom_labels)

      _ ->
        map
    end
  rescue
    ArgumentError -> map
  end

  @spec normalize_datetime(map()) :: map()
  defp normalize_datetime(map) do
    case Map.get(map, :created_at) do
      datetime when is_binary(datetime) ->
        case DateTime.from_iso8601(datetime) do
          {:ok, dt, _offset} -> Map.put(map, :created_at, dt)
          _ -> map
        end

      _ ->
        map
    end
  end

  @doc """
  Correlates signals to find similar signals based on various similarity metrics.

  This function compares signals based on multiple dimensions:
  - Category similarity (exact match)
  - Label overlap (Jaccard similarity)
  - Score proximity (numerical distance)
  - Evidence type similarity
  - Metadata field overlap

  ## Parameters

  - `signals` - List of Signal structs to analyze
  - `target_signal` - Signal to find correlations for

  ## Returns

  List of correlation maps with similarity scores, sorted by correlation strength (highest first).

  Each correlation map contains:
  - `:signal` - The correlated signal
  - `:correlation_score` - Overall correlation strength (0.0-1.0)
  - `:dimensions` - Breakdown of similarity dimensions

  ## Examples

      # Find correlations for a threat signal
      target = Signal.new!(score: 0.9, category: :threat, severity: :high,
                          source: "test", labels: [:malware, :email])

      similar = Signal.new!(score: 0.85, category: :threat, severity: :high,
                           source: "test2", labels: [:malware, :phishing])

      different = Signal.new!(score: 0.3, category: :anomaly, severity: :low,
                             source: "test3", labels: [:behavior])

      correlations = Signal.correlate_signals([similar, different], target)
      # => [
      #   %{
      #     signal: similar,
      #     correlation_score: 0.82,
      #     dimensions: %{
      #       category: 1.0,      # exact match
      #       labels: 0.5,        # 1 overlap out of 2 total unique
      #       score: 0.95,        # close score proximity
      #       evidence: 0.8,      # similar evidence types
      #       metadata: 0.7       # some metadata overlap
      #     }
      #   },
      #   %{signal: different, correlation_score: 0.12, ...}
      # ]

  """
  @spec correlate_signals([t()], t()) :: [correlation()]
  def correlate_signals(signals, target_signal) when is_list(signals) do
    signals
    |> Enum.filter(fn signal -> signal.id != target_signal.id end)
    |> Enum.map(fn signal ->
      correlation_score = calculate_correlation_score(signal, target_signal)
      dimensions = calculate_correlation_dimensions(signal, target_signal)

      %{
        signal: signal,
        correlation_score: correlation_score,
        dimensions: dimensions
      }
    end)
    |> Enum.sort_by(fn correlation -> correlation.correlation_score end, :desc)
  end

  @type correlation :: %{
          signal: t(),
          correlation_score: float(),
          dimensions: %{
            category: float(),
            labels: float(),
            score: float(),
            evidence: float(),
            metadata: float()
          }
        }

  # Calculate overall correlation score as weighted average
  @spec calculate_correlation_score(t(), t()) :: float()
  defp calculate_correlation_score(signal1, signal2) do
    dimensions = calculate_correlation_dimensions(signal1, signal2)

    # Weighted average with domain-specific weights
    weights = %{
      # Category match is very important
      category: 0.3,
      # Label overlap indicates similar context
      labels: 0.25,
      # Score proximity indicates similar confidence
      score: 0.2,
      # Evidence type similarity
      evidence: 0.15,
      # Metadata overlap (least important)
      metadata: 0.1
    }

    weighted_sum =
      Enum.reduce(dimensions, 0.0, fn {dim, value}, acc ->
        acc + value * weights[dim]
      end)

    # Ensure result is between 0.0 and 1.0
    max(0.0, min(1.0, weighted_sum))
  end

  # Calculate detailed correlation dimensions
  @spec calculate_correlation_dimensions(t(), t()) :: map()
  defp calculate_correlation_dimensions(signal1, signal2) do
    %{
      category: category_similarity(signal1.category, signal2.category),
      labels: label_similarity(signal1.labels, signal2.labels),
      score: score_proximity(signal1.score, signal2.score),
      evidence: evidence_similarity(signal1.evidence, signal2.evidence),
      metadata: metadata_similarity(signal1.metadata, signal2.metadata)
    }
  end

  # Category similarity - exact match or related categories
  @spec category_similarity(category(), category()) :: float()
  defp category_similarity(cat1, cat2) when cat1 == cat2, do: 1.0

  # Related categories have partial similarity
  defp category_similarity(:threat, :indicator), do: 0.7
  defp category_similarity(:indicator, :threat), do: 0.7
  defp category_similarity(:anomaly, :pattern), do: 0.6
  defp category_similarity(:pattern, :anomaly), do: 0.6
  defp category_similarity(:correlation, :pattern), do: 0.5
  defp category_similarity(:pattern, :correlation), do: 0.5

  defp category_similarity(_, _), do: 0.0

  # Label similarity using Jaccard similarity coefficient
  @spec label_similarity([atom()], [atom()]) :: float()
  defp label_similarity([], []), do: 1.0
  defp label_similarity([], _), do: 0.0
  defp label_similarity(_, []), do: 0.0

  defp label_similarity(labels1, labels2) do
    set1 = MapSet.new(labels1)
    set2 = MapSet.new(labels2)

    intersection_size = MapSet.intersection(set1, set2) |> MapSet.size()
    union_size = MapSet.union(set1, set2) |> MapSet.size()

    if union_size == 0 do
      0.0
    else
      intersection_size / union_size
    end
  end

  # Score proximity - closer scores have higher similarity
  @spec score_proximity(float(), float()) :: float()
  defp score_proximity(score1, score2) do
    distance = abs(score1 - score2)
    # Convert distance to similarity (1.0 - normalized distance)
    max(0.0, 1.0 - distance)
  end

  # Evidence similarity based on evidence types
  @spec evidence_similarity([evidence_item()], [evidence_item()]) :: float()
  defp evidence_similarity([], []), do: 1.0
  defp evidence_similarity([], _), do: 0.0
  defp evidence_similarity(_, []), do: 0.0

  defp evidence_similarity(evidence1, evidence2) do
    types1 = extract_evidence_types(evidence1)
    types2 = extract_evidence_types(evidence2)

    label_similarity(types1, types2)
  end

  @spec extract_evidence_types([evidence_item()]) :: [atom()]
  defp extract_evidence_types(evidence) do
    evidence
    |> Enum.map(fn item ->
      case Map.get(item, :type) || Map.get(item, "type") do
        type when is_binary(type) -> String.to_existing_atom(type)
        type when is_atom(type) -> type
        _ -> :unknown
      end
    end)
    |> Enum.uniq()
  rescue
    ArgumentError -> [:unknown]
  end

  # Metadata similarity based on common keys
  @spec metadata_similarity(map(), map()) :: float()
  defp metadata_similarity(meta1, meta2) when map_size(meta1) == 0 and map_size(meta2) == 0,
    do: 1.0

  defp metadata_similarity(meta1, meta2) when map_size(meta1) == 0 or map_size(meta2) == 0,
    do: 0.0

  defp metadata_similarity(meta1, meta2) do
    keys1 = MapSet.new(Map.keys(meta1))
    keys2 = MapSet.new(Map.keys(meta2))

    intersection_size = MapSet.intersection(keys1, keys2) |> MapSet.size()
    union_size = MapSet.union(keys1, keys2) |> MapSet.size()

    if union_size == 0 do
      0.0
    else
      intersection_size / union_size
    end
  end

  @doc """
  Aggregates multiple signals for summary reporting.

  Computes comprehensive statistics across a collection of signals including:
  - Total signal count
  - Maximum and average scores
  - Category distribution
  - Severity distribution
  - Unique labels across all signals
  - Creation timestamp

  ## Parameters

  - `signals` - List of Signal structs to aggregate

  ## Returns

  Aggregation map with summary statistics

  ## Examples

      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :critical, source: "test1")
      {:ok, signal2} = Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      aggregation = Signal.aggregate_signals([signal1, signal2])
      # => %{
      #   signal_count: 2,
      #   max_score: 0.9,
      #   avg_score: 0.75,
      #   categories: %{threat: 1, anomaly: 1},
      #   severities: %{critical: 1, medium: 1},
      #   unique_labels: [...],
      #   created_at: ~U[...]
      # }

  """
  @spec aggregate_signals([t()]) :: map()
  def aggregate_signals([]) do
    %{signal_count: 0}
  end

  def aggregate_signals(signals) when is_list(signals) do
    scores = Enum.map(signals, & &1.score)
    max_score = Enum.max(scores)
    avg_score = Enum.sum(scores) / length(signals)

    categories =
      Enum.reduce(signals, %{}, fn signal, acc ->
        Map.update(acc, signal.category, 1, &(&1 + 1))
      end)

    severities =
      Enum.reduce(signals, %{}, fn signal, acc ->
        Map.update(acc, signal.severity, 1, &(&1 + 1))
      end)

    unique_labels =
      signals
      |> Enum.flat_map(& &1.labels)
      |> Enum.uniq()

    %{
      signal_count: length(signals),
      max_score: max_score,
      avg_score: avg_score,
      categories: categories,
      severities: severities,
      unique_labels: unique_labels,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Converts a list of signals to detection_state format.

  Creates a complete detection_state structure suitable for
  SessionContext.detection_state JSONB field, including signal maps
  and aggregated summary.

  ## Parameters

  - `signals` - List of Signal structs

  ## Returns

  Detection state map with signals, summary, and updated_at

  ## Examples

      {:ok, signal1} = Signal.new(score: 0.9, category: :threat, severity: :critical, source: "test1")
      {:ok, signal2} = Signal.new(score: 0.6, category: :anomaly, severity: :medium, source: "test2")

      state = Signal.to_detection_state([signal1, signal2])
      # => %{
      #   signals: [%{id: "...", score: 0.9, ...}, %{id: "...", score: 0.6, ...}],
      #   summary: %{signal_count: 2, max_score: 0.9, ...},
      #   updated_at: ~U[...]
      # }

  """
  @spec to_detection_state([t()]) :: map()
  def to_detection_state(signals) when is_list(signals) do
    signal_maps = Enum.map(signals, &to_map/1)
    summary = aggregate_signals(signals)

    %{
      signals: signal_maps,
      summary: summary,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end
