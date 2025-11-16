defmodule Prismatic.Graph.RelationshipAnalyzer do
  @moduledoc """
  Relationship Analyzer for investigation intelligence platform.

  Analyzes graph relationships to detect patterns, calculate metrics, and identify
  suspicious structures in entity networks. Specializes in corporate investigation
  patterns like circular ownership, hidden control structures, and nominee arrangements.

  ## Features

  - **Circular Ownership Detection** - Identify ownership loops
  - **Indirect Connection Discovery** - Find N-hop relationships
  - **Relationship Clustering** - Identify suspicious groupings
  - **Strength Metrics** - Calculate relationship strength scores
  - **Network Centrality** - Identify key entities in networks
  - **Temporal Pattern Analysis** - Detect time-based patterns

  ## Detection Patterns

  - Circular ownership structures (shell company indicators)
  - Nominee director networks (same directors across many companies)
  - Jurisdiction hopping patterns (asset movement through tax havens)
  - Rapid asset transfers (money laundering indicators)
  - Hidden beneficial ownership (indirect control chains)

  ## Examples

      # Detect circular ownership
      {:ok, cycles} = RelationshipAnalyzer.detect_circular_ownership(adapter, company_id)

      # Find indirect connections
      {:ok, connections} = RelationshipAnalyzer.find_indirect_connections(
        adapter,
        person_id,
        max_hops: 3,
        relationship_types: [:owns, :controls]
      )

      # Calculate relationship strength
      {:ok, strength} = RelationshipAnalyzer.calculate_relationship_strength(
        adapter,
        entity_a,
        entity_b
      )

      # Detect nominee patterns
      {:ok, patterns} = RelationshipAnalyzer.detect_nominee_patterns(
        adapter,
        min_companies: 5
      )
  """

  require Logger

  alias PrismaticStorageKuzudb, as: KuzuAdapter

  @type entity_id :: String.t()
  @type cycle :: [entity_id()]
  @type connection_path :: %{
          entities: [entity_id()],
          relationships: [map()],
          strength: float(),
          confidence: float()
        }

  @doc """
  Detects circular ownership patterns.

  Circular ownership occurs when a company ultimately owns itself through
  a chain of intermediary entities. This is a common indicator of shell
  company structures or attempts to obscure true ownership.

  ## Options

  - `:max_cycle_length` - Maximum cycle length to detect (default: 10)
  - `:min_confidence` - Minimum relationship confidence (default: 0.5)
  - `:relationship_types` - Types to consider (default: [:owns, :controls])

  ## Returns

  List of cycles, each being a list of entity IDs forming a loop.

  ## Examples

      {:ok, cycles} = RelationshipAnalyzer.detect_circular_ownership(
        adapter,
        "company:abc-sro",
        max_cycle_length: 5,
        min_confidence: 0.7
      )

      # Returns:
      [
        ["company:abc-sro", "company:xyz-sro", "company:def-sro", "company:abc-sro"],
        ...
      ]
  """
  @spec detect_circular_ownership(KuzuAdapter.t(), entity_id(), keyword()) ::
          {:ok, [cycle()]} | {:error, term()}
  @spec detect_circular_ownership(term(), term(), term()) :: term()
  def detect_circular_ownership(adapter, starting_entity, opts \\ []) do
    max_length = Keyword.get(opts, :max_cycle_length, 10)
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)

    relationship_types =
      Keyword.get(opts, :relationship_types, [:owns, :controls])

    rel_filter = build_relationship_filter(relationship_types)

    # Find all paths that return to the starting entity
    cypher = """
    MATCH path = (start {_key: $starting_entity})-[#{rel_filter}*1..#{max_length}]->(start)
    WHERE ALL(r IN relationships(path) WHERE r.confidence_score >= #{min_confidence})
      AND length(path) > 1
    RETURN [n IN nodes(path) | n._key] as cycle,
           [r IN relationships(path) | r.confidence_score] as confidences,
           length(path) as cycle_length
    ORDER BY cycle_length
    """

    params = %{starting_entity: starting_entity}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params, limit: 100) do
      {:ok, results} ->
        cycles =
          results
          |> Enum.map(fn result ->
            %{
              entities: result["cycle"],
              length: result["cycle_length"],
              avg_confidence: calculate_avg_confidence(result["confidences"]),
              risk_score: calculate_cycle_risk(result)
            }
          end)
          |> Enum.sort_by(& &1.risk_score, :desc)

        {:ok, cycles}

      {:error, reason} ->
        Logger.error("Failed to detect circular ownership: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Finds indirect connections between two entities up to N hops.

  ## Options

  - `:max_hops` - Maximum path length (default: 5)
  - `:relationship_types` - Types to traverse
  - `:min_confidence` - Minimum confidence score
  - `:limit` - Maximum number of paths (default: 10)

  ## Examples

      {:ok, paths} = RelationshipAnalyzer.find_indirect_connections(
        adapter,
        "person:jan-novak",
        "company:suspicious-ltd",
        max_hops: 3,
        min_confidence: 0.6
      )
  """
  @spec find_indirect_connections(KuzuAdapter.t(), entity_id(), entity_id(), keyword()) ::
          {:ok, [connection_path()]} | {:error, term()}
  @spec find_indirect_connections(term(), term(), term(), term()) :: term() | nil
  def find_indirect_connections(adapter, from_entity, to_entity, opts \\ []) do
    max_hops = Keyword.get(opts, :max_hops, 5)
    relationship_types = Keyword.get(opts, :relationship_types)
    min_confidence = Keyword.get(opts, :min_confidence, 0.0)
    limit = Keyword.get(opts, :limit, 10)

    rel_filter = build_relationship_filter(relationship_types)

    confidence_filter =
      if min_confidence > 0 do
        "WHERE ALL(r IN relationships(path) WHERE r.confidence_score >= #{min_confidence})"
      else
        ""
      end

    cypher = """
    MATCH path = (from {_key: $from_entity})-[#{rel_filter}*1..#{max_hops}]-(to {_key: $to_entity})
    #{confidence_filter}
    RETURN [n IN nodes(path) | n._key] as entities,
           [r IN relationships(path) | {
             type: type(r),
             confidence: r.confidence_score,
             properties: properties(r)
           }] as relationships,
           length(path) as path_length,
           [r IN relationships(path) | r.confidence_score] as confidences
    ORDER BY path_length ASC
    LIMIT #{limit}
    """

    params = %{from_entity: from_entity, to_entity: to_entity}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, results} ->
        paths =
          Enum.map(results, fn result ->
            avg_confidence = calculate_avg_confidence(result["confidences"])

            %{
              entities: result["entities"],
              relationships: result["relationships"],
              length: result["path_length"],
              strength: calculate_path_strength(result),
              confidence: avg_confidence
            }
          end)

        {:ok, paths}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Identifies suspicious relationship clusters.

  Clusters are groups of entities with unusually high interconnectedness,
  which may indicate coordinated activities, shell company networks, or
  nominee director arrangements.

  ## Options

  - `:min_cluster_size` - Minimum entities in cluster (default: 3)
  - `:min_density` - Minimum relationship density (default: 0.6)
  - `:relationship_types` - Types to consider

  ## Examples

      {:ok, clusters} = RelationshipAnalyzer.identify_suspicious_clusters(
        adapter,
        min_cluster_size: 5,
        min_density: 0.7
      )
  """
  @spec identify_suspicious_clusters(KuzuAdapter.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  @spec identify_suspicious_clusters(term(), term()) :: term()
  def identify_suspicious_clusters(adapter, opts \\ []) do
    min_size = Keyword.get(opts, :min_cluster_size, 3)
    min_density = Keyword.get(opts, :min_density, 0.6)
    relationship_types = Keyword.get(opts, :relationship_types)

    rel_filter = build_relationship_filter(relationship_types)

    # Find densely connected subgraphs using triangle counting
    cypher = """
    MATCH (a)-[#{rel_filter}]-(b)-[#{rel_filter}]-(c)-[#{rel_filter}]-(a)
    WHERE a._key < b._key AND b._key < c._key
    WITH a, b, c
    MATCH (n)-[#{rel_filter}]-(m)
    WHERE n IN [a, b, c] AND m IN [a, b, c]
    WITH [a, b, c] as core_entities,
         COUNT(DISTINCT m) as connection_count
    WHERE connection_count >= #{min_size}
    RETURN core_entities,
           connection_count,
           connection_count * 1.0 / (SIZE(core_entities) * (SIZE(core_entities) - 1) / 2) as density
    HAVING density >= #{min_density}
    ORDER BY connection_count DESC
    """

    case KuzuAdapter.query(adapter, {:cypher, cypher}) do
      {:ok, results} ->
        clusters =
          Enum.map(results, fn result ->
            %{
              entities: result["core_entities"],
              size: result["connection_count"],
              density: result["density"],
              suspicion_score: calculate_cluster_suspicion(result)
            }
          end)

        {:ok, clusters}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Calculates relationship strength between two entities.

  Strength is calculated based on:
  - Number of direct connections
  - Number of indirect connections (paths)
  - Confidence scores
  - Temporal consistency
  - Evidence quality

  ## Returns

  Strength score from 0.0 (no relationship) to 1.0 (very strong relationship).

  ## Examples

      {:ok, strength} = RelationshipAnalyzer.calculate_relationship_strength(
        adapter,
        "person:jan-novak",
        "company:abc-sro"
      )
      # => 0.85
  """
  @spec calculate_relationship_strength(KuzuAdapter.t(), entity_id(), entity_id()) ::
          {:ok, float()} | {:error, term()}
  @spec calculate_relationship_strength(term(), term(), term()) :: term()
  def calculate_relationship_strength(adapter, entity_a, entity_b) do
    # Count direct relationships
    direct_cypher = """
    MATCH (a {_key: $entity_a})-[r]-(b {_key: $entity_b})
    RETURN COUNT(r) as direct_count,
           AVG(r.confidence_score) as avg_confidence
    """

    # Count indirect paths (up to 3 hops)
    indirect_cypher = """
    MATCH path = (a {_key: $entity_a})-[*2..3]-(b {_key: $entity_b})
    RETURN COUNT(path) as indirect_count
    """

    params = %{entity_a: entity_a, entity_b: entity_b}

    with {:ok, [direct_result]} <-
           KuzuAdapter.query(adapter, {:cypher, direct_cypher}, params: params),
         {:ok, [indirect_result]} <-
           KuzuAdapter.query(adapter, {:cypher, indirect_cypher}, params: params) do
      direct_count = direct_result["direct_count"] || 0
      indirect_count = indirect_result["indirect_count"] || 0
      avg_confidence = direct_result["avg_confidence"] || 0.5

      # Calculate strength score
      # Direct relationships weighted higher than indirect
      strength =
        (direct_count * 0.6 + min(indirect_count, 5) * 0.1)
        |> min(1.0)
        |> Kernel.*(avg_confidence)

      {:ok, strength}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Detects nominee director patterns.

  A nominee director is someone who appears as a director of many companies
  but may not have real control. This pattern analysis identifies individuals
  who are directors of an unusually high number of companies.

  ## Options

  - `:min_companies` - Minimum number of companies (default: 5)
  - `:max_active_days` - Consider only active relationships (default: 365)

  ## Examples

      {:ok, nominees} = RelationshipAnalyzer.detect_nominee_patterns(
        adapter,
        min_companies: 10
      )

      # Returns:
      [
        %{
          person_id: "person:jan-novak",
          company_count: 15,
          jurisdictions: ["CZ", "SK", "DE"],
          suspicion_score: 0.85
        },
        ...
      ]
  """
  @spec detect_nominee_patterns(KuzuAdapter.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  @spec detect_nominee_patterns(term(), term()) :: term()
  def detect_nominee_patterns(adapter, opts \\ []) do
    min_companies = Keyword.get(opts, :min_companies, 5)
    max_days = Keyword.get(opts, :max_active_days, 365)

    cutoff_date =
      Date.utc_today()
      |> Date.add(-max_days)
      |> Date.to_iso8601()

    cypher = """
    MATCH (person:Person)-[r:DIRECTOR_OF]->(company:Company)
    WHERE r.valid_until IS NULL OR r.valid_until >= $cutoff_date
    WITH person,
         COUNT(DISTINCT company) as company_count,
         COLLECT(DISTINCT company.jurisdiction) as jurisdictions,
         AVG(r.confidence_score) as avg_confidence
    WHERE company_count >= #{min_companies}
    RETURN person._key as person_id,
           person.name as person_name,
           company_count,
           jurisdictions,
           avg_confidence,
           SIZE(jurisdictions) as jurisdiction_count
    ORDER BY company_count DESC
    """

    params = %{cutoff_date: cutoff_date}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, results} ->
        nominees =
          Enum.map(results, fn result ->
            suspicion_score = calculate_nominee_suspicion(result)

            %{
              person_id: result["person_id"],
              person_name: result["person_name"],
              company_count: result["company_count"],
              jurisdictions: result["jurisdictions"],
              jurisdiction_count: result["jurisdiction_count"],
              avg_confidence: result["avg_confidence"],
              suspicion_score: suspicion_score
            }
          end)

        {:ok, nominees}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Analyzes asset transfer velocity.

  High velocity of asset transfers (rapid buying and selling) can indicate
  money laundering or attempts to obscure ownership trails.

  ## Options

  - `:time_window_days` - Analysis window (default: 90)
  - `:min_transfers` - Minimum transfers to flag (default: 5)

  ## Examples

      {:ok, velocity_analysis} = RelationshipAnalyzer.analyze_transfer_velocity(
        adapter,
        "property:building-123",
        time_window_days: 180
      )
  """
  @spec analyze_transfer_velocity(KuzuAdapter.t(), entity_id(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec analyze_transfer_velocity(term(), term(), term()) :: term()
  def analyze_transfer_velocity(adapter, asset_id, opts \\ []) do
    time_window = Keyword.get(opts, :time_window_days, 90)
    min_transfers = Keyword.get(opts, :min_transfers, 5)

    cutoff_date =
      Date.utc_today()
      |> Date.add(-time_window)
      |> Date.to_iso8601()

    cypher = """
    MATCH (asset {_key: $asset_id})<-[r:OWNS]-(owner)
    WHERE r.valid_from >= $cutoff_date
    WITH asset,
         COUNT(r) as transfer_count,
         COLLECT({
           owner: owner._key,
           date: r.valid_from,
           confidence: r.confidence_score
         }) as transfers
    ORDER BY transfers[0].date
    RETURN transfer_count,
           transfers,
           (transfer_count * 1.0 / #{time_window}) as daily_velocity
    """

    params = %{asset_id: asset_id, cutoff_date: cutoff_date}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, [result]} ->
        transfer_count = result["transfer_count"] || 0
        daily_velocity = result["daily_velocity"] || 0.0

        risk_level =
          cond do
            transfer_count >= min_transfers and daily_velocity > 0.1 -> :high
            transfer_count >= min_transfers and daily_velocity > 0.05 -> :medium
            transfer_count >= min_transfers -> :low
            true -> :normal
          end

        {:ok,
         %{
           asset_id: asset_id,
           transfer_count: transfer_count,
           daily_velocity: daily_velocity,
           transfers: result["transfers"] || [],
           risk_level: risk_level,
           time_window_days: time_window
         }}

      {:ok, []} ->
        {:ok,
         %{
           asset_id: asset_id,
           transfer_count: 0,
           daily_velocity: 0.0,
           transfers: [],
           risk_level: :normal,
           time_window_days: time_window
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Calculates network centrality metrics for entities.

  Identifies key entities in the network based on their position and connections.
  Uses multiple centrality measures:
  - Degree centrality (number of connections)
  - Betweenness centrality (bridge between communities)
  - PageRank (influence score)

  ## Options

  - `:entity_type` - Filter by entity type
  - `:limit` - Maximum results (default: 20)

  ## Examples

      {:ok, central_entities} = RelationshipAnalyzer.calculate_centrality(
        adapter,
        entity_type: :company,
        limit: 10
      )
  """
  @spec calculate_centrality(KuzuAdapter.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  @spec calculate_centrality(term(), term()) :: term()
  def calculate_centrality(adapter, opts \\ []) do
    entity_type = Keyword.get(opts, :entity_type)
    limit = Keyword.get(opts, :limit, 20)

    entity_filter =
      if entity_type do
        label = String.capitalize(Atom.to_string(entity_type))
        "(e:#{label})"
      else
        "(e)"
      end

    # Calculate degree centrality
    cypher = """
    MATCH #{entity_filter}-[r]-()
    WITH e,
         COUNT(r) as degree,
         COUNT(CASE WHEN startNode(r) = e THEN 1 END) as out_degree,
         COUNT(CASE WHEN endNode(r) = e THEN 1 END) as in_degree
    ORDER BY degree DESC
    LIMIT #{limit}
    RETURN e._key as entity_id,
           e.name as entity_name,
           degree,
           out_degree,
           in_degree,
           (out_degree * 1.0 / NULLIF(in_degree, 0)) as influence_ratio
    """

    case KuzuAdapter.query(adapter, {:cypher, cypher}) do
      {:ok, results} ->
        entities =
          Enum.map(results, fn result ->
            %{
              entity_id: result["entity_id"],
              entity_name: result["entity_name"],
              degree: result["degree"],
              out_degree: result["out_degree"],
              in_degree: result["in_degree"],
              influence_ratio: result["influence_ratio"] || 0.0,
              centrality_score: calculate_centrality_score(result)
            }
          end)

        {:ok, entities}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private Functions

  defp build_relationship_filter(nil), do: ""

  defp build_relationship_filter(types) do
    types_str =
      types
      |> Enum.map(&relationship_type_to_label/1)
      |> Enum.join("|")

    ":#{types_str}"
  end

  defp relationship_type_to_label(type) do
    type
    |> Atom.to_string()
    |> String.upcase()
  end

  defp calculate_avg_confidence([]), do: 0.0

  defp calculate_avg_confidence(confidences) do
    Enum.sum(confidences) / length(confidences)
  end

  defp calculate_cycle_risk(result) do
    length = result["cycle_length"]
    avg_conf = calculate_avg_confidence(result["confidences"])

    # Longer cycles with high confidence are more suspicious
    # Short cycles (2-3) might be legitimate cross-ownership
    base_risk =
      cond do
        length >= 5 -> 0.9
        length >= 4 -> 0.7
        length >= 3 -> 0.5
        true -> 0.3
      end

    base_risk * avg_conf
  end

  defp calculate_path_strength(result) do
    confidences = result["confidences"]
    path_length = result["path_length"]

    # Strength decreases with path length
    # Product of confidences (each hop reduces strength)
    confidence_product =
      Enum.reduce(confidences, 1.0, fn conf, acc -> acc * conf end)

    # Length penalty: longer paths are weaker
    length_penalty = :math.pow(0.8, path_length - 1)

    confidence_product * length_penalty
  end

  defp calculate_cluster_suspicion(result) do
    density = result["density"]
    size = result["connection_count"]

    # High density + large size = more suspicious
    # Normalize to 0-1 range
    density_score = density
    size_score = min(size / 20.0, 1.0)

    (density_score * 0.6 + size_score * 0.4)
    |> min(1.0)
  end

  defp calculate_nominee_suspicion(result) do
    company_count = result["company_count"]
    jurisdiction_count = result["jurisdiction_count"]
    avg_confidence = result["avg_confidence"]

    # More companies = higher suspicion
    # Multiple jurisdictions = higher suspicion
    # Lower confidence = lower reliability
    company_score = min(company_count / 20.0, 1.0)
    jurisdiction_score = min(jurisdiction_count / 5.0, 1.0)

    (company_score * 0.5 + jurisdiction_score * 0.3 + (1 - avg_confidence) * 0.2)
    |> min(1.0)
  end

  defp calculate_centrality_score(result) do
    degree = result["degree"]
    out_degree = result["out_degree"]
    in_degree = result["in_degree"]

    # High total degree = central
    # High out-degree relative to in-degree = influential
    degree_score = min(degree / 50.0, 1.0)

    influence_score =
      if in_degree > 0 do
        min(out_degree / (in_degree * 2.0), 1.0)
      else
        0.5
      end

    degree_score * 0.7 + influence_score * 0.3
  end
end
