defmodule PrismaticCzechAutocrawler.L2Synthesis.RelationshipMapper do
  @moduledoc """
  L2 Relationship Mapping for Czech Registry Autocrawler.

  Discovers and maps business relationships between Czech entities using
  graph analysis, pattern recognition, and multi-registry cross-referencing.
  Identifies ownership structures, subsidiaries, partnerships, and other
  business connections.

  ## Features

  - Ownership hierarchy discovery (parent-subsidiary relationships)
  - Statutory representatives and management mapping
  - Business partnership and collaboration detection
  - Address-based relationship inference (shared offices, branches)
  - Temporal relationship tracking (formation, dissolution, changes)
  - Industry cluster and ecosystem mapping
  - Risk propagation analysis through relationship graphs

  ## Usage

      {:ok, pid} = RelationshipMapper.start_link()
      {:ok, relationships} = RelationshipMapper.map_relationships(pid, entities)

  """

  use GenServer
  require Logger

  @type entity :: map()
  @type entity_id :: String.t()
  @type relationship :: %{
          source_entity: entity_id(),
          target_entity: entity_id(),
          relationship_type: atom(),
          confidence: float(),
          evidence: [map()],
          discovered_at: DateTime.t(),
          valid_from: Date.t() | nil,
          valid_to: Date.t() | nil,
          metadata: map()
        }

  @type state :: %{
          relationship_graph: %{entity_id() => [relationship()]},
          entity_index: %{entity_id() => entity()},
          pattern_cache: %{String.t() => [relationship()]},
          analysis_history: [map()],
          stats: %{
            relationships_discovered: non_neg_integer(),
            entities_analyzed: non_neg_integer(),
            patterns_detected: non_neg_integer(),
            confidence_distribution: %{atom() => non_neg_integer()}
          }
        }

  # Relationship types and their detection patterns
  @relationship_types %{
    ownership: %{
      patterns: [:share_ownership, :parent_subsidiary, :holding_structure],
      confidence_threshold: 0.8
    },
    management: %{
      patterns: [:statutory_representative, :director, :board_member, :authorized_person],
      confidence_threshold: 0.9
    },
    business_partnership: %{
      patterns: [:joint_venture, :cooperation_agreement, :shared_address, :similar_activities],
      confidence_threshold: 0.7
    },
    legal_succession: %{
      patterns: [:merger, :acquisition, :spin_off, :transformation],
      confidence_threshold: 0.95
    },
    geographic_cluster: %{
      patterns: [:shared_address, :same_region, :industrial_park],
      confidence_threshold: 0.6
    },
    industry_cluster: %{
      patterns: [:same_nace_code, :supply_chain, :complementary_services],
      confidence_threshold: 0.5
    }
  }

  # Evidence weights for relationship scoring (reserved for future use)
  # @evidence_weights %{
  #   registry_record: 1.0,
  #   shared_person: 0.9,
  #   shared_address: 0.7,
  #   temporal_correlation: 0.6,
  #   industry_pattern: 0.5,
  #   name_similarity: 0.4,
  #   geographic_proximity: 0.3
  # }

  ## Public API

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec map_relationships(pid(), [entity()]) :: {:ok, [relationship()]} | {:error, term()}
  def map_relationships(pid \\ __MODULE__, entities) when is_list(entities) do
    GenServer.call(pid, {:map_relationships, entities}, 30_000)
  end

  @spec discover_entity_relationships(pid(), entity()) ::
          {:ok, [relationship()]} | {:error, term()}
  def discover_entity_relationships(pid \\ __MODULE__, entity) when is_map(entity) do
    GenServer.call(pid, {:discover_relationships, entity}, 15_000)
  end

  @spec analyze_ownership_structure(pid(), entity_id()) :: {:ok, map()} | {:error, term()}
  def analyze_ownership_structure(pid \\ __MODULE__, entity_id) when is_binary(entity_id) do
    GenServer.call(pid, {:analyze_ownership, entity_id}, 15_000)
  end

  @spec find_business_clusters(pid(), atom()) :: {:ok, [map()]} | {:error, term()}
  def find_business_clusters(pid \\ __MODULE__, cluster_type \\ :all) do
    GenServer.call(pid, {:find_clusters, cluster_type}, 15_000)
  end

  @spec get_relationship_path(pid(), entity_id(), entity_id()) ::
          {:ok, [relationship()]} | {:error, term()}
  def get_relationship_path(pid \\ __MODULE__, source_id, target_id) do
    GenServer.call(pid, {:get_path, source_id, target_id}, 15_000)
  end

  @spec get_mapping_stats(pid()) :: map()
  def get_mapping_stats(pid \\ __MODULE__) do
    GenServer.call(pid, :get_stats, 15_000)
  end

  ## GenServer Implementation

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(_opts) do
    Logger.info("[RelationshipMapper] Initializing L2 Relationship Mapping Engine")

    initial_state = %{
      relationship_graph: %{},
      entity_index: %{},
      pattern_cache: %{},
      analysis_history: [],
      stats: %{
        relationships_discovered: 0,
        entities_analyzed: 0,
        patterns_detected: 0,
        confidence_distribution: %{high: 0, medium: 0, low: 0}
      }
    }

    {:ok, initial_state}
  end

  @impl true
  def handle_call({:map_relationships, entities}, _from, state) do
    Logger.info("[RelationshipMapper] Mapping relationships for #{length(entities)} entities")

    try do
      {relationships, updated_state} = perform_relationship_mapping(entities, state)
      final_state = update_mapping_stats(updated_state, length(entities), length(relationships))

      {:reply, {:ok, relationships}, final_state}
    rescue
      error ->
        Logger.error("[RelationshipMapper] Mapping failed: #{inspect(error)}")
        {:reply, {:error, {:mapping_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:discover_relationships, entity}, _from, state) do
    try do
      _entity_id = generate_entity_id(entity)
      relationships = discover_individual_relationships(entity, state)

      {:reply, {:ok, relationships}, state}
    rescue
      error ->
        Logger.error("[RelationshipMapper] Relationship discovery failed: #{inspect(error)}")
        {:reply, {:error, {:discovery_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:analyze_ownership, entity_id}, _from, state) do
    try do
      ownership_structure = analyze_ownership_hierarchy(entity_id, state)
      {:reply, {:ok, ownership_structure}, state}
    rescue
      error ->
        Logger.error("[RelationshipMapper] Ownership analysis failed: #{inspect(error)}")
        {:reply, {:error, {:analysis_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:find_clusters, cluster_type}, _from, state) do
    try do
      clusters = find_entity_clusters(cluster_type, state)
      {:reply, {:ok, clusters}, state}
    rescue
      error ->
        Logger.error("[RelationshipMapper] Cluster analysis failed: #{inspect(error)}")
        {:reply, {:error, {:cluster_analysis_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:get_path, source_id, target_id}, _from, state) do
    try do
      path = find_shortest_relationship_path(source_id, target_id, state)
      {:reply, {:ok, path}, state}
    rescue
      error ->
        Logger.error("[RelationshipMapper] Path finding failed: #{inspect(error)}")
        {:reply, {:error, {:path_finding_failed, error}}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  ## Private Functions

  @spec perform_relationship_mapping([entity()], state()) :: {[relationship()], state()}
  defp perform_relationship_mapping(entities, state) do
    # Index entities for efficient lookup
    indexed_entities =
      Enum.reduce(entities, %{}, fn entity, acc ->
        entity_id = generate_entity_id(entity)
        Map.put(acc, entity_id, entity)
      end)

    updated_state = %{state | entity_index: Map.merge(state.entity_index, indexed_entities)}

    # Discover pairwise relationships
    entity_pairs = generate_entity_pairs(entities)

    {all_relationships, final_state} =
      Enum.reduce(entity_pairs, {[], updated_state}, fn {entity1, entity2},
                                                        {acc_rels, acc_state} ->
        relationships = discover_pairwise_relationships(entity1, entity2, acc_state)
        updated_relationships = add_relationships_to_graph(relationships, acc_state)

        {relationships ++ acc_rels, %{acc_state | relationship_graph: updated_relationships}}
      end)

    # Analyze multi-entity patterns (ownership chains, clusters)
    pattern_relationships = discover_pattern_relationships(entities, final_state)

    {all_relationships ++ pattern_relationships, final_state}
  end

  @spec generate_entity_pairs([entity()]) :: [{entity(), entity()}]
  defp generate_entity_pairs(entities) do
    for {entity1, i} <- Enum.with_index(entities),
        {entity2, j} <- Enum.with_index(entities),
        i < j do
      {entity1, entity2}
    end
  end

  @spec discover_pairwise_relationships(entity(), entity(), state()) :: [relationship()]
  defp discover_pairwise_relationships(entity1, entity2, _state) do
    relationships = []

    # Check for ownership relationships
    ownership_rels = detect_ownership_relationship(entity1, entity2)
    relationships = relationships ++ ownership_rels

    # Check for management relationships
    management_rels = detect_management_relationship(entity1, entity2)
    relationships = relationships ++ management_rels

    # Check for business partnership
    partnership_rels = detect_partnership_relationship(entity1, entity2)
    relationships = relationships ++ partnership_rels

    # Check for geographic clustering
    geographic_rels = detect_geographic_relationship(entity1, entity2)
    relationships = relationships ++ geographic_rels

    # Check for industry clustering
    industry_rels = detect_industry_relationship(entity1, entity2)
    relationships = relationships ++ industry_rels

    # Filter by confidence thresholds
    Enum.filter(relationships, fn rel ->
      threshold = get_confidence_threshold(rel.relationship_type)
      rel.confidence >= threshold
    end)
  end

  @spec detect_ownership_relationship(entity(), entity()) :: [relationship()]
  defp detect_ownership_relationship(entity1, entity2) do
    # Build evidence and confidence using functional accumulation
    {evidence, confidence} = {[], 0.0}

    # Check for shared IČO patterns (parent-subsidiary)
    ico1 = Map.get(entity1, :ico)
    ico2 = Map.get(entity2, :ico)

    {evidence, confidence} =
      if ico1 && ico2 && are_related_icos?(ico1, ico2) do
        {[%{type: :ico_pattern, details: %{ico1: ico1, ico2: ico2}} | evidence], confidence + 0.3}
      else
        {evidence, confidence}
      end

    # Check for shared representatives/management
    reps1 = Map.get(entity1, :representatives, [])
    reps2 = Map.get(entity2, :representatives, [])
    shared_reps = find_shared_representatives(reps1, reps2)

    {evidence, confidence} =
      case shared_reps do
        [_ | _] ->
          {[%{type: :shared_representatives, details: shared_reps} | evidence],
           confidence + length(shared_reps) * 0.2}

        [] ->
          {evidence, confidence}
      end

    # Check for ownership records in raw data
    ownership_data = extract_ownership_data(entity1, entity2)

    {evidence, confidence} =
      case ownership_data do
        [_ | _] ->
          {[%{type: :registry_ownership, details: ownership_data} | evidence], confidence + 0.5}

        [] ->
          {evidence, confidence}
      end

    if confidence > 0 do
      entity_id1 = generate_entity_id(entity1)
      entity_id2 = generate_entity_id(entity2)

      [
        %{
          source_entity: entity_id1,
          target_entity: entity_id2,
          relationship_type: :ownership,
          confidence: min(confidence, 1.0),
          evidence: evidence,
          discovered_at: DateTime.utc_now(),
          valid_from: nil,
          valid_to: nil,
          metadata: %{detection_method: :pairwise_analysis}
        }
      ]
    else
      []
    end
  end

  @spec detect_management_relationship(entity(), entity()) :: [relationship()]
  defp detect_management_relationship(entity1, entity2) do
    # Check if any person from entity1 is a statutory representative of entity2
    reps1 = Map.get(entity1, :representatives, []) |> extract_person_names()
    reps2 = Map.get(entity2, :representatives, []) |> extract_person_names()

    shared_people = MapSet.intersection(MapSet.new(reps1), MapSet.new(reps2)) |> MapSet.to_list()

    case shared_people do
      [_ | _] ->
        entity_id1 = generate_entity_id(entity1)
        entity_id2 = generate_entity_id(entity2)

        [
          %{
            source_entity: entity_id1,
            target_entity: entity_id2,
            relationship_type: :management,
            confidence: min(length(shared_people) * 0.3, 1.0),
            evidence: [%{type: :shared_management, details: shared_people}],
            discovered_at: DateTime.utc_now(),
            valid_from: nil,
            valid_to: nil,
            metadata: %{detection_method: :management_overlap}
          }
        ]

      [] ->
        []
    end
  end

  @spec detect_partnership_relationship(entity(), entity()) :: [relationship()]
  defp detect_partnership_relationship(entity1, entity2) do
    # Build evidence and confidence using functional accumulation
    {evidence, confidence} = {[], 0.0}

    # Check for shared address
    addr1 = Map.get(entity1, :address)
    addr2 = Map.get(entity2, :address)

    {evidence, confidence} =
      if addr1 && addr2 && addresses_similar?(addr1, addr2) do
        {[%{type: :shared_address, details: %{address1: addr1, address2: addr2}} | evidence],
         confidence + 0.4}
      else
        {evidence, confidence}
      end

    # Check for similar business activities
    activities1 = Map.get(entity1, :activities, [])
    activities2 = Map.get(entity2, :activities, [])

    shared_activities =
      MapSet.intersection(MapSet.new(activities1), MapSet.new(activities2)) |> MapSet.to_list()

    {evidence, confidence} =
      case shared_activities do
        [_ | _] ->
          {[%{type: :shared_activities, details: shared_activities} | evidence],
           confidence + length(shared_activities) * 0.1}

        [] ->
          {evidence, confidence}
      end

    # Check for temporal patterns (registered around same time)
    date1 = Map.get(entity1, :registration_date)
    date2 = Map.get(entity2, :registration_date)

    {evidence, confidence} =
      if date1 && date2 && dates_close?(date1, date2) do
        {[%{type: :temporal_correlation, details: %{date1: date1, date2: date2}} | evidence],
         confidence + 0.2}
      else
        {evidence, confidence}
      end

    if confidence > 0 do
      entity_id1 = generate_entity_id(entity1)
      entity_id2 = generate_entity_id(entity2)

      [
        %{
          source_entity: entity_id1,
          target_entity: entity_id2,
          relationship_type: :business_partnership,
          confidence: min(confidence, 1.0),
          evidence: evidence,
          discovered_at: DateTime.utc_now(),
          valid_from: nil,
          valid_to: nil,
          metadata: %{detection_method: :partnership_indicators}
        }
      ]
    else
      []
    end
  end

  @spec detect_geographic_relationship(entity(), entity()) :: [relationship()]
  defp detect_geographic_relationship(entity1, entity2) do
    addr1 = Map.get(entity1, :address)
    addr2 = Map.get(entity2, :address)

    if addr1 && addr2 do
      proximity_score = calculate_geographic_proximity(addr1, addr2)

      if proximity_score > 0.5 do
        entity_id1 = generate_entity_id(entity1)
        entity_id2 = generate_entity_id(entity2)

        [
          %{
            source_entity: entity_id1,
            target_entity: entity_id2,
            relationship_type: :geographic_cluster,
            confidence: proximity_score,
            evidence: [
              %{
                type: :geographic_proximity,
                details: %{address1: addr1, address2: addr2, score: proximity_score}
              }
            ],
            discovered_at: DateTime.utc_now(),
            valid_from: nil,
            valid_to: nil,
            metadata: %{detection_method: :geographic_analysis}
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  @spec detect_industry_relationship(entity(), entity()) :: [relationship()]
  defp detect_industry_relationship(entity1, entity2) do
    activities1 = Map.get(entity1, :activities, [])
    activities2 = Map.get(entity2, :activities, [])

    if match?([_ | _], activities1) and match?([_ | _], activities2) do
      industry_similarity = calculate_industry_similarity(activities1, activities2)

      if industry_similarity > 0.3 do
        entity_id1 = generate_entity_id(entity1)
        entity_id2 = generate_entity_id(entity2)

        [
          %{
            source_entity: entity_id1,
            target_entity: entity_id2,
            relationship_type: :industry_cluster,
            confidence: industry_similarity,
            evidence: [
              %{
                type: :industry_similarity,
                details: %{
                  activities1: activities1,
                  activities2: activities2,
                  score: industry_similarity
                }
              }
            ],
            discovered_at: DateTime.utc_now(),
            valid_from: nil,
            valid_to: nil,
            metadata: %{detection_method: :industry_analysis}
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  @spec discover_pattern_relationships([entity()], state()) :: [relationship()]
  defp discover_pattern_relationships(entities, state) do
    # Analyze ownership chains
    ownership_chains = discover_ownership_chains(entities, state)

    # Analyze business clusters
    business_clusters = discover_business_clusters(entities, state)

    # Analyze network effects
    network_relationships = discover_network_relationships(entities, state)

    ownership_chains ++ business_clusters ++ network_relationships
  end

  @spec discover_individual_relationships(entity(), state()) :: [relationship()]
  defp discover_individual_relationships(entity, state) do
    entity_id = generate_entity_id(entity)
    Map.get(state.relationship_graph, entity_id, [])
  end

  ## Helper Functions

  defp generate_entity_id(entity) do
    key_data =
      [
        Map.get(entity, :ico),
        Map.get(entity, :name),
        Map.get(entity, :source)
      ]
      |> Enum.filter(&(!is_nil(&1)))
      |> Enum.join(":")

    :crypto.hash(:sha256, key_data) |> Base.encode16(case: :lower)
  end

  defp get_confidence_threshold(relationship_type) do
    @relationship_types
    |> Map.get(relationship_type, %{confidence_threshold: 0.5})
    |> Map.get(:confidence_threshold)
  end

  defp are_related_icos?(ico1, ico2) do
    # Simple heuristic: check if IČOs are sequential or follow corporate patterns
    case {String.to_integer(ico1), String.to_integer(ico2)} do
      {num1, num2} when abs(num1 - num2) <= 5 -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  defp find_shared_representatives(reps1, reps2) do
    names1 = extract_person_names(reps1)
    names2 = extract_person_names(reps2)

    MapSet.intersection(MapSet.new(names1), MapSet.new(names2))
    |> MapSet.to_list()
  end

  defp extract_person_names(representatives) when is_list(representatives) do
    Enum.map(representatives, fn rep ->
      case rep do
        %{name: name} -> String.downcase(name)
        name when is_binary(name) -> String.downcase(name)
        _ -> ""
      end
    end)
    |> Enum.filter(&(&1 != ""))
  end

  defp extract_person_names(_), do: []

  defp extract_ownership_data(entity1, entity2) do
    # Extract ownership information from raw registry data
    raw_data1 = Map.get(entity1, :raw_data, %{})
    raw_data2 = Map.get(entity2, :raw_data, %{})

    ownership_fields = [:shareholders, :owners, :parent_company, :subsidiaries]

    Enum.flat_map(ownership_fields, fn field ->
      data1 = Map.get(raw_data1, field, [])
      data2 = Map.get(raw_data2, field, [])

      ico1 = Map.get(entity1, :ico)
      ico2 = Map.get(entity2, :ico)
      name1 = Map.get(entity1, :name)
      name2 = Map.get(entity2, :name)

      # Check if entity1 is mentioned in entity2's ownership data or vice versa
      # Build list of mentions using list comprehensions
      [
        if(ico1 && Enum.any?(data2, &String.contains?(to_string(&1), ico1)),
          do: %{type: field, source: :entity2, target: :entity1, field_data: data2}
        ),
        if(ico2 && Enum.any?(data1, &String.contains?(to_string(&1), ico2)),
          do: %{type: field, source: :entity1, target: :entity2, field_data: data1}
        ),
        if(name1 && Enum.any?(data2, &String.contains?(to_string(&1), name1)),
          do: %{type: field, source: :entity2, target: :entity1, field_data: data2}
        ),
        if(name2 && Enum.any?(data1, &String.contains?(to_string(&1), name2)),
          do: %{type: field, source: :entity1, target: :entity2, field_data: data1}
        )
      ]
      |> Enum.reject(&is_nil/1)
    end)
  end

  defp addresses_similar?(addr1, addr2) do
    # Normalize and compare addresses
    norm_addr1 = normalize_address(addr1)
    norm_addr2 = normalize_address(addr2)

    # Check for exact match
    if norm_addr1 == norm_addr2 do
      true
    else
      # Check for partial matches (same street, same building)
      tokens1 = String.split(norm_addr1)
      tokens2 = String.split(norm_addr2)

      intersection = MapSet.intersection(MapSet.new(tokens1), MapSet.new(tokens2))
      union = MapSet.union(MapSet.new(tokens1), MapSet.new(tokens2))

      if MapSet.size(union) > 0 do
        MapSet.size(intersection) / MapSet.size(union) > 0.6
      else
        false
      end
    end
  end

  defp normalize_address(address) when is_binary(address) do
    address
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, " ")
    |> String.split()
    |> Enum.join(" ")
  end

  defp normalize_address(_), do: ""

  defp dates_close?(date1, date2) do
    # Check if dates are within 30 days of each other
    try do
      d1 = Date.from_iso8601!(date1)
      d2 = Date.from_iso8601!(date2)

      abs(Date.diff(d1, d2)) <= 30
    rescue
      _ -> false
    end
  end

  defp calculate_geographic_proximity(addr1, addr2) do
    # Simple geographic proximity calculation
    # In a real implementation, this would use geocoding and distance calculation
    if addresses_similar?(addr1, addr2) do
      0.8
    else
      # Check for same city/region
      norm_addr1 = normalize_address(addr1)
      norm_addr2 = normalize_address(addr2)

      tokens1 = String.split(norm_addr1)
      tokens2 = String.split(norm_addr2)

      shared_tokens = MapSet.intersection(MapSet.new(tokens1), MapSet.new(tokens2))
      total_tokens = MapSet.union(MapSet.new(tokens1), MapSet.new(tokens2))

      if MapSet.size(total_tokens) > 0 do
        MapSet.size(shared_tokens) / MapSet.size(total_tokens)
      else
        0.0
      end
    end
  end

  defp calculate_industry_similarity(activities1, activities2) do
    set1 = MapSet.new(activities1)
    set2 = MapSet.new(activities2)

    intersection = MapSet.intersection(set1, set2)
    union = MapSet.union(set1, set2)

    if MapSet.size(union) > 0 do
      MapSet.size(intersection) / MapSet.size(union)
    else
      0.0
    end
  end

  defp discover_ownership_chains(_entities, _state) do
    # PLAT-17009: Ownership chain discovery via Czech business registry data
    # Enhancement: Traverse statutory organ relationships to build ownership trees
    []
  end

  defp discover_business_clusters(_entities, _state) do
    # PLAT-17010: Business cluster discovery using shared address/person patterns
    # Enhancement: Group entities by common directors, addresses, or phone numbers
    []
  end

  defp discover_network_relationships(_entities, _state) do
    # PLAT-17011: Network relationship discovery for entity graph building
    # Enhancement: Extract relationships from ARES, Justice.cz statutory data
    []
  end

  defp analyze_ownership_hierarchy(_entity_id, _state) do
    # PLAT-17012: Ownership hierarchy analysis with percentage tracking
    # Enhancement: Build parent/child tree from beneficial ownership data
    %{
      level: 0,
      parents: [],
      children: [],
      ownership_percentage: nil
    }
  end

  defp find_entity_clusters(_cluster_type, _state) do
    # PLAT-17013: Entity cluster finding using graph algorithms
    # Enhancement: Apply connected components or community detection
    []
  end

  defp find_shortest_relationship_path(_source_id, _target_id, _state) do
    # PLAT-17014: Shortest path finding between entities via BFS/Dijkstra
    # Enhancement: Integrate with prismatic_storage_kuzudb for graph queries
    []
  end

  defp add_relationships_to_graph(relationships, state) do
    Enum.reduce(relationships, state.relationship_graph, fn rel, acc_graph ->
      source_rels = Map.get(acc_graph, rel.source_entity, [])
      Map.put(acc_graph, rel.source_entity, [rel | source_rels])
    end)
  end

  defp update_mapping_stats(state, entities_count, relationships_count) do
    current_stats = state.stats

    updated_stats = %{
      relationships_discovered: current_stats.relationships_discovered + relationships_count,
      entities_analyzed: current_stats.entities_analyzed + entities_count,
      patterns_detected: current_stats.patterns_detected,
      confidence_distribution: current_stats.confidence_distribution
    }

    %{state | stats: updated_stats}
  end
end
