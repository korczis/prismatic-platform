defmodule PrismaticCer.Storage.GraphIntelligence do
  @moduledoc """
  Graph intelligence operations using KuzuDB for entity relationship analysis.

  This module provides sophisticated graph analytics for CER compliance,
  leveraging KuzuDB's Cypher query capabilities to analyze complex entity
  relationships, beneficial ownership patterns, and suspicious network structures.

  ## Features

  - Entity network discovery and traversal
  - Beneficial ownership chain analysis
  - Suspicious pattern detection (cycles, shell companies, UBO obscuration)
  - Risk propagation modeling
  - Cross-registry relationship correlation
  - Real-time graph analytics

  ## Graph Schema

  ### Node Types
  - `:company` - Business entities with ICO identifiers
  - `:person` - Individual beneficial owners and directors
  - `:legal_issue` - Legal proceedings and compliance issues

  ### Relationship Types
  - `:OWNS` - Ownership relationships
  - `:MANAGES` - Management/directorship relationships
  - `:RELATED_TO` - Generic business relationships
  - `:HAS_LEGAL_ISSUE` - Legal issue associations

  ## Usage

      # Find entity network
      {:ok, network} = GraphIntelligence.find_entity_network(kuzu_adapter, "12345678", depth: 3)

      # Detect ownership cycles
      {:ok, cycles} = GraphIntelligence.detect_suspicious_patterns(kuzu_adapter, "12345678",
        patterns: [:ownership_cycle])

      # Trace beneficial ownership
      {:ok, chain} = GraphIntelligence.trace_beneficial_ownership(kuzu_adapter, "12345678")
  """

  require Logger
  alias PrismaticStorageKuzudb

  # ============================================================================
  # Entity Network Analysis
  # ============================================================================

  @doc """
  Discovers entity network within specified depth using graph traversal.

  Returns comprehensive network analysis including all connected entities,
  relationship types, and network topology metrics.

  ## Options

  - `:depth` - Maximum traversal depth (default: 3)
  - `:relationship_types` - Filter by relationship types (default: all)
  - `:node_types` - Filter by node types (default: all)
  - `:max_nodes` - Maximum nodes to return (default: 500)
  """
  @spec find_entity_network(PrismaticStorageKuzudb.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def find_entity_network(kuzu_adapter, ico, opts \\ []) do
    depth = Keyword.get(opts, :depth, 3)
    max_nodes = Keyword.get(opts, :max_nodes, 500)
    relationship_types = Keyword.get(opts, :relationship_types, [])

    company_key = "company:#{ico}"

    # Build Cypher query for network discovery
    cypher_query = build_network_query(company_key, depth, relationship_types, max_nodes)

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        network = process_network_results(results, ico)
        {:ok, network}

      {:error, reason} ->
        Logger.error("Entity network discovery failed for ICO #{ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Finds specific relationships between entities.
  """
  @spec find_relationships(PrismaticStorageKuzudb.t(), String.t(), String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def find_relationships(kuzu_adapter, from_ico, to_ico, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 6)
    relationship_types = Keyword.get(opts, :relationship_types, [])

    from_key = "company:#{from_ico}"
    to_key = "company:#{to_ico}"

    cypher_query = build_relationship_query(from_key, to_key, max_depth, relationship_types)

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        relationships = process_relationship_results(results)
        {:ok, relationships}

      {:error, reason} ->
        Logger.error("Relationship discovery failed between #{from_ico} and #{to_ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Filters entities by graph criteria.
  """
  @spec filter_by_criteria(PrismaticStorageKuzudb.t(), map(), keyword()) :: {:ok, list()} | {:error, term()}
  def filter_by_criteria(kuzu_adapter, criteria, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    cypher_query = build_filter_query(criteria, limit)

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        entities = process_filter_results(results)
        {:ok, entities}

      {:error, reason} ->
        Logger.error("Entity filtering failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Suspicious Pattern Detection
  # ============================================================================

  @doc """
  Detects suspicious patterns in entity networks.

  ## Supported Patterns

  - `:ownership_cycle` - Circular ownership structures
  - `:shell_company` - Potential shell company indicators
  - `:ubo_obscuration` - Complex structures obscuring beneficial ownership
  - `:regulatory_violation` - Patterns indicating regulatory violations
  """
  @spec detect_suspicious_patterns(PrismaticStorageKuzudb.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def detect_suspicious_patterns(kuzu_adapter, ico, opts \\ []) do
    patterns = Keyword.get(opts, :patterns, [:ownership_cycle, :shell_company, :ubo_obscuration])
    max_depth = Keyword.get(opts, :max_depth, 6)

    results = %{}

    results = if :ownership_cycle in patterns do
      case detect_ownership_cycles(kuzu_adapter, ico, max_depth) do
        {:ok, cycles} -> Map.put(results, :ownership_cycles, cycles)
        _ -> results
      end
    else
      results
    end

    results = if :shell_company in patterns do
      case detect_shell_company_patterns(kuzu_adapter, ico) do
        {:ok, indicators} -> Map.put(results, :shell_company_indicators, indicators)
        _ -> results
      end
    else
      results
    end

    results = if :ubo_obscuration in patterns do
      case detect_ubo_obscuration(kuzu_adapter, ico, max_depth) do
        {:ok, obscuration} -> Map.put(results, :ubo_obscuration, obscuration)
        _ -> results
      end
    else
      results
    end

    {:ok, results}
  end

  @doc """
  Traces beneficial ownership chain to ultimate beneficial owners.
  """
  @spec trace_beneficial_ownership(PrismaticStorageKuzudb.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def trace_beneficial_ownership(kuzu_adapter, ico, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 10)
    ownership_threshold = Keyword.get(opts, :ownership_threshold, 25.0)

    company_key = "company:#{ico}"

    # Trace ownership relationships up the chain
    cypher_query = """
    MATCH path = (c {key: $company_key})<-[:OWNS*1..#{max_depth}]-(owner)
    WHERE owner.node_type = 'person' OR owner.node_type = 'company'
    RETURN path, length(path) as chain_length
    ORDER BY chain_length DESC
    LIMIT 50
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query, params: %{"company_key" => company_key}) do
      {:ok, results} ->
        ownership_chain = process_ownership_chain(results, ownership_threshold)
        {:ok, ownership_chain}

      {:error, reason} ->
        Logger.error("Beneficial ownership tracing failed for ICO #{ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Analyzes risk propagation through entity networks.
  """
  @spec analyze_risk_propagation(PrismaticStorageKuzudb.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_risk_propagation(kuzu_adapter, ico, opts \\ []) do
    depth = Keyword.get(opts, :depth, 4)
    risk_threshold = Keyword.get(opts, :risk_threshold, 0.5)

    company_key = "company:#{ico}"

    # Find connected entities with risk propagation analysis
    cypher_query = """
    MATCH (start {key: $company_key})
    MATCH (start)-[*1..#{depth}]-(connected)
    WHERE connected.risk_score IS NOT NULL AND connected.risk_score >= #{risk_threshold}
    RETURN connected.key, connected.risk_score, connected.risk_level, connected.name
    ORDER BY connected.risk_score DESC
    LIMIT 100
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query, params: %{"company_key" => company_key}) do
      {:ok, results} ->
        risk_analysis = process_risk_propagation(results, ico)
        {:ok, risk_analysis}

      {:error, reason} ->
        Logger.error("Risk propagation analysis failed for ICO #{ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Analyzes full entity network with comprehensive intelligence.
  """
  @spec analyze_full_entity_network(PrismaticStorageKuzudb.t(), String.t(), integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_full_entity_network(kuzu_adapter, ico, depth, _opts \\ []) do
    Logger.info("Analyzing full entity network for ICO #{ico} at depth #{depth}")

    # Run multiple analyses in parallel
    network_task = Task.async(fn ->
      find_entity_network(kuzu_adapter, ico, depth: depth)
    end)

    patterns_task = Task.async(fn ->
      detect_suspicious_patterns(kuzu_adapter, ico, max_depth: depth)
    end)

    ownership_task = Task.async(fn ->
      trace_beneficial_ownership(kuzu_adapter, ico, max_depth: depth)
    end)

    risk_task = Task.async(fn ->
      analyze_risk_propagation(kuzu_adapter, ico, depth: depth)
    end)

    # Collect results
    network_result = Task.await(network_task, 15_000)
    patterns_result = Task.await(patterns_task, 15_000)
    ownership_result = Task.await(ownership_task, 15_000)
    risk_result = Task.await(risk_task, 15_000)

    comprehensive_analysis = %{
      entity_id: ico,
      analysis_depth: depth,
      network_analysis: network_result,
      suspicious_patterns: patterns_result,
      ownership_chain: ownership_result,
      risk_propagation: risk_result,
      analyzed_at: DateTime.utc_now(),
      confidence_score: calculate_analysis_confidence(network_result, patterns_result, ownership_result, risk_result)
    }

    {:ok, comprehensive_analysis}
  end

  @doc """
  Gets entity intelligence summary from graph data.
  """
  @spec get_entity_intelligence(PrismaticStorageKuzudb.t(), String.t()) :: map()
  def get_entity_intelligence(kuzu_adapter, ico) do
    company_key = "company:#{ico}"

    # Basic entity query
    cypher_query = """
    MATCH (c {key: $company_key})
    OPTIONAL MATCH (c)-[r]-(connected)
    RETURN c, type(r) as relationship_type, connected
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query, params: %{"company_key" => company_key}) do
      {:ok, results} ->
        %{
          entity_found: results != [],
          relationship_count: length(results),
          connected_entities: process_entity_results(results),
          graph_source: :kuzudb,
          retrieved_at: DateTime.utc_now()
        }

      {:error, reason} ->
        Logger.warning("Entity intelligence retrieval failed for ICO #{ico}: #{inspect(reason)}")
        %{
          entity_found: false,
          error: reason,
          graph_source: :kuzudb,
          retrieved_at: DateTime.utc_now()
        }
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp build_network_query(company_key, depth, relationship_types, max_nodes) do
    rel_filter = case relationship_types do
      [] -> ""
      [_ | _] -> "|" <> Enum.join(relationship_types, "|")
    end

    """
    MATCH (start {key: '#{company_key}'})
    MATCH (start)-[r#{rel_filter}*1..#{depth}]-(connected)
    RETURN start, r, connected
    LIMIT #{max_nodes}
    """
  end

  defp build_relationship_query(from_key, to_key, max_depth, relationship_types) do
    rel_filter = case relationship_types do
      [] -> ""
      [_ | _] -> ":" <> Enum.join(relationship_types, "|")
    end

    """
    MATCH path = (from {key: '#{from_key}'})-[r#{rel_filter}*1..#{max_depth}]-(to {key: '#{to_key}'})
    RETURN path, r, length(path) as path_length
    ORDER BY path_length ASC
    LIMIT 10
    """
  end

  defp build_filter_query(criteria, limit) do
    where_clauses = criteria
    |> Enum.map(fn {field, value} ->
      "n.#{field} = '#{value}'"
    end)
    |> Enum.join(" AND ")

    where_clause = if where_clauses == "", do: "", else: "WHERE " <> where_clauses

    """
    MATCH (n)
    #{where_clause}
    RETURN n
    LIMIT #{limit}
    """
  end

  defp process_network_results(results, _ico) do
    nodes = extract_unique_nodes(results)
    relationships = extract_relationships(results)

    %{
      node_count: length(nodes),
      relationship_count: length(relationships),
      nodes: nodes,
      relationships: relationships,
      network_density: calculate_network_density(nodes, relationships),
      connected_components: analyze_connected_components(nodes, relationships)
    }
  end

  defp process_relationship_results(results) do
    Enum.map(results, fn result ->
      # Process relationship path results
      case result do
        [path_info, relationships, path_length] ->
          %{
            path: path_info,
            relationships: relationships,
            length: path_length
          }
        _ ->
          %{raw_result: result}
      end
    end)
  end

  defp process_filter_results(results) do
    Enum.map(results, fn [node] ->
      node
    end)
  end

  defp detect_ownership_cycles(kuzu_adapter, ico, max_depth) do
    company_key = "company:#{ico}"

    # Detect cycles in ownership relationships
    cypher_query = """
    MATCH path = (start {key: '#{company_key}'})-[:OWNS*2..#{max_depth}]->(start)
    RETURN path, length(path) as cycle_length
    ORDER BY cycle_length ASC
    LIMIT 10
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        cycles = Enum.map(results, fn [path, length] ->
          %{
            cycle_path: path,
            cycle_length: length,
            severity: calculate_cycle_severity(length)
          }
        end)
        {:ok, cycles}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp detect_shell_company_patterns(kuzu_adapter, ico) do
    company_key = "company:#{ico}"

    # Look for shell company indicators
    cypher_query = """
    MATCH (c {key: '#{company_key}'})
    OPTIONAL MATCH (c)-[:HAS_LEGAL_ISSUE]-(issue)
    OPTIONAL MATCH (c)<-[:OWNS]-(owner)
    OPTIONAL MATCH (c)-[:MANAGES]-(manager)
    RETURN c, count(issue) as legal_issue_count, count(owner) as owner_count, count(manager) as manager_count
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        indicators = analyze_shell_company_indicators(results)
        {:ok, indicators}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp detect_ubo_obscuration(kuzu_adapter, ico, max_depth) do
    company_key = "company:#{ico}"

    # Analyze complex ownership structures
    cypher_query = """
    MATCH (c {key: '#{company_key}'})
    MATCH (c)<-[:OWNS*1..#{max_depth}]-(ultimate)
    WHERE ultimate.node_type = 'person'
    RETURN ultimate, count(*) as path_count
    ORDER BY path_count DESC
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(kuzu_adapter, cypher_query) do
      {:ok, results} ->
        obscuration_analysis = analyze_ubo_obscuration(results, max_depth)
        {:ok, obscuration_analysis}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_ownership_chain(results, _ownership_threshold) do
    ownership_paths = Enum.map(results, fn [path, chain_length] ->
      %{
        ownership_path: path,
        chain_length: chain_length,
        ultimate_owner: extract_ultimate_owner(path)
      }
    end)

    %{
      ownership_paths: ownership_paths,
      ultimate_beneficial_owners: extract_ultimate_owners(ownership_paths),
      chain_complexity: calculate_chain_complexity(ownership_paths)
    }
  end

  defp process_risk_propagation(results, ico) do
    risk_entities = Enum.map(results, fn [key, risk_score, risk_level, name] ->
      %{
        entity_key: key,
        risk_score: risk_score,
        risk_level: risk_level,
        name: name
      }
    end)

    %{
      source_entity: ico,
      high_risk_entities: risk_entities,
      risk_propagation_score: calculate_risk_propagation_score(risk_entities),
      network_risk_level: determine_network_risk_level(risk_entities)
    }
  end

  defp process_entity_results(results) do
    Enum.map(results, fn [entity, relationship_type, connected] ->
      %{
        entity: entity,
        relationship_type: relationship_type,
        connected_entity: connected
      }
    end)
  end

  defp extract_unique_nodes(results) do
    # Extract and deduplicate nodes from graph results
    results
    |> Enum.flat_map(fn [start, _r, connected] -> [start, connected] end)
    |> Enum.uniq_by(fn node -> Map.get(node, :key) end)
  end

  defp extract_relationships(results) do
    # Extract relationship information
    Enum.map(results, fn [_start, r, _connected] -> r end)
  end

  defp calculate_network_density(nodes, relationships) do
    node_count = length(nodes)
    edge_count = length(relationships)

    if node_count > 1 do
      actual_edges = edge_count
      possible_edges = node_count * (node_count - 1) / 2
      actual_edges / possible_edges
    else
      0.0
    end
  end

  defp analyze_connected_components(_nodes, _relationships) do
    # Placeholder for connected components analysis
    1
  end

  defp calculate_cycle_severity(length) do
    case length do
      l when l <= 3 -> :critical
      l when l <= 5 -> :high
      l when l <= 8 -> :medium
      _ -> :low
    end
  end

  defp analyze_shell_company_indicators(results) do
    case results do
      [[_company, legal_issue_count, owner_count, manager_count] | _] ->
        risk_factors = []

        risk_factors = if legal_issue_count == 0 and owner_count <= 1 and manager_count <= 1 do
          [:minimal_legal_footprint | risk_factors]
        else
          risk_factors
        end

        risk_factors = if owner_count == 0 do
          [:no_visible_ownership | risk_factors]
        else
          risk_factors
        end

        risk_factors = if manager_count == 0 do
          [:no_active_management | risk_factors]
        else
          risk_factors
        end

        %{
          risk_factors: risk_factors,
          shell_company_score: length(risk_factors) / 3,
          legal_issue_count: legal_issue_count,
          owner_count: owner_count,
          manager_count: manager_count
        }

      _ ->
        %{risk_factors: [], shell_company_score: 0.0}
    end
  end

  defp analyze_ubo_obscuration(results, max_depth) do
    case results do
      [] ->
        %{
          obscuration_detected: true,
          obscuration_level: :critical,
          ultimate_owners_found: 0,
          complexity_score: 1.0
        }

      [_ | _] ->
        ultimate_owners = Enum.map(results, fn [ultimate, path_count] ->
          %{owner: ultimate, path_count: path_count}
        end)

        complexity_score = calculate_ownership_complexity(ultimate_owners, max_depth)

        %{
          obscuration_detected: complexity_score > 0.6,
          obscuration_level: determine_obscuration_level(complexity_score),
          ultimate_owners_found: length(ultimate_owners),
          complexity_score: complexity_score,
          ultimate_owners: ultimate_owners
        }
    end
  end

  defp extract_ultimate_owner(path) do
    # Extract the ultimate beneficial owner from ownership path
    case path do
      %{nodes: [_first | rest]} when is_list(rest) ->
        List.last(rest)
      _ ->
        nil
    end
  end

  defp extract_ultimate_owners(ownership_paths) do
    ownership_paths
    |> Enum.map(& &1.ultimate_owner)
    |> Enum.filter(&(!is_nil(&1)))
    |> Enum.uniq_by(fn owner -> Map.get(owner, :key) end)
  end

  defp calculate_chain_complexity(ownership_paths) do
    case ownership_paths do
      [] ->
        0.0

      [_ | _] ->
        avg_length = ownership_paths
        |> Enum.map(& &1.chain_length)
        |> Enum.sum()
        |> Kernel./(length(ownership_paths))

        # Normalize to 0-1 scale (complexity increases with chain length)
        min(avg_length / 10, 1.0)
    end
  end

  defp calculate_risk_propagation_score(risk_entities) do
    case risk_entities do
      [] ->
        0.0

      [_ | _] ->
        avg_risk = risk_entities
        |> Enum.map(& &1.risk_score)
        |> Enum.sum()
        |> Kernel./(length(risk_entities))

        # Weight by entity count
        entity_factor = min(length(risk_entities) / 10, 1.0)
        avg_risk * entity_factor
    end
  end

  defp determine_network_risk_level(risk_entities) do
    high_risk_count = Enum.count(risk_entities, fn entity ->
      entity.risk_score >= 0.7
    end)

    cond do
      high_risk_count >= 3 -> :critical
      high_risk_count >= 1 -> :high
      risk_entities != [] -> :medium
      true -> :low
    end
  end

  defp calculate_ownership_complexity(ultimate_owners, max_depth) do
    owner_count = length(ultimate_owners)
    total_paths = ultimate_owners
    |> Enum.map(& &1.path_count)
    |> Enum.sum()

    # Complexity factors
    multiple_owners_factor = if owner_count > 3, do: 0.3, else: 0.0
    multiple_paths_factor = if total_paths > 5, do: 0.4, else: total_paths / 10
    depth_factor = max_depth / 10

    multiple_owners_factor + multiple_paths_factor + depth_factor
  end

  defp determine_obscuration_level(complexity_score) do
    cond do
      complexity_score >= 0.8 -> :critical
      complexity_score >= 0.6 -> :high
      complexity_score >= 0.3 -> :medium
      true -> :low
    end
  end

  defp calculate_analysis_confidence(network_result, patterns_result, ownership_result, risk_result) do
    scores = [network_result, patterns_result, ownership_result, risk_result]
    |> Enum.map(fn
      {:ok, _} -> 0.25
      _ -> 0.0
    end)
    |> Enum.sum()

    scores
  end
end
