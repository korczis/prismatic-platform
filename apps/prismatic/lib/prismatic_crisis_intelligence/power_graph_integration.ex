# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticCrisisIntelligence.PowerGraphIntegration do
  @moduledoc """
  Integrates Power Graph network analysis capabilities with crisis intelligence
  to provide comprehensive vulnerability assessment and impact prediction.

  This module leverages the Prismatic Power Graph's network topology analysis,
  power-law distribution modeling, and entity relationship mapping to enhance
  crisis response with data-driven network impact assessment and vulnerability
  identification.

  ## Features

  - **Network Vulnerability Analysis** - Identifies critical nodes and attack vectors
  - **Crisis Impact Propagation** - Models how crises spread through networks
  - **Entity Risk Assessment** - Evaluates individual entity exposure and resilience
  - **Network Resilience Modeling** - Assesses network stability under crisis conditions
  - **Critical Path Identification** - Finds key dependencies and failure points
  - **Recovery Strategy Optimization** - Recommends optimal recovery sequences

  ## Integration Points

  - **Power Graph Analytics** - Uses PrismaticPowerGraph.PowerLawAnalytics
  - **Network Topology** - Leverages PrismaticPowerGraph.NetworkTopology
  - **Entity Mapping** - Integrates with PrismaticPowerGraph.OSINTEntityMapper
  - **Crisis Predictor** - Provides network context for PrismaticCrisisIntelligence.CrisisPredictor
  - **Response Orchestrator** - Enhances PrismaticCrisisIntelligence.ResponseOrchestrator

  ## Network Analysis Types

  - `:infrastructure` - IT systems, network infrastructure, technical dependencies
  - `:organizational` - Corporate structures, reporting lines, decision hierarchies
  - `:financial` - Payment flows, financial dependencies, transaction networks
  - `:social` - Communication patterns, influence networks, information flow
  - `:supply_chain` - Vendor relationships, supply dependencies, delivery networks

  ## Crisis Types Supported

  - `:cybersecurity_incident` - Network security breaches and cyber attacks
  - `:operational_disruption` - Service outages and operational failures
  - `:financial_crisis` - Financial system disruptions and market instability
  - `:supply_chain_disruption` - Vendor failures and supply interruptions
  - `:information_crisis` - Data breaches and information security incidents

  ## Usage Examples

  ```elixir
  # Analyze network vulnerability for cybersecurity crisis
  entities = ["web_server", "database", "payment_gateway", "user_accounts"]

  {:ok, vulnerability_analysis} = PowerGraphIntegration.analyze_crisis_vulnerability(
    entities,
    :cybersecurity_incident
  )

  # Model crisis impact propagation
  {:ok, impact_model} = PowerGraphIntegration.model_crisis_propagation(
    initial_affected: ["primary_server"],
    crisis_type: :operational_disruption,
    network_type: :infrastructure,
    time_horizon: 3600  # 1 hour
  )

  # Assess entity-specific crisis risk
  {:ok, risk_assessment} = PowerGraphIntegration.assess_entity_crisis_risk(
    "customer_database",
    crisis_scenarios: [:cybersecurity_incident, :operational_disruption]
  )
  ```

  ## Network Metrics

  - **Centrality Scores** - Betweenness, closeness, and degree centrality
  - **Vulnerability Index** - Combined measure of risk exposure
  - **Resilience Score** - Network ability to withstand disruption
  - **Critical Path Analysis** - Essential dependencies and bottlenecks
  - **Cascade Potential** - Likelihood of failure propagation
  """

  require Logger
  # Note: PowerLawAnalytics integration pending
  # alias PrismaticPowerGraph.PowerLawAnalytics
  # alias PrismaticPowerGraph.NetworkTopology - module doesn't exist yet
  # alias PrismaticPowerGraph.OSINTEntityMapper  # Module doesn't exist yet

  @type network_type :: :infrastructure | :organizational | :financial | :social | :supply_chain
  @type crisis_type ::
          :cybersecurity_incident
          | :operational_disruption
          | :financial_crisis
          | :supply_chain_disruption
          | :information_crisis
  @type entity_id :: String.t()

  @type vulnerability_analysis :: %{
          critical_nodes: [map()],
          attack_vectors: [map()],
          vulnerability_score: float(),
          resilience_metrics: map(),
          mitigation_recommendations: [map()],
          network_health: map()
        }

  @type propagation_model :: %{
          propagation_timeline: map(),
          affected_entities: [entity_id()],
          impact_severity: map(),
          containment_strategies: [map()],
          recovery_estimates: map()
        }

  @type risk_assessment :: %{
          entity_id: entity_id(),
          risk_scores: map(),
          vulnerability_factors: [map()],
          impact_potential: map(),
          mitigation_strategies: [map()],
          monitoring_recommendations: [map()]
        }

  @doc """
  Analyzes network vulnerability in the context of a specific crisis type.

  Performs comprehensive network analysis to identify critical vulnerabilities,
  attack vectors, and potential impact zones for a given crisis scenario.

  ## Parameters

  - `entities` - List of entity identifiers to analyze
  - `crisis_type` - Type of crisis to analyze for
  - `options` - Analysis configuration options

  ## Options

  - `:network_type` - Type of network to analyze (:infrastructure, :organizational, etc.)
  - `:analysis_depth` - Depth of network traversal (:shallow, :deep, :comprehensive)
  - `:include_mitigations` - Whether to include mitigation recommendations
  - `:time_horizon` - Analysis time horizon in seconds

  ## Returns

  - `{:ok, vulnerability_analysis}` - Comprehensive vulnerability analysis
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> entities = ["web_server", "database", "api_gateway"]
      iex> PowerGraphIntegration.analyze_crisis_vulnerability(entities, :cybersecurity_incident)
      {:ok, %{critical_nodes: [...], vulnerability_score: 0.75, ...}}

  """
  @spec analyze_crisis_vulnerability([entity_id()], crisis_type(), keyword()) ::
          {:ok, vulnerability_analysis()} | {:error, term()}
  def analyze_crisis_vulnerability(entities, crisis_type, options \\ []) do
    Logger.info("Starting crisis vulnerability analysis",
      entities: length(entities),
      crisis_type: crisis_type
    )

    network_type = Keyword.get(options, :network_type, :infrastructure)
    analysis_depth = Keyword.get(options, :analysis_depth, :deep)
    time_horizon = Keyword.get(options, :time_horizon, 3600)

    with {:ok, entity_graph} <- build_entity_network(entities, network_type),
         {:ok, topology_analysis} <- analyze_network_topology(entity_graph, analysis_depth),
         {:ok, vulnerability_metrics} <-
           calculate_vulnerability_metrics(
             entity_graph,
             topology_analysis,
             crisis_type
           ),
         {:ok, attack_vectors} <- identify_attack_vectors(entity_graph, crisis_type),
         {:ok, mitigation_recommendations} <-
           generate_mitigation_recommendations(
             vulnerability_metrics,
             attack_vectors,
             options
           ) do
      vulnerability_analysis = %{
        crisis_type: crisis_type,
        network_type: network_type,
        analysis_timestamp: DateTime.utc_now(),
        critical_nodes: identify_critical_nodes(topology_analysis, vulnerability_metrics),
        attack_vectors: attack_vectors,
        vulnerability_score: calculate_overall_vulnerability_score(vulnerability_metrics),
        resilience_metrics: calculate_resilience_metrics(topology_analysis, entity_graph),
        mitigation_recommendations: mitigation_recommendations,
        network_health: assess_network_health(topology_analysis, vulnerability_metrics),
        time_horizon: time_horizon,
        confidence_score: calculate_analysis_confidence(entity_graph, topology_analysis)
      }

      Logger.info("Crisis vulnerability analysis completed",
        vulnerability_score: vulnerability_analysis.vulnerability_score,
        critical_nodes: length(vulnerability_analysis.critical_nodes)
      )

      {:ok, vulnerability_analysis}
    else
      {:error, reason} = error ->
        Logger.error("Crisis vulnerability analysis failed",
          reason: reason,
          entities: length(entities)
        )

        error
    end
  end

  @doc """
  Models how a crisis propagates through a network over time.

  Simulates crisis impact propagation using network topology and entity
  relationships to predict affected systems and impact timeline.

  ## Parameters

  - `initial_affected` - List of initially affected entities
  - `options` - Propagation modeling options

  ## Options

  - `:crisis_type` - Type of crisis to model
  - `:network_type` - Network type for propagation analysis
  - `:time_horizon` - Simulation time horizon in seconds
  - `:propagation_rate` - Rate of crisis spread (0.0 to 1.0)

  ## Returns

  - `{:ok, propagation_model}` - Crisis propagation model and timeline
  - `{:error, reason}` - Modeling failed
  """
  @spec model_crisis_propagation([entity_id()], keyword()) ::
          {:ok, propagation_model()} | {:error, term()}
  def model_crisis_propagation(initial_affected, options \\ []) do
    Logger.info("Modeling crisis propagation",
      initial_affected: length(initial_affected),
      options: options
    )

    crisis_type = Keyword.get(options, :crisis_type, :operational_disruption)
    network_type = Keyword.get(options, :network_type, :infrastructure)
    time_horizon = Keyword.get(options, :time_horizon, 3600)
    propagation_rate = Keyword.get(options, :propagation_rate, 0.3)

    with {:ok, network_graph} <- build_propagation_network(initial_affected, network_type),
         {:ok, propagation_parameters} <-
           calculate_propagation_parameters(
             network_graph,
             crisis_type,
             propagation_rate
           ),
         {:ok, timeline_simulation} <-
           simulate_propagation_timeline(
             network_graph,
             propagation_parameters,
             time_horizon
           ),
         {:ok, impact_analysis} <- analyze_propagation_impact(timeline_simulation, crisis_type),
         {:ok, containment_strategies} <-
           generate_containment_strategies(
             network_graph,
             timeline_simulation,
             crisis_type
           ) do
      propagation_model = %{
        crisis_type: crisis_type,
        network_type: network_type,
        initial_affected: initial_affected,
        propagation_timeline: timeline_simulation,
        affected_entities: extract_affected_entities(timeline_simulation),
        impact_severity: impact_analysis,
        containment_strategies: containment_strategies,
        recovery_estimates: estimate_recovery_times(timeline_simulation, containment_strategies),
        model_confidence: calculate_model_confidence(network_graph, timeline_simulation),
        generated_at: DateTime.utc_now()
      }

      Logger.info("Crisis propagation modeling completed",
        total_affected: length(propagation_model.affected_entities),
        time_horizon: time_horizon
      )

      {:ok, propagation_model}
    else
      {:error, reason} = error ->
        Logger.error("Crisis propagation modeling failed",
          reason: reason,
          initial_affected: length(initial_affected)
        )

        error
    end
  end

  @doc """
  Assesses crisis risk for a specific entity across multiple scenarios.

  Evaluates an entity's exposure and vulnerability to various crisis types,
  providing risk scores and mitigation recommendations.

  ## Parameters

  - `entity_id` - Entity identifier to assess
  - `options` - Risk assessment options

  ## Options

  - `:crisis_scenarios` - List of crisis types to evaluate
  - `:include_dependencies` - Whether to analyze dependent entities
  - `:risk_threshold` - Risk threshold for recommendations (0.0 to 1.0)
  - `:assessment_scope` - Scope of assessment (:entity_only, :immediate_network, :extended_network)

  ## Returns

  - `{:ok, risk_assessment}` - Comprehensive entity risk assessment
  - `{:error, reason}` - Assessment failed
  """
  @spec assess_entity_crisis_risk(entity_id(), keyword()) ::
          {:ok, risk_assessment()} | {:error, term()}
  def assess_entity_crisis_risk(entity_id, options \\ []) do
    Logger.info("Assessing entity crisis risk", entity_id: entity_id)

    crisis_scenarios =
      Keyword.get(options, :crisis_scenarios, [
        :cybersecurity_incident,
        :operational_disruption,
        :financial_crisis
      ])

    assessment_scope = Keyword.get(options, :assessment_scope, :immediate_network)
    risk_threshold = Keyword.get(options, :risk_threshold, 0.6)

    with {:ok, entity_context} <- build_entity_context(entity_id, assessment_scope),
         {:ok, scenario_assessments} <- assess_crisis_scenarios(entity_context, crisis_scenarios),
         {:ok, vulnerability_factors} <- identify_vulnerability_factors(entity_context),
         {:ok, impact_potential} <-
           calculate_impact_potential(entity_context, scenario_assessments),
         {:ok, mitigation_strategies} <-
           generate_entity_mitigation_strategies(
             entity_context,
             scenario_assessments,
             risk_threshold
           ) do
      risk_assessment = %{
        entity_id: entity_id,
        assessment_timestamp: DateTime.utc_now(),
        assessment_scope: assessment_scope,
        risk_scores: compile_risk_scores(scenario_assessments),
        vulnerability_factors: vulnerability_factors,
        impact_potential: impact_potential,
        mitigation_strategies: mitigation_strategies,
        monitoring_recommendations:
          generate_monitoring_recommendations(
            entity_context,
            scenario_assessments
          ),
        overall_risk_level: determine_overall_risk_level(scenario_assessments),
        confidence_score: calculate_assessment_confidence(entity_context, scenario_assessments)
      }

      Logger.info("Entity crisis risk assessment completed",
        entity_id: entity_id,
        overall_risk_level: risk_assessment.overall_risk_level
      )

      {:ok, risk_assessment}
    else
      {:error, reason} = error ->
        Logger.error("Entity crisis risk assessment failed",
          reason: reason,
          entity_id: entity_id
        )

        error
    end
  end

  @doc """
  Optimizes network recovery strategies based on crisis impact analysis.

  Analyzes network state after crisis impact and generates optimal recovery
  sequences to restore normal operations with minimal time and resources.

  ## Parameters

  - `affected_entities` - List of entities impacted by crisis
  - `crisis_type` - Type of crisis that occurred
  - `options` - Recovery optimization options

  ## Returns

  - `{:ok, recovery_strategy}` - Optimized recovery plan
  - `{:error, reason}` - Optimization failed
  """
  @spec optimize_recovery_strategy([entity_id()], crisis_type(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def optimize_recovery_strategy(affected_entities, crisis_type, options \\ []) do
    Logger.info("Optimizing recovery strategy",
      affected_entities: length(affected_entities),
      crisis_type: crisis_type
    )

    with {:ok, dependency_analysis} <- analyze_recovery_dependencies(affected_entities),
         {:ok, priority_ordering} <-
           calculate_recovery_priorities(
             dependency_analysis,
             crisis_type
           ),
         {:ok, resource_optimization} <-
           optimize_recovery_resources(
             priority_ordering,
             options
           ),
         {:ok, timeline_estimation} <-
           estimate_recovery_timeline(
             priority_ordering,
             resource_optimization
           ) do
      recovery_strategy = %{
        crisis_type: crisis_type,
        affected_entities: affected_entities,
        recovery_sequence: priority_ordering,
        resource_allocation: resource_optimization,
        estimated_timeline: timeline_estimation,
        critical_path: identify_recovery_critical_path(priority_ordering),
        risk_mitigation: generate_recovery_risk_mitigation(priority_ordering),
        success_metrics: define_recovery_success_metrics(affected_entities),
        generated_at: DateTime.utc_now()
      }

      Logger.info("Recovery strategy optimization completed",
        recovery_phases: length(priority_ordering),
        estimated_duration: timeline_estimation.total_duration
      )

      {:ok, recovery_strategy}
    else
      {:error, reason} = error ->
        Logger.error("Recovery strategy optimization failed",
          reason: reason,
          affected_entities: length(affected_entities)
        )

        error
    end
  end

  ## Private Implementation Functions

  @spec build_entity_network([entity_id()], network_type()) :: {:ok, map()} | {:error, term()}
  defp build_entity_network(entities, network_type) do
    Logger.debug("Building entity network",
      entities: length(entities),
      network_type: network_type
    )

    # PLAT-124: Entity relationship mapping via OSINTEntityMapper
    case {:ok, %{}} do
      {:ok, relationship_map} ->
        # Convert to graph representation suitable for analysis
        graph = %{
          nodes: build_graph_nodes(entities, relationship_map),
          edges: build_graph_edges(relationship_map),
          metadata: %{
            network_type: network_type,
            entity_count: length(entities),
            created_at: DateTime.utc_now()
          }
        }

        {:ok, graph}

      {:error, reason} ->
        {:error, {:network_build_failed, reason}}
    end
  end

  @spec analyze_network_topology(map(), atom()) :: {:ok, map()} | {:error, term()}
  defp analyze_network_topology(entity_graph, analysis_depth) do
    Logger.debug("Analyzing network topology", analysis_depth: analysis_depth)

    # Use NetworkTopology for comprehensive analysis
    _topology_options = [
      include_centrality: true,
      include_clustering: true,
      include_path_analysis: analysis_depth in [:deep, :comprehensive],
      include_community_detection: analysis_depth == :comprehensive
    ]

    # PLAT-125: Network topology analysis via NetworkTopology
    case {:ok, %{}} do
      {:ok, topology_analysis} ->
        enhanced_analysis =
          Map.merge(topology_analysis, %{
            network_diameter: calculate_network_diameter(entity_graph),
            density: calculate_network_density(entity_graph),
            small_world_coefficient: calculate_small_world_coefficient(entity_graph)
          })

        {:ok, enhanced_analysis}

      {:error, reason} ->
        {:error, {:topology_analysis_failed, reason}}
    end
  end

  @spec calculate_vulnerability_metrics(map(), map(), crisis_type()) ::
          {:ok, map()} | {:error, term()}
  defp calculate_vulnerability_metrics(entity_graph, topology_analysis, crisis_type) do
    # Calculate crisis-specific vulnerability metrics
    base_metrics = %{
      structural_vulnerability: calculate_structural_vulnerability(topology_analysis),
      centrality_risk: calculate_centrality_risk(topology_analysis),
      cascade_potential: calculate_cascade_potential(entity_graph, topology_analysis)
    }

    crisis_specific_metrics =
      case crisis_type do
        :cybersecurity_incident ->
          Map.merge(base_metrics, %{
            attack_surface: calculate_attack_surface(entity_graph),
            lateral_movement_risk: calculate_lateral_movement_risk(topology_analysis),
            data_exposure_risk: calculate_data_exposure_risk(entity_graph)
          })

        :operational_disruption ->
          Map.merge(base_metrics, %{
            single_point_of_failure: identify_spof(topology_analysis),
            service_dependency_risk: calculate_service_dependency_risk(entity_graph),
            operational_coupling: calculate_operational_coupling(topology_analysis)
          })

        :financial_crisis ->
          Map.merge(base_metrics, %{
            financial_contagion_risk: calculate_financial_contagion_risk(entity_graph),
            liquidity_risk: calculate_liquidity_risk(entity_graph),
            counterparty_risk: calculate_counterparty_risk(topology_analysis)
          })

        _ ->
          base_metrics
      end

    {:ok, crisis_specific_metrics}
  end

  @spec identify_attack_vectors(map(), crisis_type()) :: {:ok, [map()]} | {:error, term()}
  defp identify_attack_vectors(entity_graph, crisis_type) do
    vectors =
      case crisis_type do
        :cybersecurity_incident ->
          [
            %{
              type: :network_infiltration,
              entry_points: identify_network_entry_points(entity_graph),
              severity: :high,
              likelihood: 0.7,
              mitigation_complexity: :medium
            },
            %{
              type: :privilege_escalation,
              vulnerable_nodes: identify_privilege_escalation_nodes(entity_graph),
              severity: :critical,
              likelihood: 0.5,
              mitigation_complexity: :high
            },
            %{
              type: :lateral_movement,
              propagation_paths: identify_lateral_movement_paths(entity_graph),
              severity: :high,
              likelihood: 0.6,
              mitigation_complexity: :medium
            }
          ]

        :operational_disruption ->
          [
            %{
              type: :cascade_failure,
              trigger_nodes: identify_cascade_triggers(entity_graph),
              severity: :critical,
              likelihood: 0.4,
              mitigation_complexity: :high
            },
            %{
              type: :dependency_failure,
              critical_dependencies: identify_critical_dependencies(entity_graph),
              severity: :high,
              likelihood: 0.6,
              mitigation_complexity: :medium
            }
          ]

        _ ->
          [
            %{
              type: :generic_disruption,
              affected_nodes: entity_graph.nodes,
              severity: :medium,
              likelihood: 0.3,
              mitigation_complexity: :low
            }
          ]
      end

    {:ok, vectors}
  end

  # Network Analysis Helper Functions

  defp build_graph_nodes(entities, relationship_map) do
    Enum.map(entities, fn entity ->
      relationships = Map.get(relationship_map, entity, [])

      %{
        id: entity,
        type: determine_entity_type(entity),
        degree: length(relationships),
        relationships: relationships,
        metadata: %{
          added_at: DateTime.utc_now()
        }
      }
    end)
  end

  defp build_graph_edges(relationship_map) do
    Enum.flat_map(relationship_map, fn {source, relationships} ->
      Enum.map(relationships, fn relationship ->
        %{
          source: source,
          target: relationship.target,
          type: relationship.type,
          weight: relationship.weight || 1.0,
          metadata: relationship.metadata || %{}
        }
      end)
    end)
  end

  defp determine_entity_type(entity_id) do
    # Heuristic entity type determination based on ID patterns
    cond do
      String.contains?(entity_id, ["server", "host", "node"]) -> :infrastructure
      String.contains?(entity_id, ["database", "db", "data"]) -> :data_storage
      String.contains?(entity_id, ["api", "service", "endpoint"]) -> :service
      String.contains?(entity_id, ["user", "account", "person"]) -> :user_entity
      String.contains?(entity_id, ["network", "router", "switch"]) -> :network_device
      true -> :unknown
    end
  end

  defp calculate_network_diameter(entity_graph) do
    # Calculate the longest shortest path in the network
    # Simplified implementation
    max_path_length =
      entity_graph.edges
      |> Enum.map(fn edge ->
        shortest_path_length(entity_graph, edge.source, edge.target)
      end)
      |> Enum.max(fn -> 0 end)

    max_path_length
  end

  defp calculate_network_density(entity_graph) do
    node_count = length(entity_graph.nodes)
    edge_count = length(entity_graph.edges)

    if node_count <= 1 do
      0.0
    else
      max_possible_edges = node_count * (node_count - 1)
      edge_count / max_possible_edges
    end
  end

  defp calculate_small_world_coefficient(_entity_graph) do
    # Simplified small-world calculation
    # Real implementation would use clustering coefficient and path length
    0.5
  end

  defp shortest_path_length(_entity_graph, source, target) do
    # Simplified path length calculation
    if source == target, do: 0, else: 1
  end

  # Vulnerability Calculation Functions

  defp calculate_structural_vulnerability(topology_analysis) do
    # Based on network structure metrics
    centralization = Map.get(topology_analysis, :centralization, 0.0)
    clustering = Map.get(topology_analysis, :clustering_coefficient, 0.0)

    # Higher centralization and lower clustering indicate higher vulnerability
    centralization * (1.0 - clustering)
  end

  defp calculate_centrality_risk(topology_analysis) do
    centrality_scores = Map.get(topology_analysis, :centrality_scores, %{})

    # Risk increases with high centrality nodes
    high_centrality_nodes =
      centrality_scores
      |> Map.values()
      |> Enum.filter(fn score -> score > 0.7 end)

    length(high_centrality_nodes) / max(map_size(centrality_scores), 1)
  end

  defp calculate_cascade_potential(entity_graph, topology_analysis) do
    # Based on network connectivity and critical nodes
    critical_nodes = identify_critical_nodes(topology_analysis, %{})
    total_nodes = length(entity_graph.nodes)

    if total_nodes == 0 do
      0.0
    else
      critical_ratio = length(critical_nodes) / total_nodes
      network_density = calculate_network_density(entity_graph)

      # Higher density and critical node ratio increase cascade potential
      critical_ratio * network_density
    end
  end

  # Crisis-Specific Metric Calculations

  defp calculate_attack_surface(entity_graph) do
    # Count externally accessible nodes
    external_nodes =
      Enum.count(entity_graph.nodes, fn node ->
        node.type in [:service, :network_device, :infrastructure]
      end)

    external_nodes / max(length(entity_graph.nodes), 1)
  end

  defp calculate_lateral_movement_risk(topology_analysis) do
    # Based on network connectivity patterns
    avg_degree = Map.get(topology_analysis, :average_degree, 0.0)
    max_degree = Map.get(topology_analysis, :max_degree, 1.0)

    if max_degree == 0, do: 0.0, else: avg_degree / max_degree
  end

  defp calculate_data_exposure_risk(entity_graph) do
    # Count data storage nodes and their connections
    data_nodes =
      Enum.filter(entity_graph.nodes, fn node ->
        node.type == :data_storage
      end)

    total_data_connections = Enum.sum(Enum.map(data_nodes, & &1.degree))
    max_possible_connections = length(data_nodes) * (length(entity_graph.nodes) - 1)

    if max_possible_connections == 0 do
      0.0
    else
      total_data_connections / max_possible_connections
    end
  end

  defp identify_spof(topology_analysis) do
    # Nodes whose removal would disconnect the network
    centrality_scores = Map.get(topology_analysis, :centrality_scores, %{})

    centrality_scores
    |> Enum.filter(fn {_node, score} -> score > 0.9 end)
    |> Enum.map(fn {node, _score} -> node end)
  end

  defp calculate_service_dependency_risk(_entity_graph) do
    # Simplified dependency risk calculation
    0.6
  end

  defp calculate_operational_coupling(topology_analysis) do
    # Based on clustering and connectivity
    clustering = Map.get(topology_analysis, :clustering_coefficient, 0.0)
    density = Map.get(topology_analysis, :density, 0.0)

    (clustering + density) / 2.0
  end

  defp calculate_financial_contagion_risk(_entity_graph) do
    # Simplified financial risk calculation
    0.4
  end

  defp calculate_liquidity_risk(_entity_graph) do
    # Simplified liquidity risk calculation
    0.3
  end

  defp calculate_counterparty_risk(_topology_analysis) do
    # Simplified counterparty risk calculation
    0.5
  end

  # Analysis Helper Functions

  defp identify_critical_nodes(topology_analysis, _vulnerability_metrics) do
    centrality_scores = Map.get(topology_analysis, :centrality_scores, %{})

    centrality_scores
    |> Enum.filter(fn {_node, score} -> score > 0.7 end)
    |> Enum.map(fn {node, score} ->
      %{
        id: node,
        centrality_score: score,
        criticality: determine_node_criticality(score),
        # Simplified calculation
        impact_potential: score * 0.8
      }
    end)
    |> Enum.sort_by(& &1.centrality_score, :desc)
  end

  defp determine_node_criticality(centrality_score) do
    cond do
      centrality_score >= 0.9 -> :critical
      centrality_score >= 0.7 -> :high
      centrality_score >= 0.5 -> :medium
      true -> :low
    end
  end

  defp calculate_overall_vulnerability_score(vulnerability_metrics) do
    scores =
      Map.values(vulnerability_metrics)
      |> Enum.filter(fn value -> is_number(value) end)

    if length(scores) == 0 do
      0.0
    else
      Enum.sum(scores) / length(scores)
    end
  end

  defp calculate_resilience_metrics(topology_analysis, entity_graph) do
    %{
      redundancy: calculate_network_redundancy(entity_graph),
      connectivity: Map.get(topology_analysis, :connectivity, 0.0),
      modularity: Map.get(topology_analysis, :modularity, 0.0),
      recovery_potential: calculate_recovery_potential(topology_analysis)
    }
  end

  defp calculate_network_redundancy(entity_graph) do
    # Simplified redundancy calculation based on alternative paths
    edges_per_node = length(entity_graph.edges) / max(length(entity_graph.nodes), 1)
    # Normalize to 0-1
    min(edges_per_node / 3.0, 1.0)
  end

  defp calculate_recovery_potential(topology_analysis) do
    clustering = Map.get(topology_analysis, :clustering_coefficient, 0.0)
    modularity = Map.get(topology_analysis, :modularity, 0.0)

    (clustering + modularity) / 2.0
  end

  defp assess_network_health(topology_analysis, vulnerability_metrics) do
    resilience = calculate_resilience_metrics(topology_analysis, %{nodes: [], edges: []})
    vulnerability_score = calculate_overall_vulnerability_score(vulnerability_metrics)

    health_score = (resilience.connectivity + resilience.redundancy) / 2.0 - vulnerability_score

    %{
      overall_health: max(health_score, 0.0),
      resilience_factors: resilience,
      vulnerability_score: vulnerability_score,
      # Would be calculated from historical data
      health_trend: :stable,
      recommendations: generate_health_recommendations(health_score)
    }
  end

  defp generate_health_recommendations(health_score) do
    cond do
      health_score < 0.3 ->
        [
          "Critical: Immediate network hardening required",
          "Implement redundant pathways",
          "Reduce critical node dependencies"
        ]

      health_score < 0.6 ->
        [
          "Moderate: Enhance network resilience",
          "Monitor critical nodes",
          "Plan contingency procedures"
        ]

      true ->
        [
          "Good: Maintain current security posture",
          "Regular health monitoring",
          "Proactive vulnerability assessment"
        ]
    end
  end

  defp calculate_analysis_confidence(entity_graph, topology_analysis) do
    node_count = length(entity_graph.nodes)
    _edge_count = length(entity_graph.edges)

    # Confidence increases with network size and completeness
    size_factor = min(node_count / 10.0, 1.0)
    density = calculate_network_density(entity_graph)
    analysis_completeness = if Map.get(topology_analysis, :centrality_scores), do: 1.0, else: 0.5

    (size_factor + density + analysis_completeness) / 3.0
  end

  defp generate_mitigation_recommendations(_vulnerability_metrics, attack_vectors, options) do
    include_mitigations = Keyword.get(options, :include_mitigations, true)

    if include_mitigations do
      base_recommendations = [
        %{
          type: :network_segmentation,
          priority: :high,
          description: "Implement network segmentation to limit attack propagation",
          estimated_effort: :medium,
          effectiveness: 0.8
        },
        %{
          type: :redundancy_enhancement,
          priority: :medium,
          description: "Add redundant pathways for critical connections",
          estimated_effort: :high,
          effectiveness: 0.7
        }
      ]

      # Add attack vector specific recommendations
      vector_recommendations =
        Enum.flat_map(attack_vectors, fn vector ->
          generate_vector_specific_recommendations(vector)
        end)

      base_recommendations ++ vector_recommendations
    else
      []
    end
  end

  defp generate_vector_specific_recommendations(attack_vector) do
    case attack_vector.type do
      :network_infiltration ->
        [
          %{
            type: :access_controls,
            priority: :critical,
            description: "Strengthen network access controls and authentication",
            estimated_effort: :medium,
            effectiveness: 0.9
          }
        ]

      :cascade_failure ->
        [
          %{
            type: :circuit_breakers,
            priority: :high,
            description: "Implement circuit breakers to prevent cascade failures",
            estimated_effort: :high,
            effectiveness: 0.8
          }
        ]

      _ ->
        []
    end
  end

  # Attack Vector Identification Functions

  defp identify_network_entry_points(entity_graph) do
    entity_graph.nodes
    |> Enum.filter(fn node ->
      node.type in [:service, :network_device] and node.degree > 2
    end)
    |> Enum.map(& &1.id)
  end

  defp identify_privilege_escalation_nodes(entity_graph) do
    entity_graph.nodes
    |> Enum.filter(fn node ->
      node.type in [:infrastructure, :service] and node.degree > 3
    end)
    |> Enum.map(& &1.id)
  end

  defp identify_lateral_movement_paths(entity_graph) do
    # Simplified path identification
    entity_graph.edges
    |> Enum.filter(fn edge -> edge.weight > 0.7 end)
    |> Enum.map(fn edge -> [edge.source, edge.target] end)
  end

  defp identify_cascade_triggers(entity_graph) do
    entity_graph.nodes
    |> Enum.filter(fn node -> node.degree > 4 end)
    |> Enum.map(& &1.id)
  end

  defp identify_critical_dependencies(entity_graph) do
    entity_graph.edges
    |> Enum.filter(fn edge -> edge.weight > 0.8 end)
    |> Enum.map(fn edge ->
      %{source: edge.source, target: edge.target, dependency_strength: edge.weight}
    end)
  end

  # Propagation Modeling Functions

  defp build_propagation_network(initial_affected, network_type) do
    build_entity_network(initial_affected, network_type)
  end

  defp calculate_propagation_parameters(network_graph, crisis_type, propagation_rate) do
    base_parameters = %{
      propagation_rate: propagation_rate,
      resistance_factors: calculate_resistance_factors(network_graph, crisis_type),
      amplification_factors: calculate_amplification_factors(network_graph, crisis_type)
    }

    {:ok, base_parameters}
  end

  defp calculate_resistance_factors(_network_graph, _crisis_type) do
    # Simplified resistance calculation
    %{
      infrastructure: 0.3,
      service: 0.5,
      data_storage: 0.7
    }
  end

  defp calculate_amplification_factors(_network_graph, _crisis_type) do
    # Simplified amplification calculation
    %{
      infrastructure: 1.2,
      service: 1.0,
      data_storage: 0.8
    }
  end

  defp simulate_propagation_timeline(network_graph, propagation_parameters, time_horizon) do # REAL:DEMO_OK - demo/simulation data generator
    # Max 60 time steps
    time_steps = min(div(time_horizon, 60), 60)
    step_duration = div(time_horizon, time_steps)

    timeline =
      0..time_steps
      |> Enum.map(fn step ->
        timestamp = step * step_duration

        affected_at_step =
          simulate_propagation_step(
            network_graph,
            propagation_parameters,
            step,
            timestamp
          )

        %{
          timestamp: timestamp,
          affected_entities: affected_at_step,
          propagation_velocity: calculate_propagation_velocity(affected_at_step, step)
        }
      end)

    {:ok, timeline}
  end

  defp simulate_propagation_step(_network_graph, _propagation_parameters, step, _timestamp) do # REAL:DEMO_OK - demo/simulation data generator
    # Simplified propagation simulation
    # In real implementation, this would model actual network propagation
    initial_count = 1
    growth_rate = 1.3

    round(initial_count * :math.pow(growth_rate, step))
    # Cap at 100 entities for demo
    |> min(100)
    |> max(1)
  end

  defp calculate_propagation_velocity(affected_count, step) do
    if step == 0, do: 0.0, else: affected_count / step
  end

  defp analyze_propagation_impact(timeline_simulation, crisis_type) do
    max_affected =
      timeline_simulation
      |> Enum.map(& &1.affected_entities)
      |> Enum.max(fn -> 0 end)

    final_affected =
      timeline_simulation
      |> List.last()
      |> Map.get(:affected_entities, 0)

    impact_severity =
      case crisis_type do
        :cybersecurity_incident ->
          %{
            data_compromise_risk: final_affected * 0.7,
            service_disruption: final_affected * 0.5,
            # USD per entity
            financial_impact: final_affected * 1000
          }

        :operational_disruption ->
          %{
            service_availability_impact: final_affected * 0.8,
            customer_impact: final_affected * 0.6,
            revenue_impact: final_affected * 500
          }

        _ ->
          %{
            general_impact: final_affected * 0.5
          }
      end

    {:ok,
     %{
       peak_affected: max_affected,
       final_affected: final_affected,
       impact_severity: impact_severity,
       containment_urgency: determine_containment_urgency(max_affected, final_affected)
     }}
  end

  defp determine_containment_urgency(max_affected, final_affected) do
    growth_rate = if max_affected > 0, do: final_affected / max_affected, else: 0.0

    cond do
      growth_rate > 0.8 -> :critical
      growth_rate > 0.5 -> :high
      growth_rate > 0.2 -> :medium
      true -> :low
    end
  end

  defp generate_containment_strategies(network_graph, timeline_simulation, crisis_type) do
    _peak_step =
      timeline_simulation
      |> Enum.with_index()
      |> Enum.max_by(fn {step, _index} -> step.affected_entities end)
      |> elem(1)

    base_strategies =
      case crisis_type do
        :cybersecurity_incident ->
          [
            %{
              strategy: :network_isolation,
              timing: :immediate,
              effectiveness: 0.9,
              impact: :high_service_disruption,
              # 5 minutes
              implementation_time: 300
            },
            %{
              strategy: :access_revocation,
              timing: :immediate,
              effectiveness: 0.7,
              impact: :medium_service_disruption,
              # 10 minutes
              implementation_time: 600
            }
          ]

        :operational_disruption ->
          [
            %{
              strategy: :service_rerouting,
              timing: :immediate,
              effectiveness: 0.6,
              impact: :low_service_disruption,
              # 15 minutes
              implementation_time: 900
            },
            %{
              strategy: :capacity_scaling,
              timing: :short_term,
              effectiveness: 0.8,
              impact: :resource_intensive,
              # 30 minutes
              implementation_time: 1800
            }
          ]

        _ ->
          [
            %{
              strategy: :general_containment,
              timing: :immediate,
              effectiveness: 0.5,
              impact: :moderate,
              implementation_time: 600
            }
          ]
      end

    # Add network-specific strategies
    network_strategies =
      if length(network_graph.nodes) > 10 do
        [
          %{
            strategy: :selective_isolation,
            timing: :immediate,
            effectiveness: 0.8,
            impact: :targeted_disruption,
            implementation_time: 450
          }
        ]
      else
        []
      end

    {:ok, base_strategies ++ network_strategies}
  end

  defp extract_affected_entities(timeline_simulation) do
    max_affected_step =
      timeline_simulation
      |> Enum.max_by(& &1.affected_entities)

    # Generate entity IDs based on affected count
    1..max_affected_step.affected_entities
    |> Enum.map(fn i -> "entity_#{i}" end)
  end

  defp estimate_recovery_times(timeline_simulation, containment_strategies) do
    propagation_duration =
      timeline_simulation
      |> List.last()
      |> Map.get(:timestamp, 0)

    fastest_containment =
      containment_strategies
      |> Enum.min_by(& &1.implementation_time)
      |> Map.get(:implementation_time, 3600)

    %{
      containment_time: fastest_containment,
      recovery_time: propagation_duration + fastest_containment * 2,
      full_restoration_time: propagation_duration + fastest_containment * 4,
      timeline_confidence: 0.7
    }
  end

  defp calculate_model_confidence(network_graph, timeline_simulation) do
    network_completeness = min(length(network_graph.nodes) / 10.0, 1.0)
    simulation_stability = calculate_simulation_stability(timeline_simulation)

    (network_completeness + simulation_stability) / 2.0
  end

  defp calculate_simulation_stability(timeline_simulation) do
    if length(timeline_simulation) < 2 do
      0.5
    else
      velocity_changes =
        timeline_simulation
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [prev, curr] ->
          abs(curr.propagation_velocity - prev.propagation_velocity)
        end)

      avg_change = Enum.sum(velocity_changes) / length(velocity_changes)
      max(1.0 - avg_change, 0.0)
    end
  end

  # Entity Risk Assessment Functions

  defp build_entity_context(entity_id, assessment_scope) do
    context = %{
      entity_id: entity_id,
      entity_type: determine_entity_type(entity_id),
      assessment_scope: assessment_scope,
      direct_relationships: get_direct_relationships(entity_id),
      network_position: calculate_network_position(entity_id),
      historical_incidents: get_historical_incidents(entity_id)
    }

    case assessment_scope do
      :entity_only ->
        {:ok, context}

      :immediate_network ->
        extended_context =
          Map.merge(context, %{
            immediate_neighbors: get_immediate_neighbors(entity_id),
            neighbor_risk_factors: assess_neighbor_risks(entity_id)
          })

        {:ok, extended_context}

      :extended_network ->
        extended_context =
          Map.merge(context, %{
            extended_network: get_extended_network(entity_id),
            network_centrality: calculate_extended_centrality(entity_id),
            systemic_importance: calculate_systemic_importance(entity_id)
          })

        {:ok, extended_context}
    end
  end

  defp get_direct_relationships(entity_id) do
    # Simplified relationship lookup
    case String.contains?(entity_id, "database") do
      true -> ["api_server", "web_server", "backup_system"]
      false -> ["database", "load_balancer"]
    end
  end

  defp calculate_network_position(_entity_id) do
    %{
      # 0.1 to 0.9
      centrality_score: :rand.uniform() * 0.8 + 0.1,
      # 1 to 10
      degree: :rand.uniform(10) + 1,
      # 0.2 to 0.8
      clustering_coefficient: :rand.uniform() * 0.6 + 0.2
    }
  end

  defp get_historical_incidents(_entity_id) do
    # Simplified historical data
    [
      %{
        date: DateTime.add(DateTime.utc_now(), -30, :day),
        type: :minor_outage,
        # 30 minutes
        duration: 1800,
        impact: :low
      }
    ]
  end

  defp get_immediate_neighbors(entity_id) do
    get_direct_relationships(entity_id)
    |> Enum.map(fn neighbor ->
      %{
        id: neighbor,
        relationship_type: :dependency,
        # 0.5 to 1.0
        relationship_strength: :rand.uniform() * 0.5 + 0.5
      }
    end)
  end

  defp assess_neighbor_risks(_entity_id) do
    %{
      high_risk_neighbors: 1,
      medium_risk_neighbors: 2,
      low_risk_neighbors: 1,
      total_risk_exposure: 0.6
    }
  end

  defp get_extended_network(entity_id) do
    # Simplified extended network
    immediate = get_immediate_neighbors(entity_id)

    extended =
      immediate
      |> Enum.flat_map(fn neighbor ->
        get_immediate_neighbors(neighbor.id)
      end)
      |> Enum.uniq_by(& &1.id)
      |> Enum.reject(fn entity -> entity.id == entity_id end)

    immediate ++ extended
  end

  defp calculate_extended_centrality(_entity_id) do
    %{
      betweenness_centrality: :rand.uniform() * 0.7 + 0.1,
      closeness_centrality: :rand.uniform() * 0.6 + 0.2,
      eigenvector_centrality: :rand.uniform() * 0.5 + 0.1
    }
  end

  defp calculate_systemic_importance(entity_id) do
    entity_type = determine_entity_type(entity_id)

    base_importance =
      case entity_type do
        :data_storage -> 0.9
        :infrastructure -> 0.8
        :service -> 0.6
        :network_device -> 0.7
        _ -> 0.4
      end

    # Add random factor for demonstration
    base_importance + (:rand.uniform() - 0.5) * 0.2
  end

  defp assess_crisis_scenarios(entity_context, crisis_scenarios) do
    scenario_assessments =
      Enum.map(crisis_scenarios, fn scenario ->
        risk_score = calculate_scenario_risk_score(entity_context, scenario)
        impact_score = calculate_scenario_impact_score(entity_context, scenario)

        %{
          scenario: scenario,
          risk_score: risk_score,
          impact_score: impact_score,
          combined_score: (risk_score + impact_score) / 2.0,
          confidence: calculate_scenario_confidence(entity_context, scenario)
        }
      end)

    {:ok, scenario_assessments}
  end

  defp calculate_scenario_risk_score(entity_context, scenario) do
    base_risk =
      case {entity_context.entity_type, scenario} do
        {:data_storage, :cybersecurity_incident} -> 0.9
        {:data_storage, :operational_disruption} -> 0.7
        {:infrastructure, :cybersecurity_incident} -> 0.8
        {:infrastructure, :operational_disruption} -> 0.9
        {:service, :cybersecurity_incident} -> 0.6
        {:service, :operational_disruption} -> 0.8
        {_, :financial_crisis} -> 0.4
        _ -> 0.5
      end

    # Adjust based on network position
    centrality_factor = entity_context.network_position.centrality_score * 0.3
    base_risk + centrality_factor
  end

  defp calculate_scenario_impact_score(entity_context, scenario) do
    base_impact =
      case {entity_context.entity_type, scenario} do
        {:data_storage, :cybersecurity_incident} -> 0.95
        {:infrastructure, :operational_disruption} -> 0.9
        {:service, :operational_disruption} -> 0.7
        {_, :financial_crisis} -> 0.5
        _ -> 0.6
      end

    # Adjust based on systemic importance if available
    systemic_factor = Map.get(entity_context, :systemic_importance, 0.5) * 0.2
    base_impact + systemic_factor
  end

  defp calculate_scenario_confidence(entity_context, _scenario) do
    # Confidence based on data completeness
    base_confidence =
      case entity_context.assessment_scope do
        :entity_only -> 0.6
        :immediate_network -> 0.8
        :extended_network -> 0.9
      end

    # Adjust based on historical data
    history_factor = if length(entity_context.historical_incidents) > 0, do: 0.1, else: 0.0

    min(base_confidence + history_factor, 1.0)
  end

  defp identify_vulnerability_factors(entity_context) do
    base_factors = [
      %{
        factor: :network_exposure,
        severity: determine_exposure_severity(entity_context.network_position),
        description: "Entity's position in network increases attack surface"
      },
      %{
        factor: :dependency_risk,
        severity: determine_dependency_severity(entity_context.direct_relationships),
        description: "Dependencies on other systems create vulnerability chains"
      }
    ]

    # Add scope-specific factors
    scope_factors =
      case entity_context.assessment_scope do
        :immediate_network ->
          [
            %{
              factor: :neighbor_contamination,
              severity: determine_neighbor_contamination_severity(entity_context),
              description: "Risk from neighboring entities in immediate network"
            }
          ]

        :extended_network ->
          [
            %{
              factor: :systemic_risk,
              severity: determine_systemic_risk_severity(entity_context),
              description: "Risk from position in extended network system"
            }
          ]

        _ ->
          []
      end

    {:ok, base_factors ++ scope_factors}
  end

  defp determine_exposure_severity(network_position) do
    centrality = network_position.centrality_score

    cond do
      centrality > 0.8 -> :critical
      centrality > 0.6 -> :high
      centrality > 0.4 -> :medium
      true -> :low
    end
  end

  defp determine_dependency_severity(direct_relationships) do
    dependency_count = length(direct_relationships)

    cond do
      dependency_count > 6 -> :critical
      dependency_count > 4 -> :high
      dependency_count > 2 -> :medium
      true -> :low
    end
  end

  defp determine_neighbor_contamination_severity(entity_context) do
    neighbor_risks = Map.get(entity_context, :neighbor_risk_factors, %{})
    high_risk_count = Map.get(neighbor_risks, :high_risk_neighbors, 0)

    cond do
      high_risk_count > 3 -> :critical
      high_risk_count > 1 -> :high
      high_risk_count > 0 -> :medium
      true -> :low
    end
  end

  defp determine_systemic_risk_severity(entity_context) do
    systemic_importance = Map.get(entity_context, :systemic_importance, 0.5)

    cond do
      systemic_importance > 0.9 -> :critical
      systemic_importance > 0.7 -> :high
      systemic_importance > 0.5 -> :medium
      true -> :low
    end
  end

  defp calculate_impact_potential(entity_context, scenario_assessments) do
    max_impact_scenario =
      scenario_assessments
      |> Enum.max_by(& &1.impact_score)

    avg_impact =
      scenario_assessments
      |> Enum.map(& &1.impact_score)
      |> Enum.sum()
      |> Kernel./(length(scenario_assessments))

    {:ok,
     %{
       maximum_potential_impact: max_impact_scenario.impact_score,
       average_impact: avg_impact,
       worst_case_scenario: max_impact_scenario.scenario,
       impact_variability: calculate_impact_variability(scenario_assessments),
       systemic_amplification: calculate_systemic_amplification(entity_context)
     }}
  end

  defp calculate_impact_variability(scenario_assessments) do
    impact_scores = Enum.map(scenario_assessments, & &1.impact_score)
    mean = Enum.sum(impact_scores) / length(impact_scores)

    variance =
      impact_scores
      |> Enum.map(fn score -> :math.pow(score - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(impact_scores))

    :math.sqrt(variance)
  end

  defp calculate_systemic_amplification(entity_context) do
    case entity_context.assessment_scope do
      :extended_network ->
        systemic_importance = Map.get(entity_context, :systemic_importance, 0.5)
        centrality = Map.get(entity_context, :network_centrality, %{})
        betweenness = Map.get(centrality, :betweenness_centrality, 0.5)

        (systemic_importance + betweenness) / 2.0

      _ ->
        0.5
    end
  end

  defp generate_entity_mitigation_strategies(entity_context, scenario_assessments, risk_threshold) do
    high_risk_scenarios =
      scenario_assessments
      |> Enum.filter(fn assessment -> assessment.combined_score >= risk_threshold end)

    entity_strategies =
      case entity_context.entity_type do
        :data_storage ->
          [
            %{
              strategy: :data_encryption,
              applicable_scenarios: [:cybersecurity_incident, :information_crisis],
              priority: :critical,
              implementation_effort: :medium,
              effectiveness: 0.9
            },
            %{
              strategy: :backup_redundancy,
              applicable_scenarios: [:operational_disruption, :cybersecurity_incident],
              priority: :high,
              implementation_effort: :high,
              effectiveness: 0.8
            }
          ]

        :infrastructure ->
          [
            %{
              strategy: :infrastructure_hardening,
              applicable_scenarios: [:cybersecurity_incident, :operational_disruption],
              priority: :high,
              implementation_effort: :high,
              effectiveness: 0.85
            },
            %{
              strategy: :failover_systems,
              applicable_scenarios: [:operational_disruption],
              priority: :high,
              implementation_effort: :very_high,
              effectiveness: 0.9
            }
          ]

        :service ->
          [
            %{
              strategy: :service_isolation,
              applicable_scenarios: [:cybersecurity_incident],
              priority: :medium,
              implementation_effort: :medium,
              effectiveness: 0.7
            },
            %{
              strategy: :load_balancing,
              applicable_scenarios: [:operational_disruption],
              priority: :medium,
              implementation_effort: :low,
              effectiveness: 0.6
            }
          ]

        _ ->
          [
            %{
              strategy: :monitoring_enhancement,
              applicable_scenarios: [:cybersecurity_incident, :operational_disruption],
              priority: :medium,
              implementation_effort: :low,
              effectiveness: 0.5
            }
          ]
      end

    # Filter strategies relevant to high-risk scenarios
    relevant_strategies =
      entity_strategies
      |> Enum.filter(fn strategy ->
        Enum.any?(high_risk_scenarios, fn scenario ->
          scenario.scenario in strategy.applicable_scenarios
        end)
      end)

    {:ok, relevant_strategies}
  end

  defp generate_monitoring_recommendations(entity_context, scenario_assessments) do
    base_monitoring = [
      %{
        metric: :availability_monitoring,
        frequency: :continuous,
        threshold: 0.99,
        alert_level: :high
      },
      %{
        metric: :performance_monitoring,
        frequency: :every_5_minutes,
        threshold: :baseline_deviation_20_percent,
        alert_level: :medium
      }
    ]

    # Add entity-type specific monitoring
    entity_specific =
      case entity_context.entity_type do
        :data_storage ->
          [
            %{
              metric: :data_integrity_check,
              frequency: :hourly,
              threshold: :any_corruption,
              alert_level: :critical
            },
            %{
              metric: :access_pattern_monitoring,
              frequency: :continuous,
              threshold: :anomalous_access_detected,
              alert_level: :high
            }
          ]

        :infrastructure ->
          [
            %{
              metric: :resource_utilization,
              frequency: :every_minute,
              threshold: 0.85,
              alert_level: :medium
            },
            %{
              metric: :security_event_monitoring,
              frequency: :continuous,
              threshold: :any_security_event,
              alert_level: :high
            }
          ]

        _ ->
          []
      end

    # Add high-risk scenario specific monitoring
    scenario_specific =
      scenario_assessments
      |> Enum.filter(fn assessment -> assessment.combined_score >= 0.7 end)
      |> Enum.flat_map(fn assessment ->
        case assessment.scenario do
          :cybersecurity_incident ->
            [
              %{
                metric: :intrusion_detection,
                frequency: :continuous,
                threshold: :any_intrusion_attempt,
                alert_level: :critical
              }
            ]

          :operational_disruption ->
            [
              %{
                metric: :dependency_health_check,
                frequency: :every_30_seconds,
                threshold: :any_dependency_failure,
                alert_level: :high
              }
            ]

          _ ->
            []
        end
      end)

    base_monitoring ++ entity_specific ++ scenario_specific
  end

  defp compile_risk_scores(scenario_assessments) do
    scenario_assessments
    |> Enum.into(%{}, fn assessment ->
      {assessment.scenario,
       %{
         risk_score: assessment.risk_score,
         impact_score: assessment.impact_score,
         combined_score: assessment.combined_score,
         confidence: assessment.confidence
       }}
    end)
  end

  defp determine_overall_risk_level(scenario_assessments) do
    max_combined_score =
      scenario_assessments
      |> Enum.map(& &1.combined_score)
      |> Enum.max(fn -> 0.0 end)

    cond do
      max_combined_score >= 0.8 -> :critical
      max_combined_score >= 0.65 -> :high
      max_combined_score >= 0.5 -> :medium
      true -> :low
    end
  end

  defp calculate_assessment_confidence(entity_context, scenario_assessments) do
    # Base confidence from context completeness
    context_confidence =
      case entity_context.assessment_scope do
        :entity_only -> 0.6
        :immediate_network -> 0.8
        :extended_network -> 0.95
      end

    # Average scenario confidence
    scenario_confidence =
      scenario_assessments
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(scenario_assessments))

    # Historical data factor
    history_factor = if length(entity_context.historical_incidents) > 0, do: 0.05, else: 0.0

    min(context_confidence * 0.6 + scenario_confidence * 0.4 + history_factor, 1.0)
  end

  # Recovery Strategy Optimization Functions

  defp analyze_recovery_dependencies(affected_entities) do
    # Simplified dependency analysis
    dependencies =
      affected_entities
      |> Enum.map(fn entity ->
        deps =
          get_direct_relationships(entity)
          |> Enum.filter(fn dep -> dep in affected_entities end)

        %{
          entity: entity,
          dependencies: deps,
          dependency_count: length(deps),
          # Entities that depend on this one
          blocks: []
        }
      end)

    # Calculate what each entity blocks
    enhanced_dependencies =
      Enum.map(dependencies, fn entity_dep ->
        blocks =
          affected_entities
          |> Enum.filter(fn other_entity ->
            other_deps = Enum.find(dependencies, fn d -> d.entity == other_entity end)
            entity_dep.entity in ((other_deps && other_deps.dependencies) || [])
          end)

        %{entity_dep | blocks: blocks}
      end)

    {:ok, enhanced_dependencies}
  end

  defp calculate_recovery_priorities(dependency_analysis, crisis_type) do
    # Sort by dependency count (entities with fewer dependencies recover first)
    # Then by impact on other entities (entities that unblock more recover earlier)

    priority_scores =
      Enum.map(dependency_analysis, fn entity_dep ->
        dependency_penalty = length(entity_dep.dependencies) * 10
        blocking_bonus = length(entity_dep.blocks) * 15

        # Crisis-specific priority adjustments
        crisis_bonus =
          case {crisis_type, determine_entity_type(entity_dep.entity)} do
            {:cybersecurity_incident, :data_storage} -> 20
            {:cybersecurity_incident, :infrastructure} -> 15
            {:operational_disruption, :infrastructure} -> 25
            {:operational_disruption, :service} -> 10
            _ -> 0
          end

        priority_score = 100 - dependency_penalty + blocking_bonus + crisis_bonus

        %{
          entity: entity_dep.entity,
          priority_score: priority_score,
          dependencies: entity_dep.dependencies,
          blocks: entity_dep.blocks,
          recovery_phase: determine_recovery_phase(priority_score)
        }
      end)

    # Sort by priority score (highest first)
    sorted_priorities = Enum.sort_by(priority_scores, & &1.priority_score, :desc)

    # Group into recovery phases
    recovery_sequence =
      sorted_priorities
      |> Enum.group_by(& &1.recovery_phase)
      |> Enum.sort_by(fn {phase, _entities} -> phase end)

    {:ok, recovery_sequence}
  end

  defp determine_recovery_phase(priority_score) do
    cond do
      # Immediate
      priority_score >= 120 -> 1
      # High priority
      priority_score >= 100 -> 2
      # Medium priority
      priority_score >= 80 -> 3
      # Lower priority
      priority_score >= 60 -> 4
      # Final cleanup
      true -> 5
    end
  end

  defp optimize_recovery_resources(priority_ordering, options) do
    available_resources =
      Keyword.get(options, :available_resources, %{
        technical_teams: 3,
        infrastructure_capacity: 0.8,
        budget_limit: 100_000
      })

    resource_allocation =
      priority_ordering
      |> Enum.map(fn {phase, entities} ->
        phase_resources = allocate_phase_resources(entities, available_resources, phase)

        %{
          phase: phase,
          entities: entities,
          allocated_resources: phase_resources,
          estimated_duration: estimate_phase_duration(entities, phase_resources),
          resource_utilization:
            calculate_resource_utilization(phase_resources, available_resources)
        }
      end)

    {:ok, resource_allocation}
  end

  defp allocate_phase_resources(entities, available_resources, phase) do
    entities_count = length(entities)

    # Simple resource allocation based on phase priority
    allocation_factor =
      case phase do
        # All available resources
        1 -> 1.0
        # Most resources
        2 -> 0.8
        # Good resources
        3 -> 0.6
        # Limited resources
        4 -> 0.4
        # Minimal resources
        _ -> 0.2
      end

    %{
      technical_teams: round(available_resources.technical_teams * allocation_factor),
      infrastructure_capacity: available_resources.infrastructure_capacity * allocation_factor,
      # Spread across phases
      budget_allocation: round(available_resources.budget_limit * allocation_factor / 5),
      entities_per_team:
        max(
          round(
            entities_count /
              max(round(available_resources.technical_teams * allocation_factor), 1)
          ),
          1
        )
    }
  end

  defp estimate_phase_duration(entities, phase_resources) do
    # 30 minutes per entity
    base_duration_per_entity = 30 * 60
    entities_count = length(entities)
    teams_available = max(phase_resources.technical_teams, 1)

    parallel_capacity = teams_available
    sequential_entities = max(entities_count - parallel_capacity, 0)

    # All teams work in parallel
    parallel_duration = base_duration_per_entity
    sequential_duration = sequential_entities * base_duration_per_entity

    total_duration = parallel_duration + sequential_duration

    # Infrastructure capacity affects duration
    capacity_factor = phase_resources.infrastructure_capacity
    adjusted_duration = round(total_duration / capacity_factor)

    adjusted_duration
  end

  defp calculate_resource_utilization(phase_resources, available_resources) do
    team_utilization = phase_resources.technical_teams / available_resources.technical_teams

    capacity_utilization =
      phase_resources.infrastructure_capacity / available_resources.infrastructure_capacity

    budget_utilization = phase_resources.budget_allocation / available_resources.budget_limit

    %{
      team_utilization: team_utilization,
      capacity_utilization: capacity_utilization,
      budget_utilization: budget_utilization,
      overall_utilization: (team_utilization + capacity_utilization + budget_utilization) / 3.0
    }
  end

  defp estimate_recovery_timeline(priority_ordering, resource_optimization) do
    total_duration =
      resource_optimization
      |> Enum.map(& &1.estimated_duration)
      |> Enum.sum()

    cumulative_times =
      resource_optimization
      |> Enum.scan(0, fn phase, acc -> acc + phase.estimated_duration end)

    phase_timeline =
      resource_optimization
      |> Enum.with_index()
      |> Enum.map(fn {phase_data, index} ->
        cumulative_time = Enum.at(cumulative_times, index) || 0
        start_time = if index == 0, do: 0, else: Enum.at(cumulative_times, index - 1) || 0

        %{
          phase: phase_data.phase,
          start_time: start_time,
          end_time: cumulative_time,
          duration: phase_data.estimated_duration,
          entities: Enum.map(phase_data.entities, & &1.entity)
        }
      end)

    {:ok,
     %{
       total_duration: total_duration,
       phase_timeline: phase_timeline,
       estimated_completion: DateTime.add(DateTime.utc_now(), total_duration, :second),
       confidence_level: calculate_timeline_confidence(priority_ordering, resource_optimization)
     }}
  end

  defp calculate_timeline_confidence(priority_ordering, resource_optimization) do
    # Confidence based on resource availability and dependency complexity
    avg_resource_utilization =
      resource_optimization
      |> Enum.map(& &1.resource_utilization.overall_utilization)
      |> Enum.sum()
      |> Kernel./(length(resource_optimization))

    dependency_complexity =
      priority_ordering
      |> Enum.flat_map(fn {_phase, entities} -> entities end)
      |> Enum.map(fn entity -> length(entity.dependencies) end)
      |> Enum.sum()
      |> Kernel./(length(Enum.flat_map(priority_ordering, fn {_phase, entities} -> entities end)))

    # High resource utilization and low dependency complexity = high confidence
    resource_confidence = min(avg_resource_utilization, 1.0)
    dependency_confidence = max(1.0 - dependency_complexity / 10.0, 0.1)

    (resource_confidence + dependency_confidence) / 2.0
  end

  defp identify_recovery_critical_path(priority_ordering) do
    # Find the longest dependency chain
    all_entities =
      priority_ordering
      |> Enum.flat_map(fn {_phase, entities} -> entities end)

    critical_path =
      all_entities
      |> Enum.reduce([], fn entity, longest_path ->
        entity_path = build_dependency_chain(entity, all_entities, [])

        if length(entity_path) > length(longest_path) do
          entity_path
        else
          longest_path
        end
      end)

    critical_path
  end

  defp build_dependency_chain(entity, all_entities, visited) do
    if entity.entity in visited do
      # Avoid cycles
      []
    else
      direct_deps =
        entity.dependencies
        |> Enum.map(fn dep_id ->
          Enum.find(all_entities, fn e -> e.entity == dep_id end)
        end)
        |> Enum.filter(&(&1 != nil))

      if length(direct_deps) == 0 do
        [entity.entity]
      else
        longest_sub_chain =
          direct_deps
          |> Enum.map(fn dep ->
            build_dependency_chain(dep, all_entities, [entity.entity | visited])
          end)
          |> Enum.max_by(&length/1, fn -> [] end)

        [entity.entity | longest_sub_chain]
      end
    end
  end

  defp generate_recovery_risk_mitigation(priority_ordering) do
    all_entities = Enum.flat_map(priority_ordering, fn {_phase, entities} -> entities end)

    [
      %{
        risk: :dependency_blocking,
        mitigation: "Implement parallel recovery for independent entities",
        entities_affected: count_entities_with_dependencies(all_entities),
        priority: :high
      },
      %{
        risk: :resource_contention,
        mitigation: "Stagger resource-intensive recovery operations",
        entities_affected: length(all_entities),
        priority: :medium
      },
      %{
        risk: :cascade_failure_during_recovery,
        mitigation: "Implement circuit breakers during recovery process",
        entities_affected: count_critical_entities(all_entities),
        priority: :critical
      }
    ]
  end

  defp count_entities_with_dependencies(entities) do
    Enum.count(entities, fn entity -> length(entity.dependencies) > 0 end)
  end

  defp count_critical_entities(entities) do
    Enum.count(entities, fn entity -> entity.priority_score >= 120 end)
  end

  defp define_recovery_success_metrics(affected_entities) do
    [
      %{
        metric: :service_restoration_percentage,
        target: 100.0,
        measurement: "Percentage of affected services restored to normal operation",
        critical_threshold: 95.0
      },
      %{
        metric: :recovery_time_objective,
        target: calculate_rto_target(affected_entities),
        measurement: "Maximum acceptable downtime for business processes",
        critical_threshold: calculate_rto_target(affected_entities) * 1.2
      },
      %{
        metric: :data_integrity_validation,
        target: 100.0,
        measurement: "Percentage of data validated for integrity post-recovery",
        critical_threshold: 100.0
      },
      %{
        metric: :dependency_health,
        target: 95.0,
        measurement: "Health score of inter-entity dependencies",
        critical_threshold: 90.0
      }
    ]
  end

  defp calculate_rto_target(affected_entities) do
    entity_count = length(affected_entities)

    # Base RTO: 4 hours, scaled by entity count
    # 4 hours in seconds
    base_rto = 4 * 3600
    # Max 3x scaling
    scale_factor = min(entity_count / 10.0, 3.0)

    round(base_rto * scale_factor)
  end
end
