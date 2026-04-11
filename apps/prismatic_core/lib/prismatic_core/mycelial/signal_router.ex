defmodule PrismaticCore.Mycelial.SignalRouter do
  @moduledoc """
  Cross-domain signal routing for the mycelial network.

  Routes signals between domains based on type, priority, and subscription
  patterns. Enables intelligent signal propagation with transformation
  pipelines and load balancing.

  ## Architecture

  ```
  +================================================================================+
  |                         MYCELIAL SIGNAL ROUTER                                  |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  ROUTING RULES    |    |   TRANSFORMATIONS   |    |  LOAD BALANCING      |   |
  |  |  - Type matching  |    |   - Domain-specific |    |  - Priority queues   |   |
  |  |  - Domain filters |    |   - Payload enrich  |    |  - Rate limiting     |   |
  |  |  - Subscriptions  |    |   - Schema adapt    |    |  - Circuit breakers  |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  PUBSUB BRIDGE    |    |   METRICS           |    |  DEDUPLICATION       |   |
  |  |  - Topic mapping  |    |   - Throughput      |    |  - Signal hashing    |   |
  |  |  - Broadcast      |    |   - Latency         |    |  - TTL-based         |   |
  |  |  - Multicast      |    |   - Error rates     |    |  - Sliding window    |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Routing Rules

  | Signal Type | Default Routes |
  |-------------|----------------|
  | `:drift_detected` | bifurcation, blackboard |
  | `:pattern_learned` | all_osint, algorithms |
  | `:consensus_reached` | trinity, blackboard |
  | `:fix_propagated` | similar adapters |
  | `:health_changed` | hub |

  ## Usage

      # Start the router
      {:ok, router} = SignalRouter.start_link(pubsub: Prismatic.PubSub)

      # Route a signal
      :ok = SignalRouter.route(router, signal)

      # Subscribe to signal types
      :ok = SignalRouter.subscribe(router, :drift_detected, :my_domain)

      # Get routing statistics
      stats = SignalRouter.stats(router)

  ## Doctrine Compliance

  ```yaml
  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
  ```
  """

  use GenServer

  alias PrismaticCore.Mycelial.Signal

  require Logger

  @type domain :: atom()
  @type route :: %{
          target_domain: domain() | :all_osint | :all,
          topic: String.t(),
          transformation: (Signal.t() -> Signal.t()) | nil
        }

  @type state :: %{
          pubsub: module() | nil,
          pubsub_name: atom(),
          routing_rules: %{Signal.signal_type() => [route()]},
          subscriptions: %{Signal.signal_type() => MapSet.t()},
          transformations: %{domain() => (Signal.t() -> Signal.t())},
          dedup_cache: :ets.tid(),
          stats: map(),
          config: map()
        }

  @default_routing_rules %{
    drift_detected: [
      %{target_domain: :bifurcation, topic: "mycelial:bifurcation:drift_analysis"},
      %{target_domain: :blackboard, topic: "mycelial:core:knowledge_update"}
    ],
    pattern_learned: [
      %{target_domain: :all_osint, topic: "mycelial:osint:pattern_propagation"},
      %{target_domain: :algorithms, topic: "mycelial:core:algorithm_tuning"}
    ],
    consensus_reached: [
      %{target_domain: :trinity, topic: "mycelial:trinity:validation"},
      %{target_domain: :blackboard, topic: "mycelial:core:decision_record"}
    ],
    fix_propagated: [
      %{target_domain: :similar_adapters, topic: "mycelial:osint:fix_propagation"}
    ],
    knowledge_update: [
      %{target_domain: :all, topic: "mycelial:core:knowledge"}
    ],
    health_changed: [
      %{target_domain: :hub, topic: "mycelial:hub:health"}
    ],
    inference_complete: [
      %{target_domain: :requesting, topic: "mycelial:prolog:inference"}
    ],
    threshold_adapted: [
      %{target_domain: :domain_local, topic: "mycelial:local:threshold"}
    ],
    algorithm_tuned: [
      %{target_domain: :domain_local, topic: "mycelial:local:algorithm"}
    ],
    learning_recorded: [
      %{target_domain: :hub, topic: "mycelial:hub:learning"}
    ],
    strategy_updated: [
      %{target_domain: :all, topic: "mycelial:learning:strategy"}
    ]
  }

  @osint_domains [
    :osint_sources,
    :osint_czech_legal,
    :osint_business,
    :osint_social,
    :osint_network,
    :osint_monitoring,
    :osint_eu
  ]

  @all_domains [
    :osint_sources,
    :osint_czech_legal,
    :osint_business,
    :osint_social,
    :osint_network,
    :osint_monitoring,
    :osint_eu,
    :bifurcation,
    :algorithms,
    :prolog,
    :blackboard,
    :ir_pvm,
    :visitor_intelligence,
    :hub,
    :trinity
  ]

  @dedup_window_ms 60_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the signal router.

  ## Options

  - `:name` - Process name (optional)
  - `:pubsub` - PubSub module (e.g., Phoenix.PubSub)
  - `:pubsub_name` - PubSub name (default: Prismatic.PubSub)
  - `:routing_rules` - Custom routing rules (default: built-in)
  - `:dedup_window_ms` - Deduplication window (default: 60000)

  ## Examples

      {:ok, router} = SignalRouter.start_link(
        name: :mycelial_router,
        pubsub: Phoenix.PubSub,
        pubsub_name: Prismatic.PubSub
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Routes a signal through the network.

  ## Parameters

  - `router` - Router process
  - `signal` - Signal to route
  - `opts` - Options:
    - `:skip_dedup` - Skip deduplication check

  ## Returns

  - `:ok` - Signal routed successfully
  - `{:error, reason}` - Routing failed

  ## Examples

      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      :ok = SignalRouter.route(router, signal)
  """
  @spec route(GenServer.server(), Signal.t(), keyword()) :: :ok | {:error, term()}
  def route(router, %Signal{} = signal, opts \\ []) do
    GenServer.call(router, {:route, signal, opts}, 15_000)
  end

  @doc """
  Routes a signal asynchronously.

  ## Examples

      :ok = SignalRouter.route_async(router, signal)
  """
  @spec route_async(GenServer.server(), Signal.t(), keyword()) :: :ok
  def route_async(router, %Signal{} = signal, opts \\ []) do
    GenServer.cast(router, {:route_async, signal, opts})
  end

  @doc """
  Subscribes a domain to a signal type.

  ## Parameters

  - `router` - Router process
  - `signal_type` - Type of signal to subscribe to
  - `domain` - Subscribing domain

  ## Examples

      :ok = SignalRouter.subscribe(router, :drift_detected, :my_domain)
  """
  @spec subscribe(GenServer.server(), Signal.signal_type(), domain()) :: :ok
  def subscribe(router, signal_type, domain) do
    GenServer.call(router, {:subscribe, signal_type, domain}, 15_000)
  end

  @doc """
  Unsubscribes a domain from a signal type.

  ## Examples

      :ok = SignalRouter.unsubscribe(router, :drift_detected, :my_domain)
  """
  @spec unsubscribe(GenServer.server(), Signal.signal_type(), domain()) :: :ok
  def unsubscribe(router, signal_type, domain) do
    GenServer.call(router, {:unsubscribe, signal_type, domain}, 15_000)
  end

  @doc """
  Adds a custom routing rule.

  ## Parameters

  - `router` - Router process
  - `signal_type` - Signal type to route
  - `route` - Route configuration

  ## Examples

      route = %{target_domain: :my_domain, topic: "mycelial:custom:topic"}
      :ok = SignalRouter.add_route(router, :drift_detected, route)
  """
  @spec add_route(GenServer.server(), Signal.signal_type(), route()) :: :ok
  def add_route(router, signal_type, route) do
    GenServer.call(router, {:add_route, signal_type, route}, 15_000)
  end

  @doc """
  Registers a transformation function for a domain.

  Transformations are applied to signals before delivery to the domain.

  ## Examples

      transform = fn signal ->
        %{signal | payload: Map.put(signal.payload, :enriched, true)}
      end
      :ok = SignalRouter.register_transformation(router, :my_domain, transform)
  """
  @spec register_transformation(GenServer.server(), domain(), (Signal.t() -> Signal.t())) :: :ok
  def register_transformation(router, domain, transform) when is_function(transform, 1) do
    GenServer.call(router, {:register_transformation, domain, transform}, 15_000)
  end

  @doc """
  Returns routing statistics.

  ## Examples

      stats = SignalRouter.stats(router)
      stats.signals_routed
  """
  @spec stats(GenServer.server()) :: map()
  def stats(router) do
    GenServer.call(router, :stats, 15_000)
  end

  @doc """
  Returns current routing rules.
  """
  @spec get_routes(GenServer.server()) :: map()
  def get_routes(router) do
    GenServer.call(router, :get_routes, 15_000)
  end

  @doc """
  Stops the router.
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(router) do
    GenServer.stop(router, :normal)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    pubsub = Keyword.get(opts, :pubsub)
    pubsub_name = Keyword.get(opts, :pubsub_name, Prismatic.PubSub)
    routing_rules = Keyword.get(opts, :routing_rules, @default_routing_rules)
    dedup_window = Keyword.get(opts, :dedup_window_ms, @dedup_window_ms)

    # Create deduplication ETS table
    dedup_cache = :ets.new(:signal_dedup_cache, [:set, :public, read_concurrency: true])

    # Schedule periodic dedup cache cleanup
    schedule_dedup_cleanup(dedup_window)

    state = %{
      pubsub: pubsub,
      pubsub_name: pubsub_name,
      routing_rules: routing_rules,
      subscriptions: initialize_subscriptions(),
      transformations: %{},
      dedup_cache: dedup_cache,
      stats: init_stats(),
      config: %{
        dedup_window_ms: dedup_window
      }
    }

    Logger.info("[SignalRouter] Started with #{map_size(routing_rules)} routing rules")

    {:ok, state}
  end

  @impl true
  def handle_call({:route, signal, opts}, _from, state) do
    case do_route(signal, state, opts) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, _reason} = error ->
        {:reply, error, update_stats(state, :route_error)}
    end
  end

  @impl true
  def handle_call({:subscribe, signal_type, domain}, _from, state) do
    subscriptions = state.subscriptions
    current = Map.get(subscriptions, signal_type, MapSet.new())
    updated = MapSet.put(current, domain)

    new_subscriptions = Map.put(subscriptions, signal_type, updated)

    Logger.debug("[SignalRouter] Domain #{domain} subscribed to #{signal_type}")

    {:reply, :ok, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_call({:unsubscribe, signal_type, domain}, _from, state) do
    subscriptions = state.subscriptions
    current = Map.get(subscriptions, signal_type, MapSet.new())
    updated = MapSet.delete(current, domain)

    new_subscriptions = Map.put(subscriptions, signal_type, updated)

    {:reply, :ok, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_call({:add_route, signal_type, route}, _from, state) do
    current_routes = Map.get(state.routing_rules, signal_type, [])
    updated_routes = [route | current_routes]

    new_rules = Map.put(state.routing_rules, signal_type, updated_routes)

    {:reply, :ok, %{state | routing_rules: new_rules}}
  end

  @impl true
  def handle_call({:register_transformation, domain, transform}, _from, state) do
    new_transformations = Map.put(state.transformations, domain, transform)
    {:reply, :ok, %{state | transformations: new_transformations}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        routing_rules_count: map_size(state.routing_rules),
        subscriptions_count: count_subscriptions(state.subscriptions),
        transformations_count: map_size(state.transformations),
        dedup_cache_size: :ets.info(state.dedup_cache, :size)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_routes, _from, state) do
    {:reply, state.routing_rules, state}
  end

  @impl true
  def handle_cast({:route_async, signal, opts}, state) do
    case do_route(signal, state, opts) do
      {:ok, new_state} -> {:noreply, new_state}
      {:error, _} -> {:noreply, update_stats(state, :route_error)}
    end
  end

  @impl true
  def handle_info(:cleanup_dedup_cache, state) do
    cleanup_expired_dedup(state.dedup_cache, state.config.dedup_window_ms)
    schedule_dedup_cleanup(state.config.dedup_window_ms)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    :ets.delete(state.dedup_cache)
    :ok
  end

  # ============================================================================
  # Private Functions - Routing
  # ============================================================================

  defp do_route(signal, state, opts) do
    skip_dedup = Keyword.get(opts, :skip_dedup, false)

    with :ok <- maybe_check_dedup(signal, state.dedup_cache, skip_dedup),
         {:ok, validated} <- Signal.validate(signal),
         :ok <- check_can_propagate(validated),
         :ok <- check_not_expired(validated) do
      # Get routes for this signal type
      routes = get_routes_for_signal(validated, state)

      # Expand routes to concrete targets
      targets = expand_routes(routes, validated, state)

      # Deliver to all targets
      deliver_to_targets(targets, validated, state)

      # Record in dedup cache
      record_signal(validated, state.dedup_cache)

      # Update stats
      new_state = update_stats(state, {:routed, length(targets)})

      {:ok, new_state}
    end
  end

  defp get_routes_for_signal(%Signal{type: type}, state) do
    Map.get(state.routing_rules, type, [])
  end

  defp expand_routes(routes, signal, state) do
    routes
    |> Enum.flat_map(fn route ->
      expand_single_route(route, signal, state)
    end)
    |> Enum.uniq_by(fn {domain, topic, _} -> {domain, topic} end)
  end

  defp expand_single_route(%{target_domain: :all} = route, _signal, _state) do
    Enum.map(@all_domains, fn domain ->
      {domain, route.topic, Map.get(route, :transformation)}
    end)
  end

  defp expand_single_route(%{target_domain: :all_osint} = route, _signal, _state) do
    Enum.map(@osint_domains, fn domain ->
      {domain, route.topic, Map.get(route, :transformation)}
    end)
  end

  defp expand_single_route(%{target_domain: :similar_adapters} = route, signal, _state) do
    # Extract adapter info from payload and find similar adapters
    adapter_id = Map.get(signal.payload, :adapter_id)

    if adapter_id do
      # In production, this would query the coordinator for similar adapters
      # For now, return source domain
      [{signal.source_domain, route.topic, Map.get(route, :transformation)}]
    else
      []
    end
  end

  defp expand_single_route(%{target_domain: :domain_local} = route, signal, _state) do
    [{signal.source_domain, route.topic, Map.get(route, :transformation)}]
  end

  defp expand_single_route(%{target_domain: :hub} = route, _signal, _state) do
    [{:hub, route.topic, Map.get(route, :transformation)}]
  end

  defp expand_single_route(%{target_domain: :requesting} = route, signal, _state) do
    # Get requesting domain from signal metadata
    requesting = Map.get(signal.metadata, :requesting_domain, signal.source_domain)
    [{requesting, route.topic, Map.get(route, :transformation)}]
  end

  defp expand_single_route(%{target_domain: domain} = route, _signal, _state) when is_atom(domain) do
    [{domain, route.topic, Map.get(route, :transformation)}]
  end

  defp deliver_to_targets(targets, signal, state) do
    Enum.each(targets, fn {domain, topic, transformation} ->
      # Apply transformation if present
      transformed_signal =
        case transformation do
          nil -> signal
          transform when is_function(transform, 1) -> transform.(signal)
        end

      # Apply domain-specific transformation
      final_signal =
        case Map.get(state.transformations, domain) do
          nil -> transformed_signal
          domain_transform -> domain_transform.(transformed_signal)
        end

      # Forward the signal (increment hop count)
      forwarded = Signal.forward(final_signal)

      # Broadcast via PubSub if available
      broadcast_signal(forwarded, topic, state)

      # Emit telemetry
      emit_routing_telemetry(forwarded, domain, topic)
    end)
  end

  defp broadcast_signal(signal, topic, %{pubsub: nil}) do
    Logger.debug("[SignalRouter] No PubSub configured, signal #{signal.id} not broadcast to #{topic}")
    :ok
  end

  defp broadcast_signal(signal, topic, %{pubsub: pubsub, pubsub_name: pubsub_name}) do
    message = %{
      signal: signal,
      timestamp: DateTime.utc_now()
    }

    case pubsub.broadcast(pubsub_name, topic, message) do
      :ok ->
        Logger.debug("[SignalRouter] Broadcast signal #{signal.id} to #{topic}")
        :ok

      {:error, reason} ->
        Logger.warning("[SignalRouter] Failed to broadcast to #{topic}: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.warning("[SignalRouter] PubSub broadcast error: #{Exception.message(e)}")
      {:error, :pubsub_error}
  end

  # ============================================================================
  # Private Functions - Deduplication
  # ============================================================================

  defp maybe_check_dedup(_signal, _cache, true), do: :ok

  defp maybe_check_dedup(signal, cache, false) do
    hash = Signal.hash(signal)

    case :ets.lookup(cache, hash) do
      [] -> :ok
      _ -> {:error, :duplicate_signal}
    end
  end

  defp record_signal(signal, cache) do
    hash = Signal.hash(signal)
    timestamp = System.monotonic_time(:millisecond)
    :ets.insert(cache, {hash, timestamp})
  end

  defp cleanup_expired_dedup(cache, window_ms) do
    now = System.monotonic_time(:millisecond)
    cutoff = now - window_ms

    :ets.select_delete(cache, [{{:_, :"$1"}, [{:<, :"$1", cutoff}], [true]}])
  end

  defp schedule_dedup_cleanup(window_ms) do
    # Cleanup at half the window interval
    Process.send_after(self(), :cleanup_dedup_cache, div(window_ms, 2))
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp check_can_propagate(signal) do
    if Signal.can_propagate?(signal) do
      :ok
    else
      {:error, :max_hops_exceeded}
    end
  end

  defp check_not_expired(signal) do
    if Signal.expired?(signal) do
      {:error, :signal_expired}
    else
      :ok
    end
  end

  # ============================================================================
  # Private Functions - Telemetry & Stats
  # ============================================================================

  defp emit_routing_telemetry(signal, domain, topic) do
    :telemetry.execute(
      [:prismatic, :mycelial, :signal, :routed],
      %{
        hop_count: signal.hop_count,
        priority: priority_to_int(signal.priority)
      },
      %{
        signal_type: signal.type,
        source_domain: signal.source_domain,
        target_domain: domain,
        topic: topic,
        correlation_id: signal.correlation_id
      }
    )
  rescue
    _ -> :ok
  end

  defp priority_to_int(:critical), do: 4
  defp priority_to_int(:high), do: 3
  defp priority_to_int(:normal), do: 2
  defp priority_to_int(:low), do: 1

  defp init_stats do
    %{
      signals_routed: 0,
      deliveries: 0,
      duplicates_blocked: 0,
      errors: 0,
      started_at: System.monotonic_time(:millisecond)
    }
  end

  defp update_stats(state, {:routed, delivery_count}) do
    stats = state.stats

    new_stats = %{
      stats
      | signals_routed: stats.signals_routed + 1,
        deliveries: stats.deliveries + delivery_count
    }

    %{state | stats: new_stats}
  end

  defp update_stats(state, :route_error) do
    put_in(state, [:stats, :errors], state.stats.errors + 1)
  end

  # Note: :duplicate_blocked tracking available for future use when needed
  # defp update_stats(state, :duplicate_blocked) do
  #   put_in(state, [:stats, :duplicates_blocked], state.stats.duplicates_blocked + 1)
  # end

  defp initialize_subscriptions do
    Signal.valid_types()
    |> Map.new(fn type -> {type, MapSet.new()} end)
  end

  defp count_subscriptions(subscriptions) do
    subscriptions
    |> Enum.map(fn {_, domains} -> MapSet.size(domains) end)
    |> Enum.sum()
  end
end
