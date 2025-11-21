defmodule Prismatic.Mycelium.IntelligenceSubstrate do
  @moduledoc """
  Unified mycelial intelligence substrate connecting IR/PVM, Blackboard, and OSINT.

  Implements fungal network patterns for distributed intelligence:
  - **Distributed intelligence** - No single authority, emergent coordination
  - **Emergent behavior** - Intelligence arises from connections, not centralized logic
  - **Resilient communication** - Multiple pathways, graceful degradation
  - **Resource sharing** - Efficient information distribution, no duplication

  ## Architecture

  ```
  IR/PVM Domain ──┐
                  ├──→ IntelligenceSubstrate ──→ EventRouter ──→ Target Domains
  OSINT Domain ───┤         (Event Hub)               ↓
                  │                            CrossDomainAnalyzer
  Blackboard   ───┘                                   ↓
                                              Emergent Intelligence
  ```

  ## Event Types

  ### IR/PVM Events
  - `:ir_reasoning_complete` → OSINT signal generation + Blackboard persistence
  - `:pvm_trace_recorded` → Performance analysis + Blackboard indexing
  - `:ir_graph_stored` → Cross-correlation trigger

  ### OSINT Events
  - `:osint_signal_detected` → IR reasoning trigger + Blackboard storage
  - `:detection_pattern_found` → IR analysis request + Cross-investigation index
  - `:osint_signals_processed` → Signal batch completion

  ### Blackboard Events
  - `:graph_similarity_found` → IR correlation analysis + OSINT investigation
  - `:performance_anomaly` → PVM optimization request + OSINT alert

  ### Cross-Domain Emergent Events
  - `:emergent_pattern_detected` → All domains notified
  - `:optimization_opportunity` → Affected domains notified
  - `:novel_correlation` → New connection discovery
  - `:efficiency_gain` → Autonomous path improvement

  ## Usage

      # Subscribe to cross-domain events
      IntelligenceSubstrate.subscribe([:ir_reasoning_complete, :osint_signal_detected])

      # Emit cross-domain event
      IntelligenceSubstrate.emit_event(:ir_graph_stored, %{
        graph_id: "graph-123",
        complexity: :moderate,
        session_id: "session-abc"
      })

      # Route event to appropriate domains
      {:ok, decisions} = IntelligenceSubstrate.route_event(event)

      # Detect emergent intelligence
      {:ok, patterns} = IntelligenceSubstrate.detect_emergent_intelligence(:last_hour)

  ## Performance

  - Event routing: <10ms
  - Cross-domain coordination: <200ms
  - Emergent detection: <1s (background)
  - Memory: O(event_window) with automatic cleanup
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.{EventRouter, CrossDomainAnalyzer, Signals}

  @vsn "1.0.0"

  # Event routing configuration
  @event_routing %{
    # IR/PVM → Other domains
    ir_reasoning_complete: [:osint_signal_generation, :blackboard_persistence],
    pvm_trace_recorded: [:performance_analysis, :blackboard_indexing],
    ir_graph_stored: [:osint_investigation_trigger, :blackboard_storage],

    # OSINT → Other domains
    osint_signal_detected: [:ir_reasoning_trigger, :blackboard_storage],
    detection_pattern_found: [:ir_analysis_request, :cross_investigation_index],
    osint_signals_processed: [:ir_correlation_check, :blackboard_batch_store],

    # Blackboard → Other domains
    graph_similarity_found: [:ir_correlation_analysis, :osint_investigation_trigger],
    performance_anomaly: [:pvm_optimization_request, :osint_alert_generation],

    # Emergent events
    emergent_pattern_detected: [:all_domains],
    optimization_opportunity: [:affected_domains],
    novel_correlation: [:all_domains],
    efficiency_gain: [:affected_domains]
  }

  # State structure
  defstruct [
    :event_window,
    :subscribers,
    :event_history,
    :emergent_patterns,
    :routing_stats
  ]

  @type t :: %__MODULE__{
          event_window: pos_integer(),
          subscribers: map(),
          event_history: :queue.queue(),
          emergent_patterns: [map()],
          routing_stats: map()
        }

  @type event :: %{
          type: atom(),
          data: map(),
          timestamp: DateTime.t(),
          source: atom(),
          correlation_id: String.t() | nil
        }

  @type routing_decision :: %{
          domain: atom(),
          action: atom(),
          priority: :critical | :high | :normal | :low,
          metadata: map()
        }

  ## ============================================================================
  ## Public API
  ## ============================================================================

  @doc """
  Start the intelligence substrate GenServer.

  ## Options

  - `:event_window` - Number of events to keep in history (default: 1000)
  - `:name` - Process registration name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Emit cross-domain event.

  Broadcasts event to all subscribed processes and routes to appropriate domains.

  ## Parameters

  - `event_type` - Event type atom
  - `data` - Event data map

  ## Returns

  - `:ok` - Event emitted successfully
  - `{:error, term()}` - Error details

  ## Examples

      IntelligenceSubstrate.emit_event(:ir_graph_stored, %{
        graph_id: "graph-123",
        complexity: :moderate,
        node_count: 25
      })
  """
  @spec emit_event(atom(), map()) :: :ok | {:error, term()}
  def emit_event(event_type, data) when is_atom(event_type) and is_map(data) do
    GenServer.call(__MODULE__, {:emit_event, event_type, data})
  end

  @doc """
  Subscribe to cross-domain events.

  Registers calling process to receive messages for specified event types.

  ## Parameters

  - `event_types` - Single event type atom or list of event types

  ## Examples

      # Subscribe to single event type
      IntelligenceSubstrate.subscribe(:ir_reasoning_complete)

      # Subscribe to multiple event types
      IntelligenceSubstrate.subscribe([:ir_graph_stored, :osint_signal_detected])
  """
  @spec subscribe(atom() | [atom()]) :: :ok
  def subscribe(event_type) when is_atom(event_type) do
    subscribe([event_type])
  end

  def subscribe(event_types) when is_list(event_types) do
    GenServer.call(__MODULE__, {:subscribe, event_types, self()})
  end

  @doc """
  Unsubscribe from cross-domain events.

  ## Parameters

  - `event_types` - Single event type or list of event types (default: :all)
  """
  @spec unsubscribe(atom() | [atom()] | :all) :: :ok
  def unsubscribe(event_types \\ :all) do
    GenServer.call(__MODULE__, {:unsubscribe, event_types, self()})
  end

  @doc """
  Route event across domains.

  Determines target domains and actions based on event routing configuration.

  ## Parameters

  - `event` - Event map with `:type` and `:data` keys

  ## Returns

  - `{:ok, [routing_decision]}` - List of routing decisions
  - `{:error, term()}` - Routing error

  ## Examples

      event = %{
        type: :ir_graph_stored,
        data: %{graph_id: "graph-123", complexity: :moderate},
        timestamp: DateTime.utc_now(),
        source: :ir_pipeline
      }

      {:ok, decisions} = IntelligenceSubstrate.route_event(event)
      # => [
      #   %{domain: :osint, action: :investigation_trigger, priority: :normal, ...},
      #   %{domain: :blackboard, action: :storage, priority: :high, ...}
      # ]
  """
  @spec route_event(event()) :: {:ok, [routing_decision()]} | {:error, term()}
  def route_event(event) when is_map(event) do
    GenServer.call(__MODULE__, {:route_event, event})
  end

  @doc """
  Detect emergent intelligence patterns.

  Analyzes event history and cross-domain correlations to identify emergent behaviors.

  ## Time Windows

  - `:last_minute` - Events from last 60 seconds
  - `:last_hour` - Events from last 3600 seconds
  - `:last_day` - Events from last 24 hours

  ## Returns

  - `{:ok, [pattern]}` - List of detected emergent patterns
  - `{:error, term()}` - Detection error

  ## Pattern Types

  - `:novel_correlation` - New connection between domains not explicitly programmed
  - `:efficiency_gain` - System found faster path autonomously
  - `:insight_synthesis` - Multiple weak signals combined into strong insight
  - `:collective_learning` - Knowledge accumulation across investigations

  ## Examples

      {:ok, patterns} = IntelligenceSubstrate.detect_emergent_intelligence(:last_hour)

      patterns
      # => [
      #   %{
      #     type: :novel_correlation,
      #     novelty_score: 0.87,
      #     cross_domain: true,
      #     domains: [:ir_pipeline, :osint],
      #     description: "IR complexity analysis predicts OSINT signal volume",
      #     confidence: 0.92,
      #     sample_size: 150
      #   },
      #   ...
      # ]
  """
  @spec detect_emergent_intelligence(atom()) :: {:ok, [map()]} | {:error, term()}
  def detect_emergent_intelligence(time_window \\ :last_hour)
      when time_window in [:last_minute, :last_hour, :last_day] do
    GenServer.call(__MODULE__, {:detect_emergent_intelligence, time_window})
  end

  @doc """
  Check for optimization opportunities.

  Analyzes routing patterns and performance metrics to identify optimization potential.

  ## Returns

  - `{:ok, [optimization]}` - List of optimization opportunities

  ## Optimization Types

  - `:redundant_reasoning` - Similar IR graphs executed multiple times
  - `:cacheable_signals` - Frequently occurring OSINT patterns
  - `:index_optimization` - Blackboard indexes needing tuning
  - `:routing_inefficiency` - Suboptimal event routing paths

  ## Examples

      {:ok, optimizations} = IntelligenceSubstrate.check_optimization_opportunities()

      optimizations
      # => [
      #   %{
      #     type: :cacheable_signals,
      #     description: "Email breach checks for same domain repeated 15 times",
      #     potential_savings: "75% latency reduction",
      #     recommendation: "Cache email breach results for 1 hour",
      #     impact: :high
      #   },
      #   ...
      # ]
  """
  @spec check_optimization_opportunities() :: {:ok, [map()]} | {:error, term()}
  def check_optimization_opportunities do
    GenServer.call(__MODULE__, :check_optimization_opportunities)
  end

  @doc """
  Get substrate statistics.

  Returns current substrate state including event counts, subscriber counts, and routing stats.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## ============================================================================
  ## GenServer Callbacks
  ## ============================================================================

  @impl GenServer
  def init(opts) do
    event_window = Keyword.get(opts, :event_window, 1000)

    state = %__MODULE__{
      event_window: event_window,
      subscribers: %{},
      event_history: :queue.new(),
      emergent_patterns: [],
      routing_stats: %{
        total_events: 0,
        events_by_type: %{},
        routing_decisions: 0,
        emergent_detections: 0
      }
    }

    Logger.info("[IntelligenceSubstrate] Started with event_window=#{event_window}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:emit_event, event_type, data}, _from, state) do
    event = %{
      type: event_type,
      data: data,
      timestamp: DateTime.utc_now(),
      source: Map.get(data, :source, :unknown),
      correlation_id: Map.get(data, :correlation_id)
    }

    # Add to event history
    new_event_history = add_to_event_history(state.event_history, event, state.event_window)

    # Update routing stats
    new_routing_stats =
      state.routing_stats
      |> Map.update!(:total_events, &(&1 + 1))
      |> Map.update(:events_by_type, %{}, fn events_by_type ->
        Map.update(events_by_type, event_type, 1, &(&1 + 1))
      end)

    # Notify subscribers
    notify_subscribers(state.subscribers, event)

    # Route to domains
    case route_event_internal(event, state) do
      {:ok, routing_decisions} ->
        # Update routing decision count
        new_routing_stats =
          Map.update!(new_routing_stats, :routing_decisions, &(&1 + length(routing_decisions)))

        # Execute routing decisions
        execute_routing_decisions(routing_decisions, event)

        # Emit mycelial signal for cross-component coordination
        Signals.emit(event_type, :moderate, Map.put(data, :routed_to, length(routing_decisions)))

        Logger.debug("[IntelligenceSubstrate] Event emitted",
          type: event_type,
          routing_decisions: length(routing_decisions)
        )

        {:reply, :ok,
         %{state | event_history: new_event_history, routing_stats: new_routing_stats}}

      {:error, reason} = error ->
        Logger.error("[IntelligenceSubstrate] Event routing failed",
          type: event_type,
          error: inspect(reason)
        )

        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:subscribe, event_types, pid}, _from, state) do
    # Add subscriber for each event type
    new_subscribers =
      Enum.reduce(event_types, state.subscribers, fn event_type, acc ->
        subscribers_list = Map.get(acc, event_type, [])
        Map.put(acc, event_type, [pid | subscribers_list] |> Enum.uniq())
      end)

    Logger.debug("[IntelligenceSubstrate] Process subscribed",
      pid: inspect(pid),
      event_types: event_types
    )

    {:reply, :ok, %{state | subscribers: new_subscribers}}
  end

  @impl GenServer
  def handle_call({:unsubscribe, :all, pid}, _from, state) do
    # Remove subscriber from all event types
    new_subscribers =
      Enum.reduce(state.subscribers, %{}, fn {event_type, subscribers}, acc ->
        filtered = Enum.reject(subscribers, &(&1 == pid))
        if Enum.empty?(filtered), do: acc, else: Map.put(acc, event_type, filtered)
      end)

    {:reply, :ok, %{state | subscribers: new_subscribers}}
  end

  @impl GenServer
  def handle_call({:unsubscribe, event_types, pid}, _from, state) when is_list(event_types) do
    new_subscribers =
      Enum.reduce(event_types, state.subscribers, fn event_type, acc ->
        case Map.get(acc, event_type) do
          nil ->
            acc

          subscribers ->
            filtered = Enum.reject(subscribers, &(&1 == pid))

            if Enum.empty?(filtered),
              do: Map.delete(acc, event_type),
              else: Map.put(acc, event_type, filtered)
        end
      end)

    {:reply, :ok, %{state | subscribers: new_subscribers}}
  end

  @impl GenServer
  def handle_call({:route_event, event}, _from, state) do
    case route_event_internal(event, state) do
      {:ok, _decisions} = result ->
        {:reply, result, state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:detect_emergent_intelligence, time_window}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Get events in time window
    cutoff_time = calculate_cutoff_time(time_window)
    windowed_events = filter_events_by_time(state.event_history, cutoff_time)

    # Detect emergent patterns
    patterns = CrossDomainAnalyzer.detect_emergent_patterns(windowed_events)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[IntelligenceSubstrate] Emergent intelligence detected",
      pattern_count: length(patterns),
      window: time_window,
      duration_ms: duration_ms
    )

    # Update stats
    new_routing_stats =
      Map.update!(state.routing_stats, :emergent_detections, &(&1 + length(patterns)))

    {:reply, {:ok, patterns},
     %{state | routing_stats: new_routing_stats, emergent_patterns: patterns}}
  end

  @impl GenServer
  def handle_call(:check_optimization_opportunities, _from, state) do
    optimizations =
      CrossDomainAnalyzer.find_optimization_opportunities(
        state.event_history,
        state.routing_stats
      )

    {:reply, {:ok, optimizations}, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_events: state.routing_stats.total_events,
      events_by_type: state.routing_stats.events_by_type,
      routing_decisions: state.routing_stats.routing_decisions,
      emergent_detections: state.routing_stats.emergent_detections,
      subscriber_count: map_size(state.subscribers),
      event_history_size: :queue.len(state.event_history),
      emergent_pattern_count: length(state.emergent_patterns)
    }

    {:reply, {:ok, stats}, state}
  end

  ## ============================================================================
  ## Private Helpers
  ## ============================================================================

  @spec route_event_internal(event(), t()) :: {:ok, [routing_decision()]} | {:error, term()}
  defp route_event_internal(event, _state) do
    # Get routing targets from configuration
    targets = Map.get(@event_routing, event.type, [])

    if Enum.empty?(targets) do
      {:ok, []}
    else
      decisions =
        targets
        |> Enum.map(fn target ->
          create_routing_decision(target, event)
        end)
        |> Enum.reject(&is_nil/1)

      {:ok, decisions}
    end
  end

  @spec create_routing_decision(atom(), event()) :: routing_decision() | nil
  defp create_routing_decision(:all_domains, event) do
    # Special case: route to all domains
    %{
      domain: :all,
      action: :broadcast,
      priority: :high,
      metadata: %{event_type: event.type, source: event.source}
    }
  end

  defp create_routing_decision(:affected_domains, event) do
    # Determine affected domains from event data
    affected = determine_affected_domains(event)

    %{
      domain: :multiple,
      action: :targeted_broadcast,
      priority: :normal,
      metadata: %{
        event_type: event.type,
        source: event.source,
        affected_domains: affected
      }
    }
  end

  defp create_routing_decision(target, event) do
    # Extract domain and action from target
    case parse_routing_target(target) do
      {:ok, domain, action} ->
        %{
          domain: domain,
          action: action,
          priority: determine_priority(event, domain, action),
          metadata: %{
            event_type: event.type,
            source: event.source,
            correlation_id: event.correlation_id
          }
        }

      {:error, _reason} ->
        nil
    end
  end

  @spec parse_routing_target(atom()) :: {:ok, atom(), atom()} | {:error, :invalid_target}
  defp parse_routing_target(target) do
    # Parse target like :osint_signal_generation → {:osint, :signal_generation}
    target_string = Atom.to_string(target)

    case String.split(target_string, "_", parts: 2) do
      [domain_str, action_str] ->
        {:ok, String.to_existing_atom(domain_str), String.to_existing_atom(action_str)}

      _ ->
        {:error, :invalid_target}
    end
  rescue
    ArgumentError -> {:error, :invalid_target}
  end

  @spec determine_priority(event(), atom(), atom()) :: :critical | :high | :normal | :low
  defp determine_priority(%{type: type}, _domain, _action)
       when type in [:emergent_pattern_detected, :graph_similarity_found] do
    :high
  end

  defp determine_priority(%{type: type}, _domain, _action) when type in [:performance_anomaly] do
    :critical
  end

  defp determine_priority(_event, :blackboard, :persistence), do: :high
  defp determine_priority(_event, :ir_pipeline, :reasoning_trigger), do: :normal
  defp determine_priority(_event, :osint, _action), do: :normal
  defp determine_priority(_event, _domain, _action), do: :low

  @spec determine_affected_domains(event()) :: [atom()]
  defp determine_affected_domains(%{data: data}) do
    # Extract affected domains from event data
    Map.get(data, :affected_domains, [:ir_pipeline, :osint, :blackboard])
  end

  @spec execute_routing_decisions([routing_decision()], event()) :: :ok
  defp execute_routing_decisions(decisions, event) do
    # Use EventRouter to execute routing decisions
    Enum.each(decisions, fn decision ->
      EventRouter.route_to_domain(decision, event)
    end)

    :ok
  end

  @spec notify_subscribers(map(), event()) :: :ok
  defp notify_subscribers(subscribers, event) do
    # Get subscribers for this event type
    event_subscribers = Map.get(subscribers, event.type, [])

    # Send event to all subscribers
    Enum.each(event_subscribers, fn pid ->
      send(pid, {:substrate_event, event})
    end)

    :ok
  end

  @spec add_to_event_history(:queue.queue(), event(), pos_integer()) :: :queue.queue()
  defp add_to_event_history(history, event, max_size) do
    new_history = :queue.in(event, history)

    # Trim to max size
    if :queue.len(new_history) > max_size do
      {_dropped, trimmed} = :queue.out(new_history)
      trimmed
    else
      new_history
    end
  end

  @spec calculate_cutoff_time(atom()) :: DateTime.t()
  defp calculate_cutoff_time(:last_minute) do
    DateTime.add(DateTime.utc_now(), -60, :second)
  end

  defp calculate_cutoff_time(:last_hour) do
    DateTime.add(DateTime.utc_now(), -3600, :second)
  end

  defp calculate_cutoff_time(:last_day) do
    DateTime.add(DateTime.utc_now(), -86400, :second)
  end

  @spec filter_events_by_time(:queue.queue(), DateTime.t()) :: [event()]
  defp filter_events_by_time(history, cutoff_time) do
    history
    |> :queue.to_list()
    |> Enum.filter(fn event ->
      DateTime.compare(event.timestamp, cutoff_time) == :gt
    end)
  end
end
