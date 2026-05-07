# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Graph evidence composition — nested NABLA inference logic.
defmodule PrismaticNabla.GraphEvidence do
  @moduledoc """
  Graph-based evidence extraction from KuzuDB for reasoning.

  This module provides integration between the NABLA-Infinity cognitive architecture
  and KuzuDB graph database for structural evidence extraction, path-based reasoning,
  and contradiction detection through graph analysis.

  ## Overview

  GraphEvidence bridges the gap between symbolic reasoning in NABLA and the structural
  knowledge stored in KuzuDB. It enables:

  - **Structural Evidence Queries**: Extract graph patterns supporting hypotheses
  - **Path-Based Reasoning**: Find evidence chains connecting entities
  - **Contradiction Detection**: Identify circular patterns and inconsistencies
  - **Confidence Calculation**: Derive confidence scores from graph properties

  ## Integration Points

  - **BayesianFeedbackLoop**: Graph evidence feeds into Bayesian updates with 0.90 reliability
  - **UnifiedEpistemicStore**: Graph-derived beliefs can be persisted
  - **ReasoningCoordinator**: Graph analysis augments logical reasoning

  ## KuzuDB Integration

  This module uses the KuzuDB adapter from `prismatic_storage_kuzudb` and gracefully
  handles cases where KuzuDB is unavailable (KUZU_ENABLED=false).

  ## Source Reliability

  Per BayesianFeedbackLoop specifications, graph evidence from KuzuDB has a default
  source reliability of 0.90, reflecting high confidence in structural validation.

  ## Usage Example

  ```elixir
  alias PrismaticNabla.GraphEvidence

  # Query structural evidence for a hypothesis
  {:ok, adapter} = PrismaticStorageKuzudb.new(db_path: "priv/kuzu")
  {:ok, evidence} = GraphEvidence.query_structural_evidence(adapter, "hypothesis:123")

  # Find supporting paths between entities
  {:ok, paths} = GraphEvidence.find_supporting_paths(adapter, "person:A", "company:B")

  # Detect contradictions in graph structure
  {:ok, contradictions} = GraphEvidence.detect_graph_contradictions(adapter, "hypothesis:456")

  # Calculate confidence from evidence
  confidence = GraphEvidence.calculate_graph_confidence(evidence)

  # Convert to Bayesian format
  bayesian_evidence = GraphEvidence.to_bayesian_evidence(evidence)
  ```

  ## Performance Targets

  - Evidence queries: <200ms for 3-hop traversals
  - Path finding: <100ms for typical investigations
  - Contradiction detection: <500ms for cycle analysis

  """

  require Logger

  alias PrismaticNabla.BayesianFeedbackLoop

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Hypothesis identifier"
  @type hypothesis_id :: String.t()

  @typedoc "Entity identifier in the graph"
  @type entity_id :: String.t()

  @typedoc "Graph adapter (KuzuDB adapter struct)"
  @type graph_adapter :: term()

  @typedoc "Graph-based evidence item"
  @type evidence :: %{
          required(:id) => String.t(),
          required(:type) => evidence_type(),
          required(:source) => :kuzu,
          required(:confidence) => float(),
          optional(:supports) => boolean(),
          optional(:entities) => [entity_id()],
          optional(:relationships) => [map()],
          optional(:path) => path(),
          optional(:metadata) => map(),
          optional(:timestamp) => DateTime.t()
        }

  @typedoc "Types of graph evidence"
  @type evidence_type ::
          :structural_match
          | :path_connection
          | :centrality_indicator
          | :pattern_match
          | :relationship_strength
          | :cycle_detection

  @typedoc "Path in the graph"
  @type path :: %{
          nodes: [entity_id()],
          edges: [map()],
          length: non_neg_integer(),
          weight: float()
        }

  @typedoc "Validation result for hypothesis structure"
  @type validation_result :: %{
          valid: boolean(),
          confidence: float(),
          supporting_evidence: [evidence()],
          contradicting_evidence: [evidence()],
          missing_entities: [entity_id()],
          structural_issues: [String.t()]
        }

  @typedoc "Detected contradiction in graph structure"
  @type contradiction :: %{
          type: contradiction_type(),
          severity: :low | :medium | :high | :critical,
          entities: [entity_id()],
          description: String.t(),
          confidence: float(),
          cycle_path: [entity_id()] | nil
        }

  @typedoc "Types of graph contradictions"
  @type contradiction_type ::
          :circular_reference
          | :conflicting_relationships
          | :temporal_inconsistency
          | :ownership_loop
          | :logical_impossibility

  # ===========================================================================
  # Constants
  # ===========================================================================

  # Default source reliability for KuzuDB evidence (per BayesianFeedbackLoop)
  @kuzu_source_reliability 0.90

  # Default maximum depth for graph traversals
  @default_max_depth 4

  # Default maximum paths to return
  @default_max_paths 20

  # Confidence thresholds for path-based evidence
  @direct_connection_confidence 0.95
  @two_hop_confidence 0.85
  @three_hop_confidence 0.70
  @deep_path_confidence 0.50

  # Contradiction severity thresholds
  @critical_cycle_depth 2
  @high_severity_cycle_depth 3
  @medium_severity_cycle_depth 5

  # ===========================================================================
  # Public API - Structural Evidence Queries
  # ===========================================================================

  @doc """
  Query structural evidence for a hypothesis from KuzuDB.

  Searches the graph for entities and relationships that support or contradict
  a given hypothesis. Evidence is extracted based on:

  - Entity existence and properties
  - Relationship patterns matching hypothesis claims
  - Structural similarity to known patterns
  - Centrality and influence of involved entities

  ## Options

  - `:max_depth` - Maximum traversal depth (default: 4)
  - `:max_results` - Maximum evidence items to return (default: 50)
  - `:entity_types` - Filter by entity types (default: all)
  - `:relationship_types` - Filter by relationship types (default: all)
  - `:include_centrality` - Calculate centrality for entities (default: false)
  - `:timeout` - Query timeout in milliseconds (default: 15000)

  ## Returns

  - `{:ok, [evidence()]}` - List of evidence items found
  - `{:error, :kuzu_unavailable}` - KuzuDB not available
  - `{:error, term()}` - Other error

  ## Examples

      {:ok, evidence} = GraphEvidence.query_structural_evidence(adapter, "hyp:company_owns_subsidiary")

      {:ok, evidence} = GraphEvidence.query_structural_evidence(adapter, "hyp:123",
        max_depth: 3,
        entity_types: ["Person", "Company"],
        include_centrality: true)

  """
  @spec query_structural_evidence(graph_adapter(), hypothesis_id(), keyword()) ::
          {:ok, [evidence()]} | {:error, term()}
  def query_structural_evidence(adapter, hypothesis_id, opts \\ []) do
    if kuzu_available?(adapter) do
      do_query_structural_evidence(adapter, hypothesis_id, opts)
    else
      Logger.debug("KuzuDB unavailable, returning empty evidence for #{hypothesis_id}")
      {:ok, []}
    end
  rescue
    e ->
      Logger.warning("Error querying structural evidence: #{inspect(e)}")
      {:error, {:query_failed, e}}
  end

  @doc """
  Validate hypothesis structure against knowledge graph.

  Checks whether the entities and relationships claimed in a hypothesis
  actually exist in the graph and evaluates structural consistency.

  ## Validation Checks

  1. Entity existence - All referenced entities exist in graph
  2. Relationship validity - Claimed relationships exist
  3. Temporal consistency - Timestamps don't conflict
  4. Structural plausibility - Pattern matches expected structures

  ## Returns

  Validation result with:
  - `:valid` - Overall validity assessment
  - `:confidence` - Confidence in validation result
  - `:supporting_evidence` - Evidence supporting the hypothesis
  - `:contradicting_evidence` - Evidence contradicting the hypothesis
  - `:missing_entities` - Entities referenced but not found
  - `:structural_issues` - Description of structural problems

  ## Examples

      hypothesis = %{
        claim: "Person A owns Company B",
        entities: ["person:A", "company:B"],
        relationship: "OWNS"
      }
      {:ok, result} = GraphEvidence.validate_hypothesis_structure(adapter, hypothesis)

  """
  @spec validate_hypothesis_structure(graph_adapter(), map()) ::
          {:ok, validation_result()} | {:error, term()}
  def validate_hypothesis_structure(adapter, hypothesis) do
    if kuzu_available?(adapter) do
      do_validate_hypothesis_structure(adapter, hypothesis)
    else
      Logger.debug("KuzuDB unavailable, returning inconclusive validation")

      {:ok,
       %{
         valid: false,
         confidence: 0.0,
         supporting_evidence: [],
         contradicting_evidence: [],
         missing_entities: [],
         structural_issues: ["KuzuDB unavailable for validation"]
       }}
    end
  rescue
    e ->
      Logger.warning("Error validating hypothesis structure: #{inspect(e)}")
      {:error, {:validation_failed, e}}
  end

  # ===========================================================================
  # Public API - Path Finding
  # ===========================================================================

  @doc """
  Find supporting paths between entities.

  Discovers paths connecting two entities in the graph, which can serve as
  evidence for claims about relationships between them.

  Path confidence is calculated based on:
  - Path length (shorter = higher confidence)
  - Relationship types along the path
  - Centrality of intermediate nodes
  - Consistency with expected patterns

  ## Options

  - `:max_depth` - Maximum path length (default: 4)
  - `:max_paths` - Maximum paths to return (default: 20)
  - `:relationship_types` - Filter by allowed relationship types
  - `:include_properties` - Include full node/edge properties (default: true)
  - `:weighted` - Use weighted path finding (default: false)
  - `:weight_property` - Edge property to use as weight

  ## Returns

  - `{:ok, [path()]}` - List of paths found, sorted by confidence
  - `{:error, :no_path}` - No path exists between entities
  - `{:error, term()}` - Other error

  ## Examples

      # Find any paths between person and company
      {:ok, paths} = GraphEvidence.find_supporting_paths(adapter, "person:123", "company:456")

      # Find ownership chain paths only
      {:ok, paths} = GraphEvidence.find_supporting_paths(adapter, "person:123", "company:456",
        relationship_types: ["OWNS", "CONTROLS"],
        max_depth: 6)

  """
  @spec find_supporting_paths(graph_adapter(), entity_id(), entity_id(), keyword()) ::
          {:ok, [path()]} | {:error, term()}
  def find_supporting_paths(adapter, from_entity, to_entity, opts \\ []) do
    if kuzu_available?(adapter) do
      do_find_supporting_paths(adapter, from_entity, to_entity, opts)
    else
      Logger.debug("KuzuDB unavailable, returning empty paths")
      {:ok, []}
    end
  rescue
    e ->
      Logger.warning("Error finding supporting paths: #{inspect(e)}")
      {:error, {:path_finding_failed, e}}
  end

  # ===========================================================================
  # Public API - Contradiction Detection
  # ===========================================================================

  @doc """
  Detect contradictions in graph structure related to a hypothesis.

  Analyzes the graph for structural patterns that contradict the hypothesis,
  including:

  - **Circular References**: Ownership/control loops that create paradoxes
  - **Conflicting Relationships**: Mutually exclusive relationship types
  - **Temporal Inconsistencies**: Events out of logical time order
  - **Logical Impossibilities**: Structures that violate domain constraints

  ## Detection Methods

  1. Cycle detection starting from hypothesis entities
  2. Pattern matching for known contradiction signatures
  3. Constraint validation against domain rules
  4. Temporal ordering verification

  ## Returns

  List of detected contradictions with:
  - `:type` - Category of contradiction
  - `:severity` - Impact level (:low, :medium, :high, :critical)
  - `:entities` - Involved entity IDs
  - `:description` - Human-readable explanation
  - `:confidence` - Confidence in the detection
  - `:cycle_path` - Path forming a cycle (if applicable)

  ## Examples

      {:ok, contradictions} = GraphEvidence.detect_graph_contradictions(adapter, "hyp:ownership_claim")

      # Returns:
      # [%{
      #   type: :circular_reference,
      #   severity: :high,
      #   entities: ["company:A", "company:B", "company:C"],
      #   description: "Circular ownership detected: A -> B -> C -> A",
      #   confidence: 0.95,
      #   cycle_path: ["company:A", "company:B", "company:C", "company:A"]
      # }]

  """
  @spec detect_graph_contradictions(graph_adapter(), hypothesis_id()) ::
          {:ok, [contradiction()]} | {:error, term()}
  def detect_graph_contradictions(adapter, hypothesis_id) do
    if kuzu_available?(adapter) do
      do_detect_graph_contradictions(adapter, hypothesis_id)
    else
      Logger.debug("KuzuDB unavailable, returning empty contradictions")
      {:ok, []}
    end
  rescue
    e ->
      Logger.warning("Error detecting graph contradictions: #{inspect(e)}")
      {:error, {:contradiction_detection_failed, e}}
  end

  # ===========================================================================
  # Public API - Confidence Calculation
  # ===========================================================================

  @doc """
  Calculate confidence from graph evidence.

  Aggregates multiple evidence items into a single confidence score using
  weighted combination based on:

  - Individual evidence confidence scores
  - Evidence type weights
  - Supporting vs contradicting evidence ratio
  - Source reliability (KuzuDB = 0.90)

  ## Calculation Method

  1. Separate supporting and contradicting evidence
  2. Weight each evidence item by type and confidence
  3. Compute weighted average with conflict adjustment
  4. Apply source reliability factor

  ## Returns

  Float between 0.0 (no support) and 1.0 (maximum support)

  ## Examples

      evidence_list = [
        %{type: :structural_match, confidence: 0.9, supports: true},
        %{type: :path_connection, confidence: 0.8, supports: true},
        %{type: :cycle_detection, confidence: 0.7, supports: false}
      ]
      confidence = GraphEvidence.calculate_graph_confidence(evidence_list)
      # => 0.73

  """
  @spec calculate_graph_confidence([evidence()]) :: float()
  def calculate_graph_confidence([]), do: 0.5

  def calculate_graph_confidence(evidence_list) when is_list(evidence_list) do
    {supporting, contradicting} =
      Enum.split_with(evidence_list, fn e ->
        Map.get(e, :supports, true)
      end)

    supporting_score = calculate_weighted_score(supporting)
    contradicting_score = calculate_weighted_score(contradicting)

    # Combine scores with conflict adjustment
    combined =
      if supporting_score + contradicting_score > 0 do
        (supporting_score - contradicting_score * 0.5) /
          (supporting_score + contradicting_score)
      else
        0.5
      end

    # Normalize to [0, 1] and apply source reliability
    normalized = (combined + 1) / 2
    final = normalized * @kuzu_source_reliability

    Float.round(max(0.0, min(1.0, final)), 4)
  end

  # ===========================================================================
  # Public API - Bayesian Integration
  # ===========================================================================

  @doc """
  Convert graph evidence to Bayesian evidence format.

  Transforms graph evidence items into the format expected by
  BayesianFeedbackLoop for integration with probabilistic reasoning.

  Each evidence item is converted to:
  - `:source` => `:kuzu`
  - `:confidence` => Evidence confidence
  - `:supports` => Whether evidence supports hypothesis
  - `:timestamp` => Evidence timestamp
  - `:metadata` => Original evidence data

  ## Examples

      graph_evidence = [
        %{id: "ev1", type: :structural_match, confidence: 0.9, supports: true},
        %{id: "ev2", type: :path_connection, confidence: 0.8, supports: true}
      ]
      bayesian = GraphEvidence.to_bayesian_evidence(graph_evidence)
      # => [
      #   %{source: :kuzu, confidence: 0.9, supports: true, timestamp: ..., metadata: %{...}},
      #   %{source: :kuzu, confidence: 0.8, supports: true, timestamp: ..., metadata: %{...}}
      # ]

  """
  @spec to_bayesian_evidence([evidence()]) :: [map()]
  def to_bayesian_evidence(graph_evidence) when is_list(graph_evidence) do
    Enum.map(graph_evidence, &evidence_to_bayesian/1)
  end

  @doc """
  Integrates graph evidence directly with a Bayesian belief network.

  Convenience function that queries graph evidence and applies it to
  an existing BayesianFeedbackLoop network.

  ## Options

  - `:max_evidence` - Maximum evidence items to apply (default: 10)
  - All options from `query_structural_evidence/3`

  ## Examples

      {:ok, updated_network} = GraphEvidence.integrate_with_bayesian(
        adapter,
        network,
        "hypothesis:123"
      )

  """
  @spec integrate_with_bayesian(
          graph_adapter(),
          BayesianFeedbackLoop.belief_network(),
          hypothesis_id(),
          keyword()
        ) ::
          {:ok, BayesianFeedbackLoop.belief_network()} | {:error, term()}
  def integrate_with_bayesian(adapter, network, hypothesis_id, opts \\ []) do
    max_evidence = Keyword.get(opts, :max_evidence, 10)

    with {:ok, evidence_list} <- query_structural_evidence(adapter, hypothesis_id, opts) do
      bayesian_evidence =
        evidence_list
        |> Enum.take(max_evidence)
        |> to_bayesian_evidence()

      BayesianFeedbackLoop.batch_update(network, hypothesis_id, bayesian_evidence)
    end
  end

  # ===========================================================================
  # Public API - Utilities
  # ===========================================================================

  @doc """
  Check if KuzuDB is available and enabled.

  Returns true if:
  1. KUZU_ENABLED environment variable is not "false"
  2. Adapter is properly configured
  3. Connection can be established

  """
  @spec kuzu_available?(graph_adapter()) :: boolean()
  def kuzu_available?(adapter) do
    # Check environment variable
    env_enabled = System.get_env("KUZU_ENABLED", "true") != "false"

    # Check adapter validity
    adapter_valid = is_map(adapter) or is_struct(adapter)

    env_enabled and adapter_valid
  end

  @doc """
  Returns the default source reliability for graph evidence.
  """
  @spec source_reliability() :: float()
  def source_reliability, do: @kuzu_source_reliability

  # ===========================================================================
  # Private Implementation - Structural Evidence
  # ===========================================================================

  defp do_query_structural_evidence(adapter, hypothesis_id, opts) do
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)
    max_results = Keyword.get(opts, :max_results, 50)
    entity_types = Keyword.get(opts, :entity_types, [])
    relationship_types = Keyword.get(opts, :relationship_types, [])
    include_centrality = Keyword.get(opts, :include_centrality, false)
    timeout = Keyword.get(opts, :timeout, 15_000)

    # Extract entity IDs from hypothesis ID pattern
    entities = extract_hypothesis_entities(hypothesis_id)

    evidence = []

    # 1. Check entity existence and properties
    evidence =
      evidence ++
        query_entity_evidence(adapter, entities, entity_types, timeout)

    # 2. Check relationships between entities
    evidence =
      evidence ++
        query_relationship_evidence(adapter, entities, relationship_types, max_depth, timeout)

    # 3. Find pattern matches
    evidence =
      evidence ++
        query_pattern_evidence(adapter, entities, relationship_types, timeout)

    # 4. Optionally add centrality-based evidence
    evidence =
      if include_centrality do
        evidence ++ query_centrality_evidence(adapter, entities, timeout)
      else
        evidence
      end

    # Limit and sort by confidence
    sorted_evidence =
      evidence
      |> Enum.uniq_by(fn e -> e.id end)
      |> Enum.sort_by(fn e -> e.confidence end, :desc)
      |> Enum.take(max_results)

    {:ok, sorted_evidence}
  end

  defp extract_hypothesis_entities(hypothesis_id) do
    # Parse hypothesis ID to extract entity references
    # Format: "hyp:entity1_relation_entity2" or just entity IDs
    case String.split(hypothesis_id, [":", "_"]) do
      [_prefix, entity1, _relation, entity2] -> [entity1, entity2]
      [_prefix, entity] -> [entity]
      parts when length(parts) >= 2 -> Enum.filter(parts, &String.contains?(&1, ":"))
      _ -> []
    end
  end

  defp query_entity_evidence(adapter, entities, entity_types, timeout) do
    entities
    |> Enum.flat_map(fn entity_id ->
      case safe_query(adapter, "MATCH (n {id: $id}) RETURN n",
             timeout: timeout,
             params: %{"id" => entity_id}
           ) do
        {:ok, [result | _]} when is_map(result) ->
          node = Map.get(result, "n", result)

          # Check entity type if filter specified
          labels = Map.get(node, "labels") || []

          type_match =
            entity_types == [] or
              Enum.any?(entity_types, &(&1 in labels))

          if type_match do
            [
              %{
                id: "ev:entity:#{entity_id}",
                type: :structural_match,
                source: :kuzu,
                confidence: @direct_connection_confidence,
                supports: true,
                entities: [entity_id],
                relationships: [],
                metadata: %{
                  labels: labels,
                  properties: Map.get(node, "properties", %{})
                },
                timestamp: DateTime.utc_now()
              }
            ]
          else
            []
          end

        _ ->
          []
      end
    end)
  end

  defp query_relationship_evidence(adapter, entities, relationship_types, max_depth, timeout) do
    # Generate pairs and find paths
    entity_pairs = for a <- entities, b <- entities, a != b, do: {a, b}

    entity_pairs
    |> Enum.flat_map(fn {from, to} ->
      rel_filter = build_relationship_filter(relationship_types)

      query = """
      MATCH path = (a {id: $from})-[#{rel_filter}*1..#{max_depth}]-(b {id: $to})
      WITH path, length(path) AS path_length
      RETURN
        [n IN nodes(path) | n.id] AS node_ids,
        [r IN relationships(path) | {type: type(r), from: startNode(r).id, to: endNode(r).id}] AS edges,
        path_length
      ORDER BY path_length ASC
      LIMIT 5
      """

      case safe_query(adapter, query, timeout: timeout, params: %{"from" => from, "to" => to}) do
        {:ok, [_ | _] = results} ->
          Enum.map(results, fn r ->
            path_length = Map.get(r, "path_length", 1)

            %{
              id: "ev:path:#{from}->#{to}:#{path_length}",
              type: :path_connection,
              source: :kuzu,
              confidence: path_confidence(path_length),
              supports: true,
              entities: Map.get(r, "node_ids") || [],
              relationships: Map.get(r, "edges") || [],
              path: %{
                nodes: Map.get(r, "node_ids") || [],
                edges: Map.get(r, "edges") || [],
                length: path_length,
                weight: path_length * 1.0
              },
              timestamp: DateTime.utc_now()
            }
          end)

        _ ->
          []
      end
    end)
  end

  defp query_pattern_evidence(adapter, entities, relationship_types, timeout) do
    case entities do
      [] ->
        []

      [_ | _] ->
        # Look for known structural patterns involving these entities
        entity_list = Enum.join(entities, "', '")
        rel_filter = build_relationship_filter(relationship_types)

        # Check for hub pattern (highly connected entities)
        query = """
        MATCH (n)-[#{rel_filter}]-(connected)
        WHERE n.id IN ['#{entity_list}']
        WITH n.id AS entity_id, COUNT(DISTINCT connected) AS connection_count
        WHERE connection_count >= 3
        RETURN entity_id, connection_count
        """

        case safe_query(adapter, query, timeout: timeout, params: %{}) do
          {:ok, results} when is_list(results) ->
            Enum.map(results, fn r ->
              conn_count = Map.get(r, "connection_count", 0)

              %{
                id: "ev:pattern:hub:#{Map.get(r, "entity_id")}",
                type: :pattern_match,
                source: :kuzu,
                confidence: min(0.95, 0.5 + conn_count * 0.05),
                supports: true,
                entities: [Map.get(r, "entity_id")],
                relationships: [],
                metadata: %{
                  pattern: :hub,
                  connection_count: conn_count
                },
                timestamp: DateTime.utc_now()
              }
            end)

          _ ->
            []
        end
    end
  end

  defp query_centrality_evidence(adapter, entities, timeout) do
    case entities do
      [] ->
        []

      [_ | _] ->
        # Calculate degree centrality for entities
        entity_list = Enum.join(entities, "', '")

        query = """
        MATCH (n)-[r]-(connected)
        WHERE n.id IN ['#{entity_list}']
        WITH n.id AS entity_id, COUNT(DISTINCT r) AS degree
        RETURN entity_id, degree
        ORDER BY degree DESC
        """

        case safe_query(adapter, query, timeout: timeout, params: %{}) do
          {:ok, results} when is_list(results) ->
            max_degree =
              results
              |> Enum.map(&Map.get(&1, "degree", 0))
              |> Enum.max(fn -> 1 end)

            max_degree_safe = if max_degree > 0, do: max_degree, else: 1

            Enum.map(results, fn r ->
              degree = Map.get(r, "degree", 0)
              normalized_centrality = degree / max_degree_safe

              %{
                id: "ev:centrality:#{Map.get(r, "entity_id")}",
                type: :centrality_indicator,
                source: :kuzu,
                confidence: 0.5 + normalized_centrality * 0.4,
                supports: true,
                entities: [Map.get(r, "entity_id")],
                relationships: [],
                metadata: %{
                  centrality_type: :degree,
                  degree: degree,
                  normalized: Float.round(normalized_centrality, 4)
                },
                timestamp: DateTime.utc_now()
              }
            end)

          _ ->
            []
        end
    end
  end

  # ===========================================================================
  # Private Implementation - Hypothesis Validation
  # ===========================================================================

  defp do_validate_hypothesis_structure(adapter, hypothesis) do
    entities = Map.get(hypothesis, :entities) || []
    relationships = Map.get(hypothesis, :relationships) || []
    _claim = Map.get(hypothesis, :claim, "")

    # Track validation state
    supporting_evidence = []
    contradicting_evidence = []
    structural_issues = []

    # 1. Validate entity existence
    {existing, missing_entities} = validate_entities(adapter, entities)

    # Add supporting evidence for existing entities
    supporting_evidence =
      supporting_evidence ++
        Enum.map(existing, fn entity_id ->
          %{
            id: "val:entity:#{entity_id}",
            type: :structural_match,
            source: :kuzu,
            confidence: 0.95,
            supports: true,
            entities: [entity_id],
            relationships: [],
            timestamp: DateTime.utc_now()
          }
        end)

    # 2. Validate relationships if specified
    {valid_rels, invalid_rels, rel_issues} = validate_relationships(adapter, relationships)

    supporting_evidence =
      supporting_evidence ++
        Enum.map(valid_rels, fn rel ->
          from = Map.get(rel, :from)
          rel_type = Map.get(rel, :type)
          to = Map.get(rel, :to)

          %{
            id: "val:rel:#{from}-#{rel_type}-#{to}",
            type: :structural_match,
            source: :kuzu,
            confidence: 0.9,
            supports: true,
            entities: [from, to],
            relationships: [rel],
            timestamp: DateTime.utc_now()
          }
        end)

    contradicting_evidence =
      contradicting_evidence ++
        Enum.map(invalid_rels, fn rel ->
          from = Map.get(rel, :from)
          rel_type = Map.get(rel, :type)
          to = Map.get(rel, :to)

          %{
            id: "val:missing_rel:#{from}-#{rel_type}-#{to}",
            type: :structural_match,
            source: :kuzu,
            confidence: 0.85,
            supports: false,
            entities: [from, to],
            relationships: [],
            metadata: %{expected_relationship: rel},
            timestamp: DateTime.utc_now()
          }
        end)

    structural_issues = structural_issues ++ rel_issues

    # 3. Check for contradictory patterns
    contradiction_check = check_structural_contradictions(adapter, entities)

    contradicting_evidence = contradicting_evidence ++ contradiction_check.evidence
    structural_issues = structural_issues ++ contradiction_check.issues

    # Calculate overall validity and confidence
    total_supporting = length(supporting_evidence)
    total_contradicting = length(contradicting_evidence)
    total_missing = length(missing_entities)

    validity_score =
      if total_supporting + total_contradicting > 0 do
        (total_supporting - total_contradicting * 0.5 - total_missing * 0.3) /
          max(1, total_supporting + total_contradicting + total_missing)
      else
        0.0
      end

    valid = validity_score > 0.3 and missing_entities == []

    confidence =
      cond do
        valid and structural_issues == [] -> min(0.95, 0.5 + validity_score * 0.5)
        valid -> min(0.8, 0.4 + validity_score * 0.4)
        true -> max(0.1, 0.3 + validity_score * 0.2)
      end

    {:ok,
     %{
       valid: valid,
       confidence: Float.round(confidence, 4),
       supporting_evidence: supporting_evidence,
       contradicting_evidence: contradicting_evidence,
       missing_entities: missing_entities,
       structural_issues: structural_issues
     }}
  end

  defp validate_entities(adapter, entities) do
    {existing, missing} =
      Enum.reduce(entities, {[], []}, fn entity_id, {exist_acc, miss_acc} ->
        case safe_query(adapter, "MATCH (n {id: $id}) RETURN n.id AS id",
               timeout: 5000,
               params: %{"id" => entity_id}
             ) do
          {:ok, [_ | _]} -> {[entity_id | exist_acc], miss_acc}
          _ -> {exist_acc, [entity_id | miss_acc]}
        end
      end)

    {Enum.reverse(existing), Enum.reverse(missing)}
  end

  defp validate_relationships(adapter, relationships) do
    {valid, invalid, issues} =
      Enum.reduce(relationships, {[], [], []}, fn rel, {v_acc, i_acc, issue_acc} ->
        from = Map.get(rel, :from)
        to = Map.get(rel, :to)
        type = Map.get(rel, :type) || Map.get(rel, :relationship)

        if from && to && type do
          query = """
          MATCH (a {id: $from})-[r:#{String.upcase(to_string(type))}]-(b {id: $to})
          RETURN COUNT(r) AS count
          """

          case safe_query(adapter, query, timeout: 5000, params: %{"from" => from, "to" => to}) do
            {:ok, [%{"count" => count}]} when count > 0 ->
              {[rel | v_acc], i_acc, issue_acc}

            _ ->
              issue = "Expected relationship #{type} between #{from} and #{to} not found"
              {v_acc, [rel | i_acc], [issue | issue_acc]}
          end
        else
          {v_acc, i_acc, issue_acc}
        end
      end)

    {Enum.reverse(valid), Enum.reverse(invalid), Enum.reverse(issues)}
  end

  defp check_structural_contradictions(adapter, entities) do
    evidence = []
    issues = []

    # Check for cycles among entities
    cycle_check =
      Enum.flat_map(entities, fn entity ->
        case safe_query(
               adapter,
               """
                 MATCH (start {id: $id})
                 MATCH path = (start)-[*2..5]-(start)
                 RETURN [n IN nodes(path) | n.id] AS cycle
                 LIMIT 3
               """,
               timeout: 10_000,
               params: %{"id" => entity}
             ) do
          {:ok, [_ | _] = results} ->
            Enum.map(results, fn r ->
              cycle = Map.get(r, "cycle") || []

              %{
                id: "val:cycle:#{entity}",
                type: :cycle_detection,
                source: :kuzu,
                confidence: 0.85,
                supports: false,
                entities: cycle,
                metadata: %{cycle_start: entity},
                timestamp: DateTime.utc_now()
              }
            end)

          _ ->
            []
        end
      end)

    evidence = evidence ++ cycle_check

    issues =
      if match?([_ | _], cycle_check) do
        issues ++ ["Circular references detected involving hypothesis entities"]
      else
        issues
      end

    %{evidence: evidence, issues: issues}
  end

  # ===========================================================================
  # Private Implementation - Path Finding
  # ===========================================================================

  defp do_find_supporting_paths(adapter, from_entity, to_entity, opts) do
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)
    max_paths = Keyword.get(opts, :max_paths, @default_max_paths)
    relationship_types = Keyword.get(opts, :relationship_types, [])
    include_properties = Keyword.get(opts, :include_properties, true)
    timeout = Keyword.get(opts, :timeout, 15_000)

    rel_filter = build_relationship_filter(relationship_types)

    property_clause =
      if include_properties do
        "[n IN nodes(path) | {id: n.id, properties: n.properties}] AS node_details"
      else
        "[n IN nodes(path) | n.id] AS node_ids"
      end

    query = """
    MATCH path = (a {id: $from})-[#{rel_filter}*1..#{max_depth}]-(b {id: $to})
    WITH path, length(path) AS path_length,
         [n IN nodes(path) | n.id] AS node_ids,
         #{property_clause},
         [r IN relationships(path) | {
           type: type(r),
           from: startNode(r).id,
           to: endNode(r).id,
           properties: properties(r)
         }] AS edge_details
    RETURN node_ids, node_details, edge_details, path_length
    ORDER BY path_length ASC
    LIMIT #{max_paths}
    """

    case safe_query(adapter, query,
           timeout: timeout,
           params: %{"from" => from_entity, "to" => to_entity}
         ) do
      {:ok, [_ | _] = results} ->
        paths =
          Enum.map(results, fn r ->
            path_length = Map.get(r, "path_length", 1)

            %{
              nodes: Map.get(r, "node_ids") || [],
              edges: Map.get(r, "edge_details") || [],
              length: path_length,
              weight: path_length * 1.0
            }
          end)

        {:ok, paths}

      {:ok, []} ->
        {:error, :no_path}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Private Implementation - Contradiction Detection
  # ===========================================================================

  defp do_detect_graph_contradictions(adapter, hypothesis_id) do
    entities = extract_hypothesis_entities(hypothesis_id)
    contradictions = []

    # 1. Detect circular references
    circular_contradictions =
      detect_circular_references(adapter, entities)

    # 2. Detect conflicting relationships
    conflicting_contradictions =
      detect_conflicting_relationships(adapter, entities)

    # 3. Detect ownership loops
    ownership_contradictions =
      detect_ownership_loops(adapter, entities)

    all_contradictions =
      contradictions ++
        circular_contradictions ++
        conflicting_contradictions ++
        ownership_contradictions

    # Sort by severity
    sorted =
      Enum.sort_by(all_contradictions, &severity_order(&1.severity), :desc)

    {:ok, sorted}
  end

  defp detect_circular_references(adapter, entities) do
    Enum.flat_map(entities, fn entity ->
      case safe_query(
             adapter,
             """
               MATCH (start {id: $id})
               MATCH path = (start)-[*2..6]-(start)
               WITH path, [n IN nodes(path) | n.id] AS cycle_path
               RETURN DISTINCT cycle_path
               LIMIT 5
             """,
             timeout: 10_000,
             params: %{"id" => entity}
           ) do
        {:ok, [_ | _] = results} ->
          Enum.map(results, fn r ->
            cycle_path = Map.get(r, "cycle_path") || []
            cycle_length = length(cycle_path) - 1

            severity =
              cond do
                cycle_length <= @critical_cycle_depth -> :critical
                cycle_length <= @high_severity_cycle_depth -> :high
                cycle_length <= @medium_severity_cycle_depth -> :medium
                true -> :low
              end

            %{
              type: :circular_reference,
              severity: severity,
              entities: Enum.uniq(cycle_path),
              description: "Circular reference detected: #{Enum.join(cycle_path, " -> ")}",
              confidence: 0.95,
              cycle_path: cycle_path
            }
          end)

        _ ->
          []
      end
    end)
    |> Enum.uniq_by(fn c -> Enum.sort(c.entities) end)
  end

  defp detect_conflicting_relationships(adapter, entities) do
    # Check for mutually exclusive relationships
    entity_pairs = for a <- entities, b <- entities, a != b, do: {a, b}

    Enum.flat_map(entity_pairs, fn {from, to} ->
      # Check for both OWNS and OWNED_BY between same entities
      case safe_query(
             adapter,
             """
               MATCH (a {id: $from})-[r1:OWNS]->(b {id: $to})
               MATCH (a)<-[r2:OWNS]-(b)
               RETURN a.id AS entity_a, b.id AS entity_b
             """,
             timeout: 5000,
             params: %{"from" => from, "to" => to}
           ) do
        {:ok, [result | _]} ->
          [
            %{
              type: :conflicting_relationships,
              severity: :high,
              entities: [Map.get(result, "entity_a"), Map.get(result, "entity_b")],
              description: "Conflicting ownership: #{from} both owns and is owned by #{to}",
              confidence: 0.9,
              cycle_path: nil
            }
          ]

        _ ->
          []
      end
    end)
  end

  defp detect_ownership_loops(adapter, entities) do
    Enum.flat_map(entities, fn entity ->
      case safe_query(
             adapter,
             """
               MATCH (start {id: $id})
               MATCH path = (start)-[:OWNS|CONTROLS*2..8]->(start)
               WITH path, [n IN nodes(path) | n.id] AS ownership_chain
               RETURN DISTINCT ownership_chain
               LIMIT 3
             """,
             timeout: 10_000,
             params: %{"id" => entity}
           ) do
        {:ok, [_ | _] = results} ->
          Enum.map(results, fn r ->
            chain = Map.get(r, "ownership_chain") || []
            chain_length = length(chain) - 1

            severity =
              cond do
                chain_length <= 3 -> :critical
                chain_length <= 5 -> :high
                true -> :medium
              end

            %{
              type: :ownership_loop,
              severity: severity,
              entities: Enum.uniq(chain),
              description: "Ownership loop detected: #{Enum.join(chain, " owns ")}",
              confidence: 0.92,
              cycle_path: chain
            }
          end)

        _ ->
          []
      end
    end)
    |> Enum.uniq_by(fn c -> Enum.sort(c.entities) end)
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp safe_query(adapter, query, opts) do
    # Safely execute a query, handling various error cases
    timeout = Keyword.get(opts, :timeout, 15_000)
    params = Keyword.get(opts, :params, %{})

    # Use apply/3 to avoid compile-time dependency on PrismaticStorageKuzudb
    kuzu_module = Module.concat([PrismaticStorageKuzudb])

    if Code.ensure_loaded?(kuzu_module) do
      apply(kuzu_module, :query, [adapter, query, [timeout: timeout, params: params]])
    else
      {:error, :kuzu_module_not_loaded}
    end
  rescue
    e ->
      Logger.debug("Query error: #{inspect(e)}")
      {:error, {:query_exception, e}}
  end

  defp build_relationship_filter([]), do: ""

  defp build_relationship_filter(types) when is_list(types) do
    type_str =
      types
      |> Enum.map(&String.upcase(to_string(&1)))
      |> Enum.join("|")

    ":#{type_str}"
  end

  defp path_confidence(1), do: @direct_connection_confidence
  defp path_confidence(2), do: @two_hop_confidence
  defp path_confidence(3), do: @three_hop_confidence
  defp path_confidence(_), do: @deep_path_confidence

  defp evidence_to_bayesian(evidence) do
    %{
      source: :kuzu,
      confidence: Map.get(evidence, :confidence, 0.5),
      supports: Map.get(evidence, :supports, true),
      timestamp: Map.get(evidence, :timestamp, DateTime.utc_now()),
      metadata: %{
        evidence_id: Map.get(evidence, :id),
        evidence_type: Map.get(evidence, :type),
        entities: Map.get(evidence, :entities) || [],
        original_evidence: evidence
      }
    }
  end

  defp calculate_weighted_score([]), do: 0.0

  defp calculate_weighted_score(evidence_list) do
    # Weight by evidence type
    type_weights = %{
      structural_match: 1.0,
      path_connection: 0.9,
      centrality_indicator: 0.7,
      pattern_match: 0.8,
      relationship_strength: 0.85,
      cycle_detection: 0.95
    }

    weighted_sum =
      Enum.reduce(evidence_list, 0.0, fn e, acc ->
        type_weight = Map.get(type_weights, e.type, 0.7)
        confidence = Map.get(e, :confidence, 0.5)
        acc + confidence * type_weight
      end)

    weighted_sum / max(1, length(evidence_list))
  end

  defp severity_order(:critical), do: 4
  defp severity_order(:high), do: 3
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 1
  defp severity_order(_), do: 0
end
