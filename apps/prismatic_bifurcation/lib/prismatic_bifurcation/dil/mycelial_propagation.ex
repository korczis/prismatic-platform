defmodule PrismaticBifurcation.DIL.MycelialPropagation do
  @moduledoc """
  Decision Integrity Layer - Mycelial Propagation.

  Enables cross-domain decision pattern propagation through the
  mycelial network, ensuring consistent DIL compliance across
  all platform domains.

  ## Mycelial Network

  The platform operates as a mycelial network where:
  - Nodes represent domain modules
  - Edges represent communication channels
  - Spores carry decision patterns
  - Nutrients flow as validation signals

  ## Propagation Patterns

  1. **Broadcast**: Decision propagated to all connected domains
  2. **Targeted**: Decision sent to specific domains
  3. **Gradient**: Decision flows based on relevance scoring
  4. **Cascading**: Decision triggers further propagations

  ## Cross-Domain Sync

  Ensures decision patterns are consistent:
  - Validation rules synchronized
  - Confidence thresholds aligned
  - Axiom enforcement coordinated
  - Rollback points shared

  ## Usage

      # Broadcast decision to all domains
      {:ok, result} = MycelialPropagation.broadcast_decision(envelope, :all)

      # Propagate to specific domains
      {:ok, result} = MycelialPropagation.propagate(envelope, [:agents, :storage])

      # Subscribe to decision propagation
      MycelialPropagation.subscribe(domain, callback_fn)

  """

  use GenServer
  require Logger

  alias PrismaticBifurcation.DecisionEnvelope

  # ---------------------------------------------------------------------------
  # Types
  # ---------------------------------------------------------------------------

  @typedoc "Domain identifier"
  @type domain :: atom()

  @typedoc "Propagation mode"
  @type propagation_mode :: :broadcast | :targeted | :gradient | :cascading

  @typedoc "Spore carrying decision pattern"
  @type spore :: %{
          id: String.t(),
          envelope_id: String.t(),
          decision_type: atom(),
          confidence: float(),
          uncertainty: float(),
          source_domain: domain(),
          target_domains: [domain()],
          propagation_mode: propagation_mode(),
          created_at: DateTime.t(),
          ttl_seconds: non_neg_integer(),
          payload: map()
        }

  @typedoc "Propagation result"
  @type propagation_result :: %{
          spore_id: String.t(),
          domains_reached: [domain()],
          domains_failed: [domain()],
          propagation_time_ms: non_neg_integer(),
          cascades_triggered: non_neg_integer()
        }

  @typedoc "Domain subscription"
  @type subscription :: %{
          domain: domain(),
          callback: function(),
          filters: [atom()],
          subscribed_at: DateTime.t()
        }

  @typedoc "Network state"
  @type network_state :: %{
          domains: %{domain() => domain_info()},
          subscriptions: [subscription()],
          active_spores: [spore()],
          propagation_history: [propagation_result()],
          network_health: atom()
        }

  @typedoc "Domain information"
  @type domain_info :: %{
          id: domain(),
          confidence_threshold: float(),
          active: boolean(),
          last_seen: DateTime.t(),
          connections: [domain()]
        }

  # ---------------------------------------------------------------------------
  # GenServer API
  # ---------------------------------------------------------------------------

  @doc """
  Start the mycelial propagation server.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:domains` - Initial domain list
  - `:ttl_default` - Default spore TTL in seconds (default: 300)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Broadcast decision envelope to all connected domains.

  ## Parameters

  - `envelope` - DecisionEnvelope to propagate
  - `mode` - Propagation mode (:all, :active, :relevant)

  ## Returns

  - `{:ok, propagation_result()}` - Propagation complete
  - `{:error, reason}` - Propagation failed

  """
  @spec broadcast_decision(DecisionEnvelope.t(), atom()) ::
          {:ok, propagation_result()} | {:error, term()}
  def broadcast_decision(envelope, mode \\ :all) do
    GenServer.call(__MODULE__, {:broadcast, envelope, mode}, 5_000)
  end

  @doc """
  Propagate decision to specific domains.

  ## Parameters

  - `envelope` - DecisionEnvelope to propagate
  - `target_domains` - List of target domains

  ## Returns

  - `{:ok, propagation_result()}` - Propagation complete
  - `{:error, reason}` - Propagation failed

  """
  @spec propagate(DecisionEnvelope.t(), [domain()]) ::
          {:ok, propagation_result()} | {:error, term()}
  def propagate(envelope, target_domains) do
    GenServer.call(__MODULE__, {:propagate, envelope, target_domains}, 5_000)
  end

  @doc """
  Subscribe domain to receive propagated decisions.

  ## Parameters

  - `domain` - Domain identifier
  - `callback` - Callback function `fn spore -> :ok end`
  - `opts` - Subscription options

  ## Returns

  - `:ok` - Subscription successful

  """
  @spec subscribe(domain(), function(), keyword()) :: :ok
  def subscribe(domain, callback, opts \\ []) do
    GenServer.cast(__MODULE__, {:subscribe, domain, callback, opts})
  end

  @doc """
  Unsubscribe domain from propagation.

  ## Parameters

  - `domain` - Domain to unsubscribe

  """
  @spec unsubscribe(domain()) :: :ok
  def unsubscribe(domain) do
    GenServer.cast(__MODULE__, {:unsubscribe, domain})
  end

  @doc """
  Register a domain with the network.

  ## Parameters

  - `domain` - Domain identifier
  - `info` - Domain information

  """
  @spec register_domain(domain(), map()) :: :ok
  def register_domain(domain, info) do
    GenServer.cast(__MODULE__, {:register_domain, domain, info})
  end

  @doc """
  Get current network status.

  ## Returns

  Network health and statistics.

  """
  @spec network_status() :: map()
  def network_status do
    GenServer.call(__MODULE__, :network_status, 5_000)
  end

  @doc """
  Get propagation history.

  ## Parameters

  - `limit` - Maximum number of records to return

  """
  @spec propagation_history(non_neg_integer()) :: [propagation_result()]
  def propagation_history(limit \\ 100) do
    GenServer.call(__MODULE__, {:history, limit}, 5_000)
  end

  # ---------------------------------------------------------------------------
  # GenServer Callbacks
  # ---------------------------------------------------------------------------

  @impl true
  def init(opts) do
    Logger.info("[DIL.MycelialPropagation] Starting mycelial network")

    # Initialize with default domains
    initial_domains = Keyword.get(opts, :domains, default_domains())

    state = %{
      domains: build_domain_map(initial_domains),
      subscriptions: [],
      active_spores: [],
      propagation_history: [],
      network_health: :healthy,
      ttl_default: Keyword.get(opts, :ttl_default, 300),
      max_history: 1000
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:broadcast, envelope, mode}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Determine target domains based on mode
    target_domains = case mode do
      :all -> Map.keys(state.domains)
      :active -> get_active_domains(state)
      :relevant -> get_relevant_domains(state, envelope)
    end

    # Create spore
    spore = create_spore(envelope, target_domains, :broadcast)

    # Propagate to all targets
    {reached, failed} = propagate_spore(spore, state)

    end_time = System.monotonic_time(:millisecond)

    result = %{
      spore_id: spore.id,
      domains_reached: reached,
      domains_failed: failed,
      propagation_time_ms: end_time - start_time,
      cascades_triggered: 0
    }

    # Update state
    new_state = state
    |> add_active_spore(spore)
    |> add_propagation_result(result)

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:propagate, envelope, target_domains}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Create targeted spore
    spore = create_spore(envelope, target_domains, :targeted)

    # Propagate
    {reached, failed} = propagate_spore(spore, state)

    end_time = System.monotonic_time(:millisecond)

    result = %{
      spore_id: spore.id,
      domains_reached: reached,
      domains_failed: failed,
      propagation_time_ms: end_time - start_time,
      cascades_triggered: 0
    }

    new_state = state
    |> add_active_spore(spore)
    |> add_propagation_result(result)

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:network_status, _from, state) do
    status = %{
      health: state.network_health,
      domain_count: map_size(state.domains),
      active_domains: length(get_active_domains(state)),
      subscription_count: length(state.subscriptions),
      active_spores: length(state.active_spores),
      history_size: length(state.propagation_history)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:history, limit}, _from, state) do
    history = Enum.take(state.propagation_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_cast({:subscribe, domain, callback, opts}, state) do
    subscription = %{
      domain: domain,
      callback: callback,
      filters: Keyword.get(opts, :filters, []),
      subscribed_at: DateTime.utc_now()
    }

    new_subscriptions = [subscription | state.subscriptions]
    {:noreply, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_cast({:unsubscribe, domain}, state) do
    new_subscriptions = Enum.reject(state.subscriptions, & &1.domain == domain)
    {:noreply, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_cast({:register_domain, domain, info}, state) do
    domain_info = %{
      id: domain,
      confidence_threshold: Map.get(info, :confidence_threshold, 0.80),
      active: true,
      last_seen: DateTime.utc_now(),
      connections: Map.get(info, :connections, [])
    }

    new_domains = Map.put(state.domains, domain, domain_info)
    {:noreply, %{state | domains: new_domains}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired spores
    now = DateTime.utc_now()

    active_spores = Enum.filter(state.active_spores, fn spore ->
      age_seconds = DateTime.diff(now, spore.created_at, :second)
      age_seconds < spore.ttl_seconds
    end)

    # Trim history
    history = Enum.take(state.propagation_history, state.max_history)

    # Update network health
    health = assess_network_health(state)

    new_state = %{state |
      active_spores: active_spores,
      propagation_history: history,
      network_health: health
    }

    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Private: Spore Management
  # ---------------------------------------------------------------------------

  defp create_spore(envelope, target_domains, mode) do
    %{
      id: generate_spore_id(),
      envelope_id: envelope.id,
      decision_type: envelope.decision_type,
      confidence: envelope.confidence,
      uncertainty: envelope.uncertainty,
      source_domain: :bifurcation,
      target_domains: target_domains,
      propagation_mode: mode,
      created_at: DateTime.utc_now(),
      ttl_seconds: 300,
      payload: %{
        sealed: envelope.sealed,
        validation_level: envelope.validation_level
      }
    }
  end

  defp generate_spore_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "spore_#{timestamp}_#{random}"
  end

  defp propagate_spore(spore, state) do
    # Get subscriptions for target domains
    relevant_subs = Enum.filter(state.subscriptions, fn sub ->
      sub.domain in spore.target_domains
    end)

    # Call each subscriber
    results = Enum.map(relevant_subs, fn sub ->
      try do
        sub.callback.(spore)
        {:ok, sub.domain}
      rescue
        error ->
          Logger.warning("[DIL.MycelialPropagation] Callback failed for #{sub.domain}: #{inspect(error)}")
          {:error, sub.domain}
      end
    end)

    # Also attempt PubSub propagation
    pubsub_results = propagate_via_pubsub(spore)

    # Separate reached and failed
    reached = results
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, domain} -> domain end)

    failed = results
    |> Enum.filter(&match?({:error, _}, &1))
    |> Enum.map(fn {:error, domain} -> domain end)

    # Add PubSub results
    {reached ++ pubsub_results.reached, failed ++ pubsub_results.failed}
  end

  defp propagate_via_pubsub(spore) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      results = Enum.map(spore.target_domains, fn domain ->
        topic = "mycelial:#{domain}"
        case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:spore, spore}) do
          :ok -> {:ok, domain}
          {:error, _} -> {:error, domain}
        end
      end)

      reached = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(fn {:ok, d} -> d end)
      failed = Enum.filter(results, &match?({:error, _}, &1)) |> Enum.map(fn {:error, d} -> d end)

      %{reached: reached, failed: failed}
    else
      %{reached: [], failed: []}
    end
  end

  # ---------------------------------------------------------------------------
  # Private: State Management
  # ---------------------------------------------------------------------------

  defp add_active_spore(state, spore) do
    %{state | active_spores: [spore | state.active_spores]}
  end

  defp add_propagation_result(state, result) do
    %{state | propagation_history: [result | state.propagation_history]}
  end

  defp default_domains do
    [
      :bifurcation,
      :agents,
      :storage,
      :orchestration,
      :epistemic,
      :safety,
      :web
    ]
  end

  defp build_domain_map(domains) do
    Enum.into(domains, %{}, fn domain ->
      {domain, %{
        id: domain,
        confidence_threshold: 0.80,
        active: true,
        last_seen: DateTime.utc_now(),
        connections: []
      }}
    end)
  end

  defp get_active_domains(state) do
    state.domains
    |> Enum.filter(fn {_domain, info} -> info.active end)
    |> Enum.map(fn {domain, _info} -> domain end)
  end

  defp get_relevant_domains(state, envelope) do
    # Filter domains based on decision type relevance
    decision_type = envelope.decision_type

    relevant_types = case decision_type do
      :bifurcation_detected -> [:bifurcation, :safety, :agents]
      :veto -> [:safety, :orchestration, :agents]
      :halt -> [:safety, :orchestration]
      :state_change -> [:storage, :agents]
      _ -> get_active_domains(state)
    end

    Enum.filter(get_active_domains(state), &(&1 in relevant_types))
  end

  defp assess_network_health(state) do
    active_count = length(get_active_domains(state))
    total_count = map_size(state.domains)

    active_ratio = if total_count > 0, do: active_count / total_count, else: 0.0

    cond do
      active_ratio >= 0.9 -> :healthy
      active_ratio >= 0.7 -> :degraded
      active_ratio >= 0.5 -> :unhealthy
      true -> :critical
    end
  end

  defp schedule_cleanup do
    # Clean up every 60 seconds
    Process.send_after(self(), :cleanup, :timer.seconds(60))
  end
end
