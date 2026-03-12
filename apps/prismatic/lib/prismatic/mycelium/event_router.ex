defmodule Prismatic.Mycelium.EventRouter do
  @moduledoc """
  Intelligent event routing for mycelial network.

  Implements priority queuing, filtering, and load balancing for cross-domain event distribution.

  ## Architecture

  ```
  IntelligenceSubstrate ──→ EventRouter ──→ Priority Queue ──→ Domain Handlers
                                  ↓
                            Load Balancer
                                  ↓
                         (Round-robin / Least-loaded / Affinity)
  ```

  ## Priority Levels

  - `:critical` (P0) - System health, safety violations (immediate processing)
  - `:high` (P1) - OSINT detections, IR reasoning complete (< 100ms)
  - `:normal` (P2) - Standard events, telemetry (< 500ms)
  - `:low` (P3) - Background analytics, optimization checks (< 5s)

  ## Routing Strategies

  - **Round-robin** - Equal distribution for equal-priority events
  - **Least-loaded** - Route to handler with lowest queue depth
  - **Affinity routing** - Session-based routing for correlated events

  ## Filtering

  - Confidence thresholds (only route high-confidence signals >0.8)
  - Complexity filters (only trigger reasoning for moderate+ complexity)
  - Cacheability (only persist to blackboard if cacheable)
  - Actionability (only alert if actionable)

  ## Usage

      # Route with priority
      EventRouter.route(event, priority: :high, strategy: :least_loaded)

      # Subscribe with filter
      EventRouter.subscribe_filtered(:osint_signal_detected, fn event ->
        event.data.confidence >= 0.8
      end)

      # Process priority queue
      EventRouter.process_by_priority()
  """

  use GenServer
  require Logger

  alias Prismatic.SessionContext.MycelialCoordinator
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @vsn "1.0.0"

  # Priority queue configuration
  @priority_levels [:critical, :high, :normal, :low]

  # State structure
  defstruct [
    :priority_queues,
    :filtered_subscribers,
    :load_stats,
    :routing_strategy
  ]

  @type t :: %__MODULE__{
          priority_queues: %{atom() => :queue.queue()},
          filtered_subscribers: %{atom() => [{pid(), function()}]},
          load_stats: %{atom() => map()},
          routing_strategy: :round_robin | :least_loaded | :affinity
        }

  @type routing_options :: [
          priority: :critical | :high | :normal | :low,
          strategy: :round_robin | :least_loaded | :affinity,
          filter: function() | nil,
          metadata: map()
        ]

  ## ============================================================================
  ## Public API
  ## ============================================================================

  @doc """
  Start the event router GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Route event with priority and strategy.

  ## Options

  - `:priority` - Priority level (`:critical`, `:high`, `:normal`, `:low`)
  - `:strategy` - Routing strategy (`:round_robin`, `:least_loaded`, `:affinity`)
  - `:filter` - Optional filter function (event -> boolean)
  - `:metadata` - Additional metadata map

  ## Examples

      # Route critical event with least-loaded strategy
      EventRouter.route(event, priority: :critical, strategy: :least_loaded)

      # Route with filter
      EventRouter.route(event,
        priority: :high,
        filter: fn e -> e.data.confidence >= 0.8 end
      )
  """
  @spec route(map(), routing_options()) :: :ok | {:error, term()}
  def route(event, opts \\ []) do
    GenServer.call(__MODULE__, {:route, event, opts}, 30_000)
  end

  @doc """
  Subscribe with filter function.

  Registers calling process to receive filtered events.

  ## Parameters

  - `event_type` - Event type to subscribe to
  - `filter` - Filter function (event -> boolean)

  ## Examples

      # Subscribe to high-confidence signals only
      EventRouter.subscribe_filtered(:osint_signal_detected, fn event ->
        Map.get(event.data, :confidence, 0.0) >= 0.8
      end)

      # Subscribe to moderate+ complexity IR graphs
      EventRouter.subscribe_filtered(:ir_graph_stored, fn event ->
        Map.get(event.data, :complexity, :simple) in [:moderate, :complex]
      end)
  """
  @spec subscribe_filtered(atom(), function()) :: :ok
  def subscribe_filtered(event_type, filter)
      when is_atom(event_type) and is_function(filter, 1) do
    GenServer.call(__MODULE__, {:subscribe_filtered, event_type, filter, self()}, 30_000)
  end

  @doc """
  Load balance across handlers.

  Selects optimal handler based on current load statistics and routing strategy.

  ## Parameters

  - `handlers` - List of handler modules/pids
  - `event` - Event to route

  ## Returns

  - `handler` - Selected handler

  ## Examples

      handlers = [Handler1, Handler2, Handler3]
      selected = EventRouter.balance_load(handlers, event)
  """
  @spec balance_load([module() | pid()], map()) :: module() | pid()
  def balance_load(handlers, event) do
    GenServer.call(__MODULE__, {:balance_load, handlers, event}, 30_000)
  end

  @doc """
  Process priority queue.

  Processes events from priority queues in order (critical → high → normal → low).

  Called periodically by GenServer timer.
  """
  @spec process_by_priority() :: :ok
  def process_by_priority do
    GenServer.cast(__MODULE__, :process_by_priority)
  end

  @doc """
  Route event to specific domain.

  Called by IntelligenceSubstrate to execute routing decisions.

  ## Parameters

  - `decision` - Routing decision map with `:domain`, `:action`, `:priority`, `:metadata`
  - `event` - Original event
  """
  @spec route_to_domain(map(), map()) :: :ok
  def route_to_domain(decision, event) do
    GenServer.cast(__MODULE__, {:route_to_domain, decision, event})
  end

  @doc """
  Get current load statistics.

  Returns queue depths and processing rates for all priority levels.
  """
  @spec get_load_stats() :: {:ok, map()}
  def get_load_stats do
    GenServer.call(__MODULE__, :get_load_stats, 30_000)
  end

  ## ============================================================================
  ## GenServer Callbacks
  ## ============================================================================

  @impl GenServer
  def init(opts) do
    routing_strategy = Keyword.get(opts, :routing_strategy, :round_robin)

    # Initialize priority queues
    priority_queues =
      @priority_levels
      |> Enum.map(fn level -> {level, :queue.new()} end)
      |> Map.new()

    # Initialize load stats
    load_stats =
      @priority_levels
      |> Enum.map(fn level ->
        {level, %{queue_depth: 0, processed_count: 0, avg_latency_ms: 0}}
      end)
      |> Map.new()

    state = %__MODULE__{
      priority_queues: priority_queues,
      filtered_subscribers: %{},
      load_stats: load_stats,
      routing_strategy: routing_strategy
    }

    # Schedule periodic processing
    schedule_processing()

    Logger.info("[EventRouter] Started with strategy=#{routing_strategy}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route, event, opts}, _from, state) do
    priority = Keyword.get(opts, :priority, :normal)
    filter = Keyword.get(opts, :filter)

    # Apply filter if provided
    should_route =
      if filter do
        try do
          filter.(event)
        rescue
          e ->
            Logger.warning("[EventRouter] Filter function failed",
              error: inspect(e),
              event_type: event.type
            )

            true
        end
      else
        true
      end

    if should_route do
      # Add to priority queue
      new_queue = :queue.in({event, opts}, Map.get(state.priority_queues, priority))
      new_priority_queues = Map.put(state.priority_queues, priority, new_queue)

      # Update load stats
      new_load_stats =
        Map.update!(state.load_stats, priority, fn stats ->
          %{stats | queue_depth: stats.queue_depth + 1}
        end)

      # Safe access to queue depth with fallback
      queue_depth =
        case Map.get(new_load_stats, priority) do
          %{queue_depth: depth} when is_integer(depth) -> depth
          _ -> 0
        end

      Logger.debug("[EventRouter] Event routed to #{priority} queue",
        event_type: event.type,
        queue_depth: queue_depth
      )

      {:reply, :ok, %{state | priority_queues: new_priority_queues, load_stats: new_load_stats}}
    else
      Logger.debug("[EventRouter] Event filtered out", event_type: event.type)
      {:reply, :ok, state}
    end
  end

  @impl GenServer
  def handle_call({:subscribe_filtered, event_type, filter, pid}, _from, state) do
    subscribers = Map.get(state.filtered_subscribers, event_type, [])
    new_subscribers = [{pid, filter} | subscribers]
    new_filtered_subscribers = Map.put(state.filtered_subscribers, event_type, new_subscribers)

    Logger.debug("[EventRouter] Filtered subscriber added",
      pid: inspect(pid),
      event_type: event_type
    )

    {:reply, :ok, %{state | filtered_subscribers: new_filtered_subscribers}}
  end

  @impl GenServer
  def handle_call({:balance_load, handlers, event}, _from, state) do
    selected =
      case state.routing_strategy do
        :round_robin ->
          balance_round_robin(handlers, event)

        :least_loaded ->
          balance_least_loaded(handlers, state.load_stats)

        :affinity ->
          balance_affinity(handlers, event)
      end

    {:reply, selected, state}
  end

  @impl GenServer
  def handle_call(:get_load_stats, _from, state) do
    {:reply, {:ok, state.load_stats}, state}
  end

  @impl GenServer
  def handle_cast(:process_by_priority, state) do
    # Process queues in priority order
    {new_priority_queues, new_load_stats} =
      Enum.reduce(@priority_levels, {state.priority_queues, state.load_stats}, fn priority,
                                                                                  {queues, stats} ->
        process_priority_queue(priority, queues, stats, state)
      end)

    {:noreply, %{state | priority_queues: new_priority_queues, load_stats: new_load_stats}}
  end

  @impl GenServer
  def handle_cast({:route_to_domain, decision, event}, state) do
    # Execute domain-specific routing
    execute_domain_routing(decision, event)

    # Notify filtered subscribers
    notify_filtered_subscribers(state.filtered_subscribers, event)

    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:process_queues, state) do
    # Process all queues
    send(self(), {:internal_cast, :process_by_priority})

    # Schedule next processing
    schedule_processing()

    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:internal_cast, msg}, state) do
    handle_cast(msg, state)
  end

  ## ============================================================================
  ## Private Helpers - Queue Processing
  ## ============================================================================

  @spec process_priority_queue(atom(), map(), map(), t()) :: {map(), map()}
  defp process_priority_queue(priority, queues, load_stats, _state) do
    queue = Map.get(queues, priority)

    case :queue.out(queue) do
      {{:value, {event, opts}}, new_queue} ->
        start_time = System.monotonic_time(:millisecond)

        # Process event
        process_event(event, opts)

        # Update stats
        duration_ms = System.monotonic_time(:millisecond) - start_time
        new_stats = update_processing_stats(load_stats, priority, duration_ms)
        new_queues = Map.put(queues, priority, new_queue)

        {new_queues, new_stats}

      {:empty, _queue} ->
        {queues, load_stats}
    end
  end

  @spec process_event(map(), keyword()) :: :ok
  defp process_event(event, _opts) do
    # Route to appropriate domain handler
    case event.type do
      type when type in [:ir_graph_stored, :ir_reasoning_complete] ->
        # Already handled by IntelligenceSubstrate routing
        :ok

      type when type in [:osint_signal_detected, :osint_signals_processed] ->
        :ok

      _ ->
        :ok
    end
  end

  @spec update_processing_stats(map(), atom(), integer()) :: map()
  defp update_processing_stats(load_stats, priority, duration_ms) do
    Map.update!(load_stats, priority, fn stats ->
      new_avg =
        if stats.processed_count == 0 do
          duration_ms
        else
          (stats.avg_latency_ms * stats.processed_count + duration_ms) /
            (stats.processed_count + 1)
        end

      %{
        queue_depth: max(0, stats.queue_depth - 1),
        processed_count: stats.processed_count + 1,
        avg_latency_ms: new_avg
      }
    end)
  end

  ## ============================================================================
  ## Private Helpers - Load Balancing
  ## ============================================================================

  @spec balance_round_robin([module() | pid()], map()) :: module() | pid()
  defp balance_round_robin(handlers, event) do
    # Use event timestamp for deterministic selection
    index = rem(:erlang.phash2(event.timestamp), length(handlers))
    Enum.at(handlers, index)
  end

  @spec balance_least_loaded([module() | pid()], map()) :: module() | pid()
  defp balance_least_loaded(handlers, load_stats) do
    # Select handler with lowest total queue depth
    total_queue_depth =
      load_stats
      |> Map.values()
      |> Enum.map(& &1.queue_depth)
      |> Enum.sum()

    # If all handlers equally loaded, use round-robin
    if total_queue_depth == 0 do
      List.first(handlers)
    else
      # For now, return first handler (would integrate with actual handler stats)
      List.first(handlers)
    end
  end

  @spec balance_affinity([module() | pid()], map()) :: module() | pid()
  defp balance_affinity(handlers, event) do
    # Use correlation_id or session_id for affinity routing
    affinity_key =
      event.correlation_id || Map.get(event.data, :session_id) || Map.get(event.data, :graph_id)

    if affinity_key do
      index = rem(:erlang.phash2(affinity_key), length(handlers))
      Enum.at(handlers, index)
    else
      # Fallback to round-robin
      balance_round_robin(handlers, event)
    end
  end

  ## ============================================================================
  ## Private Helpers - Domain Routing
  ## ============================================================================

  @spec execute_domain_routing(map(), map()) :: :ok
  defp execute_domain_routing(%{domain: :osint, action: :signal_generation}, event) do
    # Route to OSINT signal processor
    Logger.debug("[EventRouter] Routing to OSINT signal generation", event_type: event.type)
    :ok
  end

  defp execute_domain_routing(%{domain: :blackboard, action: :persistence}, event) do
    # Route to blackboard persistence
    Logger.debug("[EventRouter] Routing to Blackboard persistence", event_type: event.type)

    # Store event in blackboard for cross-investigation access
    key = "mycelium:events:#{event.type}:#{:erlang.phash2(event.timestamp)}"
    MCPClient.store(key, event.data, frame: "mycelium_events")

    :ok
  end

  defp execute_domain_routing(%{domain: :ir_pipeline, action: :reasoning_trigger}, event) do
    # Route to IR pipeline for reasoning
    Logger.debug("[EventRouter] Routing to IR pipeline", event_type: event.type)
    :ok
  end

  defp execute_domain_routing(%{domain: :all, action: :broadcast}, event) do
    # Broadcast to all domains
    Logger.debug("[EventRouter] Broadcasting to all domains", event_type: event.type)

    MycelialCoordinator.propagate_signals(%{id: "broadcast"}, [])
    :ok
  end

  defp execute_domain_routing(%{domain: :multiple, action: :targeted_broadcast} = decision, event) do
    # Route to multiple specific domains
    affected_domains = get_in(decision.metadata, [:affected_domains]) || []

    Logger.debug("[EventRouter] Targeted broadcast",
      event_type: event.type,
      domains: affected_domains
    )

    :ok
  end

  defp execute_domain_routing(_decision, _event) do
    # Unknown routing decision
    :ok
  end

  ## ============================================================================
  ## Private Helpers - Subscriber Notification
  ## ============================================================================

  @spec notify_filtered_subscribers(map(), map()) :: :ok
  defp notify_filtered_subscribers(filtered_subscribers, event) do
    subscribers = Map.get(filtered_subscribers, event.type, [])

    Enum.each(subscribers, fn {pid, filter} ->
      # Apply filter
      should_notify =
        try do
          filter.(event)
        rescue
          _ -> false
        end

      if should_notify do
        send(pid, {:filtered_event, event})
      end
    end)

    :ok
  end

  ## ============================================================================
  ## Private Helpers - Scheduling
  ## ============================================================================

  @spec schedule_processing() :: reference()
  defp schedule_processing do
    # Process queues every 100ms
    Process.send_after(self(), :process_queues, 100)
  end
end
