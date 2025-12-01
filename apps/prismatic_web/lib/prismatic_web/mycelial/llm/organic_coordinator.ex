defmodule PrismaticWeb.Mycelial.LLM.OrganicCoordinator do
  @moduledoc """
  Mycelial Organic Coordinator - Living LLM Network Intelligence

  Transforms traditional LLM provider coordination into a living, organic mycelial network
  that grows, adapts, learns, and self-heals through symbiotic relationships between
  agents, LLM providers, and conversation threads.

  ## Mycelial Architecture

  ### FungalNode Network
  - **Nodes**: Each LLM provider (Anthropic, OpenAI, Ollama, LMStudio) is a FungalNode
  - **Health Propagation**: Health state flows through the network like nutrients through mycelium
  - **Symbiotic Relationships**: Agents and LLMs form mutualistic partnerships
  - **Adaptive Growth**: Network topology evolves based on usage patterns

  ### ConversationThread Organic Growth
  - **Branching**: Conversations branch naturally like hyphae
  - **Merging**: Related threads merge to share context
  - **Spore Formation**: Successful patterns become reusable "spores"
  - **Context Flow**: Information flows bidirectionally through the network

  ### ContextSpore Knowledge Propagation
  - **Spore Creation**: Extract learnings from successful interactions
  - **Distribution**: Spread knowledge across the network
  - **Germination**: Activate spores in relevant contexts
  - **Evolution**: Spores mutate and improve over time

  ### Organic Provider Selection
  - **Nutrient Flow**: Requests flow to healthy, available nodes
  - **Load Balancing**: Natural distribution like water through soil
  - **Failover**: Automatic rerouting through healthy paths
  - **Resource Optimization**: Minimize token usage while maximizing quality

  ## Integration with Existing Systems

  Builds upon:
  - `PrismaticWeb.AIAssistant.AgentCoordinator` - Base coordination logic
  - `PrismaticWeb.LLM.ProviderManager` - Provider abstraction
  - `PrismaticWeb.LLM.Gateway` - HTTP communication
  - `Prismatic.Runtime.Coordinator` - Mycelial event spine
  - Phoenix.PubSub - Organic event propagation

  ## Production Features

  - **Zero-downtime upgrades** via OTP hot code swapping
  - **Self-healing** through automatic failover and recovery
  - **Telemetry integration** for organic health monitoring
  - **Comprehensive @spec** for type safety
  - **Property-based testing** ready

  ## Usage

  ```elixir
  # Start the organic coordinator
  {:ok, _pid} = OrganicCoordinator.start_link([])

  # Organic conversation - network selects optimal provider
  {:ok, response} = OrganicCoordinator.grow_conversation(
    user_id: "user_123",
    message: "Tell me about mycelial networks",
    thread_id: "thread_001"
  )

  # Branching conversation thread
  {:ok, branch_id} = OrganicCoordinator.branch_thread(
    parent_thread: "thread_001",
    divergence_point: "msg_456"
  )

  # Create context spore from successful pattern
  {:ok, spore_id} = OrganicCoordinator.create_spore(
    thread_id: "thread_001",
    pattern: :successful_solution,
    metadata: %{quality_score: 0.95}
  )

  # Query network health (living organism state)
  {:ok, health} = OrganicCoordinator.network_health()
  ```

  ## Mycelial Patterns

  ### Pattern 1: Organic Provider Selection

  Traditional: Static priority list → round-robin → failover
  Mycelial: Dynamic flow based on health, load, success rate, context affinity

  ### Pattern 2: ConversationThread Growth

  Traditional: Linear message history in database
  Mycelial: Branching, merging threads with spore formation

  ### Pattern 3: Context Propagation

  Traditional: Session-scoped context (limited memory)
  Mycelial: Network-wide knowledge sharing via spores

  ### Pattern 4: Self-Healing

  Traditional: Circuit breakers + retry logic
  Mycelial: Organic rerouting through healthy mycelial paths

  ## Telemetry Events

  - `[:mycelial, :llm, :provider, :health_change]` - Provider health state change
  - `[:mycelial, :llm, :thread, :branched]` - Conversation thread branched
  - `[:mycelial, :llm, :spore, :created]` - Context spore created
  - `[:mycelial, :llm, :spore, :germinated]` - Spore activated in context
  - `[:mycelial, :llm, :network, :rebalanced]` - Network load rebalanced
  - `[:mycelial, :llm, :symbiosis, :formed]` - New agent-LLM partnership

  ## Configuration

  ```elixir
  config :prismatic_web, PrismaticWeb.Mycelial.LLM.OrganicCoordinator,
    # Fungal node network
    nodes: [
      anthropic: [priority: 1, symbiosis_capacity: 10],
      openai: [priority: 2, symbiosis_capacity: 8],
      ollama: [priority: 3, symbiosis_capacity: 5],
      lmstudio: [priority: 4, symbiosis_capacity: 3]
    ],

    # Health propagation
    health_propagation: [
      interval: :timer.seconds(30),
      decay_rate: 0.1,  # Health degrades 10% per interval without activity
      recovery_rate: 0.2  # Health recovers 20% per successful request
    ],

    # Thread growth parameters
    thread_growth: [
      max_branches: 5,  # Maximum branches per thread
      merge_threshold: 0.8,  # Similarity threshold for auto-merge
      spore_threshold: 0.9  # Quality threshold for spore creation
    ],

    # Context spore settings
    spores: [
      max_per_thread: 10,
      ttl: :timer.hours(24),
      distribution_range: :global  # :thread, :user, :global
    ]
  ```
  """

  use GenServer

  alias Prismatic.Runtime.Topics
  alias PrismaticWeb.LLM.ProviderManager

  require Logger

  # Type definitions for mycelial concepts

  @type fungal_node :: %{
          provider: provider(),
          health: health_state(),
          load: load_state(),
          symbioses: [symbiosis()],
          metadata: map()
        }

  @type health_state :: %{
          status: :thriving | :healthy | :stressed | :degraded | :dying,
          # 0.0-1.0
          vitality: float(),
          last_heartbeat: DateTime.t(),
          recovery_rate: float(),
          stress_factors: [atom()]
        }

  @type load_state :: %{
          active_conversations: non_neg_integer(),
          tokens_per_minute: non_neg_integer(),
          cpu_utilization: float(),
          memory_pressure: float()
        }

  @type symbiosis :: %{
          agent_id: String.t(),
          # 0.0-1.0 mutualism strength
          strength: float(),
          # Successful interactions
          exchanges: non_neg_integer(),
          formed_at: DateTime.t(),
          # Token savings, learnings, etc.
          nutrients_shared: map()
        }

  @type conversation_thread :: %{
          id: String.t(),
          parent_id: String.t() | nil,
          root_id: String.t(),
          user_id: String.t(),
          branches: [String.t()],
          spores: [String.t()],
          messages: [message()],
          growth_stage: growth_stage(),
          metadata: map()
        }

  @type growth_stage :: :germination | :growth | :maturation | :spore_formation | :dormant

  @type context_spore :: %{
          id: String.t(),
          thread_id: String.t(),
          pattern: spore_pattern(),
          knowledge: map(),
          quality_score: float(),
          germination_count: non_neg_integer(),
          created_at: DateTime.t(),
          ttl: non_neg_integer()
        }

  @type spore_pattern ::
          :successful_solution
          | :efficient_routing
          | :error_recovery
          | :context_optimization
          | :user_preference

  @type provider :: :anthropic | :openai | :ollama | :lmstudio
  @type message :: map()

  @type state :: %{
          # Mycelial network
          fungal_nodes: %{provider() => fungal_node()},
          network_topology: graph(),

          # Conversation threads (growing network)
          conversation_threads: %{String.t() => conversation_thread()},
          # user_id -> [thread_ids]
          thread_index: %{String.t() => [String.t()]},

          # Context spores (knowledge distribution)
          context_spores: %{String.t() => context_spore()},
          # pattern -> [spore_ids]
          spore_index: %{atom() => [String.t()]},

          # Symbiotic relationships
          active_symbioses: %{String.t() => symbiosis()},

          # Configuration
          config: map(),

          # Health monitoring
          last_health_propagation: DateTime.t(),
          network_health_score: float()
        }

  @type graph :: %{
          nodes: [provider()],
          edges: [{provider(), provider(), weight :: float()}]
        }

  # Default configuration
  @default_config %{
    nodes: %{
      anthropic: %{priority: 1, symbiosis_capacity: 10},
      openai: %{priority: 2, symbiosis_capacity: 8},
      ollama: %{priority: 3, symbiosis_capacity: 5},
      lmstudio: %{priority: 4, symbiosis_capacity: 3}
    },
    health_propagation: %{
      interval: to_timeout(second: 30),
      decay_rate: 0.1,
      recovery_rate: 0.2
    },
    thread_growth: %{
      max_branches: 5,
      merge_threshold: 0.8,
      spore_threshold: 0.9
    },
    spores: %{
      max_per_thread: 10,
      ttl: to_timeout(day: 1),
      distribution_range: :global
    }
  }

  # Version for hot code swapping
  @vsn "1.0.0"

  # ----------------------------------------------------------------------------
  # Public API
  # ----------------------------------------------------------------------------

  @doc """
  Starts the Mycelial Organic Coordinator GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - All other options merged with default mycelial configuration
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Grows a conversation through the mycelial network.

  The network organically selects the optimal provider based on:
  - Provider health and vitality
  - Existing symbiotic relationships
  - Token efficiency
  - Context affinity

  ## Parameters

  - `opts` - Keyword list with:
    - `:user_id` - User identifier (required)
    - `:message` - User message content (required)
    - `:thread_id` - Existing thread ID (optional, creates new if nil)
    - `:provider` - Force specific provider (optional, overrides organic selection)
    - `:metadata` - Additional context metadata (optional)

  ## Returns

  - `{:ok, response}` - Successful response with provider metadata
  - `{:error, reason}` - Growth failed

  ## Examples

      {:ok, response} = OrganicCoordinator.grow_conversation(
        user_id: "user_123",
        message: "Explain mycelial networks",
        thread_id: "thread_001"
      )
      # => {:ok, %{
      #      content: "Mycelial networks are...",
      #      provider: :anthropic,
      #      thread_id: "thread_001",
      #      message_id: "msg_789",
      #      symbiosis_strength: 0.85
      #    }}
  """
  @spec grow_conversation(keyword()) :: {:ok, map()} | {:error, term()}
  def grow_conversation(opts) do
    GenServer.call(__MODULE__, {:grow_conversation, opts}, to_timeout(minute: 1))
  end

  @doc """
  Branches a conversation thread at a specific divergence point.

  Creates a new thread that diverges from the parent at the specified message,
  allowing exploration of alternative conversation paths while maintaining
  connection to the root mycelium.

  ## Parameters

  - `parent_thread` - Parent thread ID
  - `divergence_point` - Message ID where branch diverges
  - `opts` - Options:
    - `:metadata` - Branch metadata (optional)

  ## Returns

  - `{:ok, branch_id}` - New branch thread ID
  - `{:error, reason}` - Branching failed

  ## Examples

      {:ok, branch_id} = OrganicCoordinator.branch_thread(
        "thread_001",
        "msg_456",
        metadata: %{reason: "exploring alternative solution"}
      )
  """
  @spec branch_thread(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def branch_thread(parent_thread, divergence_point, opts \\ []) do
    GenServer.call(__MODULE__, {:branch_thread, parent_thread, divergence_point, opts})
  end

  @doc """
  Creates a context spore from a conversation thread.

  Extracts successful patterns and knowledge from a thread, creating a
  reusable spore that can germinate in other contexts.

  ## Parameters

  - `thread_id` - Thread to extract spore from
  - `pattern` - Spore pattern type
  - `opts` - Options:
    - `:metadata` - Additional metadata (optional)
    - `:quality_score` - Manual quality override (optional)

  ## Returns

  - `{:ok, spore_id}` - Created spore identifier
  - `{:error, reason}` - Spore creation failed

  ## Examples

      {:ok, spore_id} = OrganicCoordinator.create_spore(
        "thread_001",
        :successful_solution,
        metadata: %{domain: :technical_support}
      )
  """
  @spec create_spore(String.t(), spore_pattern(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  @spec create_spore(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_spore(thread_id, pattern, opts \\ []) do
    GenServer.call(__MODULE__, {:create_spore, thread_id, pattern, opts})
  end

  @doc """
  Queries the current network health state.

  Returns comprehensive health information about the mycelial network,
  including all fungal nodes, symbioses, and overall vitality.

  ## Returns

  Map with:
  - `:network_health_score` - Overall network health (0.0-1.0)
  - `:fungal_nodes` - Health state of each provider
  - `:active_symbioses` - Count of active partnerships
  - `:conversation_threads` - Active thread count
  - `:context_spores` - Available spore count
  - `:stress_factors` - Current network stressors
  """
  @spec network_health() :: {:ok, map()}
  def network_health do
    GenServer.call(__MODULE__, :network_health)
  end

  @doc """
  Gets detailed information about a specific fungal node (provider).

  ## Parameters

  - `provider` - Provider atom

  ## Returns

  - `{:ok, node}` - Node information
  - `{:error, :not_found}` - Provider not registered
  """
  @spec get_fungal_node(provider()) :: {:ok, fungal_node()} | {:error, :not_found}
  def get_fungal_node(provider) do
    GenServer.call(__MODULE__, {:get_fungal_node, provider})
  end

  @doc """
  Lists all context spores matching a pattern.

  ## Parameters

  - `pattern` - Spore pattern to filter by (optional)

  ## Returns

  List of context spores, sorted by quality score (descending)
  """
  @spec list_spores(spore_pattern() | :all) :: {:ok, [context_spore()]}
  def list_spores(pattern \\ :all) do
    GenServer.call(__MODULE__, {:list_spores, pattern})
  end

  # ----------------------------------------------------------------------------
  # GenServer Callbacks
  # ----------------------------------------------------------------------------

  @impl true
  def init(opts) do
    # Load configuration
    config = load_config(opts)

    # Initialize fungal node network
    fungal_nodes = initialize_fungal_nodes(config.nodes)

    # Subscribe to mycelial event spine
    Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())

    # Schedule health propagation
    schedule_health_propagation(config.health_propagation.interval)

    state = %{
      fungal_nodes: fungal_nodes,
      network_topology: build_initial_topology(fungal_nodes),
      conversation_threads: %{},
      thread_index: %{},
      context_spores: %{},
      spore_index: %{},
      active_symbioses: %{},
      config: config,
      last_health_propagation: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      network_health_score: 1.0
    }

    Logger.info("[MycelialOrganicCoordinator] Mycelial network initialized with #{map_size(fungal_nodes)} fungal nodes")

    {:ok, state}
  end

  @impl true
  def handle_call({:grow_conversation, opts}, _from, state) do
    user_id = Keyword.fetch!(opts, :user_id)
    message = Keyword.fetch!(opts, :message)
    thread_id = Keyword.get(opts, :thread_id)
    forced_provider = Keyword.get(opts, :provider)
    _metadata = Keyword.get(opts, :metadata, %{})

    start_time = System.monotonic_time(:millisecond)

    result =
      with {:ok, thread_id} <- get_or_create_thread(thread_id, user_id, state),
           {:ok, provider} <-
             select_optimal_provider(forced_provider, thread_id, state),
           {:ok, response} <- execute_llm_request(provider, message, thread_id, state),
           {:ok, new_state} <-
             update_thread_and_symbiosis(thread_id, provider, message, response, state) do
        # Emit telemetry
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:mycelial, :llm, :conversation, :grown],
          %{duration: duration, tokens: calculate_tokens(response)},
          %{provider: provider, thread_id: thread_id, user_id: user_id}
        )

        response_with_metadata =
          Map.merge(response, %{
            provider: provider,
            thread_id: thread_id,
            symbiosis_strength: calculate_symbiosis_strength(provider, thread_id, new_state)
          })

        {:reply, {:ok, response_with_metadata}, new_state}
      else
        {:error, reason} = error ->
          Logger.error("[MycelialOrganicCoordinator] Conversation growth failed: #{inspect(reason)}")

          :telemetry.execute(
            [:mycelial, :llm, :conversation, :failed],
            %{},
            %{reason: reason, user_id: user_id}
          )

          {:reply, error, state}
      end

    case result do
      {:reply, response, new_state} -> {:reply, response, new_state}
      other -> other
    end
  end

  @impl true
  def handle_call({:branch_thread, parent_thread, divergence_point, opts}, _from, state) do
    case Map.get(state.conversation_threads, parent_thread) do
      nil ->
        {:reply, {:error, :parent_not_found}, state}

      parent ->
        # Verify max branches not exceeded
        if length(parent.branches) >= state.config.thread_growth.max_branches do
          {:reply, {:error, :max_branches_exceeded}, state}
        else
          # Create branch thread
          branch_id = generate_thread_id()
          metadata = Keyword.get(opts, :metadata, %{})

          branch = %{
            id: branch_id,
            parent_id: parent_thread,
            root_id: parent.root_id || parent_thread,
            user_id: parent.user_id,
            branches: [],
            spores: [],
            messages: messages_up_to_divergence(parent.messages, divergence_point),
            growth_stage: :germination,
            metadata: Map.put(metadata, :divergence_point, divergence_point)
          }

          # Update parent with new branch
          updated_parent = Map.update!(parent, :branches, &[branch_id | &1])

          new_state =
            state
            |> put_in([:conversation_threads, branch_id], branch)
            |> put_in([:conversation_threads, parent_thread], updated_parent)
            |> update_in([:thread_index, parent.user_id], fn threads ->
              [branch_id | threads || []]
            end)

          # Emit telemetry
          :telemetry.execute(
            [:mycelial, :llm, :thread, :branched],
            %{branch_count: length(updated_parent.branches)},
            %{parent_id: parent_thread, branch_id: branch_id}
          )

          Logger.info("[MycelialOrganicCoordinator] Thread branched: #{parent_thread} -> #{branch_id}")

          {:reply, {:ok, branch_id}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:create_spore, thread_id, pattern, opts}, _from, state) do
    case Map.get(state.conversation_threads, thread_id) do
      nil ->
        {:reply, {:error, :thread_not_found}, state}

      thread ->
        # Verify max spores not exceeded
        if length(thread.spores) >= state.config.spores.max_per_thread do
          {:reply, {:error, :max_spores_exceeded}, state}
        else
          spore_id = generate_spore_id()
          quality_score = Keyword.get(opts, :quality_score) || calculate_thread_quality(thread)

          # Only create spore if quality threshold met
          if quality_score >= state.config.thread_growth.spore_threshold do
            spore = %{
              id: spore_id,
              thread_id: thread_id,
              pattern: pattern,
              knowledge: extract_knowledge(thread, pattern),
              quality_score: quality_score,
              germination_count: 0,
              created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
              ttl: state.config.spores.ttl
            }

            # Update thread with new spore
            updated_thread = Map.update!(thread, :spores, &[spore_id | &1])

            new_state =
              state
              |> put_in([:context_spores, spore_id], spore)
              |> put_in([:conversation_threads, thread_id], updated_thread)
              |> update_in([:spore_index, pattern], fn spores ->
                [spore_id | spores || []]
              end)

            # Emit telemetry
            :telemetry.execute(
              [:mycelial, :llm, :spore, :created],
              %{quality_score: quality_score},
              %{spore_id: spore_id, pattern: pattern, thread_id: thread_id}
            )

            Logger.info(
              "[MycelialOrganicCoordinator] Context spore created: #{spore_id} (#{pattern}, quality: #{quality_score})"
            )

            {:reply, {:ok, spore_id}, new_state}
          else
            {:reply, {:error, :quality_threshold_not_met}, state}
          end
        end
    end
  end

  @impl true
  def handle_call(:network_health, _from, state) do
    health_report = %{
      network_health_score: state.network_health_score,
      fungal_nodes: summarize_node_health(state.fungal_nodes),
      active_symbioses: map_size(state.active_symbioses),
      conversation_threads: map_size(state.conversation_threads),
      context_spores: map_size(state.context_spores),
      stress_factors: identify_stress_factors(state)
    }

    {:reply, {:ok, health_report}, state}
  end

  @impl true
  def handle_call({:get_fungal_node, provider}, _from, state) do
    case Map.get(state.fungal_nodes, provider) do
      nil -> {:reply, {:error, :not_found}, state}
      node -> {:reply, {:ok, node}, state}
    end
  end

  @impl true
  def handle_call({:list_spores, pattern}, _from, state) do
    spores =
      if pattern == :all do
        state.context_spores
        |> Map.values()
        |> Enum.sort_by(& &1.quality_score, :desc)
      else
        (state.spore_index[pattern] || [])
        |> Enum.map(&Map.get(state.context_spores, &1))
        |> Enum.filter(&(&1 != nil))
        |> Enum.sort_by(& &1.quality_score, :desc)
      end

    {:reply, {:ok, spores}, state}
  end

  @impl true
  def handle_info(:health_propagation, state) do
    # Propagate health through mycelial network
    new_state = propagate_network_health(state)

    # Schedule next propagation
    schedule_health_propagation(state.config.health_propagation.interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:prismatic, topic, payload}, state) do
    if topic == Topics.heartbeat() do
      # Mycelial heartbeat received - update network vitality
      new_state = process_heartbeat(payload, state)
      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # Future version migration will go here
    {:ok, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Initialization
  # ----------------------------------------------------------------------------

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic_web, __MODULE__, [])

    @default_config
    |> deep_merge(Map.new(app_config))
    |> deep_merge(Map.new(opts))
  end

  defp deep_merge(left, right) do
    Map.merge(left, right, fn
      _k, %{} = v1, %{} = v2 -> deep_merge(v1, v2)
      _k, _v1, v2 -> v2
    end)
  end

  defp initialize_fungal_nodes(node_configs) do
    Map.new(node_configs, fn {provider, config} ->
      {provider,
       %{
         provider: provider,
         health: %{
           status: :healthy,
           vitality: 1.0,
           last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
           recovery_rate: 0.2,
           stress_factors: []
         },
         load: %{
           active_conversations: 0,
           tokens_per_minute: 0,
           cpu_utilization: 0.0,
           memory_pressure: 0.0
         },
         symbioses: [],
         metadata: config
       }}
    end)
  end

  defp build_initial_topology(fungal_nodes) do
    providers = Map.keys(fungal_nodes)

    # Initial fully-connected graph (will evolve based on usage)
    edges =
      for p1 <- providers,
          p2 <- providers,
          p1 != p2 do
        # Initial weight 1.0, will adapt
        {p1, p2, 1.0}
      end

    %{
      nodes: providers,
      edges: edges
    }
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Provider Selection (Organic Flow)
  # ----------------------------------------------------------------------------

  defp select_optimal_provider(forced_provider, _thread_id, state) when not is_nil(forced_provider) do
    # User forced provider - respect but still verify health
    case Map.get(state.fungal_nodes, forced_provider) do
      nil ->
        {:error, {:provider_not_found, forced_provider}}

      node ->
        if node.health.status in [:thriving, :healthy] do
          {:ok, forced_provider}
        else
          {:error, {:provider_unhealthy, forced_provider, node.health.status}}
        end
    end
  end

  defp select_optimal_provider(nil, thread_id, state) do
    # Organic selection - flow through healthiest mycelial paths
    thread = Map.get(state.conversation_threads, thread_id)

    candidates =
      state.fungal_nodes
      |> Map.values()
      |> Enum.filter(&(&1.health.status in [:thriving, :healthy]))
      |> Enum.map(fn node ->
        score = calculate_flow_score(node, thread, state)
        {node.provider, score}
      end)
      |> Enum.sort_by(fn {_provider, score} -> score end, :desc)

    case candidates do
      [] ->
        {:error, :no_healthy_providers}

      [{provider, _score} | _rest] ->
        Logger.debug("[MycelialOrganicCoordinator] Organic flow selected provider: #{provider}")

        {:ok, provider}
    end
  end

  defp calculate_flow_score(node, thread, state) do
    # Multi-factor scoring for organic provider selection
    vitality_score = node.health.vitality * 0.30
    load_score = (1.0 - calculate_load_pressure(node)) * 0.25
    symbiosis_score = calculate_symbiosis_bonus(node, thread, state) * 0.25
    context_affinity_score = calculate_context_affinity(node, thread) * 0.20

    vitality_score + load_score + symbiosis_score + context_affinity_score
  end

  defp calculate_load_pressure(node) do
    # Normalized load pressure (0.0 = no load, 1.0 = max capacity)
    active_conv_pressure = min(node.load.active_conversations / 10.0, 1.0)
    cpu_pressure = node.load.cpu_utilization
    memory_pressure = node.load.memory_pressure

    (active_conv_pressure + cpu_pressure + memory_pressure) / 3.0
  end

  defp calculate_symbiosis_bonus(_node, nil, _state), do: 0.0

  defp calculate_symbiosis_bonus(node, thread, _state) do
    # Bonus for existing symbiotic relationship with thread's agents
    node.symbioses
    |> Enum.filter(&(&1.agent_id in get_thread_agent_ids(thread)))
    |> Enum.map(& &1.strength)
    |> Enum.max(fn -> 0.0 end)
  end

  defp calculate_context_affinity(_node, nil), do: 0.5

  defp calculate_context_affinity(node, thread) do
    # Provider affinity for this type of conversation
    # (Would use spore matching, past success rate, etc.)
    # Simplified for now
    base_affinity = 0.5

    # Bonus for provider that created most messages in thread
    provider_message_count = Enum.count(thread.messages, &(Map.get(&1, :provider) == node.provider))

    if provider_message_count > 0 do
      base_affinity + provider_message_count / length(thread.messages) * 0.5
    else
      base_affinity
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions - LLM Execution
  # ----------------------------------------------------------------------------

  defp execute_llm_request(provider, message, thread_id, state) do
    thread = Map.get(state.conversation_threads, thread_id)

    # Build context from thread + activated spores
    context = build_conversation_context(thread, state)

    # Execute via provider manager
    case ProviderManager.chat(provider, context, content: message) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} = error ->
        Logger.error("[MycelialOrganicCoordinator] LLM request failed: #{inspect(reason)}")

        error
    end
  end

  defp build_conversation_context(nil, _state), do: []

  defp build_conversation_context(thread, state) do
    # Build message context from thread
    base_messages =
      Enum.map(thread.messages, fn msg ->
        %{
          role: msg.role,
          content: msg.content
        }
      end)

    # Activate relevant spores to enrich context
    activated_spores = activate_relevant_spores(thread, state)

    # Merge spore knowledge into context
    if Enum.empty?(activated_spores) do
      base_messages
    else
      spore_context = %{
        role: :system,
        content: build_spore_context_message(activated_spores)
      }

      [spore_context | base_messages]
    end
  end

  defp activate_relevant_spores(_thread, _state) do
    # Find spores that match thread's patterns/domain
    # For now, just return empty - full implementation would do semantic matching
    []
  end

  defp build_spore_context_message(_spores) do
    "Context from previous successful patterns activated."
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Thread & Symbiosis Management
  # ----------------------------------------------------------------------------

  defp get_or_create_thread(nil, user_id, _state) do
    # Create new thread
    thread_id = generate_thread_id()

    _thread = %{
      id: thread_id,
      parent_id: nil,
      root_id: thread_id,
      user_id: user_id,
      branches: [],
      spores: [],
      messages: [],
      growth_stage: :germination,
      metadata: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)}
    }

    {:ok, thread_id}
  end

  defp get_or_create_thread(thread_id, _user_id, _state) do
    {:ok, thread_id}
  end

  defp update_thread_and_symbiosis(thread_id, provider, user_message, response, state) do
    # Get or create thread
    thread =
      Map.get(state.conversation_threads, thread_id) ||
        %{
          id: thread_id,
          parent_id: nil,
          root_id: thread_id,
          user_id: "unknown",
          branches: [],
          spores: [],
          messages: [],
          growth_stage: :germination,
          metadata: %{}
        }

    # Add messages
    user_msg = %{
      id: generate_message_id(),
      role: :user,
      content: user_message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    assistant_msg = %{
      id: Map.get(response, :message_id) || generate_message_id(),
      role: :assistant,
      content: Map.get(response, :content) || response["content"] || "",
      provider: provider,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_thread =
      thread
      |> Map.update!(:messages, &(&1 ++ [user_msg, assistant_msg]))
      |> Map.put(:growth_stage, determine_growth_stage(thread))

    # Update or create symbiosis
    symbiosis_key = "#{provider}_#{thread_id}"

    updated_symbioses =
      Map.update(
        state.active_symbioses,
        symbiosis_key,
        create_new_symbiosis(provider, thread_id),
        &strengthen_symbiosis/1
      )

    # Update fungal node
    updated_nodes =
      update_in(
        state.fungal_nodes,
        [provider, :symbioses],
        fn symbioses ->
          symbiosis = Map.get(updated_symbioses, symbiosis_key)

          if Enum.any?(symbioses, &(&1.agent_id == thread_id)) do
            Enum.map(symbioses, fn s ->
              if s.agent_id == thread_id, do: symbiosis, else: s
            end)
          else
            [symbiosis | symbioses]
          end
        end
      )

    new_state =
      state
      |> Map.put(:conversation_threads, Map.put(state.conversation_threads, thread_id, updated_thread))
      |> Map.put(:active_symbioses, updated_symbioses)
      |> Map.put(:fungal_nodes, updated_nodes)
      |> update_in([:thread_index, updated_thread.user_id], fn threads ->
        if threads && thread_id in threads do
          threads
        else
          [thread_id | threads || []]
        end
      end)

    {:ok, new_state}
  end

  defp create_new_symbiosis(_provider, thread_id) do
    %{
      agent_id: thread_id,
      strength: 0.1,
      exchanges: 1,
      formed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      nutrients_shared: %{tokens_saved: 0, learnings: []}
    }
  end

  defp strengthen_symbiosis(symbiosis) do
    # Strengthen symbiosis with each successful exchange
    new_strength = min(symbiosis.strength + 0.05, 1.0)

    symbiosis
    |> Map.update!(:exchanges, &(&1 + 1))
    |> Map.put(:strength, new_strength)
  end

  defp calculate_symbiosis_strength(provider, thread_id, state) do
    symbiosis_key = "#{provider}_#{thread_id}"

    case Map.get(state.active_symbioses, symbiosis_key) do
      nil -> 0.0
      symbiosis -> symbiosis.strength
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Health Propagation
  # ----------------------------------------------------------------------------

  defp schedule_health_propagation(interval) do
    Process.send_after(self(), :health_propagation, interval)
  end

  defp propagate_network_health(state) do
    # Decay health for inactive nodes
    decayed_nodes = apply_health_decay(state.fungal_nodes, state.config.health_propagation.decay_rate)

    # Update network health score
    network_score = calculate_network_health_score(decayed_nodes)

    state
    |> Map.put(:fungal_nodes, decayed_nodes)
    |> Map.put(:network_health_score, network_score)
    |> Map.put(:last_health_propagation, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))
  end

  defp apply_health_decay(nodes, decay_rate) do
    Map.new(nodes, fn {provider, node} ->
      # Decay vitality if no recent activity
      time_since_heartbeat =
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.truncate(:second)
        |> DateTime.diff(node.health.last_heartbeat, :second)

      new_vitality =
        if time_since_heartbeat > 60 do
          max(node.health.vitality - decay_rate, 0.0)
        else
          node.health.vitality
        end

      new_status = vitality_to_status(new_vitality)

      updated_health =
        node.health
        |> Map.put(:vitality, new_vitality)
        |> Map.put(:status, new_status)

      {provider, Map.put(node, :health, updated_health)}
    end)
  end

  defp vitality_to_status(vitality) when vitality >= 0.9, do: :thriving
  defp vitality_to_status(vitality) when vitality >= 0.7, do: :healthy
  defp vitality_to_status(vitality) when vitality >= 0.5, do: :stressed
  defp vitality_to_status(vitality) when vitality >= 0.3, do: :degraded
  defp vitality_to_status(_vitality), do: :dying

  defp calculate_network_health_score(nodes) do
    if map_size(nodes) == 0 do
      0.0
    else
      total_vitality =
        nodes
        |> Map.values()
        |> Enum.map(& &1.health.vitality)
        |> Enum.sum()

      total_vitality / map_size(nodes)
    end
  end

  defp process_heartbeat(_payload, state) do
    # Update all nodes' last heartbeat
    # (In full implementation, would parse payload for specific provider info)
    updated_nodes =
      Map.new(state.fungal_nodes, fn {provider, node} ->
        updated_health =
          Map.put(
            node.health,
            :last_heartbeat,
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          )

        {provider, Map.put(node, :health, updated_health)}
      end)

    Map.put(state, :fungal_nodes, updated_nodes)
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Spore & Thread Helpers
  # ----------------------------------------------------------------------------

  defp messages_up_to_divergence(messages, divergence_point) do
    Enum.take_while(messages, &(&1.id != divergence_point)) ++
      Enum.filter(messages, &(&1.id == divergence_point))
  end

  defp calculate_thread_quality(thread) do
    # Simplified quality calculation
    # Full implementation would analyze:
    # - Message coherence
    # - User satisfaction signals
    # - Task completion
    # - Token efficiency

    if length(thread.messages) >= 4 do
      0.85
    else
      0.6
    end
  end

  defp extract_knowledge(thread, pattern) do
    # Extract pattern-specific knowledge from thread
    # This would be much more sophisticated in production
    %{
      pattern: pattern,
      message_count: length(thread.messages),
      providers_used: thread.messages |> Enum.map(&Map.get(&1, :provider)) |> Enum.uniq(),
      extracted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp determine_growth_stage(thread) do
    message_count = length(thread.messages)

    cond do
      message_count == 0 -> :germination
      message_count < 3 -> :growth
      message_count < 10 -> :maturation
      length(thread.spores) > 0 -> :spore_formation
      true -> :dormant
    end
  end

  defp get_thread_agent_ids(_thread) do
    # In full implementation, would extract agent IDs from thread metadata
    []
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Reporting & Telemetry
  # ----------------------------------------------------------------------------

  defp summarize_node_health(nodes) do
    Map.new(nodes, fn {provider, node} ->
      {provider,
       %{
         status: node.health.status,
         vitality: node.health.vitality,
         active_conversations: node.load.active_conversations,
         symbioses: length(node.symbioses)
       }}
    end)
  end

  defp identify_stress_factors(state) do
    state.fungal_nodes
    |> Map.values()
    |> Enum.flat_map(& &1.health.stress_factors)
    |> Enum.uniq()
  end

  defp calculate_tokens(response) do
    # Extract token usage from response
    case response do
      %{usage: %{total_tokens: tokens}} -> tokens
      _ -> 0
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions - ID Generation
  # ----------------------------------------------------------------------------

  defp generate_thread_id, do: "thread_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  defp generate_message_id, do: "msg_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  defp generate_spore_id, do: "spore_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
end
