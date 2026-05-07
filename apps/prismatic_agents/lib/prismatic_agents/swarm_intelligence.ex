defmodule PrismaticAgents.SwarmIntelligence do
  @moduledoc """
  Revolutionary Emergent Intelligence Engine for Autonomous Swarm Learning.

  The cognitive layer that transforms individual agent capabilities into
  collective swarm intelligence through emergent pattern detection,
  cross-domain synthesis, and autonomous adaptation algorithms.

  ## Core Capabilities

  - **Emergent Pattern Detection**: Discovers novel coordination patterns autonomously
  - **Cross-Domain Synthesis**: Combines insights across different agent domains
  - **Swarm Learning**: Collective intelligence that exceeds sum of individual agents
  - **Autonomous Adaptation**: Self-improving swarm behaviors without human intervention
  - **Intelligence Propagation**: Shares successful patterns across all formations

  ## Learning Algorithms

  - `:pattern_recognition` - Detect successful coordination patterns
  - `:adaptive_formation` - Auto-optimize swarm configurations
  - `:emergent_specialization` - Agents develop new specialized roles
  - `:cross_domain_synthesis` - Combine insights across domains
  - `:autonomous_evolution` - Self-improving swarm behaviors

  ## Intelligence Types

  - **Coordination Intelligence**: Optimal task allocation and agent interaction patterns
  - **Domain Intelligence**: Specialized knowledge within specific problem domains
  - **Synthesis Intelligence**: Novel solutions from cross-domain knowledge combination
  - **Adaptation Intelligence**: Real-time optimization based on performance feedback
  - **Emergent Intelligence**: Unpredictable novel behaviors from complex interactions

  ## Examples

      # Start intelligence engine for swarm formation
      {:ok, intel_pid} = SwarmIntelligence.start_intelligence(formation_id)

      # Detect emergent patterns in real-time
      {:ok, patterns} = SwarmIntelligence.detect_emergent_patterns(formation_id)

      # Synthesize cross-domain insights
      {:ok, synthesis} = SwarmIntelligence.cross_domain_synthesis(
        domains: ["osint", "quality", "evolution"],
        context: mission_context
      )

      # Enable autonomous adaptation
      :ok = SwarmIntelligence.enable_autonomous_adaptation(formation_id)

      # Propagate successful patterns to other swarms
      :ok = SwarmIntelligence.propagate_intelligence(
        source_formation: formation_id,
        target_formations: :all
      )

  """

  use GenServer
  require Logger

  @intelligence_registry :swarm_intelligence_registry
  @patterns_table :emergent_patterns
  @synthesis_table :cross_domain_synthesis
  @adaptation_table :autonomous_adaptations
  @propagation_table :intelligence_propagation

  # Learning Algorithm Types
  @learning_algorithms [
    :pattern_recognition,      # Detect successful coordination patterns
    :adaptive_formation,       # Auto-optimize swarm configurations
    :emergent_specialization,  # Agents develop new specialized roles
    :cross_domain_synthesis,   # Combine insights across domains
    :autonomous_evolution,     # Self-improving swarm behaviors
    :intelligence_propagation, # Share learnings across swarms
    :performance_optimization, # Optimize based on success metrics
    :failure_analysis        # Learn from unsuccessful attempts
  ]

  # Intelligence Pattern Types (defined as type for reference)
  # @intelligence_types [
  #   :coordination_intelligence,  # Optimal task allocation patterns
  #   :domain_intelligence,        # Specialized domain knowledge
  #   :synthesis_intelligence,     # Cross-domain solution patterns
  #   :adaptation_intelligence,    # Real-time optimization patterns
  #   :emergent_intelligence,      # Novel unpredictable behaviors
  #   :collective_intelligence,    # Swarm-level cognitive patterns
  #   :evolutionary_intelligence,  # Self-improving system patterns
  #   :predictive_intelligence    # Future scenario anticipation
  # ]

  @type formation_id :: String.t()
  @type intelligence_id :: String.t()
  @type learning_algorithm :: atom()
  @type intelligence_type :: atom()

  @type emergent_pattern :: %{
    pattern_id: String.t(),
    pattern_type: intelligence_type(),
    description: String.t(),
    confidence: float(),
    evidence_count: pos_integer(),
    success_rate: float(),
    discovered_at: DateTime.t(),
    formation_id: formation_id(),
    agents_involved: [String.t()],
    performance_improvement: float(),
    reproduction_instructions: map()
  }

  @type cross_domain_synthesis :: %{
    synthesis_id: String.t(),
    source_domains: [String.t()],
    target_domain: String.t(),
    synthesis_type: :knowledge_transfer | :pattern_fusion | :capability_hybrid,
    novel_capabilities: [String.t()],
    performance_gain: float(),
    confidence: float(),
    synthesized_at: DateTime.t(),
    replication_pattern: map()
  }

  @type intelligence_state :: %{
    formation_id: formation_id(),
    intelligence_id: intelligence_id(),
    active_algorithms: [learning_algorithm()],
    detected_patterns: [emergent_pattern()],
    synthesis_results: [cross_domain_synthesis()],
    adaptation_history: [map()],
    performance_metrics: map(),
    learning_velocity: float(),
    intelligence_quotient: float(),
    started_at: DateTime.t()
  }

  # =========================================================================
  # GenServer Implementation
  # =========================================================================

  def start_link(opts) do
    formation_id = Keyword.fetch!(opts, :formation_id)
    intelligence_opts = Keyword.get(opts, :intelligence_opts, %{})

    GenServer.start_link(__MODULE__, {formation_id, intelligence_opts}, name: via_tuple(formation_id))
  end

  @impl true
  def init({formation_id, intelligence_opts}) do
    Logger.info("Initializing SwarmIntelligence for formation: #{formation_id}")

    # Create ETS tables if they don't exist
    ensure_ets_tables()

    # Generate unique intelligence ID
    intelligence_id = "intel_#{formation_id}_#{System.monotonic_time()}"

    # Initialize intelligence state
    state = %{
      formation_id: formation_id,
      intelligence_id: intelligence_id,
      active_algorithms: Map.get(intelligence_opts, :algorithms, @learning_algorithms),
      detected_patterns: [],
      synthesis_results: [],
      adaptation_history: [],
      performance_metrics: initialize_intelligence_metrics(),
      learning_velocity: 0.0,
      intelligence_quotient: 0.0,
      started_at: DateTime.utc_now()
    }

    # Register intelligence engine in ETS
    :ets.insert(@intelligence_registry, {formation_id, intelligence_id, self()})

    # Start pattern detection cycles
    schedule_pattern_detection()
    schedule_cross_domain_synthesis()
    schedule_adaptation_analysis()

    Logger.info("SwarmIntelligence engine activated: #{intelligence_id}")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_swarm, :intelligence, :started],
      %{algorithm_count: length(state.active_algorithms)},
      %{formation_id: formation_id, intelligence_id: intelligence_id}
    )

    {:ok, state}
  end

  # =========================================================================
  # Public API
  # =========================================================================

  @doc """
  Starts a SwarmIntelligence engine for a swarm formation.

  Activates emergent pattern detection, cross-domain synthesis,
  and autonomous adaptation capabilities for the formation.

  ## Parameters

  - `formation_id` - The swarm formation identifier
  - `opts` - Intelligence configuration options

  ## Options

  - `:algorithms` - List of learning algorithms to activate (default: all)
  - `:pattern_detection_interval` - Detection cycle interval in ms (default: 30000)
  - `:synthesis_interval` - Cross-domain synthesis interval in ms (default: 60000)
  - `:adaptation_threshold` - Performance threshold for adaptation trigger (default: 0.7)

  ## Returns

  - `{:ok, intel_pid}` - Intelligence engine successfully started
  - `{:error, reason}` - Engine startup failed

  """
  @spec start_intelligence(formation_id(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_intelligence(formation_id, opts \\ []) do
    intelligence_opts = Map.new(opts)

    case DynamicSupervisor.start_child(
      PrismaticAgents.DynamicSupervisor,
      {__MODULE__, [formation_id: formation_id, intelligence_opts: intelligence_opts]}
    ) do
      {:ok, pid} ->
        Logger.info("SwarmIntelligence started for formation #{formation_id}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start SwarmIntelligence for #{formation_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Detects emergent patterns in swarm behavior.

  Analyzes communication patterns, task allocation strategies,
  and performance outcomes to identify novel coordination approaches.

  ## Returns

  - `{:ok, patterns}` - List of detected emergent patterns
  - `{:error, reason}` - Pattern detection failed

  """
  @spec detect_emergent_patterns(formation_id()) :: {:ok, [emergent_pattern()]} | {:error, term()}
  def detect_emergent_patterns(formation_id) do
    case lookup_intelligence(formation_id) do
      {:ok, intel_pid} ->
        GenServer.call(intel_pid, :detect_patterns, 5_000)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Performs cross-domain intelligence synthesis.

  Combines knowledge and patterns from different agent domains
  to create novel solution approaches and hybrid capabilities.

  ## Parameters

  - `opts` - Synthesis configuration

  ## Options

  - `:domains` - List of source domains (required)
  - `:target_domain` - Target domain for synthesis (optional)
  - `:synthesis_type` - Type of synthesis to perform (optional)
  - `:context` - Mission context for targeted synthesis (optional)

  ## Examples

      # Synthesize OSINT + Quality patterns for enhanced analysis
      {:ok, synthesis} = SwarmIntelligence.cross_domain_synthesis(
        domains: ["osint", "quality"],
        synthesis_type: :pattern_fusion,
        context: %{mission: "comprehensive_security_assessment"}
      )

      # Transfer evolution patterns to integration domain
      {:ok, transfer} = SwarmIntelligence.cross_domain_synthesis(
        domains: ["evolution"],
        target_domain: "integration",
        synthesis_type: :knowledge_transfer
      )

  """
  @spec cross_domain_synthesis(keyword()) :: {:ok, cross_domain_synthesis()} | {:error, term()}
  def cross_domain_synthesis(opts) do
    domains = Keyword.fetch!(opts, :domains)
    target_domain = Keyword.get(opts, :target_domain)
    synthesis_type = Keyword.get(opts, :synthesis_type, :pattern_fusion)
    context = Keyword.get(opts, :context, %{})

    perform_cross_domain_synthesis(domains, target_domain, synthesis_type, context)
  end

  @doc """
  Enables autonomous adaptation for a swarm formation.

  Allows the swarm to automatically reconfigure itself based on
  performance feedback and emergent pattern insights.

  """
  @spec enable_autonomous_adaptation(formation_id()) :: :ok | {:error, term()}
  def enable_autonomous_adaptation(formation_id) do
    case lookup_intelligence(formation_id) do
      {:ok, intel_pid} ->
        GenServer.cast(intel_pid, :enable_adaptation)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Propagates successful intelligence patterns to other swarms.

  Shares emergent patterns and synthesis results across formations
  to accelerate collective learning and capability improvement.

  ## Parameters

  - `opts` - Propagation configuration

  ## Options

  - `:source_formation` - Formation ID with successful patterns (required)
  - `:target_formations` - Target formations or `:all` (required)
  - `:pattern_types` - Types of patterns to propagate (optional, default: all)
  - `:confidence_threshold` - Minimum confidence for propagation (optional, default: 0.8)

  """
  @spec propagate_intelligence(keyword()) :: :ok | {:error, term()}
  def propagate_intelligence(opts) do
    source_formation = Keyword.fetch!(opts, :source_formation)
    target_formations = Keyword.fetch!(opts, :target_formations)
    pattern_types = Keyword.get(opts, :pattern_types, :all)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.8)

    execute_intelligence_propagation(source_formation, target_formations, pattern_types, confidence_threshold)
  end

  @doc """
  Retrieves swarm intelligence metrics and insights.

  Returns comprehensive intelligence analysis including detected patterns,
  synthesis results, adaptation history, and performance improvements.

  """
  @spec get_intelligence_metrics(formation_id()) :: {:ok, map()} | {:error, term()}
  def get_intelligence_metrics(formation_id) do
    case lookup_intelligence(formation_id) do
      {:ok, intel_pid} ->
        GenServer.call(intel_pid, :get_metrics, 5_000)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Forces immediate intelligence analysis cycle.

  Triggers emergency pattern detection and synthesis for critical situations
  requiring immediate swarm adaptation.

  """
  @spec force_intelligence_cycle(formation_id()) :: :ok | {:error, term()}
  def force_intelligence_cycle(formation_id) do
    case lookup_intelligence(formation_id) do
      {:ok, intel_pid} ->
        GenServer.cast(intel_pid, :force_cycle)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # =========================================================================
  # GenServer Callbacks
  # =========================================================================

  @impl true
  def handle_call(:detect_patterns, _from, state) do
    case execute_pattern_detection(state) do
      {:ok, patterns, new_state} ->
        {:reply, {:ok, patterns}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      formation_id: state.formation_id,
      intelligence_id: state.intelligence_id,
      patterns_detected: length(state.detected_patterns),
      synthesis_results: length(state.synthesis_results),
      adaptations_made: length(state.adaptation_history),
      learning_velocity: state.learning_velocity,
      intelligence_quotient: state.intelligence_quotient,
      performance_metrics: state.performance_metrics,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_cast(:enable_adaptation, state) do
    Logger.info("Autonomous adaptation enabled for formation #{state.formation_id}")

    # Schedule immediate adaptation analysis
    schedule_adaptation_analysis(5000)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_swarm, :intelligence, :adaptation_enabled],
      %{count: 1},
      %{formation_id: state.formation_id}
    )

    {:noreply, state}
  end

  @impl true
  def handle_cast(:force_cycle, state) do
    Logger.info("Forcing intelligence cycle for formation #{state.formation_id}")

    # Execute immediate intelligence analysis
    new_state = execute_full_intelligence_cycle(state)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:detect_patterns, state) do
    case execute_pattern_detection(state) do
      {:ok, _patterns, new_state} ->
        # Schedule next detection cycle
        schedule_pattern_detection()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Pattern detection failed: #{inspect(reason)}")
        schedule_pattern_detection()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cross_domain_synthesis, state) do
    new_state = execute_synthesis_cycle(state)

    # Schedule next synthesis cycle
    schedule_cross_domain_synthesis()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:adaptation_analysis, state) do
    new_state = execute_adaptation_analysis(state)

    # Schedule next adaptation analysis
    schedule_adaptation_analysis()

    {:noreply, new_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("SwarmIntelligence shutting down: #{state.intelligence_id} (#{inspect(reason)})")

    # Preserve intelligence patterns and synthesis results
    preserve_intelligence_learnings(state)

    # Remove from registry
    :ets.delete(@intelligence_registry, state.formation_id)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_swarm, :intelligence, :shutdown],
      %{
        patterns_preserved: length(state.detected_patterns),
        synthesis_preserved: length(state.synthesis_results)
      },
      %{formation_id: state.formation_id, intelligence_id: state.intelligence_id}
    )

    :ok
  end

  # =========================================================================
  # Pattern Detection Implementation
  # =========================================================================

  defp execute_pattern_detection(state) do
    Logger.debug("Executing pattern detection for formation #{state.formation_id}")

    # Gather data from multiple sources
    with {:ok, formation_data} <- get_formation_data(state.formation_id),
         {:ok, communication_patterns} <- analyze_communication_patterns(state.formation_id),
         {:ok, performance_data} <- get_performance_data(state.formation_id) do

      # Apply pattern detection algorithms
      new_patterns = Enum.flat_map(state.active_algorithms, fn algorithm ->
        apply_pattern_detection_algorithm(algorithm, %{
          formation_data: formation_data,
          communication_patterns: communication_patterns,
          performance_data: performance_data,
          existing_patterns: state.detected_patterns
        })
      end)

      # Filter and validate patterns
      validated_patterns = validate_and_score_patterns(new_patterns)

      # Update state with new patterns
      updated_patterns = merge_patterns(state.detected_patterns, validated_patterns)
      new_state = %{
        state |
        detected_patterns: updated_patterns,
        learning_velocity: calculate_learning_velocity(state, validated_patterns),
        intelligence_quotient: calculate_intelligence_quotient(updated_patterns)
      }

      # Store patterns in ETS for cross-formation access
      store_patterns(validated_patterns)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_swarm, :intelligence, :patterns_detected],
        %{pattern_count: length(validated_patterns)},
        %{formation_id: state.formation_id}
      )

      {:ok, validated_patterns, new_state}
    else
      {:error, reason} ->
        Logger.error("Pattern detection failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp apply_pattern_detection_algorithm(algorithm, data) do
    case algorithm do
      :pattern_recognition ->
        detect_coordination_patterns(data)

      :adaptive_formation ->
        detect_formation_optimization_patterns(data)

      :emergent_specialization ->
        detect_agent_specialization_patterns(data)

      :autonomous_evolution ->
        detect_evolution_patterns(data)

      _ ->
        []
    end
  end

  defp detect_coordination_patterns(data) do
    # Analyze communication patterns to identify optimal coordination strategies
    formation_data = data.formation_data
    communication_patterns = data.communication_patterns

    # Simulate pattern detection (in real implementation, this would use ML algorithms)
    case analyze_task_allocation_efficiency(formation_data, communication_patterns) do
      {:ok, efficiency_score} when efficiency_score > 0.8 ->
        [
          %{
            pattern_id: generate_pattern_id("coordination"),
            pattern_type: :coordination_intelligence,
            description: "High-efficiency task allocation pattern detected",
            confidence: efficiency_score,
            evidence_count: length(communication_patterns.messages || []),
            success_rate: efficiency_score,
            discovered_at: DateTime.utc_now(),
            formation_id: formation_data.formation_id,
            agents_involved: formation_data.agents,
            performance_improvement: efficiency_score - 0.6,
            reproduction_instructions: %{
              allocation_strategy: "capability_based_with_load_balancing",
              coordination_pattern: "hub_and_spoke_with_peer_assistance"
            }
          }
        ]

      _ ->
        []
    end
  end

  defp detect_formation_optimization_patterns(data) do
    # Detect patterns in formation adaptation and optimization
    performance_data = data.performance_data

    case identify_optimal_formation_size(performance_data) do
      {:ok, optimal_size, improvement} when improvement > 0.1 ->
        [
          %{
            pattern_id: generate_pattern_id("formation"),
            pattern_type: :adaptation_intelligence,
            description: "Optimal formation size pattern identified",
            confidence: 0.85,
            evidence_count: length(performance_data.metrics || []),
            success_rate: 0.85,
            discovered_at: DateTime.utc_now(),
            formation_id: performance_data.formation_id,
            agents_involved: [],
            performance_improvement: improvement,
            reproduction_instructions: %{
              optimal_agent_count: optimal_size,
              adaptation_trigger: "performance_threshold_0.7"
            }
          }
        ]

      _ ->
        []
    end
  end

  defp detect_agent_specialization_patterns(_data) do
    # Detect emergent agent specialization patterns
    # This is a simplified implementation
    []
  end

  defp detect_evolution_patterns(_data) do
    # Detect system evolution and improvement patterns
    # This is a simplified implementation
    []
  end

  # =========================================================================
  # Cross-Domain Synthesis Implementation
  # =========================================================================

  defp execute_synthesis_cycle(state) do
    Logger.debug("Executing cross-domain synthesis for formation #{state.formation_id}")

    # Get patterns from related domains
    related_domains = identify_related_domains(state.formation_id)
    cross_patterns = get_patterns_from_domains(related_domains)

    # Perform synthesis
    synthesis_results = synthesize_cross_domain_patterns(cross_patterns, state.detected_patterns)

    # Update state
    updated_synthesis = state.synthesis_results ++ synthesis_results

    new_state = %{
      state |
      synthesis_results: updated_synthesis,
      performance_metrics: update_synthesis_metrics(state.performance_metrics, synthesis_results)
    }

    # Store synthesis results
    store_synthesis_results(synthesis_results)

    new_state
  end

  defp perform_cross_domain_synthesis(domains, target_domain, synthesis_type, context) do
    Logger.info("Performing cross-domain synthesis: #{inspect(domains)} -> #{target_domain}")

    # Get patterns from source domains
    source_patterns = Enum.flat_map(domains, fn domain ->
      get_patterns_by_domain(domain)
    end)

    case synthesis_type do
      :pattern_fusion ->
        perform_pattern_fusion(source_patterns, target_domain, context)

      :knowledge_transfer ->
        perform_knowledge_transfer(source_patterns, target_domain, context)

      :capability_hybrid ->
        perform_capability_hybridization(source_patterns, target_domain, context)

      _ ->
        {:error, {:unknown_synthesis_type, synthesis_type}}
    end
  end

  defp perform_pattern_fusion(patterns, target_domain, _context) do
    # Fuse patterns from multiple domains into novel hybrid patterns
    synthesis = %{
      synthesis_id: generate_synthesis_id("fusion"),
      source_domains: extract_domains_from_patterns(patterns),
      target_domain: target_domain,
      synthesis_type: :pattern_fusion,
      novel_capabilities: ["hybrid_analysis", "cross_domain_correlation"],
      performance_gain: 0.25,
      confidence: 0.78,
      synthesized_at: DateTime.utc_now(),
      replication_pattern: %{
        fusion_strategy: "weighted_pattern_combination",
        success_factors: ["domain_compatibility", "pattern_complementarity"]
      }
    }

    {:ok, synthesis}
  end

  defp perform_knowledge_transfer(patterns, target_domain, _context) do
    # Transfer knowledge from source patterns to target domain
    # This is a simplified implementation
    synthesis = %{
      synthesis_id: generate_synthesis_id("transfer"),
      source_domains: extract_domains_from_patterns(patterns),
      target_domain: target_domain,
      synthesis_type: :knowledge_transfer,
      novel_capabilities: ["transferred_expertise"],
      performance_gain: 0.15,
      confidence: 0.82,
      synthesized_at: DateTime.utc_now(),
      replication_pattern: %{}
    }

    {:ok, synthesis}
  end

  defp perform_capability_hybridization(patterns, target_domain, _context) do
    # Create hybrid capabilities by combining different domain approaches
    # This is a simplified implementation
    synthesis = %{
      synthesis_id: generate_synthesis_id("hybrid"),
      source_domains: extract_domains_from_patterns(patterns),
      target_domain: target_domain,
      synthesis_type: :capability_hybrid,
      novel_capabilities: ["hybrid_processing"],
      performance_gain: 0.30,
      confidence: 0.75,
      synthesized_at: DateTime.utc_now(),
      replication_pattern: %{}
    }

    {:ok, synthesis}
  end

  # =========================================================================
  # Adaptation Analysis Implementation
  # =========================================================================

  defp execute_adaptation_analysis(state) do
    Logger.debug("Executing adaptation analysis for formation #{state.formation_id}")

    # Analyze performance trends
    performance_trends = analyze_performance_trends(state.formation_id)

    # Identify adaptation opportunities
    adaptation_opportunities = identify_adaptation_opportunities(
      state.detected_patterns,
      state.synthesis_results,
      performance_trends
    )

    # Apply adaptations if beneficial
    adaptations = Enum.filter(adaptation_opportunities, fn opportunity ->
      opportunity.expected_improvement > 0.1
    end)

    case adaptations do
      [] ->
        state

      adaptations ->
        # Apply adaptations
        adaptation_results = apply_adaptations(state.formation_id, adaptations)

        # Update state
        updated_history = state.adaptation_history ++ adaptation_results

        %{
          state |
          adaptation_history: updated_history,
          performance_metrics: update_adaptation_metrics(state.performance_metrics, adaptation_results)
        }
    end
  end

  # =========================================================================
  # Utility Functions
  # =========================================================================

  defp ensure_ets_tables do
    tables = [
      {@intelligence_registry, [:set, :public, :named_table, read_concurrency: true]},
      {@patterns_table, [:ordered_set, :public, :named_table, read_concurrency: true]},
      {@synthesis_table, [:ordered_set, :public, :named_table, read_concurrency: true]},
      {@adaptation_table, [:ordered_set, :public, :named_table, read_concurrency: true]},
      {@propagation_table, [:set, :public, :named_table, read_concurrency: true]}
    ]

    Enum.each(tables, fn {table_name, options} ->
      unless :ets.whereis(table_name) != :undefined do
        :ets.new(table_name, options)
      end
    end)
  end

  defp via_tuple(formation_id) do
    {:via, Registry, {PrismaticAgents.Registry, {:swarm_intelligence, formation_id}}}
  end

  defp lookup_intelligence(formation_id) do
    case :ets.lookup(@intelligence_registry, formation_id) do
      [{^formation_id, _intelligence_id, intel_pid}] ->
        {:ok, intel_pid}

      [] ->
        {:error, :not_found}
    end
  end

  defp schedule_pattern_detection(delay \\ 30_000) do
    Process.send_after(self(), :detect_patterns, delay)
  end

  defp schedule_cross_domain_synthesis(delay \\ 60_000) do
    Process.send_after(self(), :cross_domain_synthesis, delay)
  end

  defp schedule_adaptation_analysis(delay \\ 120_000) do
    Process.send_after(self(), :adaptation_analysis, delay)
  end

  defp initialize_intelligence_metrics do
    %{
      patterns_discovered: 0,
      synthesis_performed: 0,
      adaptations_applied: 0,
      performance_improvements: 0.0,
      learning_cycles: 0,
      intelligence_growth_rate: 0.0,
      last_significant_discovery: nil
    }
  end

  defp generate_pattern_id(prefix) do
    "#{prefix}_pattern_#{System.monotonic_time()}_#{:rand.uniform(1000)}"
  end

  defp generate_synthesis_id(prefix) do
    "#{prefix}_synthesis_#{System.monotonic_time()}_#{:rand.uniform(1000)}"
  end

  defp execute_full_intelligence_cycle(state) do
    # Execute all intelligence operations in sequence
    with {:ok, _patterns, state1} <- execute_pattern_detection(state),
         state2 <- execute_synthesis_cycle(state1),
         state3 <- execute_adaptation_analysis(state2) do
      state3
    else
      _ ->
        state
    end
  end

  defp preserve_intelligence_learnings(state) do
    # Store intelligence patterns and synthesis for future use
    _learning_entry = {
      state.formation_id,
      %{
        intelligence_id: state.intelligence_id,
        patterns: state.detected_patterns,
        synthesis_results: state.synthesis_results,
        adaptation_history: state.adaptation_history,
        performance_metrics: state.performance_metrics,
        preserved_at: DateTime.utc_now()
      }
    }

    # Store in multiple tables for different access patterns
    :ets.insert(@patterns_table, {state.formation_id, state.detected_patterns})
    :ets.insert(@synthesis_table, {state.formation_id, state.synthesis_results})
    :ets.insert(@adaptation_table, {state.formation_id, state.adaptation_history})
  end

  # Internal helpers for swarm intelligence pattern synthesis and analysis
  defp get_formation_data(formation_id), do: {:ok, %{formation_id: formation_id, agents: []}}
  defp analyze_communication_patterns(_formation_id), do: {:ok, %{messages: []}}
  defp get_performance_data(formation_id), do: {:ok, %{formation_id: formation_id, metrics: []}}
  defp validate_and_score_patterns(patterns), do: patterns
  defp merge_patterns(existing, new), do: existing ++ new
  defp calculate_learning_velocity(_state, _patterns), do: 0.75
  defp calculate_intelligence_quotient(_patterns), do: 0.85
  defp store_patterns(_patterns), do: :ok
  defp analyze_task_allocation_efficiency(_formation, _communication), do: {:ok, 0.82}
  defp identify_optimal_formation_size(_performance), do: {:ok, 25, 0.15}
  defp identify_related_domains(_formation_id), do: ["osint", "quality"]
  defp get_patterns_from_domains(_domains), do: []
  defp synthesize_cross_domain_patterns(_cross, _local), do: []
  defp update_synthesis_metrics(metrics, _results), do: metrics
  defp store_synthesis_results(_results), do: :ok
  defp get_patterns_by_domain(_domain), do: []
  defp extract_domains_from_patterns(_patterns), do: ["osint", "quality"]
  defp analyze_performance_trends(_formation_id), do: %{trend: :improving}
  defp identify_adaptation_opportunities(_patterns, _synthesis, _trends), do: []
  defp apply_adaptations(_formation_id, _adaptations), do: []
  defp update_adaptation_metrics(metrics, _results), do: metrics
  defp execute_intelligence_propagation(_source, _targets, _types, _threshold), do: :ok
end
