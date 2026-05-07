defmodule PrismaticCore.Mycelial do
  @moduledoc """
  Mycelial Network Foundation for the Prismatic Platform.

  This module provides the unified API for the mycelial infrastructure,
  enabling cross-domain coordination, signal routing, pattern propagation,
  and collective intelligence across all platform components.

  ## Architecture

  ```
  +================================================================================+
  |                         PRISMATIC MYCELIAL NETWORK                              |
  |================================================================================|
  |                                                                                 |
  |  +-----------------------+    +-------------------------+                       |
  |  |    MYCELIAL HUB       |    |    SIGNAL ROUTER        |                       |
  |  |  - Domain registry    |    |  - Cross-domain routes  |                       |
  |  |  - Health aggregation |    |  - Priority queues      |                       |
  |  |  - Pattern memory     |    |  - Transformations      |                       |
  |  |  - Learning state     |    |  - Deduplication        |                       |
  |  +-----------------------+    +-------------------------+                       |
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  OSINT DOMAINS    |    |   CORE DOMAINS      |    |  EVOLUTION DOMAINS   |   |
  |  |  - Sources        |    |   - Bifurcation     |    |  - IR/PVM            |   |
  |  |  - Czech Legal    |    |   - Algorithms      |    |  - Visitor Intel     |   |
  |  |  - Business       |    |   - Prolog          |    |                      |   |
  |  |  - Social         |    |   - Blackboard      |    |                      |   |
  |  |  - Network        |    |                     |    |                      |   |
  |  |  - Monitoring     |    |                     |    |                      |   |
  |  |  - EU             |    |                     |    |                      |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Quick Start

      # Start the mycelial hub
      {:ok, hub} = PrismaticCore.Mycelial.start_hub(pubsub: Phoenix.PubSub)

      # Create and emit a signal
      signal = PrismaticCore.Mycelial.signal(:drift_detected, :osint_sources, %{
        adapter: :ares,
        drift_type: :html_structure_change
      })
      :ok = PrismaticCore.Mycelial.emit(hub, signal)

      # Get network status
      status = PrismaticCore.Mycelial.status(hub)

      # Subscribe to signal types
      :ok = PrismaticCore.Mycelial.subscribe(hub, :drift_detected, :my_handler)

  ## Signal Types

  | Type | Priority | Purpose |
  |------|----------|---------|
  | `:drift_detected` | high | Source drift notification |
  | `:pattern_learned` | normal | Cross-domain learning |
  | `:knowledge_update` | normal | State synchronization |
  | `:fix_propagated` | high | Automated healing |
  | `:consensus_reached` | high | Collective decisions |
  | `:health_changed` | normal | Health status change |

  ## Connected Domains

  - **OSINT**: osint_sources, osint_czech_legal, osint_business, osint_social,
    osint_network, osint_monitoring, osint_eu
  - **Core**: bifurcation, algorithms, prolog, blackboard
  - **Evolution**: ir_pvm, visitor_intelligence

  ## Doctrine Compliance

  ```yaml
  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
  ```
  """

  alias PrismaticCore.Mycelial.{Hub, Signal, SignalRouter}

  @type hub :: pid() | atom()
  @type domain :: atom()

  # Re-export core modules
  defdelegate signal(type, source_domain, payload, opts \\ []), to: Signal, as: :new

  # ============================================================================
  # Hub Management
  # ============================================================================

  @doc """
  Starts the mycelial hub.

  ## Options

  - `:name` - Process name (optional)
  - `:pubsub` - PubSub module (e.g., Phoenix.PubSub)
  - `:pubsub_name` - PubSub name (default: Prismatic.PubSub)
  - `:auto_start_router` - Start signal router (default: true)

  ## Examples

      {:ok, hub} = Mycelial.start_hub(pubsub: Phoenix.PubSub)
  """
  @spec start_hub(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_hub(opts \\ []) do
    Hub.start_link(opts)
  end

  @doc """
  Returns the status of the mycelial network.

  ## Examples

      status = Mycelial.status(hub)
      status.health.overall
      # => :healthy
  """
  @spec status(hub()) :: map()
  def status(hub) do
    Hub.status(hub)
  end

  @doc """
  Returns network health information.

  ## Examples

      health = Mycelial.health(hub)
      health.score
      # => 0.95
  """
  @spec health(hub()) :: map()
  def health(hub) do
    Hub.network_health(hub)
  end

  @doc """
  Returns health status for a specific domain.

  ## Examples

      {:ok, health} = Mycelial.domain_health(hub, :osint_sources)
  """
  @spec domain_health(hub(), domain()) :: {:ok, map()} | {:error, :not_found}
  def domain_health(hub, domain) do
    Hub.domain_health(hub, domain)
  end

  @doc """
  Stops the mycelial hub.
  """
  @spec stop_hub(hub()) :: :ok
  def stop_hub(hub) do
    Hub.stop(hub)
  end

  # ============================================================================
  # Signal Operations
  # ============================================================================

  @doc """
  Emits a signal through the mycelial network.

  ## Parameters

  - `hub` - Hub process
  - `signal` - Signal to emit

  ## Examples

      signal = Mycelial.signal(:drift_detected, :osint_sources, %{adapter: :ares})
      :ok = Mycelial.emit(hub, signal)
  """
  @spec emit(hub(), Signal.t(), keyword()) :: :ok | {:error, term()}
  def emit(hub, %Signal{} = signal, opts \\ []) do
    Hub.process_signal(hub, signal, opts)
  end

  @doc """
  Emits a signal asynchronously (non-blocking).

  ## Examples

      :ok = Mycelial.emit_async(hub, signal)
  """
  @spec emit_async(hub(), Signal.t(), keyword()) :: :ok
  def emit_async(hub, %Signal{} = signal, opts \\ []) do
    Hub.process_signal_async(hub, signal, opts)
  end

  @doc """
  Creates and emits a signal in one operation.

  ## Parameters

  - `hub` - Hub process
  - `type` - Signal type
  - `source_domain` - Originating domain
  - `payload` - Signal payload
  - `opts` - Signal options

  ## Examples

      :ok = Mycelial.send_signal(hub, :drift_detected, :osint_sources, %{adapter: :ares})
  """
  @spec send_signal(hub(), Signal.signal_type(), domain(), map(), keyword()) ::
    :ok | {:error, term()}
  def send_signal(hub, type, source_domain, payload, opts \\ []) do
    signal = Signal.new(type, source_domain, payload, opts)
    emit(hub, signal)
  end

  # ============================================================================
  # Domain Management
  # ============================================================================

  @doc """
  Registers a domain coordinator with the hub.

  ## Examples

      :ok = Mycelial.register_domain(hub, :my_domain, coordinator_pid)
  """
  @spec register_domain(hub(), domain(), pid() | nil, keyword()) :: :ok
  def register_domain(hub, domain, coordinator \\ nil, opts \\ []) do
    Hub.register_domain(hub, domain, coordinator, opts)
  end

  @doc """
  Unregisters a domain from the hub.

  ## Examples

      :ok = Mycelial.unregister_domain(hub, :my_domain)
  """
  @spec unregister_domain(hub(), domain()) :: :ok
  def unregister_domain(hub, domain) do
    Hub.unregister_domain(hub, domain)
  end

  @doc """
  Returns all registered domains.
  """
  @spec all_domains() :: [domain()]
  def all_domains do
    Hub.all_domains()
  end

  @doc """
  Returns domain categories (osint, core, evolution, infrastructure).
  """
  @spec domain_categories() :: map()
  def domain_categories do
    Hub.domain_categories()
  end

  # ============================================================================
  # Learning & Patterns
  # ============================================================================

  @doc """
  Returns the current learning state.

  ## Examples

      learning = Mycelial.learning_state(hub)
      learning.patterns_learned
      # => 42
  """
  @spec learning_state(hub()) :: map()
  def learning_state(hub) do
    Hub.learning_state(hub)
  end

  @doc """
  Records a learned pattern.

  ## Examples

      :ok = Mycelial.record_pattern(hub, :drift_detection, %{features: features}, confidence: 0.85)
  """
  @spec record_pattern(hub(), atom(), map(), keyword()) :: :ok
  def record_pattern(hub, pattern_type, pattern_data, opts \\ []) do
    Hub.record_pattern(hub, pattern_type, pattern_data, opts)
  end

  @doc """
  Finds similar patterns in the pattern memory.

  ## Examples

      {:ok, patterns} = Mycelial.find_patterns(hub, :drift_detection, %{features: query})
  """
  @spec find_patterns(hub(), atom(), map(), keyword()) :: {:ok, [map()]}
  def find_patterns(hub, pattern_type, query, opts \\ []) do
    Hub.find_patterns(hub, pattern_type, query, opts)
  end

  # ============================================================================
  # Emergency Controls
  # ============================================================================

  @doc """
  Pauses all signal propagation (emergency control).

  ## Examples

      :ok = Mycelial.pause(hub)
  """
  @spec pause(hub()) :: :ok
  def pause(hub) do
    Hub.pause_propagation(hub)
  end

  @doc """
  Resumes signal propagation.

  ## Examples

      :ok = Mycelial.resume(hub)
  """
  @spec resume(hub()) :: :ok
  def resume(hub) do
    Hub.resume_propagation(hub)
  end

  @doc """
  Isolates a domain from the network.

  ## Examples

      :ok = Mycelial.isolate(hub, :osint_sources)
  """
  @spec isolate(hub(), domain()) :: :ok
  def isolate(hub, domain) do
    Hub.isolate_domain(hub, domain)
  end

  @doc """
  Reconnects an isolated domain.

  ## Examples

      :ok = Mycelial.reconnect(hub, :osint_sources)
  """
  @spec reconnect(hub(), domain()) :: :ok
  def reconnect(hub, domain) do
    Hub.reconnect_domain(hub, domain)
  end

  # ============================================================================
  # Router Operations (Advanced)
  # ============================================================================

  @doc """
  Starts a standalone signal router.

  For advanced use cases where direct router access is needed.

  ## Examples

      {:ok, router} = Mycelial.start_router(pubsub: Phoenix.PubSub)
  """
  @spec start_router(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_router(opts \\ []) do
    SignalRouter.start_link(opts)
  end

  @doc """
  Routes a signal directly through a router.

  ## Examples

      :ok = Mycelial.route(router, signal)
  """
  @spec route(pid(), Signal.t(), keyword()) :: :ok | {:error, term()}
  def route(router, %Signal{} = signal, opts \\ []) do
    SignalRouter.route(router, signal, opts)
  end

  @doc """
  Subscribes a domain to a signal type via router.

  ## Examples

      :ok = Mycelial.subscribe(router, :drift_detected, :my_handler)
  """
  @spec subscribe(pid(), Signal.signal_type(), domain()) :: :ok
  def subscribe(router, signal_type, domain) do
    SignalRouter.subscribe(router, signal_type, domain)
  end

  @doc """
  Returns router statistics.
  """
  @spec router_stats(pid()) :: map()
  def router_stats(router) do
    SignalRouter.stats(router)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Returns all valid signal types.

  ## Examples

      types = Mycelial.signal_types()
      :drift_detected in types
      # => true
  """
  @spec signal_types() :: [Signal.signal_type()]
  def signal_types do
    Signal.valid_types()
  end

  @doc """
  Returns PubSub topics used by the mycelial network.

  ## Examples

      topics = Mycelial.pubsub_topics()
      topics.global
      # => "mycelial:global"
  """
  @spec pubsub_topics() :: map()
  def pubsub_topics do
    Hub.pubsub_topics()
  end

  @doc """
  Validates a signal.

  ## Examples

      {:ok, valid_signal} = Mycelial.validate_signal(signal)
  """
  @spec validate_signal(Signal.t()) :: {:ok, Signal.t()} | {:error, term()}
  def validate_signal(%Signal{} = signal) do
    Signal.validate(signal)
  end
end
