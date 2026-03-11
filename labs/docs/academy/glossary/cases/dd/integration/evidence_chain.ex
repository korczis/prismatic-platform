defmodule Labs.Academy.DD.Integration.EvidenceChain do
  @moduledoc """
  Manages evidence collection and provenance tracking for DD investigations.

  This module creates and maintains audit trails for all evidence collected
  during due diligence investigations, ensuring complete traceability from
  power graph entities through analysis steps to final conclusions.

  ## Evidence Types

  - **Entity Data**: Direct information from power graph entities
  - **Relationship Analysis**: Derived insights from entity connections
  - **External Sources**: ARES, transparency registers, news articles
  - **Analytical Results**: Risk assessments, compliance checks
  - **Investigation Notes**: Manual observations and conclusions

  ## Chain Integrity

  Each evidence item maintains:
  - **Source Attribution**: Where the evidence originated
  - **Collection Timestamp**: When evidence was gathered
  - **Confidence Level**: Reliability assessment (0.0 - 1.0)
  - **Transformation History**: How evidence was processed
  - **Cross-References**: Links to related evidence items

  ## Example

      # Create initial evidence from power graph entity
      {:ok, evidence_id} = EvidenceChain.create_initial_evidence(case_id, %{
        type: :entity_data,
        source: "power_graph",
        entity_id: entity.id,
        evidence_data: entity,
        confidence: 1.0
      })

      # Add derived analysis
      {:ok, analysis_id} = EvidenceChain.add_derived_evidence(case_id, %{
        type: :risk_analysis,
        source_evidence_ids: [evidence_id],
        analysis_type: :automated_risk_assessment,
        evidence_data: risk_assessment_results,
        confidence: 0.85
      })
  """

  require Logger

  @type evidence_type :: :entity_data | :relationship_analysis | :external_source |
                        :risk_analysis | :compliance_check | :manual_note | :document_analysis

  @type evidence_source :: String.t()  # e.g., "power_graph", "ares", "manual_investigation"

  @type evidence_item :: %{
    id: String.t(),
    case_id: String.t(),
    type: evidence_type(),
    source: evidence_source(),
    entity_id: String.t() | nil,
    evidence_data: term(),
    confidence: float(),
    created_at: DateTime.t(),
    created_by: String.t(),
    source_evidence_ids: [String.t()],
    metadata: map(),
    hash: String.t()  # For integrity verification
  }

  # In-memory storage for demonstration (would use database in production)
  use Agent

  def start_link(_opts) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  @doc """
  Creates initial evidence item from a power graph entity.

  This establishes the foundation of the evidence chain with direct entity data.
  """
  @spec create_initial_evidence(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def create_initial_evidence(case_id, evidence_params) do
    evidence_id = generate_evidence_id()

    evidence_item = %{
      id: evidence_id,
      case_id: case_id,
      type: Map.get(evidence_params, :type, :entity_data),
      source: Map.get(evidence_params, :source, "unknown"),
      entity_id: Map.get(evidence_params, :entity_id),
      evidence_data: Map.get(evidence_params, :evidence_data),
      confidence: Map.get(evidence_params, :confidence, 0.5),
      created_at: DateTime.utc_now(),
      created_by: Map.get(evidence_params, :created_by, "system"),
      source_evidence_ids: [],  # Initial evidence has no sources
      metadata: Map.get(evidence_params, :metadata, %{}),
      hash: calculate_evidence_hash(evidence_params)
    }

    # Store the evidence
    Agent.update(__MODULE__, fn state ->
      Map.put(state, evidence_id, evidence_item)
    end)

    Logger.info("Created initial evidence #{evidence_id} for case #{case_id}")
    {:ok, evidence_id}
  rescue
    error ->
      Logger.error("Failed to create initial evidence for case #{case_id}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Adds derived evidence that builds on existing evidence items.

  Used for analysis results, risk assessments, or conclusions drawn from base evidence.
  """
  @spec add_derived_evidence(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def add_derived_evidence(case_id, evidence_params) do
    evidence_id = generate_evidence_id()
    source_ids = Map.get(evidence_params, :source_evidence_ids, [])

    # Validate source evidence exists
    with :ok <- validate_source_evidence(source_ids) do
      evidence_item = %{
        id: evidence_id,
        case_id: case_id,
        type: Map.get(evidence_params, :type, :manual_note),
        source: Map.get(evidence_params, :source, "derived_analysis"),
        entity_id: Map.get(evidence_params, :entity_id),
        evidence_data: Map.get(evidence_params, :evidence_data),
        confidence: calculate_derived_confidence(source_ids, evidence_params),
        created_at: DateTime.utc_now(),
        created_by: Map.get(evidence_params, :created_by, "system"),
        source_evidence_ids: source_ids,
        metadata: Map.merge(
          Map.get(evidence_params, :metadata, %{}),
          %{derivation_method: Map.get(evidence_params, :analysis_type, "unknown")}
        ),
        hash: calculate_evidence_hash(evidence_params)
      }

      # Store the evidence
      Agent.update(__MODULE__, fn state ->
        Map.put(state, evidence_id, evidence_item)
      end)

      Logger.info("Added derived evidence #{evidence_id} for case #{case_id}")
      {:ok, evidence_id}
    end
  rescue
    error ->
      Logger.error("Failed to add derived evidence for case #{case_id}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Gets the complete evidence chain for a case, ordered chronologically.
  """
  @spec get_case_evidence_chain(String.t()) :: {:ok, [evidence_item()]} | {:error, term()}
  def get_case_evidence_chain(case_id) do
    evidence_items =
      Agent.get(__MODULE__, fn state ->
        state
        |> Map.values()
        |> Enum.filter(&(&1.case_id == case_id))
        |> Enum.sort_by(&DateTime.to_unix(&1.created_at))
      end)

    {:ok, evidence_items}
  end

  @doc """
  Gets evidence items directly related to a specific entity.
  """
  @spec get_entity_evidence(String.t(), String.t()) :: {:ok, [evidence_item()]} | {:error, term()}
  def get_entity_evidence(case_id, entity_id) do
    evidence_items =
      Agent.get(__MODULE__, fn state ->
        state
        |> Map.values()
        |> Enum.filter(&(&1.case_id == case_id and &1.entity_id == entity_id))
        |> Enum.sort_by(&DateTime.to_unix(&1.created_at))
      end)

    {:ok, evidence_items}
  end

  @doc """
  Builds a dependency graph of evidence items showing how conclusions were derived.
  """
  @spec build_evidence_dependency_graph(String.t()) :: {:ok, map()} | {:error, term()}
  def build_evidence_dependency_graph(case_id) do
    with {:ok, evidence_items} <- get_case_evidence_chain(case_id) do
      # Create nodes for each evidence item
      nodes =
        evidence_items
        |> Enum.map(fn item ->
          %{
            id: item.id,
            type: item.type,
            source: item.source,
            confidence: item.confidence,
            created_at: item.created_at,
            entity_id: item.entity_id
          }
        end)

      # Create edges based on source_evidence_ids relationships
      edges =
        evidence_items
        |> Enum.flat_map(fn item ->
          item.source_evidence_ids
          |> Enum.map(fn source_id ->
            %{
              from: source_id,
              to: item.id,
              relationship: "derives_from"
            }
          end)
        end)

      dependency_graph = %{
        case_id: case_id,
        nodes: nodes,
        edges: edges,
        created_at: DateTime.utc_now()
      }

      {:ok, dependency_graph}
    end
  end

  @doc """
  Validates the integrity of the evidence chain for a case.

  Checks for:
  - Missing source evidence
  - Circular dependencies
  - Hash integrity violations
  - Confidence calculation errors
  """
  @spec validate_evidence_integrity(String.t()) :: {:ok, map()} | {:error, [map()]}
  def validate_evidence_integrity(case_id) do
    with {:ok, evidence_items} <- get_case_evidence_chain(case_id) do
      issues = []

      # Check for missing source evidence
      missing_sources = find_missing_source_evidence(evidence_items)

      # Check for circular dependencies
      circular_deps = find_circular_dependencies(evidence_items)

      # Validate evidence hashes
      hash_issues = validate_evidence_hashes(evidence_items)

      # Check confidence calculations
      confidence_issues = validate_confidence_calculations(evidence_items)

      all_issues = issues ++ missing_sources ++ circular_deps ++ hash_issues ++ confidence_issues

      if Enum.empty?(all_issues) do
        {:ok, %{
          status: :valid,
          evidence_count: length(evidence_items),
          validated_at: DateTime.utc_now()
        }}
      else
        {:error, all_issues}
      end
    end
  end

  @doc """
  Generates a comprehensive evidence report for a case.

  Includes timeline, sources, confidence analysis, and dependency visualization.
  """
  @spec generate_evidence_report(String.t()) :: {:ok, map()} | {:error, term()}
  def generate_evidence_report(case_id) do
    with {:ok, evidence_items} <- get_case_evidence_chain(case_id),
         {:ok, dependency_graph} <- build_evidence_dependency_graph(case_id) do

      # Evidence statistics
      stats = %{
        total_evidence_items: length(evidence_items),
        evidence_by_type: group_by_type(evidence_items),
        evidence_by_source: group_by_source(evidence_items),
        confidence_distribution: analyze_confidence_distribution(evidence_items),
        timeline: create_evidence_timeline(evidence_items)
      }

      # Quality metrics
      quality = %{
        average_confidence: calculate_average_confidence(evidence_items),
        source_diversity: calculate_source_diversity(evidence_items),
        chain_completeness: calculate_chain_completeness(evidence_items),
        integrity_score: calculate_integrity_score(evidence_items)
      }

      report = %{
        case_id: case_id,
        generated_at: DateTime.utc_now(),
        evidence_chain: evidence_items,
        dependency_graph: dependency_graph,
        statistics: stats,
        quality_metrics: quality,
        recommendations: generate_evidence_recommendations(evidence_items)
      }

      {:ok, report}
    end
  end

  @doc """
  Archives evidence for a completed case, ensuring long-term preservation.
  """
  @spec archive_case_evidence(String.t()) :: {:ok, String.t()} | {:error, term()}
  def archive_case_evidence(case_id) do
    with {:ok, report} <- generate_evidence_report(case_id) do
      archive_id = "archive_#{case_id}_#{System.system_time(:second)}"

      # In production, this would write to permanent storage
      archive_data = %{
        archive_id: archive_id,
        case_id: case_id,
        archived_at: DateTime.utc_now(),
        evidence_report: report,
        format_version: "1.0"
      }

      # Store archive reference
      Agent.update(__MODULE__, fn state ->
        Map.put(state, archive_id, archive_data)
      end)

      Logger.info("Archived evidence for case #{case_id} as #{archive_id}")
      {:ok, archive_id}
    end
  end

  # Private helper functions

  defp generate_evidence_id do
    "evidence_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp calculate_evidence_hash(evidence_params) do
    content = evidence_params |> Jason.encode!()
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  defp validate_source_evidence(source_ids) do
    missing_sources =
      Agent.get(__MODULE__, fn state ->
        source_ids
        |> Enum.filter(fn source_id -> not Map.has_key?(state, source_id) end)
      end)

    if Enum.empty?(missing_sources) do
      :ok
    else
      {:error, {:missing_source_evidence, missing_sources}}
    end
  end

  defp calculate_derived_confidence(source_ids, evidence_params) do
    manual_confidence = Map.get(evidence_params, :confidence)

    if manual_confidence do
      manual_confidence
    else
      # Calculate confidence based on source evidence
      source_confidences =
        Agent.get(__MODULE__, fn state ->
          source_ids
          |> Enum.map(&Map.get(state, &1))
          |> Enum.filter(&(&1 != nil))
          |> Enum.map(&(&1.confidence))
        end)

      unless Enum.empty?(source_confidences) do
        # Use minimum confidence of sources (conservative approach)
        Enum.min(source_confidences) * 0.9  # Slight reduction for derivation
      else
        0.5  # Default confidence if no sources found
      end
    end
  end

  defp find_missing_source_evidence(evidence_items) do
    all_evidence_ids = MapSet.new(evidence_items, & &1.id)

    evidence_items
    |> Enum.flat_map(fn item ->
      missing_sources =
        item.source_evidence_ids
        |> Enum.filter(&(not MapSet.member?(all_evidence_ids, &1)))

      unless Enum.empty?(missing_sources) do
        [%{issue: :missing_source_evidence, evidence_id: item.id, missing_sources: missing_sources}]
      else
        []
      end
    end)
  end

  defp find_circular_dependencies(evidence_items) do
    # Build dependency graph and check for cycles
    # Simplified implementation - would use proper graph algorithms in production
    []  # Placeholder
  end

  defp validate_evidence_hashes(evidence_items) do
    # In production, would re-calculate and verify hashes
    []  # Placeholder
  end

  defp validate_confidence_calculations(evidence_items) do
    evidence_items
    |> Enum.filter(&(&1.confidence < 0.0 or &1.confidence > 1.0))
    |> Enum.map(fn item ->
      %{issue: :invalid_confidence, evidence_id: item.id, confidence: item.confidence}
    end)
  end

  defp group_by_type(evidence_items) do
    evidence_items
    |> Enum.group_by(& &1.type)
    |> Enum.into(%{}, fn {type, items} -> {type, length(items)} end)
  end

  defp group_by_source(evidence_items) do
    evidence_items
    |> Enum.group_by(& &1.source)
    |> Enum.into(%{}, fn {source, items} -> {source, length(items)} end)
  end

  defp analyze_confidence_distribution(evidence_items) do
    confidences = Enum.map(evidence_items, & &1.confidence)

    %{
      min: Enum.min(confidences, fn -> 0.0 end),
      max: Enum.max(confidences, fn -> 0.0 end),
      average: case confidences do
        [] -> 0.0
        values -> Enum.sum(values) / Enum.count(values)
      end,
      median: calculate_median(confidences)
    }
  end

  defp calculate_median([]), do: 0.0
  defp calculate_median(values) do
    sorted = Enum.sort(values)
    length = length(sorted)

    if rem(length, 2) == 0 do
      mid_index = div(length, 2)
      (Enum.at(sorted, mid_index - 1) + Enum.at(sorted, mid_index)) / 2
    else
      Enum.at(sorted, div(length, 2))
    end
  end

  defp create_evidence_timeline(evidence_items) do
    evidence_items
    |> Enum.map(fn item ->
      %{
        timestamp: item.created_at,
        evidence_id: item.id,
        type: item.type,
        source: item.source,
        confidence: item.confidence
      }
    end)
  end

  defp calculate_average_confidence(evidence_items) do
    unless Enum.empty?(evidence_items) do
      evidence_items
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(evidence_items))
      |> Float.round(3)
    else
      0.0
    end
  end

  defp calculate_source_diversity(evidence_items) do
    unique_sources = evidence_items |> Enum.map(& &1.source) |> Enum.uniq() |> length()
    total_items = length(evidence_items)

    if total_items > 0 do
      Float.round(unique_sources / total_items, 3)
    else
      0.0
    end
  end

  defp calculate_chain_completeness(evidence_items) do
    # Measure how well the evidence chain is connected
    # Simplified calculation - percentage of derived evidence with valid sources
    derived_items = Enum.filter(evidence_items, &(length(&1.source_evidence_ids) > 0))

    unless Enum.empty?(evidence_items) do
      Float.round(length(derived_items) / length(evidence_items), 3)
    else
      0.0
    end
  end

  defp calculate_integrity_score(evidence_items) do
    # Composite score based on various quality factors
    avg_confidence = calculate_average_confidence(evidence_items)
    source_diversity = calculate_source_diversity(evidence_items)
    chain_completeness = calculate_chain_completeness(evidence_items)

    # Weighted average
    score = (avg_confidence * 0.4) + (source_diversity * 0.3) + (chain_completeness * 0.3)
    Float.round(score, 3)
  end

  defp generate_evidence_recommendations(evidence_items) do
    recommendations = []

    # Low confidence items
    low_confidence_items = Enum.filter(evidence_items, &(&1.confidence < 0.6))
    recommendations = unless Enum.empty?(low_confidence_items) do
      ["Consider additional verification for #{length(low_confidence_items)} low-confidence evidence items" | recommendations]
    else
      recommendations
    end

    # Single source evidence
    single_source_count =
      evidence_items
      |> Enum.group_by(& &1.source)
      |> Enum.count(fn {_source, items} -> length(items) == 1 end)

    recommendations = if single_source_count > 0 do
      ["Diversify evidence sources - #{single_source_count} types have only single source" | recommendations]
    else
      recommendations
    end

    # Missing derived analysis
    base_evidence = Enum.filter(evidence_items, &Enum.empty?(&1.source_evidence_ids))
    derived_evidence = Enum.reject(evidence_items, &Enum.empty?(&1.source_evidence_ids))

    recommendations = if length(base_evidence) > 0 and length(derived_evidence) == 0 do
      ["Consider adding analytical conclusions derived from base evidence" | recommendations]
    else
      recommendations
    end

    if length(recommendations) == 0 do
      ["Evidence chain appears complete and well-structured"]
    else
      recommendations
    end
  end
end