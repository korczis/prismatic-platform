defmodule Prismatic.Mycelium.UnifiedPubSub do
  @moduledoc """
  Unified PubSub namespace for all mycelial platform coordination.

  This module consolidates 26+ fragmented PubSub topics across the platform into
  a clean hierarchical namespace under the `mycelium:` prefix. It provides:

  - **Unified Topic Hierarchy**: Organized namespace for all platform coordination
  - **Intelligent Routing**: Routes topics to appropriate mycelium components
  - **Backwards Compatibility**: Aliases for existing topic usage with deprecation warnings
  - **Type Safety**: Validated topic categories and structured messages

  ## Topic Hierarchy

      mycelium:
      ├── signals:                     # Chemical signaling (Prismatic.Mycelium.Signals)
      │   ├── nutrient_abundant
      │   ├── nutrient_scarce
      │   ├── nutrient_flow
      │   ├── assembly_call
      │   ├── dispersal_signal
      │   ├── priority_boost
      │   ├── pathway_blocked
      │   ├── growth_opportunity
      │   └── network_stress
      │
      ├── agents:                      # Agent coordination (AgentSociety)
      │   ├── registered
      │   ├── claimed
      │   ├── released
      │   ├── health
      │   └── {agent_id}               # Per-agent events
      │
      ├── mcp:                         # MCP bridge topics (MCPBridge)
      │   ├── epistemic:init
      │   ├── epistemic:osint_collection
      │   ├── epistemic:ir_analysis
      │   ├── epistemic:validation
      │   ├── epistemic:synthesis
      │   ├── epistemic:complete
      │   ├── pattern_discovery
      │   ├── pattern_validation
      │   ├── pattern_propagation
      │   ├── pattern_evolution
      │   ├── network_state
      │   ├── emergency_stop
      │   ├── events
      │   ├── system
      │   ├── agents
      │   └── coordination
      │
      ├── ir:                          # IR/PVM topics (IRPipeline)
      │   ├── investigation_init
      │   ├── agent_required
      │   ├── data_discovered
      │   └── investigation_complete
      │
      ├── devcode:                     # DevCode topics (PrismaticWeb.Devcode)
      │   ├── worker_available
      │   ├── task_started
      │   └── task_completed
      │
      ├── societies:                   # Society coordination
      │   ├── {society_id}             # Per-society events
      │   └── coordination_needed
      │
      ├── blackboard:                  # Blackboard events
      │   ├── investigations
      │   └── {wildcard}
      │
      ├── investigations:              # Investigation pipeline
      │   ├── global
      │   └── {investigation_id}
      │
      ├── llm:                         # LLM orchestration
      │   └── metrics
      │
      ├── apps:                        # Application lifecycle
      │   ├── registry
      │   ├── health
      │   ├── metrics
      │   ├── telemetry:{app_id}
      │   └── app:{app_id}
      │
      ├── billing:                     # Billing system
      │   ├── analytics
      │   └── tenant:{tenant_id}
      │
      ├── system:                      # System-wide events
      │   ├── operations
      │   ├── health
      │   └── {wildcard}
      │
      ├── cross_domain:                # Cross-domain coordination
      │   ├── osint
      │   ├── enterprise
      │   ├── legal
      │   ├── ai
      │   └── metrics
      │
      └── kernel:                      # Kernel diagnostics
          ├── diagnostics_enhanced
          ├── anomaly_detection
          └── predictive_health

  ## Usage

      # Subscribe to signals
      UnifiedPubSub.subscribe(:signals, :assembly_call)

      # Broadcast to agents
      UnifiedPubSub.broadcast(:agents, :registered, %{agent_id: "email-osint"})

      # Subscribe to all MCP events
      UnifiedPubSub.subscribe(:mcp, "*")

      # Use legacy topic (with deprecation warning)
      UnifiedPubSub.subscribe_legacy("agents:registered")

  ## Migration

  See `Prismatic.Mycelium.UnifiedPubSub.Migration` for migration utilities
  and the migration guide at `.claude/docs/PUBSUB-MIGRATION.md`.
  """

  require Logger

  alias Prismatic.Mycelium.{Signals, MCPBridge}

  # ============================================================================
  # TOPIC HIERARCHY DEFINITIONS
  # ============================================================================

  # All supported topic categories in the unified namespace.
  @topic_categories [
    :signals,
    :agents,
    :mcp,
    :ir,
    :devcode,
    :societies,
    :blackboard,
    :investigations,
    :llm,
    :apps,
    :billing,
    :system,
    :cross_domain,
    :kernel,
    :cognition,
    :analytics,
    :telemetry,
    :modalities,
    :user,
    :admin,
    :crawler,
    :labs,
    :adapters,
    :prompts,
    :usage,
    :heartbeat
  ]

  # Signal subcategories mapping to Prismatic.Mycelium.Signals.
  @signal_types [
    :nutrient_abundant,
    :nutrient_scarce,
    :nutrient_flow,
    :assembly_call,
    :dispersal_signal,
    :priority_boost,
    :pathway_blocked,
    :growth_opportunity,
    :network_stress
  ]

  # Agent event subcategories.
  @agent_events [
    :registered,
    :unregistered,
    :claimed,
    :released,
    :health,
    :failure,
    :success
  ]

  # MCP subcategories mapping to MCPBridge and MyceliumTopics.
  @mcp_subcategories [
    :epistemic_init,
    :epistemic_osint_collection,
    :epistemic_ir_analysis,
    :epistemic_validation,
    :epistemic_synthesis,
    :epistemic_complete,
    :pattern_discovery,
    :pattern_validation,
    :pattern_propagation,
    :pattern_evolution,
    :network_state,
    :emergency_stop,
    :events,
    :system,
    :agents,
    :coordination,
    :mycelium_signals,
    :mycelium_emergence
  ]

  # ==========================================================================
  # FOXTROT-2: Complete Legacy Topic Mapping (40+ topics discovered)
  # ==========================================================================
  # Legacy topic to unified topic mapping.
  # Updated by FOXTROT Squad Mission - December 2025
  @legacy_topic_mapping %{
    # ========================================================================
    # Agent Topics (from society_coordinator.ex, cognitive_channel.ex)
    # ========================================================================
    "agents" => {:agents, :all},
    "agents:registered" => {:agents, :registered},
    "agents:performance_degraded" => {:agents, :performance_degraded},
    "ab_results" => {:agents, :ab_results},
    # Dynamic: "agents:#{agent_id}" handled in handle_dynamic_legacy_topic/1

    # ========================================================================
    # Society Topics (from society_coordinator.ex - 12 specific topics)
    # ========================================================================
    "societies" => {:societies, :all},
    "societies:*" => {:societies, :all},
    "societies:coordination_needed" => {:societies, :coordination_needed},
    "societies:member_added" => {:societies, :member_added},
    "societies:member_removed" => {:societies, :member_removed},
    "societies:task_failed" => {:societies, :task_failed},
    "societies:efficiency_low" => {:societies, :efficiency_low},
    "societies:structure_suboptimal" => {:societies, :structure_suboptimal},
    "societies:optimized" => {:societies, :optimized},
    "societies:coordinated" => {:societies, :coordinated},
    "societies:performance_alert" => {:societies, :performance_alert},
    # Dynamic: "societies:#{society_id}" and "societies:#{society_id}:*" handled dynamically

    # ========================================================================
    # MCP Topics (from mcp_controller.ex, mcp_pubsub_controller.ex - 15+ topics)
    # ========================================================================
    "mcp:events" => {:mcp, :events},
    "mcp:system" => {:mcp, :system},
    "mcp:agents" => {:mcp, :agents},
    "mcp:coordination" => {:mcp, :coordination},
    "mcp:broadcast" => {:mcp, :broadcast},
    "mcp:blackboard" => {:mcp, :blackboard},
    "mcp:exec" => {:mcp, :exec},
    "mcp:artifacts" => {:mcp, :artifacts},
    "mcp:discovery" => {:mcp, :discovery},
    "mcp:chat" => {:mcp, :chat},
    # MCP Epistemic pipeline topics
    "mcp:epistemic:init" => {:mcp, :epistemic_init},
    "mcp:epistemic:osint_collection" => {:mcp, :epistemic_osint_collection},
    "mcp:epistemic:ir_analysis" => {:mcp, :epistemic_ir_analysis},
    "mcp:epistemic:validation" => {:mcp, :epistemic_validation},
    "mcp:epistemic:synthesis" => {:mcp, :epistemic_synthesis},
    "mcp:epistemic:complete" => {:mcp, :epistemic_complete},
    # MCP Mycelium integration topics
    "mcp:mycelium:signals" => {:mcp, :mycelium_signals},
    "mcp:mycelium:emergence" => {:mcp, :mycelium_emergence},
    "mcp:mycelium:pattern_discovery" => {:mcp, :pattern_discovery},
    "mcp:mycelium:pattern_validation" => {:mcp, :pattern_validation},
    "mcp:mycelium:pattern_propagation" => {:mcp, :pattern_propagation},
    "mcp:mycelium:pattern_evolution" => {:mcp, :pattern_evolution},
    "mcp:mycelium:network_state" => {:mcp, :network_state},
    "mcp:mycelium:emergency_stop" => {:mcp, :emergency_stop},
    # Dynamic: "mcp:society:#{id}", "mcp:room:#{id}" handled dynamically

    # ========================================================================
    # Blackboard Topics (from cognitive_channel.ex, blackboard_sync.ex)
    # ========================================================================
    "blackboard:*" => {:blackboard, :all},
    "blackboard:investigations" => {:blackboard, :investigations},
    # Dynamic: "blackboard:#{frame_id}" handled dynamically

    # ========================================================================
    # System Topics (from society_coordinator.ex, deployment.ex)
    # ========================================================================
    "system" => {:system, :general},
    "system:*" => {:system, :all},
    "system:resource_threshold" => {:system, :resource_threshold},
    "system:optimization_trigger" => {:system, :optimization_trigger},
    "operations" => {:system, :operations},

    # ========================================================================
    # LLM Hub Topics (from ai_platform.ex, blackboard_sync.ex, agent_deployer.ex)
    # ========================================================================
    "llm_hub" => {:llm, :hub},
    "llm_hub:societies" => {:llm, :societies},
    "llm_hub:agents" => {:llm, :agents},
    "llm_hub:knowledge" => {:llm, :knowledge},
    "llm_hub:executions" => {:llm, :executions},
    "llm_hub:*" => {:llm, :all},
    "llm_metrics" => {:llm, :metrics},

    # ========================================================================
    # Prompt Topics (from prompt_generator.ex)
    # ========================================================================
    "prompt_library:*" => {:prompts, :library_all},
    "prompt_executions" => {:prompts, :executions},

    # ========================================================================
    # Investigation Topics (from burn_in_dashboard_live.ex)
    # ========================================================================
    "investigations:global" => {:investigations, :global},
    "burn_in:updates" => {:system, :burn_in_updates},
    # Dynamic: "investigations:#{case_id}" handled dynamically

    # ========================================================================
    # Cognition Topics (from cognitive_channel.ex)
    # ========================================================================
    "cognition:*" => {:cognition, :all},

    # ========================================================================
    # Analytics & Telemetry Topics (from cognitive_channel.ex)
    # ========================================================================
    "analytics:*" => {:analytics, :all},
    "telemetry:*" => {:telemetry, :all},

    # ========================================================================
    # User & Admin Topics (from stripe_controller.ex)
    # ========================================================================
    "admin:user_events" => {:admin, :user_events},
    # Dynamic: "user:#{user_id}" handled dynamically

    # ========================================================================
    # Kernel Topics (from ai_platform.ex)
    # ========================================================================
    "kernel:*" => {:kernel, :all},

    # ========================================================================
    # Agent PubSub Topics (Prismatic.AgentPubSub namespace)
    # ========================================================================
    "agent:*" => {:agent, :all},
    "agent:knowledge" => {:agent, :knowledge},
    # Dynamic: "agent:#{agent_id}" handled dynamically

    # ========================================================================
    # Modalities Topics (from cognitive_channel.ex)
    # ========================================================================
    # Dynamic: "modalities:agent:#{agent_id}:*" handled dynamically

    # ========================================================================
    # Cross-Domain Topics
    # ========================================================================
    "cross_domain:osint" => {:cross_domain, :osint},
    "cross_domain:enterprise" => {:cross_domain, :enterprise},
    "cross_domain:legal" => {:cross_domain, :legal},
    "cross_domain:ai" => {:cross_domain, :ai},
    "cross_domain:metrics" => {:cross_domain, :metrics},

    # ========================================================================
    # Apps Topics
    # ========================================================================
    "apps:registry" => {:apps, :registry},
    "apps:health" => {:apps, :health},
    "apps:metrics" => {:apps, :metrics},

    # ========================================================================
    # Billing Topics
    # ========================================================================
    "billing:analytics" => {:billing, :analytics},
    # Dynamic: "billing:tenant:#{tenant_id}" handled dynamically

    # ========================================================================
    # Miscellaneous Topics
    # ========================================================================
    "prismatic:heartbeat" => {:heartbeat, :pulse},
    "labs:sessions" => {:labs, :sessions},
    "crawler:events" => {:crawler, :events},

    # ========================================================================
    # Transcendental Topics (from mendelized_consciousness.ex)
    # ========================================================================
    "consciousness:evolution" => {:consciousness, :evolution},
    "transcendental:operations" => {:transcendental, :operations}
  }

  # PubSub name
  @pubsub_name Prismatic.PubSub

  # ============================================================================
  # PUBLIC API - SUBSCRIBE
  # ============================================================================

  @doc """
  Subscribe to a unified mycelium topic.

  ## Parameters

  - `category` - Topic category atom (`:signals`, `:agents`, `:mcp`, etc.)
  - `subcategory` - Subcategory atom or string (optional, defaults to `:all`)

  ## Returns

  - `:ok` - Successfully subscribed
  - `{:error, reason}` - Subscription failed

  ## Examples

      # Subscribe to all signals
      :ok = UnifiedPubSub.subscribe(:signals)

      # Subscribe to specific signal type
      :ok = UnifiedPubSub.subscribe(:signals, :assembly_call)

      # Subscribe to agent events
      :ok = UnifiedPubSub.subscribe(:agents, :registered)

      # Subscribe to specific agent
      :ok = UnifiedPubSub.subscribe(:agents, "email-osint")

      # Subscribe to all MCP events
      :ok = UnifiedPubSub.subscribe(:mcp, :all)
  """
  @spec subscribe(atom(), atom() | String.t()) :: :ok | {:error, term()}
  def subscribe(category, subcategory \\ :all) when is_atom(category) do
    topic = build_topic(category, subcategory)

    case Phoenix.PubSub.subscribe(@pubsub_name, topic) do
      :ok ->
        Logger.debug("[UnifiedPubSub] Subscribed to #{topic}")
        :ok

      {:error, reason} = error ->
        Logger.error("[UnifiedPubSub] Failed to subscribe to #{topic}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Subscribe to a legacy topic with automatic translation and deprecation warning.

  ## Parameters

  - `legacy_topic` - The old-style topic string

  ## Returns

  - `:ok` - Successfully subscribed
  - `{:error, reason}` - Subscription failed

  ## Examples

      # Subscribe to legacy topic (emits deprecation warning)
      :ok = UnifiedPubSub.subscribe_legacy("agents:registered")
      # => [warn] DEPRECATED: Topic 'agents:registered' should be migrated to mycelium:agents:registered
  """
  @spec subscribe_legacy(String.t()) :: :ok | {:error, term()}
  def subscribe_legacy(legacy_topic) when is_binary(legacy_topic) do
    case translate_legacy_topic(legacy_topic) do
      {:ok, {category, subcategory}} ->
        Logger.warning(
          "[UnifiedPubSub] DEPRECATED: Topic '#{legacy_topic}' should be migrated to mycelium:#{category}:#{subcategory}"
        )

        subscribe(category, subcategory)

      {:error, :unknown_topic} ->
        # Fall back to direct subscription for unknown legacy topics
        Logger.warning(
          "[UnifiedPubSub] DEPRECATED: Unknown legacy topic '#{legacy_topic}' - subscribing directly"
        )

        Phoenix.PubSub.subscribe(@pubsub_name, legacy_topic)
    end
  end

  @doc """
  Unsubscribe from a unified mycelium topic.
  """
  @spec unsubscribe(atom(), atom() | String.t()) :: :ok
  def unsubscribe(category, subcategory \\ :all) when is_atom(category) do
    topic = build_topic(category, subcategory)
    Phoenix.PubSub.unsubscribe(@pubsub_name, topic)
  end

  # ============================================================================
  # PUBLIC API - BROADCAST
  # ============================================================================

  @doc """
  Broadcast a message to a unified mycelium topic.

  ## Parameters

  - `category` - Topic category atom
  - `subcategory` - Subcategory atom or string
  - `message` - The message to broadcast

  ## Returns

  - `:ok` - Successfully broadcast
  - `{:error, reason}` - Broadcast failed

  ## Examples

      # Broadcast signal
      :ok = UnifiedPubSub.broadcast(:signals, :assembly_call, %{
        task: "complex_investigation",
        required_agents: ["osint-specialist", "graph-analyst"]
      })

      # Broadcast agent registration event
      :ok = UnifiedPubSub.broadcast(:agents, :registered, %{
        agent_id: "email-osint",
        capabilities: [:email, :breach_check]
      })

      # Broadcast to specific investigation
      :ok = UnifiedPubSub.broadcast(:investigations, "inv-123", {:progress, 45})
  """
  @spec broadcast(atom(), atom() | String.t(), term()) :: :ok | {:error, term()}
  def broadcast(category, subcategory, message) when is_atom(category) do
    topic = build_topic(category, subcategory)

    # Route to appropriate mycelium component if applicable
    route_to_component(category, subcategory, message)

    case Phoenix.PubSub.broadcast(
           @pubsub_name,
           topic,
           wrap_message(category, subcategory, message)
         ) do
      :ok ->
        Logger.debug("[UnifiedPubSub] Broadcast to #{topic}")
        :ok

      {:error, reason} = error ->
        Logger.error("[UnifiedPubSub] Failed to broadcast to #{topic}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Broadcast to a legacy topic with automatic translation and deprecation warning.
  """
  @spec broadcast_legacy(String.t(), term()) :: :ok | {:error, term()}
  def broadcast_legacy(legacy_topic, message) when is_binary(legacy_topic) do
    case translate_legacy_topic(legacy_topic) do
      {:ok, {category, subcategory}} ->
        Logger.warning(
          "[UnifiedPubSub] DEPRECATED: Broadcasting to '#{legacy_topic}' should use mycelium:#{category}:#{subcategory}"
        )

        broadcast(category, subcategory, message)

      {:error, :unknown_topic} ->
        Logger.warning(
          "[UnifiedPubSub] DEPRECATED: Unknown legacy topic '#{legacy_topic}' - broadcasting directly"
        )

        Phoenix.PubSub.broadcast(@pubsub_name, legacy_topic, message)
    end
  end

  @doc """
  Broadcast from a specific node/process (local broadcast).
  """
  @spec broadcast_from(pid(), atom(), atom() | String.t(), term()) :: :ok | {:error, term()}
  def broadcast_from(from_pid, category, subcategory, message) when is_atom(category) do
    topic = build_topic(category, subcategory)

    Phoenix.PubSub.broadcast_from(
      @pubsub_name,
      from_pid,
      topic,
      wrap_message(category, subcategory, message)
    )
  end

  @doc """
  Direct broadcast (skips routing to components).
  """
  @spec direct_broadcast(atom(), atom() | String.t(), term()) :: :ok | {:error, term()}
  def direct_broadcast(category, subcategory, message) when is_atom(category) do
    topic = build_topic(category, subcategory)

    Phoenix.PubSub.broadcast(@pubsub_name, topic, wrap_message(category, subcategory, message))
  end

  # ============================================================================
  # PUBLIC API - TOPIC UTILITIES
  # ============================================================================

  @doc """
  Build a unified topic string from category and subcategory.

  ## Examples

      iex> UnifiedPubSub.build_topic(:signals, :assembly_call)
      "mycelium:signals:assembly_call"

      iex> UnifiedPubSub.build_topic(:agents, "email-osint")
      "mycelium:agents:email-osint"

      iex> UnifiedPubSub.build_topic(:mcp, :all)
      "mycelium:mcp:*"
  """
  @spec build_topic(atom(), atom() | String.t()) :: String.t()
  def build_topic(category, :all) when is_atom(category) do
    "mycelium:#{category}:*"
  end

  def build_topic(category, subcategory) when is_atom(category) and is_atom(subcategory) do
    "mycelium:#{category}:#{subcategory}"
  end

  def build_topic(category, subcategory) when is_atom(category) and is_binary(subcategory) do
    "mycelium:#{category}:#{subcategory}"
  end

  @doc """
  Parse a unified topic string into category and subcategory.

  ## Examples

      iex> UnifiedPubSub.parse_topic("mycelium:signals:assembly_call")
      {:ok, {:signals, :assembly_call}}

      iex> UnifiedPubSub.parse_topic("invalid_topic")
      {:error, :invalid_topic}
  """
  @spec parse_topic(String.t()) :: {:ok, {atom(), atom() | String.t()}} | {:error, :invalid_topic}
  def parse_topic("mycelium:" <> rest) do
    case String.split(rest, ":", parts: 2) do
      [category_str, subcategory_str] ->
        category = String.to_existing_atom(category_str)
        subcategory = parse_subcategory(subcategory_str)
        {:ok, {category, subcategory}}

      [category_str] ->
        category = String.to_existing_atom(category_str)
        {:ok, {category, :all}}
    end
  rescue
    ArgumentError ->
      {:error, :invalid_topic}
  end

  def parse_topic(_), do: {:error, :invalid_topic}

  @doc """
  List all available topic categories.
  """
  @spec list_categories() :: [atom()]
  def list_categories, do: @topic_categories

  @doc """
  List subcategories for a given category.
  """
  @spec list_subcategories(atom()) :: [atom()]
  def list_subcategories(:signals), do: @signal_types
  def list_subcategories(:agents), do: @agent_events
  def list_subcategories(:mcp), do: @mcp_subcategories
  def list_subcategories(_category), do: []

  @doc """
  Check if a category is valid.
  """
  @spec valid_category?(atom()) :: boolean()
  def valid_category?(category), do: category in @topic_categories

  @doc """
  Get the legacy topic mapping for migration purposes.
  """
  @spec legacy_topic_mapping() :: map()
  def legacy_topic_mapping, do: @legacy_topic_mapping

  # ============================================================================
  # PUBLIC API - COMPONENT INTEGRATION
  # ============================================================================

  @doc """
  Subscribe to signals and route to Prismatic.Mycelium.Signals.

  This is a convenience function that subscribes to signal topics
  and ensures the Signals GenServer receives the messages.
  """
  @spec subscribe_signals(atom() | :all) :: :ok | {:error, term()}
  def subscribe_signals(signal_type \\ :all) do
    subscribe(:signals, signal_type)
  end

  @doc """
  Emit a signal through the unified namespace.

  Routes to `Prismatic.Mycelium.Signals.emit/3` and broadcasts.
  """
  @spec emit_signal(atom(), atom(), map()) :: :ok | {:error, term()}
  def emit_signal(signal_type, strength, metadata \\ %{}) do
    # Emit through the Signals module
    Signals.emit(signal_type, strength, metadata)

    # Also broadcast through unified namespace
    broadcast(:signals, signal_type, %{
      signal_type: signal_type,
      strength: strength,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Subscribe to agent events and route to AgentSociety.
  """
  @spec subscribe_agent_events(atom() | String.t() | :all) :: :ok | {:error, term()}
  def subscribe_agent_events(event_or_agent_id \\ :all) do
    subscribe(:agents, event_or_agent_id)
  end

  @doc """
  Subscribe to MCP events and route to MCPBridge.
  """
  @spec subscribe_mcp_events(atom() | :all) :: :ok | {:error, term()}
  def subscribe_mcp_events(subcategory \\ :all) do
    subscribe(:mcp, subcategory)
  end

  @doc """
  Emit signal to MCP through unified namespace.

  Routes to `Prismatic.Mycelium.MCPBridge.emit_signal_to_mcp/3` and broadcasts.
  """
  @spec emit_to_mcp(atom(), atom(), map()) :: :ok | {:error, term()}
  def emit_to_mcp(signal_type, strength, metadata \\ %{}) do
    # Emit through MCPBridge
    MCPBridge.emit_signal_to_mcp(signal_type, strength, metadata)

    # Also broadcast through unified namespace
    mcp_subcategory = signal_to_mcp_subcategory(signal_type)

    broadcast(:mcp, mcp_subcategory, %{
      signal_type: signal_type,
      strength: strength,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp translate_legacy_topic(legacy_topic) do
    case Map.get(@legacy_topic_mapping, legacy_topic) do
      nil -> handle_dynamic_legacy_topic(legacy_topic)
      mapping -> {:ok, mapping}
    end
  end

  defp handle_dynamic_legacy_topic(legacy_topic) do
    cond do
      # agents:{agent_id}
      String.starts_with?(legacy_topic, "agents:") ->
        agent_id = String.replace_prefix(legacy_topic, "agents:", "")
        {:ok, {:agents, agent_id}}

      # societies:{society_id}
      String.starts_with?(legacy_topic, "societies:") ->
        suffix = String.replace_prefix(legacy_topic, "societies:", "")
        {:ok, {:societies, suffix}}

      # investigations:{investigation_id}
      String.starts_with?(legacy_topic, "investigations:") ->
        suffix = String.replace_prefix(legacy_topic, "investigations:", "")
        {:ok, {:investigations, suffix}}

      # apps:{app_id} or apps:app:{app_id}
      String.starts_with?(legacy_topic, "apps:") ->
        suffix = String.replace_prefix(legacy_topic, "apps:", "")
        {:ok, {:apps, suffix}}

      # billing:tenant:{tenant_id}
      String.starts_with?(legacy_topic, "billing:tenant:") ->
        tenant_id = String.replace_prefix(legacy_topic, "billing:tenant:", "")
        {:ok, {:billing, "tenant:#{tenant_id}"}}

      # usage:tenant:{tenant_id}
      String.starts_with?(legacy_topic, "usage:tenant:") ->
        tenant_id = String.replace_prefix(legacy_topic, "usage:tenant:", "")
        {:ok, {:usage, "tenant:#{tenant_id}"}}

      # user:{user_id}
      String.starts_with?(legacy_topic, "user:") ->
        user_id = String.replace_prefix(legacy_topic, "user:", "")
        {:ok, {:user, user_id}}

      # adapter_{adapter_type}
      String.starts_with?(legacy_topic, "adapter_") ->
        adapter = String.replace_prefix(legacy_topic, "adapter_", "")
        {:ok, {:adapters, adapter}}

      # modalities:agent:{agent_id}:*
      String.starts_with?(legacy_topic, "modalities:") ->
        suffix = String.replace_prefix(legacy_topic, "modalities:", "")
        {:ok, {:modalities, suffix}}

      # kernel:{type}
      String.starts_with?(legacy_topic, "kernel:") ->
        suffix = String.replace_prefix(legacy_topic, "kernel:", "")
        {:ok, {:kernel, suffix}}

      # prompts:{type}
      String.starts_with?(legacy_topic, "prompts:") ->
        suffix = String.replace_prefix(legacy_topic, "prompts:", "")
        {:ok, {:prompts, suffix}}

      # orchestrator:{type}
      String.starts_with?(legacy_topic, "orchestrator:") ->
        suffix = String.replace_prefix(legacy_topic, "orchestrator:", "")
        {:ok, {:system, "orchestrator:#{suffix}"}}

      true ->
        {:error, :unknown_topic}
    end
  end

  defp parse_subcategory("*"), do: :all

  defp parse_subcategory(subcategory_str) do
    # Try to convert to existing atom, otherwise keep as string
    String.to_existing_atom(subcategory_str)
  rescue
    ArgumentError -> subcategory_str
  end

  defp wrap_message(category, subcategory, message) do
    %{
      __unified_pubsub__: true,
      category: category,
      subcategory: subcategory,
      payload: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      source: node()
    }
  end

  defp route_to_component(:signals, signal_type, message) when is_atom(signal_type) do
    # Route signal broadcasts to the Signals module
    if signal_type in @signal_types do
      strength = Map.get(message, :strength, :moderate)
      metadata = Map.get(message, :metadata, message)
      Signals.emit(signal_type, strength, metadata)
    end
  end

  defp route_to_component(:mcp, subcategory, message) do
    # Route MCP messages to MCPBridge
    if subcategory in @mcp_subcategories do
      MCPBridge.handle_mcp_message(%{
        topic: "mcp:#{subcategory_to_mcp_topic(subcategory)}",
        payload: message
      })
    end
  end

  defp route_to_component(:agents, event, _message) when event in @agent_events do
    # Agent events are handled by AgentSociety
    # No additional routing needed as AgentSociety already handles these
    :ok
  end

  defp route_to_component(_category, _subcategory, _message), do: :ok

  defp signal_to_mcp_subcategory(:investigation_init), do: :epistemic_init
  defp signal_to_mcp_subcategory(:data_discovered), do: :epistemic_osint_collection
  defp signal_to_mcp_subcategory(:correlation_found), do: :epistemic_ir_analysis
  defp signal_to_mcp_subcategory(:investigation_complete), do: :epistemic_complete
  defp signal_to_mcp_subcategory(:assembly_call), do: :mycelium_signals
  defp signal_to_mcp_subcategory(:priority_boost), do: :mycelium_signals
  defp signal_to_mcp_subcategory(_), do: :mycelium_signals

  defp subcategory_to_mcp_topic(:epistemic_init), do: "epistemic:init"
  defp subcategory_to_mcp_topic(:epistemic_osint_collection), do: "epistemic:osint_collection"
  defp subcategory_to_mcp_topic(:epistemic_ir_analysis), do: "epistemic:ir_analysis"
  defp subcategory_to_mcp_topic(:epistemic_validation), do: "epistemic:validation"
  defp subcategory_to_mcp_topic(:epistemic_synthesis), do: "epistemic:synthesis"
  defp subcategory_to_mcp_topic(:epistemic_complete), do: "epistemic:complete"
  defp subcategory_to_mcp_topic(:pattern_discovery), do: "mycelium:pattern_discovery"
  defp subcategory_to_mcp_topic(:pattern_validation), do: "mycelium:pattern_validation"
  defp subcategory_to_mcp_topic(:pattern_propagation), do: "mycelium:pattern_propagation"
  defp subcategory_to_mcp_topic(:pattern_evolution), do: "mycelium:pattern_evolution"
  defp subcategory_to_mcp_topic(:network_state), do: "mycelium:network_state"
  defp subcategory_to_mcp_topic(:emergency_stop), do: "mycelium:emergency_stop"
  defp subcategory_to_mcp_topic(:mycelium_signals), do: "mycelium:signals"
  defp subcategory_to_mcp_topic(:mycelium_emergence), do: "mycelium:emergence"
  defp subcategory_to_mcp_topic(other), do: to_string(other)

  # ==========================================================================
  # FOXTROT-3: Deprecation Tracking & Migration Helpers
  # ==========================================================================

  @doc """
  Track direct Phoenix.PubSub usage for migration monitoring.

  This function should be called by instrumented code to track
  legacy topic usage patterns for migration planning.

  ## Example

      # In instrumented code
      UnifiedPubSub.track_direct_usage("societies:coordination_needed", :subscribe, __MODULE__)
  """
  @spec track_direct_usage(String.t(), atom(), module()) :: :ok
  def track_direct_usage(topic, operation, caller_module) do
    # Store in ETS for migration analysis
    ensure_tracking_table()

    entry = {topic, operation, caller_module, DateTime.utc_now() |> DateTime.truncate(:second)}

    try do
      :ets.insert(:mycelium_migration_tracking, entry)
    rescue
      _ -> :ok
    catch
      _, _ -> :ok
    end

    :ok
  end

  @doc """
  Get migration tracking statistics.

  Returns a summary of direct PubSub usage patterns to help
  prioritize migration efforts.
  """
  @spec get_migration_stats() :: %{
          total_tracked: non_neg_integer(),
          by_topic: %{String.t() => non_neg_integer()},
          by_operation: %{atom() => non_neg_integer()},
          by_module: %{module() => non_neg_integer()}
        }
  def get_migration_stats do
    ensure_tracking_table()

    try do
      entries = :ets.tab2list(:mycelium_migration_tracking)

      %{
        total_tracked: length(entries),
        by_topic:
          entries
          |> Enum.group_by(fn {topic, _, _, _} -> topic end)
          |> Enum.map(fn {topic, items} -> {topic, length(items)} end)
          |> Enum.into(%{}),
        by_operation:
          entries
          |> Enum.group_by(fn {_, op, _, _} -> op end)
          |> Enum.map(fn {op, items} -> {op, length(items)} end)
          |> Enum.into(%{}),
        by_module:
          entries
          |> Enum.group_by(fn {_, _, mod, _} -> mod end)
          |> Enum.map(fn {mod, items} -> {mod, length(items)} end)
          |> Enum.into(%{})
      }
    rescue
      _ -> %{total_tracked: 0, by_topic: %{}, by_operation: %{}, by_module: %{}}
    catch
      _, _ -> %{total_tracked: 0, by_topic: %{}, by_operation: %{}, by_module: %{}}
    end
  end

  @doc """
  Clear migration tracking data.
  """
  @spec clear_migration_stats() :: :ok
  def clear_migration_stats do
    ensure_tracking_table()

    try do
      :ets.delete_all_objects(:mycelium_migration_tracking)
    rescue
      _ -> :ok
    catch
      _, _ -> :ok
    end

    :ok
  end

  defp ensure_tracking_table do
    case :ets.whereis(:mycelium_migration_tracking) do
      :undefined ->
        try do
          :ets.new(:mycelium_migration_tracking, [
            :bag,
            :public,
            :named_table,
            write_concurrency: true
          ])
        rescue
          _ -> :ok
        catch
          _, _ -> :ok
        end

      _ ->
        :ok
    end
  end

  # ==========================================================================
  # FOXTROT-4: Key Coordination Point Migration Helpers
  # ==========================================================================

  @doc """
  Subscribe to society coordination events (high-traffic coordination point).

  Replaces the common pattern:
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:coordination_needed")

  ## Example

      # Instead of direct Phoenix.PubSub usage
      UnifiedPubSub.subscribe_society_coordination()
  """
  @spec subscribe_society_coordination() :: :ok | {:error, term()}
  def subscribe_society_coordination do
    subscribe(:societies, :coordination_needed)
  end

  @doc """
  Subscribe to all society member events (member_added, member_removed).
  """
  @spec subscribe_society_members() :: :ok | {:error, term()}
  def subscribe_society_members do
    with :ok <- subscribe(:societies, :member_added),
         :ok <- subscribe(:societies, :member_removed) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Subscribe to system optimization triggers.

  Replaces:
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:optimization_trigger")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:resource_threshold")
  """
  @spec subscribe_system_optimization() :: :ok | {:error, term()}
  def subscribe_system_optimization do
    with :ok <- subscribe(:system, :optimization_trigger),
         :ok <- subscribe(:system, :resource_threshold) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Broadcast society coordination needed event.

  Replaces:
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "societies:coordination_needed", message)
  """
  @spec broadcast_coordination_needed(map()) :: :ok | {:error, term()}
  def broadcast_coordination_needed(message) do
    broadcast(:societies, :coordination_needed, message)
  end

  @doc """
  Broadcast system optimization trigger.

  Replaces:
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "system:optimization_trigger", message)
  """
  @spec broadcast_optimization_trigger(map()) :: :ok | {:error, term()}
  def broadcast_optimization_trigger(message) do
    broadcast(:system, :optimization_trigger, message)
  end

  @doc """
  Subscribe to all MCP coordination events (high-traffic integration point).

  Replaces multiple Phoenix.PubSub.subscribe calls for MCP topics.
  """
  @spec subscribe_mcp_coordination() :: :ok | {:error, term()}
  def subscribe_mcp_coordination do
    with :ok <- subscribe(:mcp, :coordination),
         :ok <- subscribe(:mcp, :events),
         :ok <- subscribe(:mcp, :broadcast) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Subscribe to all blackboard events.

  Replaces:
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
  """
  @spec subscribe_blackboard_all() :: :ok | {:error, term()}
  def subscribe_blackboard_all do
    subscribe(:blackboard, :all)
  end

  @doc """
  Subscribe to LLM hub events for AI platform coordination.

  Replaces multiple llm_hub:* subscriptions.
  """
  @spec subscribe_llm_hub() :: :ok | {:error, term()}
  def subscribe_llm_hub do
    subscribe(:llm, :all)
  end

  @doc """
  Subscribe to agent performance events.

  Replaces:
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:performance_degraded")
  """
  @spec subscribe_agent_performance() :: :ok | {:error, term()}
  def subscribe_agent_performance do
    subscribe(:agents, :performance_degraded)
  end

  @doc """
  Get comprehensive topic inventory for documentation.

  Returns a structured map of all available topics organized by domain.
  """
  @spec get_topic_inventory() :: map()
  def get_topic_inventory do
    %{
      static_mappings: @legacy_topic_mapping,
      total_static_topics: map_size(@legacy_topic_mapping),
      categories: @topic_categories,
      dynamic_patterns: [
        "agents:{agent_id}",
        "societies:{society_id}",
        "societies:{society_id}:*",
        "mcp:society:{society_id}",
        "mcp:room:{room_id}",
        "blackboard:{frame_id}",
        "user:{user_id}",
        "billing:tenant:{tenant_id}",
        "usage:tenant:{tenant_id}",
        "apps:telemetry:{app_id}",
        "apps:app:{app_id}",
        "modalities:agent:{agent_id}:*",
        "investigations:{case_id}"
      ],
      high_traffic_topics: [
        "societies:coordination_needed",
        "mcp:events",
        "mcp:coordination",
        "blackboard:*",
        "agents:performance_degraded",
        "system:optimization_trigger"
      ],
      migration_priority: %{
        critical: ["societies:coordination_needed", "mcp:events", "mcp:coordination"],
        high: ["blackboard:*", "llm_hub:*", "agents:performance_degraded"],
        medium: ["system:*", "analytics:*", "telemetry:*"],
        low: ["consciousness:*", "transcendental:*", "labs:*"]
      }
    }
  end
end
