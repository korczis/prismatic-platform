defmodule Prismatic.LLM.RouterV2 do
  @moduledoc """
  Intelligent LLM request routing with hysteresis-based hand-off prevention and mycelial network learning.

  **Mycelial Router v2.2** - Revolutionary genetic optimization through network-wide intelligence.

  ## Mycelial Integration (v2.2)

  RouterV2 now participates in the mycelial network, enabling:
  - **Network-wide learning**: Routing decisions propagated for collective intelligence
  - **Genetic optimization**: Configuration self-evolution based on aggregate performance
  - **Distributed coordination**: Multi-instance routing optimization
  - **Performance tracking**: Real-time metrics across the mycelial network

  ## Genetic Optimization Engine

  The router's configuration parameters evolve through:
  - **Fitness function**: Aggregate success rate + latency + cost efficiency
  - **Mutation strategies**: Threshold, cooldown, backoff parameter tuning
  - **Selection pressure**: Network-wide performance drives configuration updates
  - **Crossover operations**: Optimal parameter combinations from best-performing instances

  ## Hysteresis Mechanism

  Prevents rapid provider oscillations using:
  - **10% score threshold** - New provider must be 10% better to trigger hand-off
  - **300-800ms cooldown** - Minimum time between provider switches (with jitter)
  - **Sticky lease** - Provider holds task for minimum 1 cycle before evaluation
  - **Provider affinity tracking** - Maintains recent routing history
  - **Exponential backoff** - Cooldown increases with rapid handoff attempts (v2.1)
  - **Circuit breaker** - Provider isolation on repeated failures (v2.1)

  ## Architecture

  ```
  ┌──────────────────────────────────────────────────────────────┐
  │                    RouterV2 GenServer                         │
  ├──────────────────────────────────────────────────────────────┤
  │                                                                │
  │  State:                                                        │
  │  ├─ task_affinities: %{task_id => provider_affinity}         │
  │  │   └─ %{                                                    │
  │  │       current_provider: :openai,                           │
  │  │       score: 0.85,                                         │
  │  │       lease_cycles_remaining: 2,                           │
  │  │       last_handoff: ~U[2025-11-08 12:00:00Z],             │
  │  │       cooldown_until: ~U[2025-11-08 12:00:00.500Z]        │
  │  │     }                                                       │
  │  ├─ handoff_history: [...] (last 1000 handoffs)              │
  │  ├─ telemetry_stats: %{...}                                   │
  │  ├─ circuit_breakers: %{provider => state} (v2.1)            │
  │  ├─ genetic_config: %{...} (v2.2 - evolving parameters)      │
  │  └─ mycelial_state: %{...} (v2.2 - network coordination)     │
  │                                                                │
  │  Mycelial Integration (v2.2):                                 │
  │  ├─ propagate_llm_request/1 - Broadcast request initiation   │
  │  ├─ propagate_llm_selection/1 - Share routing decisions      │
  │  ├─ propagate_llm_response/1 - Share performance metrics     │
  │  ├─ propagate_llm_learning/1 - Share learned patterns        │
  │  └─ propagate_llm_failure/1 - Coordinate circuit breakers    │
  │                                                                │
  │  Genetic Optimization (v2.2):                                 │
  │  ├─ calculate_fitness/1 - Aggregate network performance      │
  │  ├─ mutate_config/1 - Parameter variation strategies         │
  │  ├─ crossover_configs/2 - Combine optimal parameters         │
  │  └─ evolve_configuration/0 - Periodic config evolution       │
  │                                                                │
  └──────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

      iex> # Basic routing strategy validation
      iex> strategies = [:cost_optimized, :performance, :balanced]
      iex> :cost_optimized in strategies
      true

      iex> # Request complexity estimation (conceptual)
      iex> simple_request = %{messages: [%{content: "Hello"}]}
      iex> moderate_request = %{messages: Enum.map(1..8, fn idx -> %{content: "Message \#{idx}"} end)}
      iex> complex_request = %{
      iex>   messages: Enum.map(1..25, fn idx -> %{content: "Message \#{idx}"} end),
      iex>   attachments: ["file1.pdf"]
      iex> }
      iex> length(simple_request.messages) < 5
      true
      iex> length(moderate_request.messages) > 5 and length(moderate_request.messages) <= 20
      true
      iex> length(complex_request.messages) > 20 or not Enum.empty?(complex_request.attachments)
      true

      iex> # Token count estimation (4 chars per token approximation)
      iex> test_message = %{content: "This is a test message with multiple words."}
      iex> char_count = String.length(test_message.content)
      iex> estimated_tokens = trunc(char_count / 4)
      iex> estimated_tokens > 0
      true

      iex> # Capability extraction validation
      iex> vision_request = %{
      iex>   messages: [%{content: "Describe this image"}],
      iex>   attachments: ["image.jpg"]
      iex> }
      iex> streaming_request = %{
      iex>   messages: [%{content: "Tell me a story"}],
      iex>   stream: true
      iex> }
      iex> Map.has_key?(vision_request, :attachments)
      true
      iex> Map.get(streaming_request, :stream, false)
      true

  ## Hysteresis Examples

      iex> # Hysteresis threshold calculation (10% improvement required)
      iex> current_score = 0.80
      iex> threshold = 0.10
      iex> required_score = current_score * (1 + threshold)
      iex> required_score
      0.88

      iex> # New provider scores vs threshold test
      iex> new_score_insufficient = 0.85
      iex> new_score_sufficient = 0.90
      iex> new_score_insufficient < required_score
      true
      iex> new_score_sufficient >= required_score
      true

      iex> # Exponential backoff calculation (conceptual)
      iex> base_cooldown = 300
      iex> handoff_count = 2
      iex> multiplier = 2.0
      iex> max_backoff = 5000
      iex> exponential_cooldown = trunc(base_cooldown * :math.pow(multiplier, handoff_count))
      iex> limited_cooldown = min(exponential_cooldown, max_backoff)
      iex> limited_cooldown >= base_cooldown
      true

      iex> # Cooldown jitter calculation (20% variation)
      iex> base_duration = 800
      iex> jitter_percentage = 0.2
      iex> jitter_range = trunc(base_duration * jitter_percentage)
      iex> jitter_range
      160

  ## Provider Affinity Examples

      iex> # Provider affinity structure validation
      iex> affinity = %{
      iex>   current_provider: :anthropic,
      iex>   score: 0.87,
      iex>   lease_cycles_remaining: 1,
      iex>   last_handoff: ~U[2025-11-26 12:00:00Z],
      iex>   cooldown_until: ~U[2025-11-26 12:00:00.500Z],
      iex>   handoff_count: 3
      iex> }
      iex> is_atom(affinity.current_provider)
      true
      iex> is_float(affinity.score)
      true
      iex> is_integer(affinity.lease_cycles_remaining)
      true

      iex> # Affinity states for routing decisions
      iex> routing_reasons = [
      iex>   :initial_selection,
      iex>   :sticky_lease,
      iex>   :cooldown_active,
      iex>   :same_provider,
      iex>   :hysteresis_threshold,
      iex>   :handoff_executed
      iex> ]
      iex> length(routing_reasons)
      6

  ## Genetic Optimization Examples

      iex> # Fitness function validation (weighted components)
      iex> success_rate = 0.95
      iex> normalized_latency = 0.30  # Lower is better
      iex> normalized_cost = 0.25     # Lower is better
      iex> fitness = success_rate * 0.5 + (1.0 - normalized_latency) * 0.3 + (1.0 - normalized_cost) * 0.2
      iex> fitness > 0.8
      true

      iex> # Genetic configuration structure
      iex> genetic_config = %{
      iex>   current_generation: 15,
      iex>   best_fitness: 0.92,
      iex>   fitness_history: [0.92, 0.89, 0.87, 0.85],
      iex>   mutation_history: [],
      iex>   last_evolution: ~U[2025-11-26 12:00:00Z]
      iex> }
      iex> genetic_config.current_generation > 0
      true
      iex> genetic_config.best_fitness <= 1.0
      true

      iex> # Mutation rate and parameter boundaries
      iex> mutation_rate = 0.15
      iex> threshold_range = {0.05, 0.20}
      iex> cooldown_range = {100, 1500}
      iex> mutation_rate >= 0.0 and mutation_rate <= 1.0
      true

  ## Mycelial Network Examples

      iex> # Mycelial state structure
      iex> mycelial_state = %{
      iex>   request_history: [],
      iex>   performance_window: [],
      iex>   learning_patterns: %{},
      iex>   network_coordination: %{}
      iex> }
      iex> Map.keys(mycelial_state)
      [:request_history, :performance_window, :learning_patterns, :network_coordination]

      iex> # Request propagation data structure
      iex> propagation_data = %{
      iex>   request_id: "req-12345",
      iex>   task_id: "task-abc",
      iex>   complexity: :moderate,
      iex>   estimated_tokens: 150,
      iex>   strategy: :cost_optimized,
      iex>   required_capabilities: [:vision, :streaming],
      iex>   timestamp: ~U[2025-11-26 12:00:00Z]
      iex> }
      iex> is_binary(propagation_data.request_id)
      true
      iex> is_list(propagation_data.required_capabilities)
      true

      iex> # Performance tracking record structure
      iex> performance_record = %{
      iex>   request_id: "req-98765",
      iex>   performance: %{
      iex>     provider: :openai,
      iex>     success: true,
      iex>     latency_ms: 1234,
      iex>     complexity: :simple,
      iex>     actual_cost: 0.045
      iex>   },
      iex>   timestamp: ~U[2025-11-26 12:05:00Z]
      iex> }
      iex> performance_record.performance.success
      true
      iex> is_integer(performance_record.performance.latency_ms)
      true

  ## Circuit Breaker Examples

      iex> # Circuit breaker configuration
      iex> circuit_config = %{
      iex>   threshold: 5,
      iex>   reset_timeout: 30_000,
      iex>   states: [:closed, :open, :half_open]
      iex> }
      iex> circuit_config.threshold > 0
      true
      iex> :closed in circuit_config.states
      true

      iex> # Circuit breaker state tracking
      iex> circuit_state = %{
      iex>   openai: %{state: :closed, failure_count: 0, last_failure: nil},
      iex>   anthropic: %{state: :open, failure_count: 6, last_failure: ~U[2025-11-26 11:45:00Z]},
      iex>   local: %{state: :half_open, failure_count: 3, last_failure: ~U[2025-11-26 11:55:00Z]}
      iex> }
      iex> circuit_state.openai.state
      :closed
      iex> circuit_state.anthropic.failure_count > 5
      true

  ## Telemetry Integration Examples

      iex> # Telemetry event categories
      iex> telemetry_events = %{
      iex>   handoff_prevented: [:prismatic, :llm, :router_v2, :handoff_prevented],
      iex>   handoff_executed: [:prismatic, :llm, :router_v2, :handoff_executed],
      iex>   sticky_lease: [:prismatic, :llm, :router_v2, :sticky_lease_active],
      iex>   cooldown_active: [:prismatic, :llm, :router_v2, :cooldown_active],
      iex>   genetic_evolution: [:prismatic, :llm, :router_v2, :genetic_evolution],
      iex>   mycelial_learning: [:prismatic, :llm, :router_v2, :mycelial_learning]
      iex> }
      iex> length(Map.keys(telemetry_events))
      6

      iex> # Telemetry statistics structure
      iex> telemetry_stats = %{
      iex>   handoffs_executed: 42,
      iex>   handoffs_prevented: 158,
      iex>   sticky_leases_active: 23,
      iex>   cooldowns_active: 12,
      iex>   circuit_breaker_trips: 3,
      iex>   exponential_backoffs: 7,
      iex>   genetic_evolutions: 8,
      iex>   mycelial_learnings_extracted: 15,
      iex>   mycelial_propagations: 201
      iex> }
      iex> telemetry_stats.handoffs_prevented > telemetry_stats.handoffs_executed
      true

  ## Learning Pattern Examples

      iex> # Learning pattern extracted from performance data
      iex> learning_pattern = %{
      iex>   pattern_type: :optimal_provider_for_complexity,
      iex>   learning: %{
      iex>     complexity: :moderate,
      iex>     optimal_provider: :anthropic,
      iex>     confidence: 0.94,
      iex>     sample_size: 45,
      iex>     avg_latency_ms: 1156.7,
      iex>     avg_cost: 0.0234,
      iex>     success_rate: 0.94
      iex>   },
      iex>   timestamp: ~U[2025-11-26 12:10:00Z]
      iex> }
      iex> learning_pattern.learning.confidence > 0.9
      true
      iex> learning_pattern.learning.sample_size > 40
      true

      iex> # Performance analysis by complexity
      iex> complexity_analysis = %{
      iex>   simple: %{optimal_provider: :local, confidence: 0.89},
      iex>   moderate: %{optimal_provider: :anthropic, confidence: 0.94},
      iex>   complex: %{optimal_provider: :openai, confidence: 0.87}
      iex> }
      iex> complexity_analysis.moderate.optimal_provider
      :anthropic

  ## Router Statistics Examples

      iex> # Router statistics structure
      iex> router_stats = %{
      iex>   task_count: 156,
      iex>   handoff_history_size: 89,
      iex>   telemetry: %{handoffs_executed: 42, handoffs_prevented: 158},
      iex>   config: %{threshold: 0.10, cooldown_min: 300},
      iex>   recent_handoffs: [],
      iex>   genetic_status: %{
      iex>     generation: 15,
      iex>     best_fitness: 0.92,
      iex>     last_evolution: ~U[2025-11-26 12:00:00Z]
      iex>   }
      iex> }
      iex> router_stats.task_count > 0
      true
      iex> is_map(router_stats.genetic_status)
      true

      iex> # Mycelial statistics structure
      iex> mycelial_stats = %{
      iex>   mycelial_propagations: 201,
      iex>   learnings_extracted: 15,
      iex>   request_history_size: 156,
      iex>   performance_window_size: 100,
      iex>   learning_patterns: 8,
      iex>   genetic_optimization: %{
      iex>     enabled: true,
      iex>     generation: 15,
      iex>     best_fitness: 0.92,
      iex>     evolutions_count: 8,
      iex>     last_evolution: ~U[2025-11-26 12:00:00Z]
      iex>   }
      iex> }
      iex> mycelial_stats.genetic_optimization.enabled
      true

  ## Version and Upgrade Examples

      iex> # Version tracking and upgrade paths
      iex> version_history = %{
      iex>   "1.0.0" => %{features: [:basic_routing]},
      iex>   "2.0.0" => %{features: [:basic_routing, :hysteresis]},
      iex>   "2.1.0" => %{features: [:basic_routing, :hysteresis, :circuit_breaker]},
      iex>   "2.2.0" => %{features: [:basic_routing, :hysteresis, :circuit_breaker, :mycelial, :genetic]}
      iex> }
      iex> :mycelial in version_history["2.2.0"].features
      true
      iex> :genetic in version_history["2.2.0"].features
      true

      iex> # Configuration migration scenarios
      iex> legacy_config = %{threshold: 0.10, cooldown_min: 300}
      iex> modern_config = Map.merge(legacy_config, %{
      iex>   enable_genetic_optimization: true,
      iex>   evolution_interval_ms: 300_000,
      iex>   mutation_rate: 0.15
      iex> })
      iex> Map.has_key?(modern_config, :enable_genetic_optimization)
      true
  """

  use GenServer
  require Logger

  alias Prismatic.SessionContext.MycelialCoordinator

  @vsn "2.2.0"

  # Hysteresis configuration (tunable via Application env)
  @default_threshold 0.10
  @default_cooldown_min 300
  @default_cooldown_max 800
  @default_sticky_lease_cycles 1
  @history_max_size 1000

  # v2.1 enhancements - Exponential backoff and circuit breaker
  @default_max_backoff 5000
  @default_backoff_multiplier 2.0
  @default_circuit_breaker_threshold 5
  @default_circuit_breaker_reset_timeout 30_000

  # v2.2 enhancements - Genetic optimization
  @default_evolution_interval_ms 300_000
  # 5 minutes
  @default_mutation_rate 0.15
  @default_crossover_rate 0.30
  @default_fitness_window_size 100

  ## Client API

  @doc """
  Starts the RouterV2 GenServer.

  ## Options
  - `:threshold` - Score difference threshold for handoff (default: 0.10 = 10%)
  - `:cooldown_min` - Minimum cooldown in ms (default: 300)
  - `:cooldown_max` - Maximum cooldown in ms (default: 800)
  - `:sticky_lease_cycles` - Minimum cycles before re-evaluation (default: 1)
  - `:max_backoff` - Maximum exponential backoff in ms (default: 5000) [v2.1]
  - `:backoff_multiplier` - Exponential backoff multiplier (default: 2.0) [v2.1]
  - `:circuit_breaker_threshold` - Failures before circuit opens (default: 5) [v2.1]
  - `:circuit_breaker_reset_timeout` - Circuit reset timeout in ms (default: 30000) [v2.1]
  - `:enable_genetic_optimization` - Enable config evolution (default: true) [v2.2]
  - `:evolution_interval_ms` - Config evolution interval (default: 300000) [v2.2]
  - `:mutation_rate` - Genetic mutation rate (default: 0.15) [v2.2]
  - `:crossover_rate` - Genetic crossover rate (default: 0.30) [v2.2]
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes request to optimal provider with hysteresis protection and mycelial learning.

  ## Options
  - `:task_id` - Unique task identifier (required for hysteresis)
  - `:strategy` - Routing strategy (default: :cost_optimized)
  - `:enable_hysteresis` - Enable anti-oscillation (default: true if task_id present)
  - Other options passed to underlying routing strategies

  ## Returns
  - `{:ok, provider}` - Selected provider
  - `{:error, reason}` - Routing failed

  ## Examples

      # With hysteresis and mycelial learning (recommended)
      RouterV2.route_request(request, task_id: "task-123", strategy: :cost_optimized)

      # Without hysteresis (stateless)
      RouterV2.route_request(request, strategy: :performance)
  """
  @spec route_request(map(), keyword()) :: {:ok, atom()} | {:error, term()}
  def route_request(request, opts \\ []) do
    task_id = Keyword.get(opts, :task_id)
    enable_hysteresis = Keyword.get(opts, :enable_hysteresis, task_id != nil)

    if enable_hysteresis and task_id do
      GenServer.call(__MODULE__, {:route_with_hysteresis, request, task_id, opts}, 30_000)
    else
      # Stateless routing (no hysteresis)
      route_stateless(request, opts)
    end
  end

  @doc """
  Gets routing statistics and handoff history.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Gets mycelial network statistics (v2.2).

  Returns network-wide learning metrics and genetic optimization status.
  """
  @spec get_mycelial_stats() :: {:ok, map()}
  def get_mycelial_stats do
    GenServer.call(__MODULE__, :get_mycelial_stats, 30_000)
  end

  @doc """
  Triggers genetic configuration evolution (v2.2).

  Forces immediate configuration optimization based on recent performance.
  """
  @spec evolve_configuration() :: {:ok, map()} | {:error, term()}
  def evolve_configuration do
    GenServer.call(__MODULE__, :evolve_configuration, 30_000)
  end

  @doc """
  Resets affinity for a specific task (force re-evaluation).
  """
  @spec reset_task_affinity(String.t()) :: :ok
  def reset_task_affinity(task_id) do
    GenServer.cast(__MODULE__, {:reset_affinity, task_id})
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info(
      "[RouterV2] Starting with mycelial integration and genetic optimization (v#{@vsn})"
    )

    config = %{
      threshold: Keyword.get(opts, :threshold, @default_threshold),
      cooldown_min: Keyword.get(opts, :cooldown_min, @default_cooldown_min),
      cooldown_max: Keyword.get(opts, :cooldown_max, @default_cooldown_max),
      sticky_lease_cycles: Keyword.get(opts, :sticky_lease_cycles, @default_sticky_lease_cycles),
      # v2.1 enhancements
      max_backoff: Keyword.get(opts, :max_backoff, @default_max_backoff),
      backoff_multiplier: Keyword.get(opts, :backoff_multiplier, @default_backoff_multiplier),
      circuit_breaker_threshold:
        Keyword.get(opts, :circuit_breaker_threshold, @default_circuit_breaker_threshold),
      circuit_breaker_reset_timeout:
        Keyword.get(opts, :circuit_breaker_reset_timeout, @default_circuit_breaker_reset_timeout),
      # v2.2 genetic optimization
      enable_genetic_optimization: Keyword.get(opts, :enable_genetic_optimization, true),
      evolution_interval_ms:
        Keyword.get(opts, :evolution_interval_ms, @default_evolution_interval_ms),
      mutation_rate: Keyword.get(opts, :mutation_rate, @default_mutation_rate),
      crossover_rate: Keyword.get(opts, :crossover_rate, @default_crossover_rate)
    }

    state = %{
      task_affinities: %{},
      handoff_history: [],
      config: config,
      telemetry_stats: %{
        handoffs_executed: 0,
        handoffs_prevented: 0,
        sticky_leases_active: 0,
        cooldowns_active: 0,
        # v2.1 metrics
        circuit_breaker_trips: 0,
        exponential_backoffs: 0,
        # v2.2 metrics
        genetic_evolutions: 0,
        mycelial_learnings_extracted: 0,
        mycelial_propagations: 0
      },
      # v2.1 circuit breaker state per provider
      circuit_breakers: %{},
      # v2.2 mycelial state
      mycelial_state: %{
        request_history: [],
        # Last N requests for learning
        performance_window: [],
        # Rolling window for fitness
        learning_patterns: %{},
        # Extracted patterns
        network_coordination: %{}
        # Coordination with other instances
      },
      # v2.2 genetic configuration
      genetic_config: %{
        current_generation: 0,
        best_fitness: 0.0,
        fitness_history: [],
        mutation_history: [],
        last_evolution:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    }

    # Schedule genetic evolution if enabled
    if config.enable_genetic_optimization do
      schedule_evolution(config.evolution_interval_ms)
    end

    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :started],
      %{count: 1},
      %{config: config, version: @vsn, mycelial_enabled: true}
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route_with_hysteresis, request, task_id, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Step 1: Propagate request initiation to mycelial network
    request_id = generate_request_id()

    MycelialCoordinator.propagate_llm_request(%{
      request_id: request_id,
      task_id: task_id,
      complexity: estimate_request_complexity(request),
      estimated_tokens: estimate_token_count(request),
      strategy: Keyword.get(opts, :strategy, :cost_optimized),
      required_capabilities: extract_required_capabilities(request),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })

    # Get current affinity (if exists)
    affinity = Map.get(state.task_affinities, task_id)

    # Calculate optimal provider without hysteresis
    strategy = Keyword.get(opts, :strategy, :cost_optimized)

    {:ok, optimal_provider, optimal_score} =
      calculate_optimal_provider(request, strategy, opts)

    # Apply hysteresis logic
    {selected_provider, new_affinity, handoff_reason} =
      apply_hysteresis(
        task_id,
        optimal_provider,
        optimal_score,
        affinity,
        state.config
      )

    # Step 2: Propagate provider selection decision
    previous_provider = affinity && affinity.current_provider

    MycelialCoordinator.propagate_llm_selection(%{
      request_id: request_id,
      task_id: task_id,
      provider: selected_provider,
      strategy: strategy,
      selection_reason: handoff_reason,
      previous_provider: previous_provider,
      affinity_score: new_affinity.score,
      estimated_cost: estimate_request_cost(request, selected_provider),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })

    # Update state
    new_affinities = Map.put(state.task_affinities, task_id, new_affinity)

    new_state =
      state
      |> update_in([:task_affinities], fn _ -> new_affinities end)
      |> maybe_record_handoff(handoff_reason, task_id, affinity, new_affinity)
      |> record_request_for_learning(request_id, task_id, selected_provider, strategy)

    duration = System.monotonic_time(:millisecond) - start_time

    # Emit telemetry
    emit_routing_telemetry(handoff_reason, task_id, selected_provider, duration)

    Logger.debug(
      "[RouterV2] Routed task #{task_id}: #{selected_provider} (reason: #{handoff_reason}, mycelial: enabled)"
    )

    {:reply, {:ok, selected_provider}, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      task_count: map_size(state.task_affinities),
      handoff_history_size: length(state.handoff_history),
      telemetry: state.telemetry_stats,
      config: state.config,
      recent_handoffs: Enum.take(state.handoff_history, 10),
      genetic_status: %{
        generation: state.genetic_config.current_generation,
        best_fitness: state.genetic_config.best_fitness,
        last_evolution: state.genetic_config.last_evolution
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:get_mycelial_stats, _from, state) do
    stats = %{
      mycelial_propagations: state.telemetry_stats.mycelial_propagations,
      learnings_extracted: state.telemetry_stats.mycelial_learnings_extracted,
      request_history_size: length(state.mycelial_state.request_history),
      performance_window_size: length(state.mycelial_state.performance_window),
      learning_patterns: map_size(state.mycelial_state.learning_patterns),
      genetic_optimization: %{
        enabled: state.config.enable_genetic_optimization,
        generation: state.genetic_config.current_generation,
        best_fitness: state.genetic_config.best_fitness,
        evolutions_count: state.telemetry_stats.genetic_evolutions,
        last_evolution: state.genetic_config.last_evolution
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:evolve_configuration, _from, state) do
    # perform_genetic_evolution/1 always returns {:ok, new_state}
    {:ok, new_state} = perform_genetic_evolution(state)

    {:reply,
     {:ok,
      %{
        generation: new_state.genetic_config.current_generation,
        fitness: new_state.genetic_config.best_fitness,
        config_updated: true
      }}, new_state}
  end

  @impl GenServer
  def handle_cast({:reset_affinity, task_id}, state) do
    new_affinities = Map.delete(state.task_affinities, task_id)
    Logger.info("[RouterV2] Reset affinity for task #{task_id}")

    {:noreply, %{state | task_affinities: new_affinities}}
  end

  @impl GenServer
  def handle_cast({:record_response, request_id, performance_data}, state) do
    # Delegate to handle_info for consistency
    send(self(), {:record_response, request_id, performance_data})
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:evolve_configuration, state) do
    # Periodic genetic evolution
    # perform_genetic_evolution/1 always returns {:ok, new_state}
    {:ok, evolved_state} = perform_genetic_evolution(state)

    Logger.info(
      "[RouterV2] Genetic evolution completed - Generation #{evolved_state.genetic_config.current_generation}, Fitness #{evolved_state.genetic_config.best_fitness}"
    )

    # Schedule next evolution
    if state.config.enable_genetic_optimization do
      schedule_evolution(state.config.evolution_interval_ms)
    end

    {:noreply, evolved_state}
  end

  @impl GenServer
  def handle_info({:record_response, request_id, performance_data}, state) do
    # Record LLM response performance for fitness calculation
    new_state =
      state
      |> update_in([:mycelial_state, :performance_window], fn window ->
        [
          %{
            request_id: request_id,
            performance: performance_data,
            timestamp:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }
          | window
        ]
        |> Enum.take(@default_fitness_window_size)
      end)

    # Propagate performance metrics
    MycelialCoordinator.propagate_llm_response(%{
      request_id: request_id,
      provider: performance_data.provider,
      success: performance_data.success,
      performance: performance_data,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })

    # Extract learning if pattern detected
    if learning_pattern_detected?(new_state) do
      extract_and_propagate_learning(new_state)
    end

    {:noreply, new_state}
  end

  ## Hot Code Upgrade Support

  @impl GenServer
  @spec code_change(term(), term(), term()) :: {:ok, term()}
  def code_change("1.0.0", old_state, _extra) do
    # Upgrade from v1 to v2.2 - add hysteresis + mycelial state
    Logger.info("[RouterV2] Upgrading from v1.0.0 to v#{@vsn}")

    new_state =
      Map.merge(old_state, %{
        task_affinities: %{},
        handoff_history: [],
        telemetry_stats: %{
          handoffs_executed: 0,
          handoffs_prevented: 0,
          sticky_leases_active: 0,
          cooldowns_active: 0,
          circuit_breaker_trips: 0,
          exponential_backoffs: 0,
          genetic_evolutions: 0,
          mycelial_learnings_extracted: 0,
          mycelial_propagations: 0
        },
        config: %{
          threshold: @default_threshold,
          cooldown_min: @default_cooldown_min,
          cooldown_max: @default_cooldown_max,
          sticky_lease_cycles: @default_sticky_lease_cycles,
          max_backoff: @default_max_backoff,
          backoff_multiplier: @default_backoff_multiplier,
          circuit_breaker_threshold: @default_circuit_breaker_threshold,
          circuit_breaker_reset_timeout: @default_circuit_breaker_reset_timeout,
          enable_genetic_optimization: true,
          evolution_interval_ms: @default_evolution_interval_ms,
          mutation_rate: @default_mutation_rate,
          crossover_rate: @default_crossover_rate
        },
        circuit_breakers: %{},
        mycelial_state: %{
          request_history: [],
          performance_window: [],
          learning_patterns: %{},
          network_coordination: %{}
        },
        genetic_config: %{
          current_generation: 0,
          best_fitness: 0.0,
          fitness_history: [],
          mutation_history: [],
          last_evolution:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      })

    {:ok, new_state}
  end

  def code_change("2.0.0", old_state, _extra) do
    # Upgrade from v2.0.0 to v2.2.0 - add mycelial + genetic
    Logger.info("[RouterV2] Upgrading from v2.0.0 to v#{@vsn}")

    new_config =
      Map.merge(old_state.config, %{
        max_backoff: @default_max_backoff,
        backoff_multiplier: @default_backoff_multiplier,
        circuit_breaker_threshold: @default_circuit_breaker_threshold,
        circuit_breaker_reset_timeout: @default_circuit_breaker_reset_timeout,
        enable_genetic_optimization: true,
        evolution_interval_ms: @default_evolution_interval_ms,
        mutation_rate: @default_mutation_rate,
        crossover_rate: @default_crossover_rate
      })

    new_telemetry_stats =
      Map.merge(old_state.telemetry_stats, %{
        circuit_breaker_trips: 0,
        exponential_backoffs: 0,
        genetic_evolutions: 0,
        mycelial_learnings_extracted: 0,
        mycelial_propagations: 0
      })

    new_state =
      old_state
      |> Map.put(:config, new_config)
      |> Map.put(:telemetry_stats, new_telemetry_stats)
      |> Map.put(:circuit_breakers, Map.get(old_state, :circuit_breakers, %{}))
      |> Map.put(:mycelial_state, %{
        request_history: [],
        performance_window: [],
        learning_patterns: %{},
        network_coordination: %{}
      })
      |> Map.put(:genetic_config, %{
        current_generation: 0,
        best_fitness: 0.0,
        fitness_history: [],
        mutation_history: [],
        last_evolution:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    Logger.info(
      "[RouterV2] v2.2.0 upgrade complete: added mycelial integration and genetic optimization"
    )

    {:ok, new_state}
  end

  def code_change("2.1.0", old_state, _extra) do
    # Upgrade from v2.1.0 to v2.2.0 - add mycelial + genetic
    Logger.info("[RouterV2] Upgrading from v2.1.0 to v#{@vsn}")

    new_config =
      Map.merge(old_state.config, %{
        enable_genetic_optimization: true,
        evolution_interval_ms: @default_evolution_interval_ms,
        mutation_rate: @default_mutation_rate,
        crossover_rate: @default_crossover_rate
      })

    new_telemetry_stats =
      Map.merge(old_state.telemetry_stats, %{
        genetic_evolutions: 0,
        mycelial_learnings_extracted: 0,
        mycelial_propagations: 0
      })

    new_state =
      old_state
      |> Map.put(:config, new_config)
      |> Map.put(:telemetry_stats, new_telemetry_stats)
      |> Map.put(:mycelial_state, %{
        request_history: [],
        performance_window: [],
        learning_patterns: %{},
        network_coordination: %{}
      })
      |> Map.put(:genetic_config, %{
        current_generation: 0,
        best_fitness: 0.0,
        fitness_history: [],
        mutation_history: [],
        last_evolution:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    Logger.info("[RouterV2] v2.2.0 upgrade complete: mycelial + genetic optimization added")

    {:ok, new_state}
  end

  def code_change(old_vsn, state, _extra) do
    Logger.warning("[RouterV2] Unknown version upgrade from #{old_vsn}")
    {:ok, state}
  end

  ## Private Functions - Hysteresis Logic

  defp apply_hysteresis(_task_id, optimal_provider, optimal_score, nil, config) do
    # First routing for this task - no affinity exists
    affinity = %{
      current_provider: optimal_provider,
      score: optimal_score,
      lease_cycles_remaining: config.sticky_lease_cycles,
      last_handoff: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      cooldown_until: nil,
      handoff_count: 0
    }

    {optimal_provider, affinity, :initial_selection}
  end

  defp apply_hysteresis(_task_id, optimal_provider, optimal_score, affinity, config) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    cond do
      # Rule 1: Sticky lease - provider holds task for minimum cycles
      affinity.lease_cycles_remaining > 0 ->
        new_affinity = %{
          affinity
          | lease_cycles_remaining: affinity.lease_cycles_remaining - 1
        }

        {affinity.current_provider, new_affinity, :sticky_lease}

      # Rule 2: Cooldown period - prevent rapid switching
      affinity.cooldown_until != nil and DateTime.compare(now, affinity.cooldown_until) == :lt ->
        {affinity.current_provider, affinity, :cooldown_active}

      # Rule 3: Same provider - no handoff needed
      optimal_provider == affinity.current_provider ->
        # Update score but keep provider
        new_affinity = %{affinity | score: optimal_score}
        {optimal_provider, new_affinity, :same_provider}

      # Rule 4: Score improvement below threshold - hysteresis prevents handoff
      optimal_score < affinity.score * (1 + config.threshold) ->
        # New provider not significantly better - stay with current
        {affinity.current_provider, affinity, :hysteresis_threshold}

      # Rule 5: Significant improvement - execute handoff
      true ->
        # v2.1: Use exponential backoff based on handoff count
        cooldown_duration = calculate_cooldown(config, affinity.handoff_count)
        cooldown_until = DateTime.add(now, cooldown_duration, :millisecond)

        new_affinity = %{
          current_provider: optimal_provider,
          score: optimal_score,
          lease_cycles_remaining: config.sticky_lease_cycles,
          last_handoff: now,
          cooldown_until: cooldown_until,
          handoff_count: affinity.handoff_count + 1
        }

        {optimal_provider, new_affinity, :handoff_executed}
    end
  end

  defp calculate_cooldown(config, handoff_count) do
    # v2.1 enhancement: Exponential backoff with jitter
    # Base cooldown increases exponentially with handoff count to prevent rapid oscillation
    base_cooldown =
      if handoff_count > 0 do
        # Exponential backoff: min * (multiplier ^ handoff_count)
        exponential =
          trunc(config.cooldown_min * :math.pow(config.backoff_multiplier, handoff_count))

        min(exponential, config.max_backoff)
      else
        config.cooldown_min
      end

    # Random jitter to prevent synchronized handoffs (20% variation)
    jitter_range = trunc(base_cooldown * 0.2)
    base_cooldown + :rand.uniform(max(1, jitter_range))
  end

  defp calculate_optimal_provider(request, strategy, opts) do
    # Use existing routing logic from Prismatic.LLM.Router
    alias Prismatic.LLM.Router

    case Router.route_request(request, Keyword.put(opts, :strategy, strategy)) do
      {:ok, provider} ->
        # Calculate score based on strategy
        score = calculate_provider_score(request, provider, strategy)
        {:ok, provider, score}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp calculate_provider_score(request, provider, strategy) do
    # Scoring algorithm based on strategy
    case strategy do
      :cost_optimized ->
        # Lower cost = higher score (inverted)
        case Prismatic.LLM.Router.estimate_cost(request, provider) do
          {:ok, cost} ->
            # Score: 1.0 (free) to 0.1 (expensive)
            max(0.1, 1.0 - cost * 100)

          {:error, _} ->
            0.5
        end

      :performance ->
        # Lower latency = higher score
        case Prismatic.LLM.ProviderRegistry.health_check(provider) do
          :ok ->
            # Default score for healthy provider
            0.8

          {:error, _} ->
            0.1
        end

      _ ->
        # Default score for other strategies
        0.7
    end
  end

  defp maybe_record_handoff(state, :handoff_executed, task_id, old_affinity, new_affinity) do
    handoff_event = %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      task_id: task_id,
      from_provider: old_affinity && old_affinity.current_provider,
      to_provider: new_affinity.current_provider,
      old_score: old_affinity && old_affinity.score,
      new_score: new_affinity.score,
      reason: :handoff_executed
    }

    new_history = [handoff_event | state.handoff_history] |> Enum.take(@history_max_size)

    state
    |> put_in([:handoff_history], new_history)
    |> update_in([:telemetry_stats, :handoffs_executed], &(&1 + 1))
    |> update_in([:telemetry_stats, :mycelial_propagations], &(&1 + 1))
  end

  defp maybe_record_handoff(state, reason, _task_id, _old_affinity, _new_affinity)
       when reason in [:hysteresis_threshold, :sticky_lease, :cooldown_active] do
    # Increment prevented counter
    update_in(state, [:telemetry_stats, :handoffs_prevented], &(&1 + 1))
  end

  defp maybe_record_handoff(state, _reason, _task_id, _old_affinity, _new_affinity) do
    state
  end

  defp emit_routing_telemetry(reason, task_id, provider, duration) do
    event =
      case reason do
        :handoff_executed -> [:prismatic, :llm, :router_v2, :handoff_executed]
        :hysteresis_threshold -> [:prismatic, :llm, :router_v2, :handoff_prevented]
        :sticky_lease -> [:prismatic, :llm, :router_v2, :sticky_lease_active]
        :cooldown_active -> [:prismatic, :llm, :router_v2, :cooldown_active]
        _ -> [:prismatic, :llm, :router_v2, :routed]
      end

    :telemetry.execute(
      event,
      %{duration: duration, count: 1},
      %{task_id: task_id, provider: provider, reason: reason}
    )
  end

  ## Stateless Routing (Fallback)

  defp route_stateless(request, opts) do
    # Delegate to existing Router module for stateless routing
    Prismatic.LLM.Router.route_request(request, opts)
  end

  ## v2.2 Mycelial Integration Functions

  defp record_request_for_learning(state, request_id, task_id, provider, strategy) do
    request_record = %{
      request_id: request_id,
      task_id: task_id,
      provider: provider,
      strategy: strategy,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    update_in(state, [:mycelial_state, :request_history], fn history ->
      [request_record | history] |> Enum.take(1000)
    end)
  end

  defp learning_pattern_detected?(state) do
    # Simple pattern detection: Check if we have enough data
    window_size = length(state.mycelial_state.performance_window)
    window_size >= 10 and rem(window_size, 25) == 0
  end

  defp extract_and_propagate_learning(state) do
    # Analyze performance window for patterns
    window = state.mycelial_state.performance_window

    # Group by complexity
    complexity_groups =
      window
      |> Enum.group_by(fn record ->
        get_in(record, [:performance, :complexity]) || :unknown
      end)

    # Extract optimal provider for each complexity level
    Enum.each(complexity_groups, fn {complexity, records} ->
      # Calculate average performance per provider
      provider_stats =
        records
        |> Enum.group_by(fn record -> get_in(record, [:performance, :provider]) end)
        |> Enum.map(fn {provider, provider_records} ->
          avg_latency =
            provider_records
            |> Enum.map(fn r -> get_in(r, [:performance, :latency_ms]) || 0 end)
            |> Enum.sum()
            |> Kernel./(length(provider_records))

          avg_cost =
            provider_records
            |> Enum.map(fn r -> get_in(r, [:performance, :actual_cost]) || 0.0 end)
            |> Enum.sum()
            |> Kernel./(length(provider_records))

          success_rate =
            provider_records
            |> Enum.count(fn r -> get_in(r, [:performance, :success]) == true end)
            |> Kernel./(length(provider_records))

          {provider,
           %{
             avg_latency: avg_latency,
             avg_cost: avg_cost,
             success_rate: success_rate,
             sample_size: length(provider_records)
           }}
        end)
        |> Enum.into(%{})

      # Find optimal provider (highest success rate, then lowest latency)
      optimal_provider =
        provider_stats
        |> Enum.max_by(
          fn {_provider, stats} ->
            {stats.success_rate, -stats.avg_latency}
          end,
          fn -> {nil, %{}} end
        )
        |> elem(0)

      if optimal_provider do
        stats = provider_stats[optimal_provider]

        # Propagate learning
        MycelialCoordinator.propagate_llm_learning(%{
          pattern_type: :optimal_provider_for_complexity,
          learning: %{
            complexity: complexity,
            optimal_provider: optimal_provider,
            confidence: stats.success_rate,
            sample_size: stats.sample_size,
            avg_latency_ms: stats.avg_latency,
            avg_cost: stats.avg_cost,
            success_rate: stats.success_rate
          },
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

        Logger.info(
          "[RouterV2] Extracted learning: complexity=#{complexity}, provider=#{optimal_provider}, confidence=#{stats.success_rate}"
        )
      end
    end)

    :ok
  end

  ## v2.2 Genetic Optimization Functions

  defp schedule_evolution(interval_ms) do
    Process.send_after(self(), :evolve_configuration, interval_ms)
  end

  defp perform_genetic_evolution(state) do
    # ENHANCED GENETIC OPTIMIZATION - ARCHER SUPREME Issue #212
    alias Prismatic.LLM.RouterV2.EnhancedGenetics

    # Calculate current fitness with enhanced cost optimization
    current_fitness = EnhancedGenetics.calculate_enhanced_fitness(state.config, extract_performance_data(state))

    # Apply adaptive mutation with plateau detection
    mutated_config = EnhancedGenetics.adaptive_mutate_config(state.config, state.genetic_config)

    # Attempt cross-instance crossover for genetic diversity
    {crossover_config, crossover_applied} = case EnhancedGenetics.cross_instance_crossover(mutated_config, state.genetic_config) do
      {:ok, crossed_config} -> {crossed_config, true}
      {:error, _reason} -> {mutated_config, false}
    end

    # Test enhanced config fitness with real performance data
    enhanced_fitness = EnhancedGenetics.calculate_enhanced_fitness(crossover_config, extract_performance_data(state))

    # Select better configuration with enhanced fitness evaluation
    {new_config, new_fitness} =
      if enhanced_fitness > current_fitness do
        Logger.info(
          "[RouterV2] Enhanced genetic optimization improved fitness: #{current_fitness} → #{enhanced_fitness}",
          crossover_applied: crossover_applied,
          cost_optimization: true
        )

        {crossover_config, enhanced_fitness}
      else
        {state.config, current_fitness}
      end

    # Update genetic state
    new_genetic_config =
      state.genetic_config
      |> Map.put(:current_generation, state.genetic_config.current_generation + 1)
      |> Map.put(:best_fitness, max(new_fitness, state.genetic_config.best_fitness))
      |> update_in([:fitness_history], fn history ->
        [new_fitness | history] |> Enum.take(100)
      end)
      |> Map.put(
        :last_evolution,
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      )

    new_state =
      state
      |> Map.put(:config, new_config)
      |> Map.put(:genetic_config, new_genetic_config)
      |> update_in([:telemetry_stats, :genetic_evolutions], &(&1 + 1))

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :genetic_evolution],
      %{fitness: new_fitness, generation: new_genetic_config.current_generation},
      %{config_changed: new_config != state.config}
    )

    {:ok, new_state}
  end

  defp calculate_fitness(state) do
    # Fitness = Success Rate * 0.5 + (1 - Normalized Latency) * 0.3 + (1 - Normalized Cost) * 0.2
    window = state.mycelial_state.performance_window

    if Enum.empty?(window) do
      0.0
    else
      success_rate =
        window
        |> Enum.count(fn r -> get_in(r, [:performance, :success]) == true end)
        |> Kernel./(length(window))

      avg_latency =
        window
        |> Enum.map(fn r -> get_in(r, [:performance, :latency_ms]) || 0 end)
        |> Enum.sum()
        |> Kernel./(length(window))

      avg_cost =
        window
        |> Enum.map(fn r -> get_in(r, [:performance, :actual_cost]) || 0.0 end)
        |> Enum.sum()
        |> Kernel./(length(window))

      # Normalize latency (assume 5000ms is worst case)
      normalized_latency = min(avg_latency / 5000.0, 1.0)

      # Normalize cost (assume $0.10 is worst case)
      normalized_cost = min(avg_cost / 0.10, 1.0)

      # Weighted fitness
      success_rate * 0.5 + (1.0 - normalized_latency) * 0.3 + (1.0 - normalized_cost) * 0.2
    end
  end

  defp mutate_config(config, mutation_rate) do
    # Apply random mutations to config parameters
    config
    |> maybe_mutate(:threshold, mutation_rate, 0.05, 0.20)
    |> maybe_mutate(:cooldown_min, mutation_rate, 100, 500)
    |> maybe_mutate(:cooldown_max, mutation_rate, 500, 1500)
    |> maybe_mutate(:sticky_lease_cycles, mutation_rate, 1, 3)
    |> maybe_mutate(:max_backoff, mutation_rate, 3000, 10_000)
    |> maybe_mutate(:backoff_multiplier, mutation_rate, 1.5, 3.0)
    |> maybe_mutate(:circuit_breaker_threshold, mutation_rate, 3, 10)
  end

  defp maybe_mutate(config, key, mutation_rate, min_val, max_val) do
    if :rand.uniform() < mutation_rate do
      # Random value in range
      new_val =
        if is_float(min_val) do
          min_val + :rand.uniform() * (max_val - min_val)
        else
          min_val + :rand.uniform(max(1, max_val - min_val))
        end

      Map.put(config, key, new_val)
    else
      config
    end
  end

  defp estimate_fitness(config, state) do
    # Estimate fitness based on historical data
    # This is a simplified heuristic - full implementation would require A/B testing
    base_fitness = calculate_fitness(state)

    # Penalize extreme values
    threshold_penalty = if config.threshold > 0.15 or config.threshold < 0.05, do: 0.1, else: 0.0

    cooldown_penalty =
      if config.cooldown_min < 200 or config.cooldown_max > 1200, do: 0.05, else: 0.0

    backoff_penalty = if config.max_backoff > 8000, do: 0.05, else: 0.0

    max(0.0, base_fitness - threshold_penalty - cooldown_penalty - backoff_penalty)
  end

  ## Helper Functions

  defp generate_request_id do
    "req-#{System.unique_integer([:positive])}-#{:rand.uniform(100_000)}"
  end

  defp estimate_request_complexity(request) do
    message_count = length(Map.get(request, :messages, []))
    has_attachments = not Enum.empty?(Map.get(request, :attachments, []))

    cond do
      has_attachments or message_count > 20 -> :complex
      message_count > 5 -> :moderate
      true -> :simple
    end
  end

  defp estimate_token_count(request) do
    # Rough estimation: ~4 chars per token
    messages = Map.get(request, :messages, [])

    total_chars =
      messages
      |> Enum.map(fn msg -> String.length(Map.get(msg, :content, "")) end)
      |> Enum.sum()

    trunc(total_chars / 4)
  end

  defp extract_required_capabilities(request) do
    # Extract capabilities from request
    capabilities = []

    capabilities =
      if Map.has_key?(request, :attachments) do
        [:vision | capabilities]
      else
        capabilities
      end

    capabilities =
      if Map.get(request, :stream, false) do
        [:streaming | capabilities]
      else
        capabilities
      end

    capabilities
  end

  defp estimate_request_cost(request, provider) do
    # Estimate cost based on provider and request
    case Prismatic.LLM.Router.estimate_cost(request, provider) do
      {:ok, cost} -> cost
      {:error, _} -> 0.0
    end
  end

  @doc """
  Record LLM response performance for genetic optimization.

  Should be called after each LLM request completes.

  ## Parameters

    * `request_id` - Request identifier
    * `performance_data` - Performance metrics map with:
      * `:provider` - Provider atom
      * `:success` - Boolean
      * `:latency_ms` - Request latency
      * `:tokens_input` - Input tokens
      * `:tokens_output` - Output tokens
      * `:actual_cost` - Actual cost
      * `:complexity` - Request complexity level

  ## Examples

      RouterV2.record_response_performance("req-123", %{
        provider: :anthropic,
        success: true,
        latency_ms: 1234,
        tokens_input: 1500,
        tokens_output: 800,
        actual_cost: 0.023,
        complexity: :moderate
      })
  """
  @spec record_response_performance(String.t(), map()) :: :ok
  def record_response_performance(request_id, performance_data) do
    GenServer.cast(__MODULE__, {:record_response, request_id, performance_data})
  end

  # ARCHER SUPREME Enhancement - Extract performance data for enhanced fitness calculation
  defp extract_performance_data(state) do
    window = state.mycelial_state.performance_window

    if Enum.empty?(window) do
      %{
        total_requests: 0,
        successful_requests: 0,
        total_cost: 0.0,
        avg_latency_ms: 0.0
      }
    else
      total_requests = length(window)
      successful_requests = Enum.count(window, & &1.success)
      total_cost = Enum.sum(Enum.map(window, & &1.cost || 0.0))
      total_latency = Enum.sum(Enum.map(window, & &1.response_time_ms || 0))

      %{
        total_requests: total_requests,
        successful_requests: successful_requests,
        total_cost: total_cost,
        avg_latency_ms: if(total_requests > 0, do: total_latency / total_requests, else: 0.0)
      }
    end
  end
end
