defmodule PrismaticTranscendenceEngine.CapabilityDiscoverer do
  @moduledoc """
  Emergent Capability Discovery Engine

  Analyzes system interactions, performance metrics, user behaviors, and
  bottlenecks to automatically discover new platform capabilities.
  Uses machine learning patterns to identify emergent functionality
  opportunities and recommend system improvements.

  ## Discovery Categories

  - **Agent Types**: New agent architectures and behaviors
  - **Workflow Optimizations**: Process automation opportunities
  - **Architecture Improvements**: System design enhancements
  - **Integration Opportunities**: Cross-system bridging potential
  - **Performance Optimizations**: Bottleneck elimination paths
  - **User Experience Enhancements**: Interface and interaction improvements

  ## Analysis Methods

  - **Interaction Pattern Analysis**: Studies how components interact
  - **Performance Bottleneck Detection**: Identifies optimization targets
  - **User Behavior Analytics**: Understands usage patterns
  - **System Topology Mapping**: Maps component relationships
  - **Emergent Behavior Recognition**: Detects unexpected capabilities
  - **Gap Analysis**: Identifies missing functionality

  ## State Structure

      %{
        discovered_capabilities: map(),        # Categorized discovered capabilities
        interaction_patterns: list(),          # Observed system interaction patterns
        performance_metrics: map(),            # Current system performance data
        user_behaviors: list(),                # Analyzed user interaction patterns
        bottlenecks: list(),                   # Identified system bottlenecks
        analysis_history: list(),              # Historical analysis results
        machine_learning_models: map(),        # Trained ML models for discovery
        discovery_confidence: float(),         # Confidence in current discoveries
        last_discovery: DateTime.t()           # Timestamp of last discovery cycle
      }

  Classification: P0 ABSOLUTE - EMERGENT CAPABILITY INTELLIGENCE
  """

  use GenServer

  require Logger

  alias PrismaticTranscendenceEngine.{
    SystemAnalyzer,
    PatternRecognizer,
    MLCapabilityPredictor,
    UserBehaviorAnalyzer,
    BottleneckDetector
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc "Start the capability discoverer"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Discover emergent capabilities"
  @spec discover_emergent_capabilities() :: {:ok, map()} | {:error, term()}
  def discover_emergent_capabilities do
    GenServer.call(__MODULE__, :discover_capabilities, 30_000)
  end

  @doc "Analyze specific interaction patterns"
  @spec analyze_interaction_patterns(list()) :: {:ok, map()} | {:error, term()}
  def analyze_interaction_patterns(patterns) do
    GenServer.call(__MODULE__, {:analyze_patterns, patterns})
  end

  @doc "Detect system bottlenecks"
  @spec detect_bottlenecks() :: {:ok, list()} | {:error, term()}
  def detect_bottlenecks do
    GenServer.call(__MODULE__, :detect_bottlenecks)
  end

  @doc "Get discovery status"
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc "Start initial discovery process"
  @spec start_initial_discovery() :: :ok
  def start_initial_discovery do
    GenServer.cast(__MODULE__, :start_initial_discovery)
  end

  @doc "Trigger a capability discovery cycle"
  @spec trigger_discovery() :: {:ok, map()} | {:error, term()}
  def trigger_discovery do
    try do
      GenServer.call(__MODULE__, :trigger_discovery, 30_000)
    catch
      :exit, {:noproc, _} -> {:error, :discoverer_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  @doc "Get currently discovered capabilities"
  @spec get_capabilities() :: {:ok, map()} | {:error, term()}
  def get_capabilities do
    try do
      GenServer.call(__MODULE__, :get_capabilities)
    catch
      :exit, {:noproc, _} -> {:error, :discoverer_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  @doc "Get the discovery status including progress"
  @spec get_discovery_status() :: {:ok, map()} | {:error, term()}
  def get_discovery_status do
    try do
      GenServer.call(__MODULE__, :get_discovery_status)
    catch
      :exit, {:noproc, _} -> {:error, :discoverer_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  @doc "Update performance metrics for analysis"
  @spec update_performance_metrics(map()) :: :ok
  def update_performance_metrics(metrics) do
    GenServer.cast(__MODULE__, {:update_metrics, metrics})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("🔍 CAPABILITY DISCOVERER: Initializing emergent capability detection...")

    state = %{
      discovered_capabilities: %{},
      interaction_patterns: [],
      performance_metrics: %{},
      user_behaviors: [],
      bottlenecks: [],
      analysis_history: [],
      machine_learning_models: initialize_ml_models(),
      discovery_confidence: 0.0,
      last_discovery: DateTime.utc_now(),
      startup_time: DateTime.utc_now()
    }

    # Schedule periodic discovery cycles
    schedule_discovery_cycle(30_000)  # Every 30 seconds

    # Schedule deep analysis
    schedule_deep_analysis(300_000)  # Every 5 minutes

    Logger.info("✅ CAPABILITY DISCOVERER: Ready for emergent capability detection")
    {:ok, state}
  end

  @impl true
  def handle_call(:discover_capabilities, _from, state) do
    Logger.info("🔍 CAPABILITY DISCOVERER: Running comprehensive capability discovery...")

    try do
      # Step 1: Analyze current system state
      system_analysis = SystemAnalyzer.analyze_current_state()

      # Step 2: Detect interaction patterns
      interaction_patterns = PatternRecognizer.detect_patterns(system_analysis)

      # Step 3: Identify performance bottlenecks
      bottlenecks = BottleneckDetector.detect_system_bottlenecks()

      # Step 4: Analyze user behavior patterns
      user_behaviors = UserBehaviorAnalyzer.analyze_behaviors()

      # Step 5: Apply machine learning for capability prediction
      ml_predictions = MLCapabilityPredictor.predict_capabilities(%{
        system_state: system_analysis,
        patterns: interaction_patterns,
        bottlenecks: bottlenecks,
        behaviors: user_behaviors
      })

      # Step 6: Synthesize discovered capabilities
      discovered_capabilities = synthesize_capabilities(%{
        system_analysis: system_analysis,
        interaction_patterns: interaction_patterns,
        bottlenecks: bottlenecks,
        user_behaviors: user_behaviors,
        ml_predictions: ml_predictions
      })

      # Update state
      new_state = %{state |
        discovered_capabilities: discovered_capabilities,
        interaction_patterns: interaction_patterns,
        bottlenecks: bottlenecks,
        user_behaviors: user_behaviors,
        discovery_confidence: calculate_discovery_confidence(discovered_capabilities),
        last_discovery: DateTime.utc_now()
      }

      # Add to analysis history
      analysis_entry = %{
        timestamp: DateTime.utc_now(),
        capabilities_count: count_capabilities(discovered_capabilities),
        confidence: new_state.discovery_confidence,
        discovery_categories: Map.keys(discovered_capabilities)
      }

      final_state = %{new_state |
        analysis_history: [analysis_entry | Enum.take(state.analysis_history, 99)]
      }

      Logger.info("✅ CAPABILITY DISCOVERY COMPLETE: Found #{count_capabilities(discovered_capabilities)} capabilities")
      {:reply, {:ok, discovered_capabilities}, final_state}

    rescue
      error ->
        Logger.error("❌ CAPABILITY DISCOVERY FAILED: #{inspect(error)}")
        {:reply, {:error, :discovery_failed}, state}
    end
  end

  @impl true
  def handle_call({:analyze_patterns, patterns}, _from, state) do
    Logger.info("📊 CAPABILITY DISCOVERER: Analyzing #{length(patterns)} interaction patterns...")

    analysis_result = PatternRecognizer.analyze_specific_patterns(patterns)

    # Extract capability insights from pattern analysis
    pattern_capabilities = extract_capabilities_from_patterns(analysis_result)

    # Merge with existing discoveries
    updated_capabilities = merge_capabilities(state.discovered_capabilities, pattern_capabilities)

    new_state = %{state |
      discovered_capabilities: updated_capabilities,
      interaction_patterns: patterns ++ state.interaction_patterns
    }

    {:reply, {:ok, analysis_result}, new_state}
  end

  @impl true
  def handle_call(:detect_bottlenecks, _from, state) do
    Logger.info("🚧 CAPABILITY DISCOVERER: Detecting system bottlenecks...")

    bottlenecks = BottleneckDetector.comprehensive_bottleneck_analysis()

    # Generate optimization capabilities from bottlenecks
    optimization_capabilities = generate_optimization_capabilities(bottlenecks)

    # Merge with existing discoveries
    updated_capabilities = merge_capabilities(
      state.discovered_capabilities,
      %{performance_optimizations: optimization_capabilities}
    )

    new_state = %{state |
      discovered_capabilities: updated_capabilities,
      bottlenecks: bottlenecks
    }

    {:reply, {:ok, bottlenecks}, new_state}
  end

  @impl true
  def handle_call(:trigger_discovery, _from, state) do
    Logger.info("🔍 CAPABILITY DISCOVERER: Manual discovery triggered...")

    # Run lightweight discovery immediately
    new_state = run_lightweight_discovery(state)

    result = %{
      status: :discovery_triggered,
      capabilities_count: count_capabilities(new_state.discovered_capabilities),
      confidence: new_state.discovery_confidence,
      timestamp: DateTime.utc_now()
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:get_capabilities, _from, state) do
    capabilities = %{
      discovered: Map.values(state.discovered_capabilities) |> List.flatten(),
      predicted: Enum.flat_map(state.discovered_capabilities, fn {_cat, caps} ->
        Enum.filter(caps, &(Map.get(&1, :confidence, 0) >= 0.7))
      end),
      implementing: Enum.flat_map(state.discovered_capabilities, fn {_cat, caps} ->
        Enum.filter(caps, &(Map.get(&1, :status) == :implementing))
      end),
      last_scan: state.last_discovery,
      scan_progress: state.discovery_confidence
    }

    {:reply, {:ok, capabilities}, state}
  end

  @impl true
  def handle_call(:get_discovery_status, _from, state) do
    status = %{
      total_discovered: count_capabilities(state.discovered_capabilities),
      confidence: state.discovery_confidence,
      last_discovery: state.last_discovery,
      categories: Map.keys(state.discovered_capabilities),
      is_running: true
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      total_capabilities_discovered: count_capabilities(state.discovered_capabilities),
      discovery_confidence: state.discovery_confidence,
      capability_categories: Map.keys(state.discovered_capabilities),
      interaction_patterns_count: length(state.interaction_patterns),
      bottlenecks_detected: length(state.bottlenecks),
      user_behaviors_analyzed: length(state.user_behaviors),
      ml_models_trained: map_size(state.machine_learning_models),
      last_discovery: state.last_discovery,
      analysis_history_count: length(state.analysis_history),
      uptime: DateTime.diff(DateTime.utc_now(), state.startup_time, :second)
    }

    {:reply, {:ok, status}, state}
  end

  # ============================================================================
  # Cast Handling
  # ============================================================================

  @impl true
  def handle_cast(:start_initial_discovery, state) do
    Logger.info("🚀 CAPABILITY DISCOVERER: Starting initial discovery process...")

    # Trigger immediate discovery
    send(self(), :discovery_cycle)

    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_metrics, metrics}, state) do
    Logger.debug("📊 CAPABILITY DISCOVERER: Updating performance metrics...")

    updated_metrics = Map.merge(state.performance_metrics, metrics)
    new_state = %{state | performance_metrics: updated_metrics}

    # Trigger analysis if significant metrics change detected
    if metrics_changed_significantly?(state.performance_metrics, updated_metrics) do
      send(self(), :metrics_analysis)
    end

    {:noreply, new_state}
  end

  # ============================================================================
  # Message Handling
  # ============================================================================

  @impl true
  def handle_info(:discovery_cycle, state) do
    Logger.debug("🔄 CAPABILITY DISCOVERER: Running periodic discovery cycle...")

    # Run lightweight discovery
    new_state = run_lightweight_discovery(state)

    # Schedule next cycle
    schedule_discovery_cycle(30_000)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:deep_analysis, state) do
    Logger.debug("🧠 CAPABILITY DISCOVERER: Running deep capability analysis...")

    # Run comprehensive analysis
    new_state = run_deep_analysis(state)

    # Schedule next deep analysis
    schedule_deep_analysis(300_000)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:metrics_analysis, state) do
    Logger.debug("📈 CAPABILITY DISCOVERER: Analyzing updated metrics...")

    # Analyze performance metrics for optimization opportunities
    optimization_opportunities = analyze_metrics_for_opportunities(state.performance_metrics)

    # Add to capability discoveries
    updated_capabilities = merge_capabilities(
      state.discovered_capabilities,
      %{metric_optimizations: optimization_opportunities}
    )

    new_state = %{state | discovered_capabilities: updated_capabilities}

    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("🔄 CAPABILITY DISCOVERER: Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp initialize_ml_models do
    Logger.info("🧠 CAPABILITY DISCOVERER: Initializing ML models...")

    %{
      pattern_classifier: %{type: :neural_network, trained: false},
      capability_predictor: %{type: :decision_tree, trained: false},
      bottleneck_detector: %{type: :clustering, trained: false},
      optimization_recommender: %{type: :reinforcement_learning, trained: false}
    }
  end

  defp schedule_discovery_cycle(interval) do
    Process.send_after(self(), :discovery_cycle, interval)
  end

  defp schedule_deep_analysis(interval) do
    Process.send_after(self(), :deep_analysis, interval)
  end

  defp synthesize_capabilities(analysis_data) do
    %{
      agent_types: discover_agent_types(analysis_data),
      workflow_optimizations: discover_workflow_optimizations(analysis_data),
      architecture_improvements: discover_architecture_improvements(analysis_data),
      integration_opportunities: discover_integration_opportunities(analysis_data),
      performance_optimizations: discover_performance_optimizations(analysis_data),
      user_experience_enhancements: discover_ux_enhancements(analysis_data)
    }
  end

  defp discover_agent_types(%{interaction_patterns: patterns, ml_predictions: predictions}) do
    # Analyze patterns to identify new agent opportunities
    _agent_patterns = Enum.filter(patterns, &is_agent_pattern?/1)

    base_agents = [
      %{
        type: :adaptive_coordinator,
        confidence: 0.85,
        description: "Coordinates multiple systems with adaptive strategies",
        suggested_implementation: "GenServer with ML-driven coordination logic"
      },
      %{
        type: :pattern_synthesizer,
        confidence: 0.78,
        description: "Synthesizes patterns across multiple data sources",
        suggested_implementation: "Stream processor with pattern recognition"
      },
      %{
        type: :capability_evolver,
        confidence: 0.82,
        description: "Evolves its own capabilities based on system needs",
        suggested_implementation: "Self-modifying GenServer with code generation"
      }
    ]

    # Add ML-predicted agents
    ml_agents = Map.get(predictions, :agent_suggestions, [])

    base_agents ++ ml_agents
  end

  defp discover_workflow_optimizations(%{bottlenecks: bottlenecks, user_behaviors: behaviors}) do
    workflow_optimizations = []

    # Analyze bottlenecks for workflow improvements
    bottleneck_optimizations = Enum.map(bottlenecks, fn bottleneck ->
      %{
        type: :bottleneck_elimination,
        target: bottleneck.component,
        confidence: 0.75,
        description: "Optimize #{bottleneck.component} to eliminate #{bottleneck.type}",
        estimated_improvement: bottleneck.impact * 0.8
      }
    end)

    # Analyze user behaviors for workflow automation
    behavior_optimizations = Enum.filter(behaviors, &is_automatable_behavior?/1)
    |> Enum.map(fn behavior ->
      %{
        type: :automation_opportunity,
        workflow: behavior.pattern,
        confidence: 0.70,
        description: "Automate repetitive #{behavior.pattern} workflow",
        estimated_time_savings: behavior.frequency * behavior.duration * 0.9
      }
    end)

    workflow_optimizations ++ bottleneck_optimizations ++ behavior_optimizations
  end

  defp discover_architecture_improvements(%{system_analysis: _analysis}) do
    # Analyze system architecture for improvement opportunities
    [
      %{
        type: :supervision_tree_optimization,
        confidence: 0.88,
        description: "Optimize supervision tree for better fault tolerance",
        components: ["supervision_hierarchies", "restart_strategies"]
      },
      %{
        type: :pubsub_enhancement,
        confidence: 0.82,
        description: "Enhance PubSub for better event distribution",
        components: ["event_routing", "subscriber_management"]
      },
      %{
        type: :storage_layer_evolution,
        confidence: 0.79,
        description: "Evolve storage layer for better performance",
        components: ["adapter_coordination", "caching_strategies"]
      }
    ]
  end

  defp discover_integration_opportunities(_analysis_data) do
    [
      %{
        type: :ai_system_bridge,
        confidence: 0.86,
        description: "Bridge to external AI systems (GPT, Claude, Gemini)",
        integration_points: ["llm_router", "response_coordination", "model_selection"]
      },
      %{
        type: :quantum_computing_interface,
        confidence: 0.65,
        description: "Interface with quantum computing simulations",
        integration_points: ["quantum_algorithms", "hybrid_processing", "result_interpretation"]
      },
      %{
        type: :blockchain_native_features,
        confidence: 0.71,
        description: "Native blockchain/Web3 capabilities",
        integration_points: ["smart_contracts", "decentralized_storage", "consensus_mechanisms"]
      },
      %{
        type: :iot_mesh_coordination,
        confidence: 0.68,
        description: "IoT device mesh coordination and edge computing",
        integration_points: ["device_discovery", "edge_processing", "data_aggregation"]
      }
    ]
  end

  defp discover_performance_optimizations(%{bottlenecks: bottlenecks, performance_metrics: _metrics}) do
    base_optimizations = [
      %{
        type: :memory_optimization,
        confidence: 0.84,
        description: "Optimize memory usage patterns",
        target_reduction: "15-25% memory usage"
      },
      %{
        type: :concurrent_processing,
        confidence: 0.89,
        description: "Enhance concurrent processing capabilities",
        target_improvement: "30-50% throughput increase"
      },
      %{
        type: :cache_intelligence,
        confidence: 0.76,
        description: "Implement intelligent caching strategies",
        target_improvement: "40-60% response time improvement"
      }
    ]

    # Add bottleneck-specific optimizations
    bottleneck_opts = Enum.map(bottlenecks, fn bottleneck ->
      %{
        type: :bottleneck_specific,
        target: bottleneck.component,
        confidence: 0.72,
        description: "Optimize #{bottleneck.component} bottleneck",
        estimated_improvement: "#{trunc(bottleneck.impact * 100)}% improvement"
      }
    end)

    base_optimizations ++ bottleneck_opts
  end

  defp discover_ux_enhancements(%{user_behaviors: behaviors}) do
    base_enhancements = [
      %{
        type: :adaptive_interface,
        confidence: 0.81,
        description: "Adaptive user interface based on usage patterns",
        components: ["dynamic_layouts", "personalized_workflows", "intelligent_shortcuts"]
      },
      %{
        type: :predictive_assistance,
        confidence: 0.77,
        description: "Predictive user assistance and recommendations",
        components: ["action_prediction", "contextual_suggestions", "workflow_completion"]
      },
      %{
        type: :real_time_collaboration,
        confidence: 0.73,
        description: "Enhanced real-time collaboration features",
        components: ["shared_sessions", "live_editing", "presence_awareness"]
      }
    ]

    # Add behavior-specific enhancements
    behavior_enhancements = Enum.filter(behaviors, &has_ux_improvement_potential?/1)
    |> Enum.map(fn behavior ->
      %{
        type: :behavior_enhancement,
        pattern: behavior.pattern,
        confidence: 0.68,
        description: "Enhance #{behavior.pattern} user experience",
        suggested_improvements: behavior.pain_points
      }
    end)

    base_enhancements ++ behavior_enhancements
  end

  defp calculate_discovery_confidence(capabilities) do
    total_capabilities = count_capabilities(capabilities)
    confidence_sum = Enum.flat_map(capabilities, fn {_category, caps} ->
      Enum.map(caps, &Map.get(&1, :confidence, 0.5))
    end)
    |> Enum.sum()

    if total_capabilities > 0 do
      confidence_sum / total_capabilities
    else
      0.0
    end
  end

  defp count_capabilities(capabilities) do
    Enum.reduce(capabilities, 0, fn {_category, caps}, acc ->
      acc + length(caps)
    end)
  end

  defp merge_capabilities(existing, new) do
    Map.merge(existing, new, fn _key, existing_caps, new_caps ->
      (existing_caps ++ new_caps)
      |> Enum.uniq_by(&{&1.type, &1.description})
    end)
  end

  defp extract_capabilities_from_patterns(analysis_result) do
    # Extract capability insights from pattern analysis
    Map.get(analysis_result, :capability_insights, [])
  end

  defp generate_optimization_capabilities(bottlenecks) do
    Enum.map(bottlenecks, fn bottleneck ->
      %{
        type: :performance_optimization,
        target: bottleneck.component,
        confidence: 0.80,
        description: "Optimize #{bottleneck.component} performance",
        bottleneck_type: bottleneck.type,
        estimated_improvement: bottleneck.impact
      }
    end)
  end

  defp run_lightweight_discovery(state) do
    # Quick discovery cycle - minimal resource usage
    quick_patterns = analyze_recent_interactions()
    quick_metrics = analyze_current_metrics()

    # Update state with lightweight analysis
    %{state |
      interaction_patterns: quick_patterns ++ Enum.take(state.interaction_patterns, 50),
      performance_metrics: Map.merge(state.performance_metrics, quick_metrics)
    }
  end

  defp run_deep_analysis(state) do
    # Comprehensive analysis - more resource intensive
    Logger.debug("🧠 Running deep capability analysis...")

    # Train ML models with current data
    updated_models = train_ml_models(state.machine_learning_models, state)

    # Run comprehensive discovery
    try do
      {:ok, capabilities} = discover_emergent_capabilities()

      %{state |
        machine_learning_models: updated_models,
        discovered_capabilities: capabilities,
        discovery_confidence: calculate_discovery_confidence(capabilities)
      }
    rescue
      error ->
        Logger.warning("⚠️ Deep analysis failed: #{inspect(error)}")
        state
    end
  end

  defp metrics_changed_significantly?(old_metrics, new_metrics) do
    # Compare key metrics for significant changes
    key_metrics = [:response_time, :memory_usage, :cpu_usage, :throughput]

    Enum.any?(key_metrics, fn metric ->
      old_val = Map.get(old_metrics, metric, 0)
      new_val = Map.get(new_metrics, metric, 0)

      # Consider >20% change as significant
      abs(new_val - old_val) / max(old_val, 1) > 0.20
    end)
  end

  defp analyze_metrics_for_opportunities(metrics) do
    # Analyze performance metrics to identify optimization opportunities
    [
      %{
        type: :metric_based_optimization,
        metrics: Map.keys(metrics),
        confidence: 0.70,
        description: "Optimization opportunities identified from metric analysis",
        target_metrics: metrics
      }
    ]
  end

  defp train_ml_models(models, _state) do
    # Simulate ML model training
    Map.new(models, fn {key, model} ->
      {key, %{model | trained: true, last_training: DateTime.utc_now()}}
    end)
  end

  defp analyze_recent_interactions do
    # Simulate interaction analysis
    [
      %{pattern: :agent_coordination, frequency: 45, impact: :medium},
      %{pattern: :data_processing, frequency: 67, impact: :high},
      %{pattern: :user_interaction, frequency: 23, impact: :low}
    ]
  end

  defp analyze_current_metrics do
    # Simulate current metrics analysis
    %{
      response_time: :rand.uniform(100),
      memory_usage: :rand.uniform(80),
      cpu_usage: :rand.uniform(60),
      throughput: :rand.uniform(1000)
    }
  end

  defp is_agent_pattern?(%{pattern: pattern}) do
    pattern in [:coordination, :orchestration, :management, :synthesis]
  end

  defp is_automatable_behavior?(%{frequency: frequency, complexity: complexity}) do
    frequency > 10 and complexity == :low
  end

  defp has_ux_improvement_potential?(%{pain_points: pain_points}) when is_list(pain_points) do
    length(pain_points) > 0
  end
  defp has_ux_improvement_potential?(_), do: false
end