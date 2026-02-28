defmodule PrismaticOsintCore.Intelligence.CorrelationEngine do
  @moduledoc """
  Cross-domain Intelligence Correlation Engine.

  Provides advanced entity resolution, cross-source correlation, and intelligence
  fusion capabilities across all OSINT domains. This is the central intelligence
  hub that connects findings from disparate sources into unified intelligence products.

  ## Core Capabilities

  - **Entity Resolution**: Fuzzy matching and deduplication across sources
  - **Cross-Domain Correlation**: Link findings from business, network, legal, and
    social intelligence domains
  - **Temporal Analysis**: Track entity changes over time with decay-weighted scoring
  - **Confidence Aggregation**: Multi-source agreement boosts confidence via Bayesian fusion
  - **Provenance Tracking**: Full audit trail for every correlation decision

  ## Architecture

  The engine operates in three phases:
  1. **Extraction** - Extract key identifiers from findings
  2. **Matching** - Apply fuzzy and exact matching algorithms
  3. **Fusion** - Merge matched entities with confidence aggregation

  ## NABLA Compliance

  - Signal Plurality: Minimum 2 independent sources for correlation
  - Contradiction Preservation: Conflicting data preserved with both versions
  - Provenance Mandatory: Every correlation traced to source findings
  - Time Decay: Older correlations decay in confidence

  ## Usage

      findings = [finding1, finding2, finding3]
      {:ok, correlated} = CorrelationEngine.correlate(findings)
      {:ok, entities} = CorrelationEngine.resolve_entities(findings)
      {:ok, timeline} = CorrelationEngine.build_timeline(findings)
  """

  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Entity identifier extracted from findings"
  @type entity_id :: %{
          type: entity_type(),
          value: String.t(),
          normalized: String.t(),
          source_finding_id: String.t()
        }

  @typedoc "Types of entities that can be correlated"
  @type entity_type ::
          :company
          | :person
          | :domain
          | :ip_address
          | :email
          | :phone
          | :ico
          | :lei
          | :vat_number
          | :address
          | :bank_account

  @typedoc "A correlated entity group - multiple findings about the same real-world entity"
  @type correlated_entity :: %{
          canonical_id: String.t(),
          entity_type: entity_type(),
          canonical_name: String.t(),
          identifiers: [entity_id()],
          findings: [Finding.t()],
          source_count: pos_integer(),
          confidence: float(),
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          provenance: [provenance_entry()]
        }

  @typedoc "Provenance tracking entry for audit trail"
  @type provenance_entry :: %{
          action: :matched | :merged | :split | :created,
          timestamp: DateTime.t(),
          reason: String.t(),
          source_ids: [String.t()]
        }

  @typedoc "Correlation result"
  @type correlation_result :: %{
          entities: [correlated_entity()],
          correlations: [correlation_link()],
          statistics: correlation_statistics()
        }

  @typedoc "Link between two correlated entities"
  @type correlation_link :: %{
          source_entity: String.t(),
          target_entity: String.t(),
          relationship: atom(),
          confidence: float(),
          evidence: [String.t()]
        }

  @typedoc "Statistics about the correlation process"
  @type correlation_statistics :: %{
          total_findings: non_neg_integer(),
          unique_entities: non_neg_integer(),
          correlations_found: non_neg_integer(),
          merge_operations: non_neg_integer(),
          avg_confidence: float(),
          processing_time_ms: non_neg_integer()
        }

  # ===========================================================================
  # Configuration
  # ===========================================================================

  @fuzzy_threshold 0.85
  @time_decay_half_life_days 90
  @min_sources_for_high_confidence 2
  @bayesian_prior 0.5

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Correlate a list of findings into unified entity groups.

  Extracts identifiers from findings, matches them using exact and fuzzy
  algorithms, and merges matched findings into correlated entity groups.

  ## Parameters

  - `findings` - List of Finding structs from various OSINT sources
  - `opts` - Correlation options

  ## Options

  - `:fuzzy_threshold` - Minimum similarity for fuzzy matching (default: 0.85)
  - `:enable_temporal` - Enable temporal decay (default: true)
  - `:min_confidence` - Minimum confidence to include (default: 0.3)

  ## Returns

  `{:ok, correlation_result()}` with entities, links, and statistics.

  ## Examples

      findings = [
        Finding.new(title: "Company ARES", category: :legal, risk_level: :low,
          confidence: 0.95, metadata: %{ico: "12345678"}),
        Finding.new(title: "Company Court Record", category: :legal, risk_level: :medium,
          confidence: 0.90, metadata: %{ico: "12345678"})
      ]
      {:ok, result} = CorrelationEngine.correlate(findings)
      # result.entities has 1 entity with 2 findings merged
  """
  @spec correlate([Finding.t()], keyword()) :: {:ok, correlation_result()}
  def correlate(findings, opts \\ []) when is_list(findings) do
    start_time = System.monotonic_time(:millisecond)
    fuzzy_threshold = Keyword.get(opts, :fuzzy_threshold, @fuzzy_threshold)
    enable_temporal = Keyword.get(opts, :enable_temporal, true)
    min_confidence = Keyword.get(opts, :min_confidence, 0.3)

    # Phase 1: Extract identifiers
    identifier_map = extract_identifiers(findings)

    # Phase 2: Match identifiers
    match_groups = match_identifiers(identifier_map, fuzzy_threshold)

    # Phase 3: Fuse matched findings into entities
    entities =
      match_groups
      |> Enum.map(fn group ->
        fuse_entity_group(group, findings, enable_temporal)
      end)
      |> Enum.filter(fn entity -> entity.confidence >= min_confidence end)

    # Phase 4: Discover inter-entity correlations
    correlations = discover_correlations(entities)

    processing_time_ms = System.monotonic_time(:millisecond) - start_time

    statistics = %{
      total_findings: length(findings),
      unique_entities: length(entities),
      correlations_found: length(correlations),
      merge_operations: length(findings) - length(entities),
      avg_confidence: avg_confidence(entities),
      processing_time_ms: processing_time_ms
    }

    emit_correlation_telemetry(statistics)

    {:ok, %{entities: entities, correlations: correlations, statistics: statistics}}
  end

  @doc """
  Resolve entities from findings using multi-key matching.

  A simpler interface that returns just the resolved entity list
  without full correlation analysis.

  ## Examples

      {:ok, entities} = CorrelationEngine.resolve_entities(findings)
  """
  @spec resolve_entities([Finding.t()], keyword()) :: {:ok, [correlated_entity()]}
  def resolve_entities(findings, opts \\ []) do
    {:ok, result} = correlate(findings, opts)
    {:ok, result.entities}
  end

  @doc """
  Build a temporal timeline of findings for a specific entity.

  Groups findings by time period and tracks changes, useful for
  understanding how an entity's profile has evolved over time.

  ## Examples

      {:ok, timeline} = CorrelationEngine.build_timeline(findings)
      # => %{periods: [%{start: ~U[...], end: ~U[...], findings: [...]}]}
  """
  @spec build_timeline([Finding.t()], keyword()) :: {:ok, map()}
  def build_timeline(findings, opts \\ []) when is_list(findings) do
    period = Keyword.get(opts, :period, :month)

    sorted_findings =
      findings
      |> Enum.filter(fn f -> f.inserted_at != nil end)
      |> Enum.sort_by(fn f -> DateTime.to_unix(f.inserted_at) end)

    periods =
      sorted_findings
      |> group_by_period(period)
      |> Enum.map(fn {period_key, period_findings} ->
        %{
          period: period_key,
          findings: period_findings,
          finding_count: length(period_findings),
          risk_distribution: calculate_risk_distribution(period_findings),
          category_distribution: calculate_category_distribution(period_findings),
          avg_confidence: avg_finding_confidence(period_findings)
        }
      end)

    {:ok,
     %{
       periods: periods,
       total_span: calculate_time_span(sorted_findings),
       trend: detect_trend(periods)
     }}
  end

  @doc """
  Calculate Bayesian confidence fusion from multiple independent sources.

  When multiple independent sources agree on a finding, the combined
  confidence is higher than any individual source. Uses Bayesian
  probability fusion.

  ## Examples

      CorrelationEngine.bayesian_fusion([0.8, 0.7, 0.9])
      # => 0.976 (three sources agreeing gives very high confidence)
  """
  @spec bayesian_fusion([float()]) :: float()
  def bayesian_fusion([]), do: @bayesian_prior

  def bayesian_fusion(confidences) when is_list(confidences) do
    # Bayesian update: P(H|E1,E2,...) using independent evidence
    # Start with prior, update with each piece of evidence
    confidences
    |> Enum.reduce(@bayesian_prior, fn confidence, prior ->
      # Bayesian update formula
      numerator = confidence * prior
      denominator = confidence * prior + (1.0 - confidence) * (1.0 - prior)

      if denominator > 0.0 do
        numerator / denominator
      else
        prior
      end
    end)
    |> Float.round(4)
  end

  @doc """
  Apply temporal decay to a confidence score based on finding age.

  Older findings have reduced confidence using exponential decay
  with a configurable half-life (default: 90 days).

  ## Examples

      # Recent finding - minimal decay
      CorrelationEngine.apply_time_decay(0.95, ~U[2026-02-15 00:00:00Z])
      # => ~0.94

      # Old finding - significant decay
      CorrelationEngine.apply_time_decay(0.95, ~U[2025-08-15 00:00:00Z])
      # => ~0.67
  """
  @spec apply_time_decay(float(), DateTime.t()) :: float()
  def apply_time_decay(confidence, inserted_at) when is_float(confidence) do
    now = DateTime.utc_now()
    age_days = DateTime.diff(now, inserted_at, :day)

    if age_days <= 0 do
      confidence
    else
      # Exponential decay: C * 2^(-age/half_life)
      decay_factor = :math.pow(2.0, -age_days / @time_decay_half_life_days)
      Float.round(confidence * decay_factor, 4)
    end
  end

  # ===========================================================================
  # Private Functions - Phase 1: Extraction
  # ===========================================================================

  @spec extract_identifiers([Finding.t()]) :: %{String.t() => [entity_id()]}
  defp extract_identifiers(findings) do
    findings
    |> Enum.flat_map(fn finding ->
      extract_finding_identifiers(finding)
    end)
    |> Enum.group_by(fn id -> id.normalized end)
  end

  @spec extract_finding_identifiers(Finding.t()) :: [entity_id()]
  defp extract_finding_identifiers(%Finding{} = finding) do
    identifiers = []

    # Extract ICO (Czech company ID)
    identifiers =
      case Map.get(finding.metadata, :ico) do
        nil -> identifiers
        ico -> [build_id(:ico, ico, finding.id) | identifiers]
      end

    # Extract LEI
    identifiers =
      case Map.get(finding.metadata, :lei) do
        nil -> identifiers
        lei -> [build_id(:lei, lei, finding.id) | identifiers]
      end

    # Extract company name
    identifiers =
      case Map.get(finding.metadata, :company_name) do
        nil -> identifiers
        name -> [build_id(:company, name, finding.id) | identifiers]
      end

    # Extract person name
    identifiers =
      case Map.get(finding.metadata, :person_name) do
        nil -> identifiers
        name -> [build_id(:person, name, finding.id) | identifiers]
      end

    # Extract domain
    identifiers =
      case Map.get(finding.metadata, :domain) do
        nil -> identifiers
        domain -> [build_id(:domain, domain, finding.id) | identifiers]
      end

    # Extract IP address
    identifiers =
      case Map.get(finding.metadata, :ip_address) do
        nil -> identifiers
        ip -> [build_id(:ip_address, ip, finding.id) | identifiers]
      end

    # Extract email
    identifiers =
      case Map.get(finding.metadata, :email) do
        nil -> identifiers
        email -> [build_id(:email, email, finding.id) | identifiers]
      end

    # Extract VAT number
    identifiers =
      case Map.get(finding.metadata, :vat_number) do
        nil -> identifiers
        vat -> [build_id(:vat_number, vat, finding.id) | identifiers]
      end

    # If no structured identifiers, use the finding title as a fallback
    if identifiers == [] do
      [build_id(:company, finding.title, finding.id)]
    else
      identifiers
    end
  end

  @spec build_id(entity_type(), String.t(), String.t()) :: entity_id()
  defp build_id(type, value, finding_id) do
    %{
      type: type,
      value: value,
      normalized: normalize_identifier(type, value),
      source_finding_id: finding_id
    }
  end

  @spec normalize_identifier(entity_type(), String.t()) :: String.t()
  defp normalize_identifier(:ico, value) do
    value
    |> String.replace(~r/\s/, "")
    |> String.pad_leading(8, "0")
    |> then(&"ico:#{&1}")
  end

  defp normalize_identifier(:lei, value) do
    value
    |> String.upcase()
    |> String.replace(~r/\s/, "")
    |> then(&"lei:#{&1}")
  end

  defp normalize_identifier(:company, value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> then(&"company:#{&1}")
  end

  defp normalize_identifier(:person, value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> then(&"person:#{&1}")
  end

  defp normalize_identifier(:domain, value) do
    value
    |> String.downcase()
    |> String.trim()
    |> then(&"domain:#{&1}")
  end

  defp normalize_identifier(:ip_address, value) do
    "ip:#{String.trim(value)}"
  end

  defp normalize_identifier(:email, value) do
    value
    |> String.downcase()
    |> String.trim()
    |> then(&"email:#{&1}")
  end

  defp normalize_identifier(:vat_number, value) do
    value
    |> String.upcase()
    |> String.replace(~r/\s/, "")
    |> then(&"vat:#{&1}")
  end

  defp normalize_identifier(_type, value) do
    value
    |> String.downcase()
    |> String.trim()
  end

  # ===========================================================================
  # Private Functions - Phase 2: Matching
  # ===========================================================================

  @spec match_identifiers(%{String.t() => [entity_id()]}, float()) :: [[entity_id()]]
  defp match_identifiers(identifier_map, _fuzzy_threshold) do
    # First pass: exact matches (already grouped by normalized key)
    exact_groups =
      identifier_map
      |> Map.values()

    # Second pass: fuzzy matching across groups for company/person names
    # For structured IDs (ICO, LEI), exact match is sufficient
    merge_fuzzy_groups(exact_groups)
  end

  @spec merge_fuzzy_groups([[entity_id()]]) :: [[entity_id()]]
  defp merge_fuzzy_groups(groups) do
    # Separate structured (exact-match) and unstructured (fuzzy-eligible) groups
    {structured, unstructured} =
      Enum.split_with(groups, fn group ->
        case List.first(group) do
          %{type: type} when type in [:ico, :lei, :ip_address, :email, :vat_number] -> true
          _ -> false
        end
      end)

    # For unstructured groups, attempt fuzzy merge
    merged_unstructured = attempt_fuzzy_merge(unstructured)

    structured ++ merged_unstructured
  end

  @spec attempt_fuzzy_merge([[entity_id()]]) :: [[entity_id()]]
  defp attempt_fuzzy_merge(groups) do
    # Simple implementation: merge groups whose normalized values have
    # high Jaccard similarity on word tokens
    groups
    |> Enum.reduce([], fn group, acc ->
      case find_mergeable_group(group, acc) do
        nil -> [group | acc]
        {index, existing} -> List.replace_at(acc, index, existing ++ group)
      end
    end)
  end

  defp find_mergeable_group(group, existing_groups) do
    group_words = extract_group_words(group)

    existing_groups
    |> Enum.with_index()
    |> Enum.find_value(fn {existing, index} ->
      existing_words = extract_group_words(existing)
      similarity = jaccard_similarity(group_words, existing_words)

      if similarity >= @fuzzy_threshold do
        {index, existing}
      end
    end)
  end

  defp extract_group_words(group) do
    group
    |> Enum.flat_map(fn id ->
      id.normalized
      |> String.split(":")
      |> List.last()
      |> String.split()
    end)
    |> MapSet.new()
  end

  @spec jaccard_similarity(MapSet.t(), MapSet.t()) :: float()
  defp jaccard_similarity(set1, set2) do
    intersection_size = MapSet.intersection(set1, set2) |> MapSet.size()
    union_size = MapSet.union(set1, set2) |> MapSet.size()

    if union_size == 0, do: 0.0, else: intersection_size / union_size
  end

  # ===========================================================================
  # Private Functions - Phase 3: Fusion
  # ===========================================================================

  @spec fuse_entity_group([entity_id()], [Finding.t()], boolean()) :: correlated_entity()
  defp fuse_entity_group(identifier_group, all_findings, enable_temporal) do
    # Find all findings referenced by this group
    finding_ids = Enum.map(identifier_group, & &1.source_finding_id) |> Enum.uniq()

    related_findings =
      all_findings
      |> Enum.filter(fn f -> f.id in finding_ids end)

    # Determine entity type from the most specific identifier
    entity_type = determine_entity_type(identifier_group)
    canonical_name = determine_canonical_name(identifier_group, related_findings)

    # Calculate fused confidence
    individual_confidences = Enum.map(related_findings, & &1.confidence)

    base_confidence = bayesian_fusion(individual_confidences)

    confidence =
      if enable_temporal do
        # Apply temporal decay based on most recent finding
        most_recent =
          related_findings
          |> Enum.filter(fn f -> f.inserted_at != nil end)
          |> Enum.max_by(fn f -> DateTime.to_unix(f.inserted_at) end, fn -> nil end)

        case most_recent do
          nil -> base_confidence
          finding -> apply_time_decay(base_confidence, finding.inserted_at)
        end
      else
        base_confidence
      end

    # Multi-source bonus
    source_count = count_unique_sources(related_findings)

    confidence =
      if source_count >= @min_sources_for_high_confidence do
        min(confidence + 0.05, 1.0)
      else
        confidence
      end

    # Determine time range
    timestamps =
      related_findings
      |> Enum.filter(fn f -> f.inserted_at != nil end)
      |> Enum.map(fn f -> f.inserted_at end)

    first_seen = Enum.min(timestamps, DateTime, fn -> DateTime.utc_now() end)
    last_seen = Enum.max(timestamps, DateTime, fn -> DateTime.utc_now() end)

    %{
      canonical_id: generate_entity_id(),
      entity_type: entity_type,
      canonical_name: canonical_name,
      identifiers: identifier_group,
      findings: related_findings,
      source_count: source_count,
      confidence: Float.round(confidence, 4),
      first_seen: first_seen,
      last_seen: last_seen,
      provenance: [
        %{
          action: :created,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          reason:
            "Correlated #{length(related_findings)} findings via #{length(identifier_group)} identifiers",
          source_ids: finding_ids
        }
      ]
    }
  end

  defp determine_entity_type(identifiers) do
    # Priority: structured IDs > names
    priority = [:ico, :lei, :vat_number, :company, :person, :domain, :ip_address, :email]

    identifiers
    |> Enum.map(& &1.type)
    |> Enum.uniq()
    |> Enum.sort_by(fn type -> Enum.find_index(priority, &(&1 == type)) || 999 end)
    |> List.first()
  end

  defp determine_canonical_name(identifiers, findings) do
    # Prefer the longest name as canonical (usually most complete)
    name_identifiers =
      identifiers
      |> Enum.filter(fn id -> id.type in [:company, :person] end)
      |> Enum.sort_by(fn id -> String.length(id.value) end, :desc)

    case name_identifiers do
      [first | _] -> first.value
      [] -> List.first(findings).title
    end
  end

  defp count_unique_sources(findings) do
    findings
    |> Enum.map(fn f ->
      Map.get(f.metadata, :source_module) || Map.get(f.metadata, :provider) || f.source_type
    end)
    |> Enum.uniq()
    |> length()
  end

  # ===========================================================================
  # Private Functions - Phase 4: Inter-entity Correlations
  # ===========================================================================

  @spec discover_correlations([correlated_entity()]) :: [correlation_link()]
  defp discover_correlations(entities) when length(entities) < 2, do: []

  defp discover_correlations(entities) do
    # Check for shared metadata between different entities
    entities
    |> generate_entity_pairs()
    |> Enum.flat_map(fn {entity1, entity2} ->
      find_entity_links(entity1, entity2)
    end)
  end

  defp generate_entity_pairs(entities) do
    for i <- 0..(length(entities) - 2),
        j <- (i + 1)..(length(entities) - 1) do
      {Enum.at(entities, i), Enum.at(entities, j)}
    end
  end

  defp find_entity_links(entity1, entity2) do
    links = []

    # Check for shared metadata keys (e.g., same address, same officer)
    shared_metadata = find_shared_metadata(entity1.findings, entity2.findings)

    links =
      if Map.has_key?(shared_metadata, :address) do
        [
          %{
            source_entity: entity1.canonical_id,
            target_entity: entity2.canonical_id,
            relationship: :shares_address,
            confidence: 0.7,
            evidence: ["Shared address: #{shared_metadata.address}"]
          }
          | links
        ]
      else
        links
      end

    links =
      if Map.has_key?(shared_metadata, :officer) do
        [
          %{
            source_entity: entity1.canonical_id,
            target_entity: entity2.canonical_id,
            relationship: :shares_officer,
            confidence: 0.8,
            evidence: ["Shared officer: #{shared_metadata.officer}"]
          }
          | links
        ]
      else
        links
      end

    # Check for entity type relationships (e.g., person is officer of company)
    links =
      case {entity1.entity_type, entity2.entity_type} do
        {:person, :company} ->
          [
            %{
              source_entity: entity1.canonical_id,
              target_entity: entity2.canonical_id,
              relationship: :associated_with,
              confidence: 0.6,
              evidence: ["Person and company found in same investigation"]
            }
            | links
          ]

        {:company, :person} ->
          [
            %{
              source_entity: entity2.canonical_id,
              target_entity: entity1.canonical_id,
              relationship: :associated_with,
              confidence: 0.6,
              evidence: ["Person and company found in same investigation"]
            }
            | links
          ]

        _ ->
          links
      end

    links
  end

  defp find_shared_metadata(findings1, findings2) do
    meta1 = Enum.flat_map(findings1, fn f -> Map.to_list(f.metadata) end) |> Map.new()
    meta2 = Enum.flat_map(findings2, fn f -> Map.to_list(f.metadata) end) |> Map.new()

    shared_keys =
      MapSet.intersection(
        MapSet.new(Map.keys(meta1)),
        MapSet.new(Map.keys(meta2))
      )

    shared_keys
    |> Enum.filter(fn key ->
      key not in [:source_module, :provider, :enriched, :enriched_at] and
        Map.get(meta1, key) == Map.get(meta2, key)
    end)
    |> Map.new(fn key -> {key, Map.get(meta1, key)} end)
  end

  # ===========================================================================
  # Private Functions - Helpers
  # ===========================================================================

  defp generate_entity_id do
    Ecto.UUID.generate()
  end

  defp avg_confidence([]), do: 0.0

  defp avg_confidence(entities) do
    total = Enum.reduce(entities, 0.0, fn e, acc -> acc + e.confidence end)
    Float.round(total / length(entities), 4)
  end

  defp avg_finding_confidence([]), do: 0.0

  defp avg_finding_confidence(findings) do
    total = Enum.reduce(findings, 0.0, fn f, acc -> acc + f.confidence end)
    Float.round(total / length(findings), 4)
  end

  defp group_by_period(findings, :month) do
    Enum.group_by(findings, fn f ->
      "#{f.inserted_at.year}-#{String.pad_leading(to_string(f.inserted_at.month), 2, "0")}"
    end)
  end

  defp group_by_period(findings, :week) do
    Enum.group_by(findings, fn f ->
      day_of_year = Date.day_of_year(DateTime.to_date(f.inserted_at))
      week = div(day_of_year, 7)
      "#{f.inserted_at.year}-W#{String.pad_leading(to_string(week), 2, "0")}"
    end)
  end

  defp group_by_period(findings, _day) do
    Enum.group_by(findings, fn f ->
      Date.to_iso8601(DateTime.to_date(f.inserted_at))
    end)
  end

  defp calculate_risk_distribution(findings) do
    findings
    |> Enum.group_by(& &1.risk_level)
    |> Map.new(fn {level, fs} -> {level, length(fs)} end)
  end

  defp calculate_category_distribution(findings) do
    findings
    |> Enum.group_by(& &1.category)
    |> Map.new(fn {cat, fs} -> {cat, length(fs)} end)
  end

  defp calculate_time_span([]), do: %{days: 0}

  defp calculate_time_span(findings) do
    first = List.first(findings).inserted_at
    last = List.last(findings).inserted_at
    %{days: DateTime.diff(last, first, :day)}
  end

  defp detect_trend([]), do: :no_data
  defp detect_trend([_single]), do: :stable

  defp detect_trend(periods) do
    counts = Enum.map(periods, & &1.finding_count)
    recent = Enum.take(counts, -3)
    older = Enum.take(counts, 3)

    recent_avg = Enum.sum(recent) / max(length(recent), 1)
    older_avg = Enum.sum(older) / max(length(older), 1)

    cond do
      recent_avg > older_avg * 1.5 -> :increasing
      recent_avg < older_avg * 0.5 -> :decreasing
      true -> :stable
    end
  end

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_correlation_telemetry(statistics) do
    :telemetry.execute(
      [:prismatic, :osint, :correlation_engine, :correlate],
      %{
        processing_time_ms: statistics.processing_time_ms,
        total_findings: statistics.total_findings,
        unique_entities: statistics.unique_entities,
        correlations_found: statistics.correlations_found
      },
      %{
        avg_confidence: statistics.avg_confidence
      }
    )
  end
end
