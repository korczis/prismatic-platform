defmodule PrismaticCore.Mycelial.Hub do
  @moduledoc """
  Central coordination hub for platform-wide mycelial networks.

  The Hub acts as the central nervous system of the Prismatic Platform,
  connecting all domain networks and enabling cross-domain coordination,
  signal processing, knowledge synthesis, and pattern recognition.

  ## Architecture

  ```
  +================================================================================+
  |                           MYCELIAL HUB                                          |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  DOMAIN REGISTRY  |    |   SIGNAL ROUTER     |    |  HEALTH AGGREGATOR   |   |
  |  |  - 13+ domains    |    |   - Cross-domain    |    |  - Domain health     |   |
  |  |  - Coordinators   |    |   - Priority queues |    |  - Network health    |   |
  |  |  - Status track   |    |   - Transformations |    |  - Alerts            |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  LEARNING STATE   |    |   PATTERN CORE      |    |  TRINITY BRIDGE      |   |
  |  |  - Pattern memory |    |   - Recognition     |    |  - NABLA validation  |   |
  |  |  - Correlations   |    |   - Propagation     |    |  - Gate coordination |   |
  |  |  - Confidence     |    |   - Similarity      |    |  - Compliance track  |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Connected Domains

  | Domain | Purpose | Type |
  |--------|---------|------|
  | osint_sources | OSINT adapter coordination | OSINT |
  | osint_czech_legal | Czech legal domain | OSINT |
  | osint_business | Business intelligence | OSINT |
  | osint_social | Social media intel | OSINT |
  | osint_network | Network infrastructure | OSINT |
  | osint_monitoring | Continuous monitoring | OSINT |
  | osint_eu | EU institutions | OSINT |
  | bifurcation | Dynamical systems | Core |
  | algorithms | Computational | Core |
  | prolog | Logic reasoning | Core |
  | blackboard | Knowledge repository | Core |
  | ir_pvm | IR propagation | Evolution |
  | visitor_intelligence | Visitor patterns | Evolution |

  ## Usage

      # Start the hub
      {:ok, hub} = Hub.start_link(
        name: :mycelial_hub,
        pubsub: Phoenix.PubSub,
        pubsub_name: Prismatic.PubSub
      )

      # Register a domain coordinator
      :ok = Hub.register_domain(hub, :osint_sources, coordinator_pid)

      # Process a signal
      :ok = Hub.process_signal(hub, signal)

      # Get network health
      health = Hub.network_health(hub)

      # Get platform status
      status = Hub.status(hub)

  ## Doctrine Compliance

  ```yaml
  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
  ```
  """

  use GenServer

  alias PrismaticCore.Mycelial.{Signal, SignalRouter}

  require Logger

  @type domain :: atom()
  @type domain_type :: :osint | :core | :evolution | :infrastructure
  @type health_status :: :healthy | :degraded | :unhealthy | :unknown
  @type learning_state :: %{
          patterns_learned: non_neg_integer(),
          correlations: map(),
          confidence_avg: float(),
          last_update: DateTime.t()
        }

  @type domain_info :: %{
          domain: domain(),
          domain_type: domain_type(),
          coordinator: pid() | nil,
          status: health_status(),
          last_signal: DateTime.t() | nil,
          signal_count: non_neg_integer(),
          error_count: non_neg_integer(),
          registered_at: DateTime.t()
        }

  @type state :: %{
          domain_registry: %{domain() => domain_info()},
          signal_router: pid() | nil,
          health_state: %{
            overall: health_status(),
            score: float(),
            domains: map()
          },
          learning_state: learning_state(),
          pattern_memory: map(),
          trinity_state: %{
            compliant: boolean(),
            last_check: DateTime.t() | nil,
            violations: [map()]
          },
          metrics: map(),
          config: map()
        }

  @domains %{
    osint: [
      :osint_sources,
      :osint_czech_legal,
      :osint_business,
      :osint_social,
      :osint_network,
      :osint_monitoring,
      :osint_eu
    ],
    core: [:bifurcation, :algorithms, :prolog, :blackboard],
    evolution: [:ir_pvm, :visitor_intelligence],
    infrastructure: [:hub, :trinity]
  }

  @all_domains Enum.flat_map(@domains, fn {_, domains} -> domains end)

  @pubsub_topics %{
    global: "mycelial:global",
    osint: "mycelial:osint:*",
    bifurcation: "mycelial:bifurcation:*",
    core: "mycelial:core:*",
    trinity: "mycelial:trinity:*",
    hub: "mycelial:hub:*"
  }

  @health_check_interval 10_000
  @learning_sync_interval 30_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the mycelial hub.

  ## Options

  - `:name` - Process name (optional)
  - `:pubsub` - PubSub module
  - `:pubsub_name` - PubSub name (default: Prismatic.PubSub)
  - `:auto_start_router` - Start signal router (default: true)
  - `:health_check_interval` - Health check interval ms (default: 10000)

  ## Examples

      {:ok, hub} = Hub.start_link(
        name: :mycelial_hub,
        pubsub: Phoenix.PubSub
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Registers a domain coordinator with the hub.

  ## Parameters

  - `hub` - Hub process
  - `domain` - Domain identifier
  - `coordinator` - Coordinator process (optional)
  - `opts` - Options:
    - `:domain_type` - Type of domain (:osint, :core, :evolution, :infrastructure)

  ## Examples

      :ok = Hub.register_domain(hub, :osint_sources, coordinator_pid)
  """
  @spec register_domain(GenServer.server(), domain(), pid() | nil, keyword()) :: :ok
  def register_domain(hub, domain, coordinator \\ nil, opts \\ []) do
    GenServer.call(hub, {:register_domain, domain, coordinator, opts}, 15_000)
  end

  @doc """
  Unregisters a domain from the hub.

  ## Examples

      :ok = Hub.unregister_domain(hub, :osint_sources)
  """
  @spec unregister_domain(GenServer.server(), domain()) :: :ok
  def unregister_domain(hub, domain) do
    GenServer.call(hub, {:unregister_domain, domain}, 15_000)
  end

  @doc """
  Processes a signal through the hub.

  ## Parameters

  - `hub` - Hub process
  - `signal` - Signal to process
  - `opts` - Options:
    - `:priority_override` - Override signal priority
    - `:skip_learning` - Skip learning update

  ## Examples

      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      :ok = Hub.process_signal(hub, signal)
  """
  @spec process_signal(GenServer.server(), Signal.t(), keyword()) :: :ok | {:error, term()}
  def process_signal(hub, %Signal{} = signal, opts \\ []) do
    GenServer.call(hub, {:process_signal, signal, opts}, 15_000)
  end

  @doc """
  Processes a signal asynchronously.

  ## Examples

      :ok = Hub.process_signal_async(hub, signal)
  """
  @spec process_signal_async(GenServer.server(), Signal.t(), keyword()) :: :ok
  def process_signal_async(hub, %Signal{} = signal, opts \\ []) do
    GenServer.cast(hub, {:process_signal_async, signal, opts})
  end

  @doc """
  Returns network health status.

  ## Examples

      health = Hub.network_health(hub)
      health.overall
      # => :healthy
  """
  @spec network_health(GenServer.server()) :: map()
  def network_health(hub) do
    GenServer.call(hub, :network_health, 15_000)
  end

  @doc """
  Returns domain-specific health.

  ## Examples

      {:ok, health} = Hub.domain_health(hub, :osint_sources)
  """
  @spec domain_health(GenServer.server(), domain()) :: {:ok, map()} | {:error, :not_found}
  def domain_health(hub, domain) do
    GenServer.call(hub, {:domain_health, domain}, 15_000)
  end

  @doc """
  Returns complete hub status.

  ## Examples

      status = Hub.status(hub)
  """
  @spec status(GenServer.server()) :: map()
  def status(hub) do
    GenServer.call(hub, :status, 15_000)
  end

  @doc """
  Returns learning state.

  ## Examples

      learning = Hub.learning_state(hub)
  """
  @spec learning_state(GenServer.server()) :: learning_state()
  def learning_state(hub) do
    GenServer.call(hub, :learning_state, 15_000)
  end

  @doc """
  Records a learned pattern.

  ## Examples

      :ok = Hub.record_pattern(hub, :drift_detection, pattern_data, confidence: 0.85)
  """
  @spec record_pattern(GenServer.server(), atom(), map(), keyword()) :: :ok
  def record_pattern(hub, pattern_type, pattern_data, opts \\ []) do
    GenServer.cast(hub, {:record_pattern, pattern_type, pattern_data, opts})
  end

  @doc """
  Finds similar patterns in the pattern memory.

  ## Examples

      {:ok, patterns} = Hub.find_patterns(hub, :drift_detection, %{features: features})
  """
  @spec find_patterns(GenServer.server(), atom(), map(), keyword()) :: {:ok, [map()]}
  def find_patterns(hub, pattern_type, query, opts \\ []) do
    GenServer.call(hub, {:find_patterns, pattern_type, query, opts}, 15_000)
  end

  @doc """
  Pauses signal propagation (emergency control).

  ## Examples

      :ok = Hub.pause_propagation(hub)
  """
  @spec pause_propagation(GenServer.server()) :: :ok
  def pause_propagation(hub) do
    GenServer.call(hub, :pause_propagation, 15_000)
  end

  @doc """
  Resumes signal propagation.

  ## Examples

      :ok = Hub.resume_propagation(hub)
  """
  @spec resume_propagation(GenServer.server()) :: :ok
  def resume_propagation(hub) do
    GenServer.call(hub, :resume_propagation, 15_000)
  end

  @doc """
  Isolates a domain from the network.

  ## Examples

      :ok = Hub.isolate_domain(hub, :osint_sources)
  """
  @spec isolate_domain(GenServer.server(), domain()) :: :ok
  def isolate_domain(hub, domain) do
    GenServer.call(hub, {:isolate_domain, domain}, 15_000)
  end

  @doc """
  Reconnects an isolated domain.

  ## Examples

      :ok = Hub.reconnect_domain(hub, :osint_sources)
  """
  @spec reconnect_domain(GenServer.server(), domain()) :: :ok
  def reconnect_domain(hub, domain) do
    GenServer.call(hub, {:reconnect_domain, domain}, 15_000)
  end

  @doc """
  Returns PubSub topics for the hub.
  """
  @spec pubsub_topics() :: map()
  def pubsub_topics, do: @pubsub_topics

  @doc """
  Returns all domain categories.
  """
  @spec domain_categories() :: map()
  def domain_categories, do: @domains

  @doc """
  Returns all domains.
  """
  @spec all_domains() :: [domain()]
  def all_domains, do: @all_domains

  @doc """
  Stops the hub.
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(hub) do
    GenServer.stop(hub, :normal)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    pubsub = Keyword.get(opts, :pubsub)
    pubsub_name = Keyword.get(opts, :pubsub_name, Prismatic.PubSub)
    auto_start_router = Keyword.get(opts, :auto_start_router, true)
    health_interval = Keyword.get(opts, :health_check_interval, @health_check_interval)

    # Start signal router if configured
    router =
      if auto_start_router do
        case SignalRouter.start_link(pubsub: pubsub, pubsub_name: pubsub_name) do
          {:ok, pid} -> pid
          _ -> nil
        end
      end

    state = %{
      domain_registry: initialize_domain_registry(),
      signal_router: router,
      health_state: %{
        overall: :unknown,
        score: 0.0,
        domains: %{}
      },
      learning_state: %{
        patterns_learned: 0,
        correlations: %{},
        confidence_avg: 0.0,
        last_update: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      pattern_memory: %{},
      trinity_state: %{
        compliant: true,
        last_check: nil,
        violations: []
      },
      metrics: init_metrics(),
      config: %{
        pubsub: pubsub,
        pubsub_name: pubsub_name,
        health_check_interval: health_interval,
        propagation_paused: false,
        isolated_domains: MapSet.new()
      }
    }

    # Schedule periodic tasks
    schedule_health_check(health_interval)
    schedule_learning_sync(@learning_sync_interval)

    Logger.info("[MycelialHub] Started with #{map_size(state.domain_registry)} domains")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_domain, domain, coordinator, opts}, _from, state) do
    domain_type = Keyword.get(opts, :domain_type, infer_domain_type(domain))

    info = %{
      domain: domain,
      domain_type: domain_type,
      coordinator: coordinator,
      status: :unknown,
      last_signal: nil,
      signal_count: 0,
      error_count: 0,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_registry = Map.put(state.domain_registry, domain, info)

    Logger.info("[MycelialHub] Registered domain #{domain} (type: #{domain_type})")

    {:reply, :ok, %{state | domain_registry: new_registry}}
  end

  @impl true
  def handle_call({:unregister_domain, domain}, _from, state) do
    new_registry = Map.delete(state.domain_registry, domain)
    {:reply, :ok, %{state | domain_registry: new_registry}}
  end

  @impl true
  def handle_call({:process_signal, signal, opts}, _from, state) do
    case do_process_signal(signal, state, opts) do
      {:ok, new_state} -> {:reply, :ok, new_state}
      {:error, _reason} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:network_health, _from, state) do
    {:reply, state.health_state, state}
  end

  @impl true
  def handle_call({:domain_health, domain}, _from, state) do
    case Map.get(state.domain_registry, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      info -> {:reply, {:ok, %{status: info.status, signal_count: info.signal_count}}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      domains_registered: map_size(state.domain_registry),
      domains_by_type: count_domains_by_type(state.domain_registry),
      health: state.health_state,
      learning: state.learning_state,
      trinity_compliant: state.trinity_state.compliant,
      propagation_paused: state.config.propagation_paused,
      isolated_domains: MapSet.to_list(state.config.isolated_domains),
      metrics: state.metrics,
      router_active: state.signal_router != nil
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:learning_state, _from, state) do
    {:reply, state.learning_state, state}
  end

  @impl true
  def handle_call({:find_patterns, pattern_type, query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)

    patterns =
      state.pattern_memory
      |> Map.get(pattern_type, [])
      |> Enum.filter(fn p -> p.confidence >= min_confidence end)
      |> Enum.map(fn p -> {p, compute_similarity(p.features, query)} end)
      |> Enum.filter(fn {_, sim} -> sim >= 0.5 end)
      |> Enum.sort_by(fn {_, sim} -> sim end, :desc)
      |> Enum.take(limit)
      |> Enum.map(fn {p, sim} -> Map.put(p, :similarity, sim) end)

    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_call(:pause_propagation, _from, state) do
    Logger.warning("[MycelialHub] Signal propagation PAUSED")
    new_config = Map.put(state.config, :propagation_paused, true)
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_call(:resume_propagation, _from, state) do
    Logger.info("[MycelialHub] Signal propagation RESUMED")
    new_config = Map.put(state.config, :propagation_paused, false)
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_call({:isolate_domain, domain}, _from, state) do
    new_isolated = MapSet.put(state.config.isolated_domains, domain)
    new_config = Map.put(state.config, :isolated_domains, new_isolated)
    Logger.warning("[MycelialHub] Domain #{domain} ISOLATED from network")
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_call({:reconnect_domain, domain}, _from, state) do
    new_isolated = MapSet.delete(state.config.isolated_domains, domain)
    new_config = Map.put(state.config, :isolated_domains, new_isolated)
    Logger.info("[MycelialHub] Domain #{domain} RECONNECTED to network")
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_cast({:process_signal_async, signal, opts}, state) do
    case do_process_signal(signal, state, opts) do
      {:ok, new_state} -> {:noreply, new_state}
      {:error, _} -> {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:record_pattern, pattern_type, pattern_data, opts}, state) do
    confidence = Keyword.get(opts, :confidence, 0.5)

    pattern = %{
      id: generate_pattern_id(),
      type: pattern_type,
      features: pattern_data,
      confidence: confidence,
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    current_patterns = Map.get(state.pattern_memory, pattern_type, [])
    # Keep last 1000 patterns per type
    updated_patterns = [pattern | current_patterns] |> Enum.take(1000)

    new_memory = Map.put(state.pattern_memory, pattern_type, updated_patterns)

    # Update learning state
    new_learning = %{
      state.learning_state
      | patterns_learned: state.learning_state.patterns_learned + 1,
        last_update: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:noreply, %{state | pattern_memory: new_memory, learning_state: new_learning}}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_health = compute_network_health(state.domain_registry)
    schedule_health_check(state.config.health_check_interval)

    # Log if health degraded
    if new_health.overall == :unhealthy and state.health_state.overall != :unhealthy do
      Logger.warning("[MycelialHub] Network health DEGRADED to #{new_health.overall}")
    end

    {:noreply, %{state | health_state: new_health}}
  end

  @impl true
  def handle_info(:learning_sync, state) do
    # Update average confidence
    avg_confidence = compute_avg_confidence(state.pattern_memory)

    new_learning = %{
      state.learning_state
      | confidence_avg: avg_confidence,
        last_update: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    schedule_learning_sync(@learning_sync_interval)

    {:noreply, %{state | learning_state: new_learning}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.signal_router do
      SignalRouter.stop(state.signal_router)
    end

    :ok
  end

  # ============================================================================
  # Private Functions - Signal Processing
  # ============================================================================

  defp do_process_signal(signal, state, opts) do
    # Check if propagation is paused
    if state.config.propagation_paused do
      {:error, :propagation_paused}
    else
      # Check if source domain is isolated
      if MapSet.member?(state.config.isolated_domains, signal.source_domain) do
        {:error, :domain_isolated}
      else
        # Update domain stats
        new_registry = update_domain_signal_stats(state.domain_registry, signal)

        # Route through signal router if available
        if state.signal_router do
          skip_learning = Keyword.get(opts, :skip_learning, false)

          case SignalRouter.route(state.signal_router, signal) do
            :ok ->
              new_metrics = update_metrics(state.metrics, :signal_processed)

              # Update learning if enabled
              new_state =
                if skip_learning do
                  %{state | domain_registry: new_registry, metrics: new_metrics}
                else
                  maybe_update_learning(
                    %{state | domain_registry: new_registry, metrics: new_metrics},
                    signal
                  )
                end

              {:ok, new_state}

            {:error, reason} ->
              _new_registry = update_domain_error_stats(new_registry, signal.source_domain)
              {:error, reason}
          end
        else
          # No router, just update stats
          new_metrics = update_metrics(state.metrics, :signal_processed)
          {:ok, %{state | domain_registry: new_registry, metrics: new_metrics}}
        end
      end
    end
  end

  defp update_domain_signal_stats(registry, signal) do
    case Map.get(registry, signal.source_domain) do
      nil ->
        registry

      info ->
        updated = %{
          info
          | last_signal: DateTime.utc_now() |> DateTime.truncate(:second),
            signal_count: info.signal_count + 1,
            status: :healthy
        }

        Map.put(registry, signal.source_domain, updated)
    end
  end

  defp update_domain_error_stats(registry, domain) do
    case Map.get(registry, domain) do
      nil ->
        registry

      info ->
        updated = %{info | error_count: info.error_count + 1}
        Map.put(registry, domain, updated)
    end
  end

  defp maybe_update_learning(state, %Signal{type: :pattern_learned} = signal) do
    # Extract pattern from signal and record it
    pattern_type = Map.get(signal.payload, :pattern_type, :unknown)
    pattern_data = Map.get(signal.payload, :pattern_data, %{})
    confidence = Map.get(signal.payload, :confidence, 0.5)

    pattern = %{
      id: generate_pattern_id(),
      type: pattern_type,
      features: pattern_data,
      confidence: confidence,
      source: signal.source_domain,
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    current_patterns = Map.get(state.pattern_memory, pattern_type, [])
    updated_patterns = [pattern | current_patterns] |> Enum.take(1000)

    new_memory = Map.put(state.pattern_memory, pattern_type, updated_patterns)
    new_learning = %{state.learning_state | patterns_learned: state.learning_state.patterns_learned + 1}

    %{state | pattern_memory: new_memory, learning_state: new_learning}
  end

  defp maybe_update_learning(state, _signal), do: state

  # ============================================================================
  # Private Functions - Health
  # ============================================================================

  defp compute_network_health(registry) do
    domain_health =
      registry
      |> Map.new(fn {domain, info} ->
        status = compute_domain_status(info)
        {domain, status}
      end)

    healthy_count = Enum.count(domain_health, fn {_, s} -> s == :healthy end)
    total_count = map_size(domain_health)

    score = if total_count > 0, do: healthy_count / total_count, else: 0.0

    overall =
      cond do
        score >= 0.9 -> :healthy
        score >= 0.7 -> :degraded
        score >= 0.5 -> :unhealthy
        true -> :critical
      end

    %{
      overall: overall,
      score: Float.round(score, 3),
      domains: domain_health
    }
  end

  defp compute_domain_status(info) do
    now = DateTime.utc_now()

    cond do
      # No signals ever - unknown
      is_nil(info.last_signal) -> :unknown
      # Too many errors
      info.error_count > info.signal_count * 0.3 -> :unhealthy
      # No signal in 5 minutes
      DateTime.diff(now, info.last_signal, :second) > 300 -> :degraded
      # All good
      true -> :healthy
    end
  end

  # ============================================================================
  # Private Functions - Learning
  # ============================================================================

  defp compute_avg_confidence(pattern_memory) do
    all_confidences =
      pattern_memory
      |> Enum.flat_map(fn {_, patterns} ->
        Enum.map(patterns, & &1.confidence)
      end)

    if Enum.empty?(all_confidences) do
      0.0
    else
      Enum.sum(all_confidences) / length(all_confidences)
    end
  end

  defp compute_similarity(features1, features2) when is_map(features1) and is_map(features2) do
    # Simple Jaccard-like similarity on map keys
    keys1 = Map.keys(features1) |> MapSet.new()
    keys2 = Map.keys(features2) |> MapSet.new()

    intersection = MapSet.intersection(keys1, keys2) |> MapSet.size()
    union = MapSet.union(keys1, keys2) |> MapSet.size()

    if union == 0, do: 0.0, else: intersection / union
  end

  defp compute_similarity(_, _), do: 0.0

  # ============================================================================
  # Private Functions - Initialization
  # ============================================================================

  defp initialize_domain_registry do
    @all_domains
    |> Map.new(fn domain ->
      {domain,
       %{
         domain: domain,
         domain_type: infer_domain_type(domain),
         coordinator: nil,
         status: :unknown,
         last_signal: nil,
         signal_count: 0,
         error_count: 0,
         registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end)
  end

  defp infer_domain_type(domain) do
    cond do
      domain in @domains.osint -> :osint
      domain in @domains.core -> :core
      domain in @domains.evolution -> :evolution
      domain in @domains.infrastructure -> :infrastructure
      true -> :unknown
    end
  end

  defp count_domains_by_type(registry) do
    registry
    |> Enum.group_by(fn {_, info} -> info.domain_type end)
    |> Map.new(fn {type, domains} -> {type, length(domains)} end)
  end

  # ============================================================================
  # Private Functions - Metrics
  # ============================================================================

  defp init_metrics do
    %{
      signals_processed: 0,
      signals_dropped: 0,
      patterns_recorded: 0,
      health_checks: 0,
      started_at: System.monotonic_time(:millisecond)
    }
  end

  defp update_metrics(metrics, :signal_processed) do
    %{metrics | signals_processed: metrics.signals_processed + 1}
  end

  # Note: :signal_dropped tracking available for future use when needed
  # defp update_metrics(metrics, :signal_dropped) do
  #   %{metrics | signals_dropped: metrics.signals_dropped + 1}
  # end

  # ============================================================================
  # Private Functions - Scheduling
  # ============================================================================

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp schedule_learning_sync(interval) do
    Process.send_after(self(), :learning_sync, interval)
  end

  defp generate_pattern_id do
    "pat_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
