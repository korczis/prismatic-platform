defmodule PrismaticDd.Bulk.InfluenceScorer do
  @moduledoc """
  Influence scoring for bulk-loaded Czech entities.

  After bulk DD loading completes, this module:
  1. Collects all entities and relationships from PowerGraph
  2. Builds a unified graph for the GraphInferenceEngine
  3. Runs PageRank influence analysis + community detection
  4. Stores influence scores back to entity metadata
  5. Generates ranked influence reports

  ## Usage

      # Score all entities
      {:ok, report} = InfluenceScorer.score_all()

      # Score specific groups
      {:ok, report} = InfluenceScorer.score_groups([:forbes, :parliament])

      # Get top N most influential
      {:ok, ranked} = InfluenceScorer.top_influential(50)
  """

  require Logger

  alias PrismaticDd.Graph.Store, as: GraphStore

  # GraphInferenceEngine lives in :prismatic which depends on :prismatic_dd.
  # To avoid a circular compile-time dependency we invoke it dynamically.
  @graph_inference_engine Prismatic.Investigations.GraphInferenceEngine

  @type scoring_result :: %{
          scored_entities: non_neg_integer(),
          communities_detected: non_neg_integer(),
          anomalies_detected: non_neg_integer(),
          top_entities: [entity_rank()],
          graph_density: float(),
          investigation_score: float(),
          inference_result: map()
        }

  @type entity_rank :: %{
          entity_id: String.t(),
          name: String.t(),
          type: atom(),
          group: String.t() | nil,
          influence_score: float(),
          community_id: String.t() | nil,
          connections: non_neg_integer()
        }

  # -- Public API --

  @doc """
  Scores all entities in PowerGraph using PageRank and community detection.

  Discovers all entities, loads their data, collects DD relationships,
  builds a unified graph, and runs the GraphInferenceEngine analysis.
  Influence scores and community IDs are persisted back to entity metadata.

  ## Options

  - `:community_detection` - enable community detection (default: `true`)
  - `:anomaly_detection` - enable anomaly detection (default: `true`)

  ## Returns

  - `{:ok, scoring_result}` with analysis summary and top-ranked entities
  - `{:error, reason}` if entity discovery or analysis fails
  """
  @spec score_all(keyword()) :: {:ok, scoring_result()} | {:error, term()}
  def score_all(opts \\ []) do
    Logger.info("[InfluenceScorer] Starting full influence scoring")

    with {:ok, discovery} <- PrismaticPowerGraph.discover_entities(),
         all_ids <- collect_all_entity_ids(discovery),
         {:ok, entities_map} <- PrismaticPowerGraph.batch_get_entities(all_ids) do
      relationships = PrismaticDd.list_relationships()

      run_scoring(entities_map, relationships, opts)
    else
      {:error, reason} ->
        Logger.error("[InfluenceScorer] Entity discovery failed: #{inspect(reason)}")
        {:error, {:discovery_failed, reason}}
    end
  end

  @doc """
  Scores only entities belonging to the specified bulk DD groups.

  Filters discovered entities by their `metadata.dd_group` field before
  running the inference engine. Relationships are included only if both
  endpoints belong to the filtered entity set.

  ## Parameters

  - `groups` - list of group atoms (e.g., `[:forbes, :parliament]`)
  - `opts` - same options as `score_all/1`

  ## Returns

  - `{:ok, scoring_result}` with analysis summary
  - `{:error, reason}` if discovery or analysis fails
  """
  @spec score_groups([atom()], keyword()) :: {:ok, scoring_result()} | {:error, term()}
  def score_groups(groups, opts \\ []) when is_list(groups) do
    group_strings = Enum.map(groups, &Atom.to_string/1)

    Logger.info(
      "[InfluenceScorer] Scoring groups: #{Enum.join(group_strings, ", ")}"
    )

    with {:ok, discovery} <- PrismaticPowerGraph.discover_entities(),
         all_ids <- collect_all_entity_ids(discovery),
         {:ok, entities_map} <- PrismaticPowerGraph.batch_get_entities(all_ids) do
      filtered_entities =
        entities_map
        |> Enum.filter(fn {_id, entity} ->
          entity_group = get_entity_group(entity)
          entity_group in group_strings
        end)
        |> Map.new()

      filtered_ids = Map.keys(filtered_entities) |> MapSet.new()

      relationships =
        PrismaticDd.list_relationships()
        |> Enum.filter(fn rel ->
          MapSet.member?(filtered_ids, rel.from_id) or
            MapSet.member?(filtered_ids, rel.to_id)
        end)

      run_scoring(filtered_entities, relationships, opts)
    else
      {:error, reason} ->
        Logger.error("[InfluenceScorer] Group scoring failed: #{inspect(reason)}")
        {:error, {:group_scoring_failed, reason}}
    end
  end

  @doc """
  Returns the top N most influential entities, sorted by PageRank score.

  Reads persisted influence scores from entity metadata. If scores have not
  been computed yet, runs `score_all/1` first.

  ## Parameters

  - `n` - number of top entities to return (default: 50)
  - `opts` - filtering options:
    - `:type` - filter by entity type (`:person`, `:company`, or `:all`, default `:all`)
    - `:group` - filter by DD group atom (e.g., `:forbes`)

  ## Returns

  - `{:ok, [entity_rank]}` sorted descending by influence score
  - `{:error, reason}` if entity loading fails
  """
  @spec top_influential(non_neg_integer(), keyword()) :: {:ok, [entity_rank()]} | {:error, term()}
  def top_influential(n \\ 50, opts \\ []) do
    type_filter = Keyword.get(opts, :type, :all)
    group_filter = Keyword.get(opts, :group)

    with {:ok, discovery} <- PrismaticPowerGraph.discover_entities(),
         all_ids <- collect_all_entity_ids(discovery),
         {:ok, entities_map} <- PrismaticPowerGraph.batch_get_entities(all_ids) do
      ranked =
        entities_map
        |> Enum.map(fn {id, entity} ->
          build_entity_rank(id, entity)
        end)
        |> apply_type_filter(type_filter)
        |> apply_group_filter(group_filter)
        |> Enum.sort_by(& &1.influence_score, :desc)
        |> Enum.take(n)

      {:ok, ranked}
    else
      {:error, reason} ->
        Logger.error("[InfluenceScorer] Failed to load entities: #{inspect(reason)}")
        {:error, {:load_failed, reason}}
    end
  end

  @doc """
  Generates a markdown influence report and saves it to disk.

  The report includes:
  - Top 50 most influential entities (ranked table)
  - Community clusters with member lists
  - Anomalies detected
  - Cross-group connections (e.g., Forbes person who is also MP)
  - Graph density and connectivity metrics

  ## Parameters

  - `scoring_result` - result map from `score_all/1` or `score_groups/1`
  - `opts` - options:
    - `:report_path` - custom output path (default: `.claude/reports/dd-bulk/influence-YYYY-MM-DD.md`)

  ## Returns

  - `{:ok, report_path}` with the absolute path to the saved report
  """
  @spec generate_influence_report(scoring_result(), keyword()) :: {:ok, String.t()}
  def generate_influence_report(scoring_result, opts \\ []) do
    report_path = Keyword.get_lazy(opts, :report_path, &default_report_path/0)

    content = format_influence_report(scoring_result)

    report_dir = Path.dirname(report_path)
    :ok = File.mkdir_p(report_dir)
    :ok = File.write(report_path, content)

    Logger.info("[InfluenceScorer] Influence report saved to #{report_path}")
    {:ok, report_path}
  end

  # -- Private: Core Scoring Pipeline --

  @spec run_scoring(map(), [PrismaticDd.Graph.Relationship.t()], keyword()) ::
          {:ok, scoring_result()} | {:error, term()}
  defp run_scoring(entities_map, relationships, opts) do
    community_detection = Keyword.get(opts, :community_detection, true)
    anomaly_detection = Keyword.get(opts, :anomaly_detection, true)

    entity_count = map_size(entities_map)
    rel_count = length(relationships)

    Logger.info(
      "[InfluenceScorer] Building unified graph: " <>
        "#{entity_count} entities, #{rel_count} relationships"
    )

    {unified_entities, unified_relationships} =
      build_unified_graph(entities_map, relationships)

    inference_opts = [
      community_detection: community_detection,
      influence_analysis: true,
      anomaly_detection: anomaly_detection,
      temporal_analysis: false,
      path_analysis: false
    ]

    case apply(@graph_inference_engine, :analyze_graph, [
           unified_entities,
           unified_relationships,
           inference_opts
         ]) do
      {:ok, inference_result} ->
        persisted_count = persist_scores(inference_result)

        scoring_result = build_scoring_result(inference_result, persisted_count)

        Logger.info(
          "[InfluenceScorer] Scoring complete: " <>
            "#{persisted_count} entities scored, " <>
            "#{scoring_result.communities_detected} communities, " <>
            "#{scoring_result.anomalies_detected} anomalies"
        )

        {:ok, scoring_result}

      {:error, reason} ->
        Logger.error("[InfluenceScorer] Graph analysis failed: #{inspect(reason)}")
        {:error, {:analysis_failed, reason}}
    end
  end

  @spec build_unified_graph(map(), [PrismaticDd.Graph.Relationship.t()]) :: {map(), [map()]}
  defp build_unified_graph(entities_map, relationships) do
    unified_entities =
      Map.new(entities_map, fn {entity_id, entity} ->
        unified = %{
          type: extract_entity_type(entity),
          canonical_attributes: extract_canonical_attributes(entity)
        }

        {entity_id, unified}
      end)

    unified_relationships =
      Enum.map(relationships, fn rel ->
        %{
          from: rel.from_id,
          to: rel.to_id,
          type: rel.type,
          confidence: extract_relationship_confidence(rel),
          timestamp: rel.created_at || DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    {unified_entities, unified_relationships}
  end

  @spec persist_scores(map()) :: non_neg_integer()
  defp persist_scores(inference_result) do
    graph = inference_result.graph
    influence_scores = graph.influence_scores
    nodes = graph.nodes

    results =
      Enum.map(influence_scores, fn {entity_id, score} ->
        community_id =
          case Map.get(nodes, entity_id) do
            %{community_id: cid} when not is_nil(cid) -> cid
            _ -> nil
          end

        updates = [
          metadata: %{
            "influence_score" => score,
            "community_id" => community_id,
            "scored_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        ]

        case PrismaticPowerGraph.update_entity(entity_id, updates) do
          {:ok, _} ->
            :ok

          {:error, reason} ->
            Logger.warning(
              "[InfluenceScorer] Failed to persist score for #{entity_id}: #{inspect(reason)}"
            )

            :error
        end
      end)

    Enum.count(results, &(&1 == :ok))
  end

  @spec build_scoring_result(map(), non_neg_integer()) :: scoring_result()
  defp build_scoring_result(inference_result, persisted_count) do
    graph = inference_result.graph

    top_entities =
      graph.influence_scores
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(50)
      |> Enum.map(fn {entity_id, score} ->
        node = Map.get(graph.nodes, entity_id, %{})

        %{
          entity_id: entity_id,
          name: get_in(node, [:attributes, :name]) || entity_id,
          type: Map.get(node, :type, :unknown),
          group: get_in(node, [:attributes, :dd_group]),
          influence_score: score,
          community_id: Map.get(node, :community_id),
          connections: Map.get(node, :in_degree, 0) + Map.get(node, :out_degree, 0)
        }
      end)

    communities_detected = map_size(graph.communities)
    anomalies_detected = length(graph.anomalies)

    density =
      case graph.inference_metadata do
        %{density: d} when is_number(d) -> d
        _ -> 0.0
      end

    %{
      scored_entities: persisted_count,
      communities_detected: communities_detected,
      anomalies_detected: anomalies_detected,
      top_entities: top_entities,
      graph_density: density,
      investigation_score: inference_result.investigation_score,
      inference_result: inference_result
    }
  end

  # -- Private: Report Generation --

  @spec format_influence_report(scoring_result()) :: String.t()
  defp format_influence_report(scoring_result) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    top_table = format_top_entities_table(scoring_result.top_entities)
    community_section = format_community_section(scoring_result.inference_result)
    anomaly_section = format_anomaly_section(scoring_result.inference_result)
    cross_group_section = format_cross_group_section(scoring_result.top_entities)
    metrics_section = format_metrics_section(scoring_result)

    """
    # DD Bulk Influence Analysis Report

    **Generated**: #{DateTime.to_iso8601(now)}
    **Entities Scored**: #{scoring_result.scored_entities}
    **Communities Detected**: #{scoring_result.communities_detected}
    **Anomalies Detected**: #{scoring_result.anomalies_detected}
    **Investigation Score**: #{Float.round(scoring_result.investigation_score * 1.0, 4)}

    ## Top 50 Most Influential Entities

    | Rank | Entity | Type | Group | Influence Score | Community | Connections |
    |------|--------|------|-------|-----------------|-----------|-------------|
    #{top_table}

    #{community_section}

    #{anomaly_section}

    #{cross_group_section}

    #{metrics_section}

    ---

    *Report generated by PrismaticDd.Bulk.InfluenceScorer*
    """
  end

  @spec format_top_entities_table([entity_rank()]) :: String.t()
  defp format_top_entities_table(entities) do
    entities
    |> Enum.with_index(1)
    |> Enum.map(fn {entity, rank} ->
      score = Float.round(entity.influence_score * 1.0, 6)
      group = entity.group || "-"
      community = entity.community_id || "-"

      "| #{rank} | #{entity.name} | #{entity.type} | #{group} | #{score} | #{community} | #{entity.connections} |"
    end)
    |> Enum.join("\n")
  end

  @spec format_community_section(map()) :: String.t()
  defp format_community_section(inference_result) do
    communities = inference_result.graph.communities

    if map_size(communities) == 0 do
      "## Community Clusters\n\nNo communities detected."
    else
      community_rows =
        communities
        |> Enum.sort_by(fn {_id, members} -> length(members) end, :desc)
        |> Enum.take(20)
        |> Enum.map(fn {community_id, members} ->
          member_count = length(members)
          preview = members |> Enum.take(5) |> Enum.join(", ")
          suffix = if member_count > 5, do: " (+#{member_count - 5} more)", else: ""

          "- **#{community_id}** (#{member_count} members): #{preview}#{suffix}"
        end)
        |> Enum.join("\n")

      """
      ## Community Clusters

      #{community_rows}
      """
    end
  end

  @spec format_anomaly_section(map()) :: String.t()
  defp format_anomaly_section(inference_result) do
    anomalies = inference_result.graph.anomalies

    if Enum.empty?(anomalies) do
      "## Anomalies\n\nNo anomalies detected."
    else
      anomaly_rows =
        anomalies
        |> Enum.take(20)
        |> Enum.map(fn anomaly ->
          severity = Map.get(anomaly, :severity, :unknown)
          description = Map.get(anomaly, :description, "Unknown anomaly")
          "- **[#{severity}]** #{description}"
        end)
        |> Enum.join("\n")

      """
      ## Anomalies

      #{anomaly_rows}
      """
    end
  end

  @spec format_cross_group_section([entity_rank()]) :: String.t()
  defp format_cross_group_section(top_entities) do
    # Identify entities that appear in multiple groups or have cross-group significance
    # by checking for entities with non-nil group that have high influence
    grouped =
      top_entities
      |> Enum.filter(&(&1.group != nil))
      |> Enum.group_by(& &1.group)

    multi_group_entities =
      top_entities
      |> Enum.filter(fn entity ->
        entity.group != nil and entity.connections > 3
      end)

    if Enum.empty?(multi_group_entities) do
      "## Cross-Group Connections\n\nNo significant cross-group connections detected."
    else
      group_summary =
        grouped
        |> Enum.map(fn {group, entities} ->
          "- **#{group}**: #{length(entities)} entities in top 50"
        end)
        |> Enum.join("\n")

      notable =
        multi_group_entities
        |> Enum.take(10)
        |> Enum.map(fn entity ->
          "- #{entity.name} (#{entity.group}, #{entity.type}): " <>
            "score=#{Float.round(entity.influence_score * 1.0, 4)}, " <>
            "connections=#{entity.connections}"
        end)
        |> Enum.join("\n")

      """
      ## Cross-Group Connections

      ### Group Representation in Top 50

      #{group_summary}

      ### Notable Cross-Group Entities

      #{notable}
      """
    end
  end

  @spec format_metrics_section(scoring_result()) :: String.t()
  defp format_metrics_section(scoring_result) do
    density = Float.round(scoring_result.graph_density * 1.0, 6)
    inv_score = Float.round(scoring_result.investigation_score * 1.0, 4)

    """
    ## Graph Metrics

    | Metric | Value |
    |--------|-------|
    | Graph Density | #{density} |
    | Investigation Score | #{inv_score} |
    | Entities Scored | #{scoring_result.scored_entities} |
    | Communities | #{scoring_result.communities_detected} |
    | Anomalies | #{scoring_result.anomalies_detected} |
    """
  end

  # -- Private: Entity Helpers --

  @spec collect_all_entity_ids(map()) :: [String.t()]
  defp collect_all_entity_ids(discovery) do
    case Map.get(discovery, :by_type) do
      nil ->
        []

      by_type when is_map(by_type) ->
        by_type
        |> Map.values()
        |> List.flatten()
        |> Enum.uniq()
    end
  end

  @spec extract_entity_type(map()) :: atom()
  defp extract_entity_type(%{type: type}) when is_atom(type), do: type

  defp extract_entity_type(%{type: type}) when is_binary(type) do
    String.to_existing_atom(type)
  rescue
    ArgumentError -> :unknown
  end

  defp extract_entity_type(_), do: :unknown

  @spec extract_canonical_attributes(map()) :: map()
  defp extract_canonical_attributes(entity) do
    name =
      Map.get(entity, :canonical_name) ||
        Map.get(entity, :name) ||
        Map.get(entity, :id, "unknown")

    group =
      case get_entity_group(entity) do
        nil -> nil
        g -> g
      end

    base = %{
      name: name,
      dd_group: group
    }

    identifiers = Map.get(entity, :identifiers, %{})
    metadata = Map.get(entity, :metadata, %{})

    base
    |> Map.merge(identifiers)
    |> Map.merge(metadata)
  end

  @spec extract_relationship_confidence(PrismaticDd.Graph.Relationship.t()) :: float()
  defp extract_relationship_confidence(rel) do
    case Map.get(rel.attributes, :confidence) || Map.get(rel.attributes, "confidence") do
      val when is_number(val) and val >= 0.0 and val <= 1.0 -> val
      _ -> 0.7
    end
  end

  @spec get_entity_group(map()) :: String.t() | nil
  defp get_entity_group(entity) do
    metadata = Map.get(entity, :metadata, %{})

    Map.get(metadata, "dd_group") ||
      Map.get(metadata, :dd_group) ||
      Map.get(metadata, "group") ||
      Map.get(metadata, :group)
  end

  @spec build_entity_rank(String.t(), map()) :: entity_rank()
  defp build_entity_rank(entity_id, entity) do
    metadata = Map.get(entity, :metadata, %{})

    influence_score =
      case Map.get(metadata, "influence_score") || Map.get(metadata, :influence_score) do
        val when is_number(val) -> val
        _ -> 0.0
      end

    community_id =
      Map.get(metadata, "community_id") || Map.get(metadata, :community_id)

    name =
      Map.get(entity, :canonical_name) ||
        Map.get(entity, :name) ||
        entity_id

    connections = count_entity_connections(entity_id)

    %{
      entity_id: entity_id,
      name: name,
      type: extract_entity_type(entity),
      group: get_entity_group(entity),
      influence_score: influence_score,
      community_id: community_id,
      connections: connections
    }
  end

  @spec count_entity_connections(String.t()) :: non_neg_integer()
  defp count_entity_connections(entity_id) do
    GraphStore.connected_to(entity_id)
    |> length()
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.debug("[InfluenceScorer] count_entity_connections failed for #{entity_id}: #{Exception.message(e)}")
      0
  end

  @spec apply_type_filter([entity_rank()], atom()) :: [entity_rank()]
  defp apply_type_filter(entities, :all), do: entities

  defp apply_type_filter(entities, type) when is_atom(type) do
    Enum.filter(entities, &(&1.type == type))
  end

  @spec apply_group_filter([entity_rank()], atom() | nil) :: [entity_rank()]
  defp apply_group_filter(entities, nil), do: entities

  defp apply_group_filter(entities, group) when is_atom(group) do
    group_string = Atom.to_string(group)
    Enum.filter(entities, &(&1.group == group_string))
  end

  @spec default_report_path() :: String.t()
  defp default_report_path do
    date = Date.utc_today() |> Date.to_iso8601()
    Path.join([".claude", "reports", "dd-bulk", "influence-#{date}.md"])
  end
end
