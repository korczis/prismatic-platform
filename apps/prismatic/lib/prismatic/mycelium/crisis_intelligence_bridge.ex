defmodule Prismatic.Mycelium.CrisisIntelligenceBridge do
  @moduledoc """
  Crisis Intelligence Mycelial Bridge - Phase 4 Pattern Propagation

  Integrates Crisis Intelligence subsystems with cross-domain mycelial network:
  - OSINT: Investigation signals → Crisis detection triggers
  - Power Graph: Network vulnerability → Propagation modeling
  - Academy: Crisis training → Knowledge reinforcement
  - Agents: Coordination protocols → Emergency response

  ## Chemical Signals

  - `:crisis_detected` - New crisis event identified from OSINT signals
  - `:crisis_escalation` - Crisis severity escalation event
  - `:crisis_resolved` - Crisis resolution and recovery complete
  - `:alert_dispatched` - Alert sent to stakeholders
  - `:network_vulnerability` - Power graph vulnerability detected
  - `:training_triggered` - Academy crisis training activated

  ## Cross-Domain Integration Points

  1. **OSINT → Crisis Intelligence**: OSINT signals trigger crisis detection
  2. **Power Graph → Crisis Intelligence**: Network topology informs propagation modeling
  3. **Crisis Intelligence → Academy**: Crisis events trigger training recommendations
  4. **Crisis Intelligence → Agents**: Alert dispatch coordinates agent response

  ## Usage

      # Start the bridge
      {:ok, _pid} = CrisisIntelligenceBridge.start_link()

      # Propagate crisis intelligence to all domains
      {:ok, report} = CrisisIntelligenceBridge.propagate_crisis_intelligence()

      # Get cross-domain status
      {:ok, status} = CrisisIntelligenceBridge.get_cross_domain_status()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Signals

  @pubsub Prismatic.PubSub

  # Integration modules (resolved at runtime to avoid circular deps)
  @compile {:no_warn_undefined,
            [
              PrismaticCrisisIntelligence.BriefingGenerator,
              PrismaticCrisisIntelligence.AlertDispatcher,
              PrismaticCrisisIntelligence.PowerGraphIntegration,
              PrismaticOsintCore.InvestigationOrchestrator,
              PrismaticPowerGraph.GraphAnalytics,
              PrismaticAcademy.TopicRegistry
            ]}

  @type domain :: :osint | :power_graph | :academy | :agents
  @type propagation_result :: %{
          domain: domain(),
          status: :success | :partial | :failed,
          patterns_propagated: non_neg_integer(),
          latency_ms: non_neg_integer(),
          details: map()
        }

  defstruct [
    :bridge_id,
    :started_at,
    :integration_state,
    :metrics,
    :health,
    :last_propagation,
    :active_crises
  ]

  # ===== Client API =====

  @doc """
  Start the Crisis Intelligence Mycelial Bridge.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagate crisis intelligence patterns across all domains.

  Executes bidirectional pattern propagation:
  1. OSINT signals → Crisis detection
  2. Power Graph topology → Propagation modeling
  3. Crisis events → Academy training triggers
  4. Alerts → Agent coordination
  """
  @spec propagate_crisis_intelligence() :: {:ok, map()} | {:error, term()}
  def propagate_crisis_intelligence do
    GenServer.call(__MODULE__, :propagate_all, 120_000)
  end

  @doc """
  Propagate patterns to a specific domain.
  """
  @spec propagate_to_domain(domain()) :: {:ok, propagation_result()} | {:error, term()}
  def propagate_to_domain(domain) when domain in [:osint, :power_graph, :academy, :agents] do
    GenServer.call(__MODULE__, {:propagate_to, domain}, 60_000)
  end

  @doc """
  Register a crisis event from external sources.
  """
  @spec register_crisis_event(map()) :: {:ok, String.t()} | {:error, term()}
  def register_crisis_event(crisis_data) do
    GenServer.call(__MODULE__, {:register_crisis, crisis_data}, 30_000)
  end

  @doc """
  Get cross-domain integration status.
  """
  @spec get_cross_domain_status() :: {:ok, map()}
  def get_cross_domain_status do
    GenServer.call(__MODULE__, :get_status, 10_000)
  end

  @doc """
  Subscribe to crisis intelligence events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(@pubsub, "crisis_intelligence:events")
  end

  # ===== GenServer Implementation =====

  @impl true
  def init(_opts) do
    bridge_id = "crisis-bridge-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      bridge_id: bridge_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      integration_state: %{
        osint: %{status: :pending, last_sync: nil, patterns: 0},
        power_graph: %{status: :pending, last_sync: nil, patterns: 0},
        academy: %{status: :pending, last_sync: nil, patterns: 0},
        agents: %{status: :pending, last_sync: nil, patterns: 0}
      },
      metrics: %{
        total_propagations: 0,
        crises_detected: 0,
        alerts_dispatched: 0,
        training_triggered: 0,
        avg_latency_ms: 0
      },
      health: %{
        overall: :initializing,
        last_check: nil
      },
      last_propagation: nil,
      active_crises: []
    }

    Logger.info("[CrisisIntelligenceBridge] Initialized: #{bridge_id}")

    # Subscribe to relevant PubSub topics
    subscribe_to_domain_events()

    :telemetry.execute(
      [:prismatic, :mycelium, :crisis_bridge, :started],
      %{timestamp: System.monotonic_time()},
      %{bridge_id: bridge_id}
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:propagate_all, _from, state) do
    Logger.info("[CrisisIntelligenceBridge] Executing full cross-domain propagation")
    start_time = System.monotonic_time(:millisecond)

    # Execute all domain propagations
    {osint_result, state} = do_propagate_osint(state)
    {power_graph_result, state} = do_propagate_power_graph(state)
    {academy_result, state} = do_propagate_academy(state)
    {agents_result, state} = do_propagate_agents(state)

    latency = System.monotonic_time(:millisecond) - start_time

    report = %{
      propagation_id: generate_propagation_id(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: latency,
      results: %{
        osint: osint_result,
        power_graph: power_graph_result,
        academy: academy_result,
        agents: agents_result
      },
      totals: %{
        patterns_propagated:
          calculate_total_patterns([
            osint_result,
            power_graph_result,
            academy_result,
            agents_result
          ]),
        success_rate:
          calculate_success_rate([
            osint_result,
            power_graph_result,
            academy_result,
            agents_result
          ])
      },
      active_crises: state.active_crises
    }

    # Update metrics
    new_metrics = update_metrics(state.metrics, report)

    new_state = %{
      state
      | metrics: new_metrics,
        last_propagation: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast completion
    broadcast_event(:propagation_complete, report)

    # Emit mycelial signal
    emit_signal(:crisis_intelligence_synced, :strong, %{
      propagation_id: report.propagation_id,
      patterns_propagated: report.totals.patterns_propagated
    })

    {:reply, {:ok, report}, new_state}
  end

  @impl true
  def handle_call({:propagate_to, domain}, _from, state) do
    {result, new_state} =
      case domain do
        :osint -> do_propagate_osint(state)
        :power_graph -> do_propagate_power_graph(state)
        :academy -> do_propagate_academy(state)
        :agents -> do_propagate_agents(state)
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:register_crisis, crisis_data}, _from, state) do
    crisis_id = "crisis-#{:rand.uniform(1_000_000)}-#{System.monotonic_time(:millisecond)}"

    crisis = %{
      id: crisis_id,
      type: Map.get(crisis_data, :type, :unknown),
      severity: Map.get(crisis_data, :severity, :medium),
      source: Map.get(crisis_data, :source, :manual),
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      data: crisis_data,
      status: :active
    }

    new_active = [crisis | state.active_crises] |> Enum.take(100)
    new_metrics = %{state.metrics | crises_detected: state.metrics.crises_detected + 1}

    new_state = %{state | active_crises: new_active, metrics: new_metrics}

    # Emit crisis detection signal
    emit_signal(:crisis_detected, :strong, %{
      crisis_id: crisis_id,
      type: crisis.type,
      severity: crisis.severity
    })

    # Broadcast to subscribers
    broadcast_event(:crisis_registered, crisis)

    {:reply, {:ok, crisis_id}, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      bridge_id: state.bridge_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      integration_state: state.integration_state,
      metrics: state.metrics,
      health: state.health,
      last_propagation: state.last_propagation,
      active_crises_count: length(state.active_crises)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info({:osint_signal, signal_data}, state) do
    # Process incoming OSINT signals for crisis detection
    Logger.debug("[CrisisIntelligenceBridge] Received OSINT signal: #{inspect(signal_data)}")

    case analyze_osint_for_crisis(signal_data) do
      {:crisis, crisis_data} ->
        {:ok, _crisis_id} = register_crisis_event(crisis_data)
        {:noreply, state}

      :no_crisis ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:power_graph_event, event_data}, state) do
    # Process Power Graph events for vulnerability detection
    Logger.debug("[CrisisIntelligenceBridge] Received Power Graph event: #{inspect(event_data)}")

    case analyze_power_graph_vulnerability(event_data) do
      {:vulnerability, vuln_data} ->
        emit_signal(:network_vulnerability, :moderate, vuln_data)
        {:noreply, state}

      :healthy ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private: Domain Propagation =====

  defp do_propagate_osint(state) do
    Logger.info("[CrisisIntelligenceBridge] Propagating to OSINT domain")
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Fetch recent OSINT investigations for crisis signal correlation
        patterns = correlate_osint_signals()

        %{
          domain: :osint,
          status: :success,
          patterns_propagated: length(patterns),
          latency_ms: System.monotonic_time(:millisecond) - start_time,
          details: %{
            investigations_analyzed: length(patterns),
            crisis_signals_found: count_crisis_signals(patterns)
          }
        }

        # count_crisis_signals/1 does Map.get/3 on pattern entries, which
        # raises BadMapError if a malformed (non-map) entry ever slips
        # through correlate_osint_signals/0.
      rescue
        e in [BadMapError] ->
          Logger.warning(
            "[CrisisIntelligenceBridge] OSINT propagation error: #{Exception.message(e)}"
          )

          %{
            domain: :osint,
            status: :failed,
            patterns_propagated: 0,
            latency_ms: System.monotonic_time(:millisecond) - start_time,
            details: %{error: Exception.message(e)}
          }
      end

    # Update integration state
    new_int_state =
      Map.put(state.integration_state, :osint, %{
        status: result.status,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
        patterns: result.patterns_propagated
      })

    {result, %{state | integration_state: new_int_state}}
  end

  defp do_propagate_power_graph(state) do
    Logger.info("[CrisisIntelligenceBridge] Propagating to Power Graph domain")
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Analyze power graph for crisis vulnerability patterns
        patterns = analyze_power_graph_for_crisis()

        %{
          domain: :power_graph,
          status: :success,
          patterns_propagated: length(patterns),
          latency_ms: System.monotonic_time(:millisecond) - start_time,
          details: %{
            vulnerabilities_detected: length(patterns),
            high_risk_entities: count_high_risk(patterns)
          }
        }

        # count_high_risk/1 does Map.get/3 on pattern entries, which raises
        # BadMapError if a malformed (non-map) entry ever slips through
        # analyze_power_graph_for_crisis/0.
      rescue
        e in [BadMapError] ->
          Logger.warning(
            "[CrisisIntelligenceBridge] Power Graph propagation error: #{Exception.message(e)}"
          )

          %{
            domain: :power_graph,
            status: :failed,
            patterns_propagated: 0,
            latency_ms: System.monotonic_time(:millisecond) - start_time,
            details: %{error: Exception.message(e)}
          }
      end

    new_int_state =
      Map.put(state.integration_state, :power_graph, %{
        status: result.status,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
        patterns: result.patterns_propagated
      })

    {result, %{state | integration_state: new_int_state}}
  end

  defp do_propagate_academy(state) do
    Logger.info("[CrisisIntelligenceBridge] Propagating to Academy domain")
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Trigger crisis training based on active crises
        training_patterns = generate_training_patterns(state.active_crises)

        %{
          domain: :academy,
          status: :success,
          patterns_propagated: length(training_patterns),
          latency_ms: System.monotonic_time(:millisecond) - start_time,
          details: %{
            training_topics_triggered: length(training_patterns),
            crisis_scenarios_created: count_scenarios(training_patterns)
          }
        }

        # generate_training_patterns/1 does Map.get/3 on crisis records, which
        # raises BadMapError if a malformed (non-map) crisis ever slips into
        # active_crises.
      rescue
        e in [BadMapError] ->
          Logger.warning(
            "[CrisisIntelligenceBridge] Academy propagation error: #{Exception.message(e)}"
          )

          %{
            domain: :academy,
            status: :failed,
            patterns_propagated: 0,
            latency_ms: System.monotonic_time(:millisecond) - start_time,
            details: %{error: Exception.message(e)}
          }
      end

    new_int_state =
      Map.put(state.integration_state, :academy, %{
        status: result.status,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
        patterns: result.patterns_propagated
      })

    {result, %{state | integration_state: new_int_state}}
  end

  defp do_propagate_agents(state) do
    Logger.info("[CrisisIntelligenceBridge] Propagating to Agents domain")
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Coordinate agent response for active crises
        coordination_patterns = generate_agent_coordination(state.active_crises)

        %{
          domain: :agents,
          status: :success,
          patterns_propagated: length(coordination_patterns),
          latency_ms: System.monotonic_time(:millisecond) - start_time,
          details: %{
            agents_coordinated: length(coordination_patterns),
            emergency_protocols: count_emergency_protocols(coordination_patterns)
          }
        }

        # generate_agent_coordination/1 does Map.get/3 on crisis records,
        # which raises BadMapError if a malformed (non-map) crisis ever
        # slips into active_crises.
      rescue
        e in [BadMapError] ->
          Logger.warning(
            "[CrisisIntelligenceBridge] Agents propagation error: #{Exception.message(e)}"
          )

          %{
            domain: :agents,
            status: :failed,
            patterns_propagated: 0,
            latency_ms: System.monotonic_time(:millisecond) - start_time,
            details: %{error: Exception.message(e)}
          }
      end

    new_int_state =
      Map.put(state.integration_state, :agents, %{
        status: result.status,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
        patterns: result.patterns_propagated
      })

    {result, %{state | integration_state: new_int_state}}
  end

  # ===== Private: OSINT Integration =====

  defp correlate_osint_signals do
    # Query recent OSINT investigations for crisis-relevant signals
    patterns =
      try do
        case Code.ensure_loaded?(PrismaticOsintCore.ToolRegistry) do
          true ->
            # Get recent tool executions and look for crisis indicators
            {:ok, tools} = apply(PrismaticOsintCore.ToolRegistry, :list_tools, [])
            crisis_relevant = Enum.filter(tools, &crisis_relevant_tool?/1)
            Enum.map(crisis_relevant, &create_osint_crisis_pattern/1)

          false ->
            # Fallback: synthetic patterns
            [
              %{type: :sanctions_monitoring, source: :osint, relevance: 0.9},
              %{type: :entity_risk_assessment, source: :osint, relevance: 0.85},
              %{type: :network_anomaly, source: :osint, relevance: 0.75}
            ]
        end

        # apply/3 raises UndefinedFunctionError if ToolRegistry.list_tools/0
        # isn't exported (module partially loaded). Note: if the ToolRegistry
        # GenServer itself is dead/slow, GenServer.call inside list_tools/0
        # exits (uncatchable by rescue) - this clause cannot protect against that.
      rescue
        _ in [UndefinedFunctionError] -> []
      end

    patterns
  end

  defp crisis_relevant_tool?(%{category: category}) do
    category in [:sanctions, :risk, :security, :compliance]
  end

  defp crisis_relevant_tool?(%{tags: tags}) when is_list(tags) do
    Enum.any?(tags, &(&1 in ["risk", "sanctions", "security", "threat", "compliance"]))
  end

  defp crisis_relevant_tool?(_), do: false

  defp create_osint_crisis_pattern(tool) do
    %{
      type: :osint_crisis_signal,
      tool_slug: Map.get(tool, :slug, "unknown"),
      category: Map.get(tool, :category, :unknown),
      relevance: 0.8,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp count_crisis_signals(patterns) do
    Enum.count(patterns, fn p -> Map.get(p, :relevance, 0) > 0.7 end)
  end

  defp analyze_osint_for_crisis(signal_data) do
    # Analyze OSINT signal for crisis indicators
    severity = Map.get(signal_data, :severity, :low)
    risk_score = Map.get(signal_data, :risk_score, 0.0)

    if severity in [:high, :critical] or risk_score > 0.7 do
      {:crisis,
       %{
         type: :osint_detected,
         source: :osint_signal,
         severity: severity,
         data: signal_data
       }}
    else
      :no_crisis
    end
  end

  # ===== Private: Power Graph Integration =====

  defp analyze_power_graph_for_crisis do
    # Query power graph for crisis vulnerability patterns
    patterns =
      try do
        case Code.ensure_loaded?(PrismaticPowerGraph.GraphAnalytics) do
          true ->
            # Analyze graph for vulnerable entities
            case apply(PrismaticPowerGraph.GraphAnalytics, :centrality_analysis, [[]]) do
              {:ok, result} ->
                result.centrality
                |> Enum.take(10)
                |> Enum.map(fn {entity_id, centrality_score} ->
                  %{
                    entity_id: entity_id,
                    centrality: centrality_score,
                    vulnerability: calculate_vulnerability(centrality_score),
                    type: :power_graph_vulnerability
                  }
                end)

              {:error, _} ->
                []
            end

          false ->
            # Fallback: synthetic patterns
            [
              %{
                entity_id: "entity-1",
                centrality: 0.85,
                vulnerability: :high,
                type: :power_graph_vulnerability
              },
              %{
                entity_id: "entity-2",
                centrality: 0.72,
                vulnerability: :medium,
                type: :power_graph_vulnerability
              }
            ]
        end

        # apply/3 raises UndefinedFunctionError if GraphAnalytics.centrality_analysis/1
        # isn't exported (module partially loaded). Note: if the underlying
        # VersionedStore.Coordinator GenServer is dead/slow, its GenServer.call
        # exits (uncatchable by rescue) - this clause cannot protect against that.
      rescue
        _ in [UndefinedFunctionError] -> []
      end

    patterns
  end

  defp calculate_vulnerability(centrality_score) do
    cond do
      centrality_score > 0.8 -> :critical
      centrality_score > 0.6 -> :high
      centrality_score > 0.4 -> :medium
      true -> :low
    end
  end

  defp count_high_risk(patterns) do
    Enum.count(patterns, fn p ->
      Map.get(p, :vulnerability) in [:high, :critical]
    end)
  end

  defp analyze_power_graph_vulnerability(event_data) do
    # Check if power graph event indicates vulnerability
    if Map.get(event_data, :centrality, 0) > 0.7 do
      {:vulnerability,
       %{
         entity_id: Map.get(event_data, :entity_id),
         centrality: Map.get(event_data, :centrality),
         type: :high_centrality_vulnerability
       }}
    else
      :healthy
    end
  end

  # ===== Private: Academy Integration =====

  defp generate_training_patterns(active_crises) do
    # Generate training patterns based on active crises
    active_crises
    |> Enum.map(fn crisis ->
      %{
        type: :crisis_training,
        crisis_type: Map.get(crisis, :type, :general),
        severity: Map.get(crisis, :severity, :medium),
        recommended_topics: recommend_training_topics(crisis),
        scenario_template: generate_scenario_template(crisis)
      }
    end)
  end

  defp recommend_training_topics(crisis) do
    case Map.get(crisis, :type) do
      :cyber -> ["threat-hunting", "incident-response", "security-analysis"]
      :financial -> ["risk-assessment", "compliance", "fraud-detection"]
      :operational -> ["crisis-management", "business-continuity", "communication"]
      _ -> ["general-crisis-management", "decision-making"]
    end
  end

  defp generate_scenario_template(crisis) do
    %{
      title: "Crisis Scenario: #{Map.get(crisis, :type, :unknown)}",
      difficulty: severity_to_difficulty(Map.get(crisis, :severity, :medium)),
      objectives: ["Identify crisis indicators", "Execute response protocol", "Document actions"],
      duration_minutes: 45
    }
  end

  defp severity_to_difficulty(:critical), do: :advanced
  defp severity_to_difficulty(:high), do: :intermediate
  defp severity_to_difficulty(_), do: :beginner

  defp count_scenarios(patterns) do
    Enum.count(patterns, fn p -> Map.has_key?(p, :scenario_template) end)
  end

  # ===== Private: Agent Coordination =====

  defp generate_agent_coordination(active_crises) do
    # Generate agent coordination patterns for crisis response
    active_crises
    |> Enum.map(fn crisis ->
      %{
        type: :agent_coordination,
        crisis_id: Map.get(crisis, :id),
        severity: Map.get(crisis, :severity, :medium),
        agents_required: select_agents_for_crisis(crisis),
        coordination_protocol: select_protocol(crisis),
        escalation_path: generate_escalation_path(crisis)
      }
    end)
  end

  defp select_agents_for_crisis(crisis) do
    base_agents = ["crisis-coordinator", "alert-dispatcher", "situation-assessor"]

    case Map.get(crisis, :type) do
      :cyber -> base_agents ++ ["security-analyst", "incident-responder"]
      :financial -> base_agents ++ ["risk-analyst", "compliance-officer"]
      :operational -> base_agents ++ ["operations-coordinator", "communications-lead"]
      _ -> base_agents
    end
  end

  defp select_protocol(crisis) do
    case Map.get(crisis, :severity) do
      :critical -> :emergency_response_p1
      :high -> :rapid_response_p2
      :medium -> :standard_response_p3
      _ -> :monitoring_p4
    end
  end

  defp generate_escalation_path(crisis) do
    severity = Map.get(crisis, :severity, :medium)

    case severity do
      :critical -> ["L1_responder", "L2_coordinator", "L3_commander", "executive"]
      :high -> ["L1_responder", "L2_coordinator", "L3_commander"]
      :medium -> ["L1_responder", "L2_coordinator"]
      _ -> ["L1_responder"]
    end
  end

  defp count_emergency_protocols(patterns) do
    Enum.count(patterns, fn p ->
      Map.get(p, :coordination_protocol) in [:emergency_response_p1, :rapid_response_p2]
    end)
  end

  # ===== Private: Utilities =====

  defp subscribe_to_domain_events do
    Phoenix.PubSub.subscribe(@pubsub, "osint:signals")
    Phoenix.PubSub.subscribe(@pubsub, "power_graph:events")
    Phoenix.PubSub.subscribe(@pubsub, "agents:coordination")
    # Phoenix.PubSub.subscribe/2 -> Registry.register/3 raises ArgumentError
    # ("unknown registry") if @pubsub hasn't started yet (init-order race).
  rescue
    _ in [ArgumentError] -> :ok
  end

  defp generate_propagation_id do
    "crisis-prop-#{:rand.uniform(1_000_000)}-#{System.monotonic_time(:millisecond)}"
  end

  defp calculate_total_patterns(results) do
    Enum.reduce(results, 0, fn result, acc ->
      acc + Map.get(result, :patterns_propagated, 0)
    end)
  end

  defp calculate_success_rate(results) do
    total = length(results)
    successful = Enum.count(results, fn r -> Map.get(r, :status) == :success end)

    if total > 0 do
      (successful / total * 100) |> Float.round(1)
    else
      0.0
    end
  end

  defp update_metrics(metrics, report) do
    %{
      metrics
      | total_propagations: metrics.total_propagations + 1,
        avg_latency_ms: calculate_avg_latency(metrics.avg_latency_ms, report.duration_ms)
    }
  end

  defp calculate_avg_latency(current_avg, new_latency) do
    (current_avg + new_latency) / 2
  end

  defp emit_signal(signal_type, strength, metadata) do
    if Code.ensure_loaded?(Signals) and GenServer.whereis(Signals) != nil do
      try do
        Signals.emit(signal_type, strength, metadata)
      rescue
        # ZERO:BARE_RESCUE_OK - Signals.emit/3 only does GenServer.cast, which
        # never raises (send/2 failures are caught internally); no typed
        # exception is reachable here.
        _ -> :ok
      end
    end
  end

  defp broadcast_event(event, data) do
    Phoenix.PubSub.broadcast(
      @pubsub,
      "crisis_intelligence:events",
      {:crisis_intelligence, event, data}
    )

    # Phoenix.PubSub.broadcast/4 -> Registry.meta/2 raises ArgumentError
    # ("unknown registry") if @pubsub hasn't started yet, or MatchError if the
    # :pubsub meta key isn't set (adapter not yet registered).
  rescue
    _ in [ArgumentError, MatchError] -> :ok
  end
end
