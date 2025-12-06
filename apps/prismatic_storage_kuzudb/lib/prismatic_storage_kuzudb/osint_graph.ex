defmodule PrismaticStorageKuzudb.OsintGraph do
  @moduledoc """
  OSINT-optimized graph intelligence operations for entity relationship analysis.

  Provides specialized graph functions for Open Source Intelligence (OSINT)
  investigations, including entity network discovery, suspicious pattern detection,
  influence scoring, and common connection analysis.

  ## OSINT Use Cases

  - **Entity Network Discovery**: Map connections between persons, companies, addresses
  - **Ownership Structure Analysis**: Detect circular ownership, shell companies, UBOs
  - **Influence Scoring**: Calculate entity importance in investigation context
  - **Connection Analysis**: Find hidden links between seemingly unrelated entities
  - **Risk Pattern Detection**: Identify anomalous relationship patterns

  ## Performance Targets

  - Entity network: <200ms for 3-hop networks on 100K entity graphs
  - Pattern detection: <500ms for standard suspicious pattern library
  - Influence scoring: <100ms per entity

  ## Usage

      alias PrismaticStorageKuzudb.OsintGraph

      # Discover entity's network
      {:ok, network} = OsintGraph.find_entity_network(adapter, "person:123", depth: 3)

      # Detect suspicious patterns
      {:ok, patterns} = OsintGraph.detect_suspicious_patterns(adapter, "investigation:456")

      # Calculate influence scores
      {:ok, score} = OsintGraph.calculate_influence_score(adapter, "company:789")

      # Find connections between two entities
      {:ok, connections} = OsintGraph.find_common_connections(adapter,
        "person:1", "company:2")

  """

  alias PrismaticStorageKuzudb.GraphAlgorithms

  require Logger

  @type entity_id :: String.t()
  @type investigation_id :: String.t()
  @type network_map :: %{
          center_entity: entity_id(),
          nodes: [map()],
          edges: [map()],
          depth: integer(),
          statistics: map()
        }
  @type pattern_match :: %{
          pattern_type: atom(),
          severity: :low | :medium | :high | :critical,
          entities: [entity_id()],
          description: String.t(),
          confidence: float()
        }
  @type connection :: %{
          entity_id: entity_id(),
          connection_type: atom(),
          distance: integer(),
          paths: [[entity_id()]]
        }
  @type opts :: keyword()

  # ============================================================================
  # ENTITY NETWORK DISCOVERY
  # ============================================================================

  @doc """
  Discovers the complete network around an entity.

  Maps all connections, relationships, and related entities within specified depth.
  Optimized for OSINT investigation workflows.

  ## Options

  - `:depth` - Maximum relationship depth (default: 3)
  - `:max_nodes` - Maximum nodes to return (default: 500)
  - `:relationship_types` - Filter by relationship types
  - `:entity_types` - Filter by entity types (Person, Company, Address, etc.)
  - `:include_properties` - Include full entity properties (default: true)

  ## Returns

  Network map with:
  - `:center_entity` - The source entity ID
  - `:nodes` - All discovered entities
  - `:edges` - All relationships
  - `:depth` - Actual depth explored
  - `:statistics` - Network metrics

  ## Examples

      # Basic network discovery
      {:ok, network} = OsintGraph.find_entity_network(adapter, "person:john-doe")

      # Limited to ownership relationships
      {:ok, network} = OsintGraph.find_entity_network(adapter, "company:123",
        depth: 4,
        relationship_types: ["OWNS", "CONTROLS", "BENEFICIAL_OWNER"])

      # Only persons and companies
      {:ok, network} = OsintGraph.find_entity_network(adapter, "person:123",
        entity_types: ["Person", "Company"])

  """
  @spec find_entity_network(struct(), entity_id(), opts()) ::
          {:ok, network_map()} | {:error, term()}
  def find_entity_network(adapter, entity_id, opts \\ []) do
    depth = Keyword.get(opts, :depth, 3)
    max_nodes = Keyword.get(opts, :max_nodes, 500)
    relationship_types = Keyword.get(opts, :relationship_types, [])
    entity_types = Keyword.get(opts, :entity_types, [])
    include_properties = Keyword.get(opts, :include_properties, true)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    rel_filter = build_relationship_filter(relationship_types)
    entity_filter = build_entity_filter(entity_types)

    property_projection =
      if include_properties do
        "{id: n.id, labels: labels(n), properties: n.properties, depth: length(path)}"
      else
        "{id: n.id, labels: labels(n), depth: length(path)}"
      end

    cypher_query = """
    MATCH (center {id: $entity_id})
    MATCH path = (center)-[#{rel_filter}*0..#{depth}]-(n)
    #{entity_filter}
    WITH DISTINCT n, path, center
    LIMIT #{max_nodes}
    WITH center,
         COLLECT(DISTINCT n #{property_projection}) AS nodes,
         COLLECT(DISTINCT {
           from: startNode(last(relationships(path))).id,
           to: endNode(last(relationships(path))).id,
           type: type(last(relationships(path))),
           properties: properties(last(relationships(path)))
         }) AS edges
    RETURN center.id AS center_entity,
           nodes,
           [e IN edges WHERE e.from IS NOT NULL] AS edges,
           SIZE(nodes) AS node_count,
           SIZE([e IN edges WHERE e.from IS NOT NULL]) AS edge_count
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"entity_id" => entity_id}
         ) do
      {:ok, [result | _]} when is_map(result) ->
        nodes = Map.get(result, "nodes", [])
        edges = Map.get(result, "edges", [])

        network = %{
          center_entity: entity_id,
          nodes: nodes,
          edges: edges,
          depth: depth,
          statistics: %{
            node_count: Map.get(result, "node_count", length(nodes)),
            edge_count: Map.get(result, "edge_count", length(edges)),
            density: calculate_network_density(length(nodes), length(edges)),
            max_depth_reached: calculate_max_depth(nodes)
          }
        }

        {:ok, network}

      {:ok, []} ->
        {:ok,
         %{
           center_entity: entity_id,
           nodes: [],
           edges: [],
           depth: depth,
           statistics: %{node_count: 0, edge_count: 0, density: 0.0, max_depth_reached: 0}
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Expands an existing network by exploring additional entity connections.

  Useful for iterative investigation when initial network needs expansion.

  ## Options

  - `:from_entities` - List of entity IDs to expand from
  - `:depth` - Additional depth to explore
  - `:exclude_entities` - Entities already in the network

  """
  @spec expand_network(struct(), network_map(), opts()) ::
          {:ok, network_map()} | {:error, term()}
  def expand_network(adapter, existing_network, opts \\ []) do
    from_entities = Keyword.get(opts, :from_entities, [])
    additional_depth = Keyword.get(opts, :depth, 1)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    # Determine expansion points
    expansion_points =
      if Enum.empty?(from_entities) do
        # Use leaf nodes (nodes at max depth) as expansion points
        existing_network.nodes
        |> Enum.filter(fn n -> Map.get(n, "depth", 0) == existing_network.depth end)
        |> Enum.map(fn n -> Map.get(n, "id") end)
      else
        from_entities
      end

    if Enum.empty?(expansion_points) do
      {:ok, existing_network}
    else
      existing_ids =
        existing_network.nodes
        |> Enum.map(fn n -> Map.get(n, "id") end)
        |> MapSet.new()

      cypher_query = """
      UNWIND $expansion_points AS start_id
      MATCH (start {id: start_id})
      MATCH path = (start)-[*1..#{additional_depth}]-(n)
      WHERE NOT n.id IN $existing_ids
      WITH DISTINCT n, path
      RETURN COLLECT(DISTINCT {
        id: n.id,
        labels: labels(n),
        properties: n.properties
      }) AS new_nodes,
      COLLECT(DISTINCT {
        from: startNode(last(relationships(path))).id,
        to: endNode(last(relationships(path))).id,
        type: type(last(relationships(path)))
      }) AS new_edges
      """

      case PrismaticStorageKuzudb.query(adapter, cypher_query,
             timeout: timeout,
             params: %{
               "expansion_points" => expansion_points,
               "existing_ids" => MapSet.to_list(existing_ids)
             }
           ) do
        {:ok, [result | _]} when is_map(result) ->
          new_nodes = Map.get(result, "new_nodes", [])
          new_edges = Map.get(result, "new_edges", [])

          expanded = %{
            existing_network
            | nodes: existing_network.nodes ++ new_nodes,
              edges: existing_network.edges ++ new_edges,
              depth: existing_network.depth + additional_depth,
              statistics: %{
                existing_network.statistics
                | node_count: length(existing_network.nodes) + length(new_nodes),
                  edge_count: length(existing_network.edges) + length(new_edges)
              }
          }

          {:ok, expanded}

        {:ok, []} ->
          {:ok, existing_network}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ============================================================================
  # SUSPICIOUS PATTERN DETECTION
  # ============================================================================

  @doc """
  Detects suspicious patterns within an investigation context.

  Scans the graph for known OSINT red flags and anomalous relationship patterns.

  ## Pattern Types Detected

  - `:circular_ownership` - Ownership loops suggesting control obfuscation
  - `:shell_company` - Companies with minimal activity but complex ownership
  - `:rapid_changes` - Frequent ownership/structure changes
  - `:offshore_connections` - Links to known offshore jurisdictions
  - `:beneficial_owner_obscured` - UBO chains exceeding normal depth
  - `:address_clustering` - Multiple unrelated entities at same address
  - `:director_network` - Suspicious director relationships

  ## Options

  - `:patterns` - List of specific patterns to check (default: all)
  - `:min_severity` - Minimum severity to report (default: :low)
  - `:max_results` - Maximum patterns to return (default: 50)

  ## Examples

      # Check all patterns
      {:ok, patterns} = OsintGraph.detect_suspicious_patterns(adapter, "inv:123")

      # Check specific patterns
      {:ok, patterns} = OsintGraph.detect_suspicious_patterns(adapter, "inv:123",
        patterns: [:circular_ownership, :shell_company])

      # Only high severity
      {:ok, patterns} = OsintGraph.detect_suspicious_patterns(adapter, "inv:123",
        min_severity: :high)

  """
  @spec detect_suspicious_patterns(struct(), investigation_id(), opts()) ::
          {:ok, [pattern_match()]} | {:error, term()}
  def detect_suspicious_patterns(adapter, investigation_id, opts \\ []) do
    patterns_to_check =
      Keyword.get(opts, :patterns, [
        :circular_ownership,
        :shell_company,
        :beneficial_owner_obscured,
        :address_clustering,
        :director_network
      ])

    min_severity = Keyword.get(opts, :min_severity, :low)
    max_results = Keyword.get(opts, :max_results, 50)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 30_000))

    # Run pattern detection queries
    all_patterns =
      patterns_to_check
      |> Task.async_stream(
        fn pattern_type ->
          detect_pattern(adapter, investigation_id, pattern_type, timeout)
        end,
        timeout: timeout + 1000,
        ordered: false
      )
      |> Enum.flat_map(fn
        {:ok, {:ok, patterns}} -> patterns
        _ -> []
      end)
      |> filter_by_severity(min_severity)
      |> Enum.sort_by(& &1.severity, &severity_order/2)
      |> Enum.take(max_results)

    {:ok, all_patterns}
  end

  @doc """
  Runs a specific suspicious pattern detection query.

  Lower-level function for targeted pattern analysis.
  """
  @spec detect_pattern(struct(), investigation_id(), atom(), integer()) ::
          {:ok, [pattern_match()]} | {:error, term()}
  def detect_pattern(adapter, investigation_id, pattern_type, timeout \\ 15_000)

  def detect_pattern(adapter, _investigation_id, :circular_ownership, timeout) do
    cypher_query = """
    MATCH (c:Company)
    MATCH path = (c)-[:OWNS|CONTROLS*2..6]-(c)
    WITH c, [n IN nodes(path) | n.id] AS cycle_entities
    WHERE SIZE(cycle_entities) >= 3
    RETURN DISTINCT cycle_entities AS entities
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        patterns =
          Enum.map(results, fn r ->
            %{
              pattern_type: :circular_ownership,
              severity: :high,
              entities: Map.get(r, "entities", []),
              description: "Circular ownership structure detected",
              confidence: 0.85
            }
          end)

        {:ok, patterns}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def detect_pattern(adapter, _investigation_id, :shell_company, timeout) do
    cypher_query = """
    MATCH (c:Company)
    WHERE c.properties.employee_count <= 1
       OR c.properties.revenue = 0
       OR c.properties.activity_level = 'dormant'
    MATCH (c)-[:OWNS|CONTROLS*1..3]->(other:Company)
    WITH c, COUNT(DISTINCT other) AS controlled_count
    WHERE controlled_count >= 2
    RETURN c.id AS entity,
           controlled_count,
           c.properties AS properties
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        patterns =
          Enum.map(results, fn r ->
            %{
              pattern_type: :shell_company,
              severity: :medium,
              entities: [Map.get(r, "entity")],
              description:
                "Potential shell company: minimal activity but controls #{Map.get(r, "controlled_count", 0)} entities",
              confidence: 0.7
            }
          end)

        {:ok, patterns}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def detect_pattern(adapter, _investigation_id, :beneficial_owner_obscured, timeout) do
    cypher_query = """
    MATCH path = (p:Person)-[:OWNS|CONTROLS|BENEFICIAL_OWNER*5..10]->(c:Company)
    WITH p, c, length(path) AS chain_length
    WHERE chain_length >= 5
    RETURN p.id AS person,
           c.id AS company,
           chain_length
    ORDER BY chain_length DESC
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        patterns =
          Enum.map(results, fn r ->
            %{
              pattern_type: :beneficial_owner_obscured,
              severity: :high,
              entities: [Map.get(r, "person"), Map.get(r, "company")],
              description:
                "Deep ownership chain (#{Map.get(r, "chain_length", 0)} levels) obscures beneficial owner",
              confidence: 0.8
            }
          end)

        {:ok, patterns}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def detect_pattern(adapter, _investigation_id, :address_clustering, timeout) do
    cypher_query = """
    MATCH (a:Address)<-[:REGISTERED_AT|LOCATED_AT]-(e)
    WITH a, COLLECT(DISTINCT e.id) AS entities_at_address, COUNT(DISTINCT e) AS entity_count
    WHERE entity_count >= 10
    RETURN a.id AS address,
           entities_at_address,
           entity_count
    ORDER BY entity_count DESC
    LIMIT 10
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        patterns =
          Enum.map(results, fn r ->
            %{
              pattern_type: :address_clustering,
              severity: :medium,
              entities: Map.get(r, "entities_at_address", []),
              description:
                "#{Map.get(r, "entity_count", 0)} entities registered at same address (potential nominee address)",
              confidence: 0.75
            }
          end)

        {:ok, patterns}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def detect_pattern(adapter, _investigation_id, :director_network, timeout) do
    cypher_query = """
    MATCH (p:Person)-[:DIRECTOR_OF]->(c1:Company)
    MATCH (p)-[:DIRECTOR_OF]->(c2:Company)
    WHERE c1 <> c2
    WITH p, COUNT(DISTINCT c1) AS directorships
    WHERE directorships >= 5
    MATCH (p)-[:DIRECTOR_OF]->(companies:Company)
    WITH p, directorships, COLLECT(DISTINCT companies.id) AS company_list
    RETURN p.id AS person,
           directorships,
           company_list
    ORDER BY directorships DESC
    LIMIT 20
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        patterns =
          Enum.map(results, fn r ->
            severity = if Map.get(r, "directorships", 0) >= 10, do: :high, else: :medium

            %{
              pattern_type: :director_network,
              severity: severity,
              entities: [Map.get(r, "person") | Map.get(r, "company_list", [])],
              description: "Person holds #{Map.get(r, "directorships", 0)} directorships (potential nominee)",
              confidence: 0.7
            }
          end)

        {:ok, patterns}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def detect_pattern(_adapter, _investigation_id, pattern_type, _timeout) do
    Logger.warning("Unknown pattern type: #{pattern_type}")
    {:ok, []}
  end

  # ============================================================================
  # INFLUENCE SCORING
  # ============================================================================

  @doc """
  Calculates the influence score for an entity within its network.

  Influence is measured by considering:
  - Number and quality of connections
  - Centrality in the network
  - Control over other entities
  - Information flow potential

  ## Options

  - `:context` - Investigation context for relative scoring
  - `:algorithm` - Scoring algorithm (:combined, :pagerank, :control_based)

  ## Returns

  Float between 0.0 (no influence) and 1.0 (maximum influence).

  ## Examples

      {:ok, score} = OsintGraph.calculate_influence_score(adapter, "person:ceo")
      # => {:ok, 0.87}

  """
  @spec calculate_influence_score(struct(), entity_id(), opts()) ::
          {:ok, float()} | {:error, term()}
  def calculate_influence_score(adapter, entity_id, opts \\ []) do
    algorithm = Keyword.get(opts, :algorithm, :combined)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    case algorithm do
      :combined ->
        calculate_combined_influence(adapter, entity_id, timeout)

      :pagerank ->
        calculate_pagerank_influence(adapter, entity_id, timeout)

      :control_based ->
        calculate_control_influence(adapter, entity_id, timeout)

      _ ->
        {:error, :unknown_algorithm}
    end
  end

  defp calculate_combined_influence(adapter, entity_id, timeout) do
    # Combine multiple metrics
    cypher_query = """
    MATCH (e {id: $entity_id})

    // Direct connections
    OPTIONAL MATCH (e)-[r1]-()
    WITH e, COUNT(DISTINCT r1) AS direct_connections

    // Entities controlled
    OPTIONAL MATCH (e)-[:OWNS|CONTROLS*1..3]->(controlled)
    WITH e, direct_connections, COUNT(DISTINCT controlled) AS controlled_count

    // Incoming influence (who looks to this entity)
    OPTIONAL MATCH (other)-[:OWNS|CONTROLS|REPORTS_TO]->(e)
    WITH e, direct_connections, controlled_count, COUNT(DISTINCT other) AS incoming_influence

    // Calculate composite score
    WITH e,
         direct_connections,
         controlled_count,
         incoming_influence,
         (direct_connections * 0.3 +
          controlled_count * 0.4 +
          incoming_influence * 0.3) AS raw_score

    RETURN direct_connections,
           controlled_count,
           incoming_influence,
           raw_score
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"entity_id" => entity_id}
         ) do
      {:ok, [result | _]} when is_map(result) ->
        raw_score = Map.get(result, "raw_score", 0)
        # Normalize to 0-1 range using sigmoid-like function
        normalized = 1.0 / (1.0 + :math.exp(-raw_score / 10.0 + 2))
        {:ok, Float.round(normalized, 4)}

      {:ok, []} ->
        {:ok, 0.0}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp calculate_pagerank_influence(adapter, entity_id, timeout) do
    case GraphAlgorithms.centrality_measures(adapter, [entity_id], :pagerank, timeout: timeout) do
      {:ok, scores} ->
        score = Map.get(scores, entity_id, 0.0)
        {:ok, Float.round(score, 4)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp calculate_control_influence(adapter, entity_id, timeout) do
    cypher_query = """
    MATCH (e {id: $entity_id})
    OPTIONAL MATCH path = (e)-[:OWNS|CONTROLS*1..5]->(controlled)
    WITH e, controlled, length(path) AS distance
    WITH e, SUM(CASE WHEN controlled IS NOT NULL THEN 1.0 / distance ELSE 0 END) AS control_score
    RETURN control_score
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"entity_id" => entity_id}
         ) do
      {:ok, [result | _]} when is_map(result) ->
        control_score = Map.get(result, "control_score", 0)
        # Normalize
        normalized = min(1.0, control_score / 10.0)
        {:ok, Float.round(normalized, 4)}

      {:ok, []} ->
        {:ok, 0.0}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Ranks all entities in a network by influence score.

  Useful for identifying key players in an investigation.

  ## Options

  - `:limit` - Maximum entities to return (default: 20)
  - `:entity_types` - Filter by entity types

  """
  @spec rank_by_influence(struct(), opts()) ::
          {:ok, [{entity_id(), float()}]} | {:error, term()}
  def rank_by_influence(adapter, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    entity_types = Keyword.get(opts, :entity_types, [])
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 30_000))

    entity_filter = build_entity_filter(entity_types)

    cypher_query = """
    MATCH (e)
    #{entity_filter}
    OPTIONAL MATCH (e)-[r]-()
    WITH e, COUNT(DISTINCT r) AS connections
    OPTIONAL MATCH (e)-[:OWNS|CONTROLS*1..3]->(controlled)
    WITH e, connections, COUNT(DISTINCT controlled) AS controlled_count
    WITH e, (connections * 0.4 + controlled_count * 0.6) AS influence_score
    RETURN e.id AS entity_id, influence_score
    ORDER BY influence_score DESC
    LIMIT #{limit}
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout, params: %{}) do
      {:ok, results} when is_list(results) ->
        # Normalize scores
        max_score =
          results
          |> Enum.map(fn r -> Map.get(r, "influence_score", 0) end)
          |> Enum.max(fn -> 1 end)

        max_score_safe = if is_number(max_score) and max_score > 0, do: max_score, else: 1

        ranked =
          Enum.map(results, fn r ->
            score = Map.get(r, "influence_score", 0)
            score_float = if is_number(score), do: score / 1, else: 0.0
            normalized = score_float / max_score_safe
            {Map.get(r, "entity_id"), Float.round(normalized, 4)}
          end)

        {:ok, ranked}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # CONNECTION ANALYSIS
  # ============================================================================

  @doc """
  Finds common connections between two entities.

  Identifies shared relationships, mutual connections, and common associates.

  ## Options

  - `:max_depth` - Maximum hops to search (default: 3)
  - `:max_results` - Maximum connections to return (default: 50)
  - `:relationship_types` - Filter by relationship types

  ## Returns

  List of common connections with:
  - `:entity_id` - The connecting entity
  - `:connection_type` - Type of connection
  - `:distance` - Combined distance from both source entities
  - `:paths` - Paths through which entities connect

  ## Examples

      {:ok, connections} = OsintGraph.find_common_connections(adapter,
        "person:suspect-a", "person:suspect-b")

      # Filter to business connections only
      {:ok, connections} = OsintGraph.find_common_connections(adapter,
        "company:a", "company:b",
        relationship_types: ["OWNS", "PARTNER", "SUPPLIER"])

  """
  @spec find_common_connections(struct(), entity_id(), entity_id(), opts()) ::
          {:ok, [connection()]} | {:error, term()}
  def find_common_connections(adapter, entity_a, entity_b, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 3)
    max_results = Keyword.get(opts, :max_results, 50)
    relationship_types = Keyword.get(opts, :relationship_types, [])
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    rel_filter = build_relationship_filter(relationship_types)

    cypher_query = """
    MATCH (a {id: $entity_a}), (b {id: $entity_b})
    MATCH path1 = (a)-[#{rel_filter}*1..#{max_depth}]-(common)
    MATCH path2 = (b)-[#{rel_filter}*1..#{max_depth}]-(common)
    WHERE a <> common AND b <> common
    WITH common,
         length(path1) AS dist_a,
         length(path2) AS dist_b,
         [node in nodes(path1) | node.id] AS path_from_a,
         [node in nodes(path2) | node.id] AS path_from_b
    WITH common.id AS entity_id,
         labels(common) AS entity_labels,
         dist_a + dist_b AS total_distance,
         COLLECT(DISTINCT {from_a: path_from_a, from_b: path_from_b}) AS paths
    RETURN entity_id,
           entity_labels,
           total_distance,
           paths
    ORDER BY total_distance ASC
    LIMIT #{max_results}
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"entity_a" => entity_a, "entity_b" => entity_b}
         ) do
      {:ok, results} when is_list(results) ->
        connections =
          Enum.map(results, fn r ->
            %{
              entity_id: r["entity_id"],
              connection_type: determine_connection_type(r["entity_labels"]),
              distance: r["total_distance"],
              paths: Map.get(r, "paths", [])
            }
          end)

        {:ok, connections}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Finds the shortest connection path between two entities.

  Optimized for quick "how are they connected?" queries.

  """
  @spec find_shortest_connection(struct(), entity_id(), entity_id(), opts()) ::
          {:ok, map()} | {:error, :no_connection | term()}
  def find_shortest_connection(adapter, entity_a, entity_b, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 6)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    case GraphAlgorithms.shortest_path(adapter, entity_a, entity_b,
           max_depth: max_depth,
           timeout: timeout
         ) do
      {:ok, path} ->
        {:ok,
         %{
           connected: true,
           distance: length(Map.get(path, :edges, [])),
           path: path
         }}

      {:error, :no_path} ->
        {:error, :no_connection}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Analyzes the relationship strength between two entities.

  Considers:
  - Number of connection paths
  - Relationship types
  - Directness of connections
  - Shared associations

  """
  @spec analyze_relationship_strength(struct(), entity_id(), entity_id(), opts()) ::
          {:ok, map()} | {:error, term()}
  def analyze_relationship_strength(adapter, entity_a, entity_b, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 4)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    cypher_query = """
    MATCH (a {id: $entity_a}), (b {id: $entity_b})

    // Direct relationship
    OPTIONAL MATCH (a)-[direct]-(b)
    WITH a, b, COUNT(DISTINCT direct) AS direct_count, COLLECT(DISTINCT type(direct)) AS direct_types

    // Indirect paths
    OPTIONAL MATCH path = (a)-[*2..#{max_depth}]-(b)
    WITH a, b, direct_count, direct_types,
         COUNT(DISTINCT path) AS indirect_paths,
         AVG(length(path)) AS avg_path_length

    // Common connections
    OPTIONAL MATCH (a)-[]-(common)-[]-(b)
    WITH a, b, direct_count, direct_types, indirect_paths, avg_path_length,
         COUNT(DISTINCT common) AS common_connections

    RETURN direct_count,
           direct_types,
           indirect_paths,
           avg_path_length,
           common_connections
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"entity_a" => entity_a, "entity_b" => entity_b}
         ) do
      {:ok, [result | _]} when is_map(result) ->
        direct_count = Map.get(result, "direct_count", 0)
        indirect_paths = Map.get(result, "indirect_paths", 0)
        common_connections = Map.get(result, "common_connections", 0)
        avg_path = Map.get(result, "avg_path_length", 0)

        # Calculate strength score (0.0 to 1.0)
        strength =
          cond do
            direct_count > 0 -> 0.8 + min(0.2, direct_count * 0.05)
            indirect_paths > 0 -> 0.3 + min(0.4, indirect_paths * 0.02 / max(avg_path, 1))
            common_connections > 0 -> 0.1 + min(0.2, common_connections * 0.02)
            true -> 0.0
          end

        analysis = %{
          entity_a: entity_a,
          entity_b: entity_b,
          strength: Float.round(strength, 4),
          direct_relationship: direct_count > 0,
          direct_types: Map.get(result, "direct_types", []),
          indirect_paths: indirect_paths,
          average_path_length: avg_path,
          common_connections: common_connections
        }

        {:ok, analysis}

      {:ok, []} ->
        {:ok,
         %{
           entity_a: entity_a,
           entity_b: entity_b,
           strength: 0.0,
           direct_relationship: false,
           direct_types: [],
           indirect_paths: 0,
           average_path_length: 0,
           common_connections: 0
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # ULTIMATE BENEFICIAL OWNER (UBO) ANALYSIS
  # ============================================================================

  @doc """
  Traces ultimate beneficial owners (UBOs) for a company.

  Follows ownership chains to identify natural persons with significant control.

  ## Options

  - `:threshold` - Minimum ownership percentage to consider (default: 25.0)
  - `:max_depth` - Maximum ownership chain depth (default: 10)

  ## Returns

  List of potential UBOs with ownership percentage and path.

  """
  @spec trace_beneficial_owners(struct(), entity_id(), opts()) ::
          {:ok, [map()]} | {:error, term()}
  def trace_beneficial_owners(adapter, company_id, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 25.0)
    max_depth = Keyword.get(opts, :max_depth, 10)
    timeout = Keyword.get(opts, :timeout, Map.get(adapter.config, :timeout, 15_000))

    cypher_query = """
    MATCH (company {id: $company_id})
    MATCH path = (person:Person)-[:OWNS|CONTROLS|BENEFICIAL_OWNER*1..#{max_depth}]->(company)
    WITH person, path,
         REDUCE(pct = 100.0, r in relationships(path) |
           pct * COALESCE(r.ownership_percentage, 100.0) / 100.0
         ) AS effective_ownership
    WHERE effective_ownership >= $threshold
    WITH person.id AS ubo_id,
         person.properties AS ubo_properties,
         effective_ownership,
         [n in nodes(path) | n.id] AS ownership_path
    RETURN ubo_id, ubo_properties, effective_ownership, ownership_path
    ORDER BY effective_ownership DESC
    """

    case PrismaticStorageKuzudb.query(adapter, cypher_query,
           timeout: timeout,
           params: %{"company_id" => company_id, "threshold" => threshold}
         ) do
      {:ok, results} when is_list(results) ->
        ubos =
          Enum.map(results, fn r ->
            ownership = r["effective_ownership"] || 0
            ownership_float = if is_number(ownership), do: ownership / 1, else: 0.0

            %{
              ubo_id: r["ubo_id"],
              properties: Map.get(r, "ubo_properties", %{}),
              effective_ownership: Float.round(ownership_float, 2),
              ownership_path: Map.get(r, "ownership_path", []),
              is_direct: length(Map.get(r, "ownership_path", [])) <= 2
            }
          end)

        {:ok, ubos}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp build_relationship_filter([]), do: ""

  defp build_relationship_filter(types) when is_list(types) do
    type_str = types |> Enum.map(&String.upcase/1) |> Enum.join("|")
    ":#{type_str}"
  end

  defp build_entity_filter([]), do: ""

  defp build_entity_filter(types) when is_list(types) do
    type_conditions =
      types
      |> Enum.map(fn t -> "'#{t}' IN labels(n)" end)
      |> Enum.join(" OR ")

    "WHERE #{type_conditions}"
  end

  defp calculate_network_density(node_count, _edge_count) when node_count <= 1, do: 0.0

  defp calculate_network_density(node_count, edge_count) do
    max_edges = node_count * (node_count - 1) / 2
    if max_edges > 0, do: Float.round(edge_count / max_edges, 4), else: 0.0
  end

  defp calculate_max_depth(nodes) do
    nodes
    |> Enum.map(fn n -> Map.get(n, "depth", 0) end)
    |> Enum.max(fn -> 0 end)
  end

  defp filter_by_severity(patterns, min_severity) do
    min_order = severity_to_order(min_severity)

    Enum.filter(patterns, fn p ->
      severity_to_order(p.severity) >= min_order
    end)
  end

  defp severity_to_order(:low), do: 1
  defp severity_to_order(:medium), do: 2
  defp severity_to_order(:high), do: 3
  defp severity_to_order(:critical), do: 4
  defp severity_to_order(_), do: 0

  defp severity_order(s1, s2) do
    severity_to_order(s1) >= severity_to_order(s2)
  end

  defp determine_connection_type(labels) when is_list(labels) do
    cond do
      "Person" in labels -> :person
      "Company" in labels -> :company
      "Address" in labels -> :address
      "Document" in labels -> :document
      true -> :entity
    end
  end

  defp determine_connection_type(_), do: :entity
end
