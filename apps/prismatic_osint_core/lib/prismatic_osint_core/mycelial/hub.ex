defmodule PrismaticOsintCore.Mycelial.Hub do
  @moduledoc """
  Unified Mycelial Coordination Hub for ALL OSINT Operations.

  Central nervous system of the OSINT mycelial network, coordinating signals,
  drift detection, fix propagation, and pattern learning across all OSINT domains.

  ## Domain Coordinators

  The hub manages domain-specific coordinators:
  - **czech_legal** - Czech legal registry adapters (Justice, ARES, ISIR, etc.)
  - **network** - Network scanning and reconnaissance tools
  - **visitor** - Visitor intelligence enrichment sources
  - **social** - Social media OSINT sources
  - **business** - Business intelligence sources
  - **eu** - EU-wide registry sources

  ## Signal Types

  - `:source_degraded` - Intelligence source health declined
  - `:drift_detected` - Data format or availability change
  - `:fix_propagated` - Fix applied from one domain to another
  - `:pattern_learned` - New pattern discovered
  - `:consensus_required` - Multi-domain agreement needed
  - `:threat_detected` - Security-relevant signal

  ## Cross-Domain Capabilities

  - Signal propagation between domains (e.g., network scan feeds visitor enrichment)
  - Cross-domain drift detection (correlated failures across domains)
  - Fix propagation (solution in one domain applied to similar patterns in others)
  - Pattern learning (successful strategies shared across the network)
  - Network health aggregation (unified health view of all OSINT operations)

  ## Usage

      # Start the hub
      {:ok, pid} = Hub.start_link([])

      # Register a domain coordinator
      :ok = Hub.register_domain(:czech_legal, %{
        module: PrismaticOsintSources.Mycelial.CzechLegalCoordinator,
        priority: :high,
        sources: 9
      })

      # Propagate a signal across domains
      {:ok, propagation} = Hub.propagate_signal(:source_degraded, %{
        origin_domain: :network,
        source_id: :nmap,
        severity: :warning,
        details: %{response_time_ms: 5000}
      })

      # Detect cross-domain drift
      {:ok, drifts} = Hub.detect_cross_domain_drift()

      # Get network topology
      {:ok, topology} = Hub.get_topology()

      # Learn a pattern
      :ok = Hub.learn_pattern(:network, %{
        type: :rate_limit_evasion,
        strategy: :exponential_backoff,
        effectiveness: 0.95
      })
  """

  use GenServer
  require Logger

  @type signal_type ::
          :source_degraded
          | :drift_detected
          | :fix_propagated
          | :pattern_learned
          | :consensus_required
          | :threat_detected

  @type domain_id :: atom()

  @type domain_config :: %{
          module: module() | nil,
          priority: :critical | :high | :medium | :low,
          sources: non_neg_integer(),
          status: :active | :degraded | :offline,
          registered_at: DateTime.t(),
          last_signal: DateTime.t() | nil,
          health_score: float(),
          metadata: map()
        }

  @type signal :: %{
          id: String.t(),
          type: signal_type(),
          origin_domain: domain_id(),
          payload: map(),
          timestamp: DateTime.t(),
          propagated_to: [domain_id()],
          acknowledged_by: [domain_id()]
        }

  @type hub_state :: %{
          domains: %{domain_id() => domain_config()},
          signals: [signal()],
          cross_domain_drifts: [map()],
          learned_patterns: %{domain_id() => [map()]},
          propagation_log: [map()],
          started_at: DateTime.t(),
          generation: non_neg_integer()
        }

  # ETS table for fast lookups
  @ets_table :mycelial_hub_state
  @signal_history_limit 500
  @drift_history_limit 100
  @propagation_log_limit 200
  @pattern_limit_per_domain 50

  # Health check intervals
  @cross_domain_check_interval :timer.minutes(10)

  # ===== Client API =====

  @doc """
  Start the Mycelial Hub GenServer.

  ## Options

  - `:name` - Process name (defaults to `__MODULE__`)
  - `:domains` - Initial domain configurations to register

  ## Examples

      {:ok, pid} = Hub.start_link([])
      {:ok, pid} = Hub.start_link(name: :my_hub)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Register an OSINT domain coordinator with the hub.

  ## Parameters

  - `domain_id` - Unique atom identifier for the domain
  - `config` - Domain configuration map

  ## Examples

      :ok = Hub.register_domain(:czech_legal, %{
        module: CzechLegalCoordinator,
        priority: :high,
        sources: 9
      })
  """
  @spec register_domain(domain_id(), map()) :: :ok | {:error, term()}
  def register_domain(domain_id, config) when is_atom(domain_id) and is_map(config) do
    GenServer.call(__MODULE__, {:register_domain, domain_id, config}, 15_000)
  end

  @doc """
  Propagate a signal across all registered domains.

  Signals are the primary communication mechanism in the mycelial network.
  Each signal is broadcast to all registered domains and logged for analysis.

  ## Parameters

  - `signal_type` - Type of signal (see `t:signal_type/0`)
  - `payload` - Signal payload with details

  ## Required Payload Keys

  - `:origin_domain` - Domain that originated the signal
  - Any additional domain-specific data

  ## Examples

      {:ok, propagation} = Hub.propagate_signal(:source_degraded, %{
        origin_domain: :network,
        source_id: :nmap,
        severity: :warning
      })
  """
  @spec propagate_signal(signal_type(), map()) :: {:ok, map()} | {:error, term()}
  def propagate_signal(signal_type, payload) when is_atom(signal_type) and is_map(payload) do
    GenServer.call(__MODULE__, {:propagate_signal, signal_type, payload}, 30_000)
  end

  @doc """
  Detect drift patterns that span multiple domains.

  Cross-domain drift indicates systemic issues (e.g., network-wide
  degradation, coordinated source failures, infrastructure problems).

  ## Returns

  - `{:ok, drifts}` - List of detected cross-domain drift patterns
  - `{:error, reason}` - If detection fails

  ## Examples

      {:ok, drifts} = Hub.detect_cross_domain_drift()
      # => {:ok, [%{type: :correlated_degradation, domains: [:network, :visitor], ...}]}
  """
  @spec detect_cross_domain_drift() :: {:ok, [map()]} | {:error, term()}
  def detect_cross_domain_drift do
    GenServer.call(__MODULE__, :detect_cross_domain_drift, 30_000)
  end

  @doc """
  Apply a fix across multiple domains.

  When a fix is discovered in one domain, this propagates it to other
  domains that might benefit from the same solution.

  ## Parameters

  - `fix_type` - Type of fix being applied
  - `fix_data` - Fix details including origin domain and strategy

  ## Examples

      {:ok, result} = Hub.apply_cross_domain_fix(:rate_limit_adjustment, %{
        origin_domain: :czech_legal,
        strategy: :exponential_backoff,
        parameters: %{base_delay_ms: 1000, max_retries: 5}
      })
  """
  @spec apply_cross_domain_fix(atom(), map()) :: {:ok, map()} | {:error, term()}
  def apply_cross_domain_fix(fix_type, fix_data) when is_atom(fix_type) and is_map(fix_data) do
    GenServer.call(__MODULE__, {:apply_cross_domain_fix, fix_type, fix_data}, 60_000)
  end

  @doc """
  Get aggregate health from all registered domains.

  ## Returns

  Map with overall health score, per-domain health, active signals,
  and network statistics.

  ## Examples

      {:ok, health} = Hub.get_network_health()
      # => {:ok, %{
      #   overall_score: 0.92,
      #   overall_status: :healthy,
      #   domains: %{czech_legal: %{score: 0.95, ...}, ...},
      #   active_signals: 3,
      #   ...
      # }}
  """
  @spec get_network_health() :: {:ok, map()}
  def get_network_health do
    GenServer.call(__MODULE__, :get_network_health, 15_000)
  end

  @doc """
  Return the mycelial network topology map.

  Shows all registered domains, their connections, signal flows,
  and the overall network structure.

  ## Examples

      {:ok, topology} = Hub.get_topology()
      # => {:ok, %{
      #   nodes: [%{id: :czech_legal, type: :domain, ...}, ...],
      #   edges: [%{from: :network, to: :visitor, weight: 15}, ...],
      #   ...
      # }}
  """
  @spec get_topology() :: {:ok, map()}
  def get_topology do
    GenServer.call(__MODULE__, :get_topology, 10_000)
  end

  @doc """
  Store a learned pattern for reuse across the network.

  Patterns represent successful strategies, discovered correlations,
  or operational insights that can benefit other domains.

  ## Parameters

  - `domain_id` - Domain where the pattern was learned
  - `pattern` - Pattern data (must include `:type` key)

  ## Examples

      :ok = Hub.learn_pattern(:network, %{
        type: :scan_optimization,
        strategy: :parallel_port_scan,
        effectiveness: 0.92,
        conditions: %{target_count: "> 100"}
      })
  """
  @spec learn_pattern(domain_id(), map()) :: :ok | {:error, term()}
  def learn_pattern(domain_id, pattern) when is_atom(domain_id) and is_map(pattern) do
    GenServer.call(__MODULE__, {:learn_pattern, domain_id, pattern}, 15_000)
  end

  @doc """
  Retrieve learned patterns filtered by domain.

  ## Parameters

  - `domain_id` - Domain to retrieve patterns for, or `:all` for all patterns

  ## Examples

      {:ok, patterns} = Hub.get_learned_patterns(:network)
      {:ok, all_patterns} = Hub.get_learned_patterns(:all)
  """
  @spec get_learned_patterns(domain_id() | :all) :: {:ok, [map()]}
  def get_learned_patterns(domain_id) when is_atom(domain_id) do
    GenServer.call(__MODULE__, {:get_learned_patterns, domain_id}, 15_000)
  end

  @doc """
  Subscribe to hub events via Phoenix.PubSub.

  ## Examples

      :ok = Hub.subscribe()
  """
  @spec subscribe() :: :ok
  def subscribe do
    broadcast_safe(fn ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:hub:events")
    end)
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(keyword()) :: {:ok, hub_state()}
  def init(opts) do
    # Create ETS table for fast cross-process lookups.
    # Handle table already existing (e.g., in tests or restarts).
    # Use try/rescue to handle TOCTOU race between whereis and new/delete.
    case :ets.whereis(@ets_table) do
      :undefined ->
        try do
          :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])
        rescue
          ArgumentError ->
            # Table was created by another process between check and create
            :ets.delete_all_objects(@ets_table)
        end

      _ref ->
        :ets.delete_all_objects(@ets_table)
    end

    initial_domains =
      opts
      |> Keyword.get(:domains, [])
      |> Enum.map(fn {id, config} -> {id, build_domain_config(config)} end)
      |> Enum.into(%{})

    state = %{
      domains: initial_domains,
      signals: [],
      cross_domain_drifts: [],
      learned_patterns: %{},
      propagation_log: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      generation: 0
    }

    # Update ETS with initial state
    update_ets_state(state)

    # Schedule periodic cross-domain checks
    schedule_cross_domain_check()

    Logger.debug("[Mycelial.Hub] Initialized with #{map_size(initial_domains)} domains")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_domain, domain_id, config}, _from, state) do
    domain_config = build_domain_config(config)
    new_domains = Map.put(state.domains, domain_id, domain_config)
    new_state = %{state | domains: new_domains}

    update_ets_state(new_state)

    emit_signal("mycelial:hub:events", %{
      type: :domain_registered,
      domain_id: domain_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    Logger.info("[Mycelial.Hub] Domain registered: #{domain_id}")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:propagate_signal, signal_type, payload}, _from, state) do
    signal = build_signal(signal_type, payload)
    origin = Map.get(payload, :origin_domain)

    # Determine target domains (all except origin)
    target_domains =
      state.domains
      |> Map.keys()
      |> Enum.reject(&(&1 == origin))

    # Propagate to each target
    propagation_results =
      Enum.map(target_domains, fn domain_id ->
        result = deliver_signal_to_domain(domain_id, signal, state)
        {domain_id, result}
      end)

    successful =
      Enum.filter(propagation_results, fn {_, r} -> r == :ok end)
      |> Enum.map(fn {d, _} -> d end)

    failed =
      Enum.filter(propagation_results, fn {_, r} -> r != :ok end)
      |> Enum.map(fn {d, _} -> d end)

    # Update signal with propagation info
    completed_signal = %{
      signal
      | propagated_to: successful,
        acknowledged_by: successful
    }

    # Record propagation
    propagation_record = %{
      signal_id: signal.id,
      signal_type: signal_type,
      origin: origin,
      targets: target_domains,
      successful: successful,
      failed: failed,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_signals = [completed_signal | Enum.take(state.signals, @signal_history_limit - 1)]

    new_log = [
      propagation_record | Enum.take(state.propagation_log, @propagation_log_limit - 1)
    ]

    new_state = %{state | signals: new_signals, propagation_log: new_log}
    update_ets_state(new_state)

    # Emit hub event
    emit_signal("mycelial:hub:events", %{
      type: :signal_propagated,
      signal_type: signal_type,
      origin: origin,
      reached: length(successful),
      failed: length(failed),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    result = %{
      signal_id: signal.id,
      propagated_to: successful,
      failed: failed,
      total_targets: length(target_domains)
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:detect_cross_domain_drift, _from, state) do
    drifts = perform_cross_domain_drift_detection(state)

    new_drifts =
      (drifts ++ state.cross_domain_drifts)
      |> Enum.take(@drift_history_limit)

    new_state = %{state | cross_domain_drifts: new_drifts}

    {:reply, {:ok, drifts}, new_state}
  end

  @impl true
  def handle_call({:apply_cross_domain_fix, fix_type, fix_data}, _from, state) do
    origin = Map.get(fix_data, :origin_domain)

    # Determine which domains can accept this fix type
    applicable_domains =
      state.domains
      |> Map.keys()
      |> Enum.reject(&(&1 == origin))

    results =
      Enum.map(applicable_domains, fn domain_id ->
        result = attempt_cross_domain_fix(domain_id, fix_type, fix_data, state)
        {domain_id, result}
      end)

    successful = Enum.count(results, fn {_, r} -> r == :ok end)
    failed = Enum.count(results, fn {_, r} -> r != :ok end)

    # Record the fix propagation as a signal
    fix_signal =
      build_signal(:fix_propagated, %{
        origin_domain: origin,
        fix_type: fix_type,
        targets: applicable_domains,
        successful: successful,
        failed: failed
      })

    new_signals = [fix_signal | Enum.take(state.signals, @signal_history_limit - 1)]
    new_state = %{state | signals: new_signals}

    result =
      {:ok, %{fix_type: fix_type, successful: successful, failed: failed, results: results}}

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_network_health, _from, state) do
    health = build_network_health(state)
    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:get_topology, _from, state) do
    topology = build_topology(state)
    {:reply, {:ok, topology}, state}
  end

  @impl true
  def handle_call({:learn_pattern, domain_id, pattern}, _from, state) do
    case Map.has_key?(state.domains, domain_id) do
      true ->
        timestamped_pattern =
          Map.put(pattern, :learned_at, DateTime.utc_now() |> DateTime.truncate(:second))

        existing = Map.get(state.learned_patterns, domain_id, [])

        updated =
          [timestamped_pattern | existing]
          |> Enum.take(@pattern_limit_per_domain)

        new_patterns = Map.put(state.learned_patterns, domain_id, updated)
        new_state = %{state | learned_patterns: new_patterns}

        # Propagate pattern_learned signal
        emit_signal("mycelial:hub:events", %{
          type: :pattern_learned,
          domain_id: domain_id,
          pattern_type: Map.get(pattern, :type),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })

        Logger.info(
          "[Mycelial.Hub] Pattern learned in #{domain_id}: #{inspect(Map.get(pattern, :type))}"
        )

        {:reply, :ok, new_state}

      false ->
        {:reply, {:error, :domain_not_registered}, state}
    end
  end

  @impl true
  def handle_call({:get_learned_patterns, :all}, _from, state) do
    all_patterns =
      state.learned_patterns
      |> Enum.flat_map(fn {domain_id, patterns} ->
        Enum.map(patterns, &Map.put(&1, :domain, domain_id))
      end)

    {:reply, {:ok, all_patterns}, state}
  end

  @impl true
  def handle_call({:get_learned_patterns, domain_id}, _from, state) do
    patterns = Map.get(state.learned_patterns, domain_id, [])
    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_info(:cross_domain_check, state) do
    # Perform periodic cross-domain health assessment
    drifts = perform_cross_domain_drift_detection(state)

    new_state =
      if drifts != [] do
        Logger.warning("[Mycelial.Hub] Cross-domain drift detected: #{length(drifts)} patterns")

        new_drifts =
          (drifts ++ state.cross_domain_drifts)
          |> Enum.take(@drift_history_limit)

        %{state | cross_domain_drifts: new_drifts}
      else
        state
      end

    schedule_cross_domain_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp build_domain_config(config) do
    %{
      module: Map.get(config, :module),
      priority: Map.get(config, :priority, :medium),
      sources: Map.get(config, :sources, 0),
      status: :active,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_signal: nil,
      health_score: 1.0,
      metadata: Map.get(config, :metadata, %{})
    }
  end

  defp build_signal(signal_type, payload) do
    %{
      id: generate_signal_id(),
      type: signal_type,
      origin_domain: Map.get(payload, :origin_domain),
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      propagated_to: [],
      acknowledged_by: []
    }
  end

  defp generate_signal_id do
    "sig_" <>
      (:crypto.strong_rand_bytes(8)
       |> Base.hex_encode32(case: :lower, padding: false)
       |> binary_part(0, 12))
  end

  defp deliver_signal_to_domain(domain_id, signal, state) do
    case Map.get(state.domains, domain_id) do
      nil ->
        {:error, :domain_not_found}

      domain_config ->
        # Update domain's last_signal timestamp
        _updated_config = %{
          domain_config
          | last_signal: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Emit domain-specific PubSub event
        emit_signal("mycelial:domain:#{domain_id}", %{
          type: :signal_received,
          signal: signal,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })

        Logger.debug("[Mycelial.Hub] Signal delivered to #{domain_id}: #{signal.type}")

        :ok
    end
  end

  defp perform_cross_domain_drift_detection(state) do
    domains = state.domains
    recent_signals = Enum.take(state.signals, 50)

    drifts = []

    # Pattern 1: Correlated degradation - multiple domains degraded simultaneously
    degraded_domains =
      domains
      |> Enum.filter(fn {_id, config} -> config.health_score < 0.7 end)
      |> Enum.map(fn {id, _} -> id end)

    drifts =
      if length(degraded_domains) >= 2 do
        [
          %{
            type: :correlated_degradation,
            domains: degraded_domains,
            severity: :high,
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            description: "Multiple domains showing degraded health simultaneously"
          }
          | drifts
        ]
      else
        drifts
      end

    # Pattern 2: Signal cascade - rapid succession of similar signals
    signal_clusters = cluster_recent_signals(recent_signals)

    cascade_drifts =
      signal_clusters
      |> Enum.filter(fn {_type, signals} -> length(signals) >= 3 end)
      |> Enum.map(fn {signal_type, clustered_signals} ->
        affected_domains =
          clustered_signals
          |> Enum.map(& &1.origin_domain)
          |> Enum.uniq()

        %{
          type: :signal_cascade,
          signal_type: signal_type,
          domains: affected_domains,
          count: length(clustered_signals),
          severity: if(length(clustered_signals) >= 5, do: :critical, else: :warning),
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          description:
            "Rapid cascade of #{signal_type} signals across #{length(affected_domains)} domains"
        }
      end)

    drifts ++ cascade_drifts
  end

  defp cluster_recent_signals(signals) do
    # Group signals by type within a time window
    now = DateTime.utc_now()

    signals
    |> Enum.filter(fn signal ->
      DateTime.diff(now, signal.timestamp, :second) < 300
    end)
    |> Enum.group_by(& &1.type)
  end

  defp attempt_cross_domain_fix(domain_id, fix_type, fix_data, state) do
    case Map.get(state.domains, domain_id) do
      nil ->
        {:error, :domain_not_found}

      domain_config ->
        # If the domain has a coordinator module, delegate to it
        case domain_config.module do
          nil ->
            Logger.debug("[Mycelial.Hub] No module for #{domain_id}, recording fix intent")

            :ok

          module ->
            if Code.ensure_loaded?(module) and
                 function_exported?(module, :apply_cross_domain_fix, 2) do
              try do
                module.apply_cross_domain_fix(fix_type, fix_data)
              rescue
                e in [
                  UndefinedFunctionError,
                  FunctionClauseError,
                  ArgumentError,
                  RuntimeError,
                  MatchError,
                  KeyError,
                  ErlangError
                ] ->
                  Logger.warning(
                    "[Mycelial.Hub] Fix application failed for #{domain_id}: #{inspect(e)}"
                  )

                  {:error, :fix_application_failed}
              end
            else
              Logger.debug(
                "[Mycelial.Hub] Module #{inspect(module)} does not support cross-domain fixes"
              )

              :ok
            end
        end
    end
  end

  defp build_network_health(state) do
    domain_healths =
      state.domains
      |> Enum.map(fn {id, config} ->
        {id,
         %{
           score: config.health_score,
           status: config.status,
           priority: config.priority,
           sources: config.sources,
           last_signal: config.last_signal
         }}
      end)
      |> Enum.into(%{})

    scores = Enum.map(domain_healths, fn {_, h} -> h.score end)

    overall_score =
      if scores != [] do
        Float.round(Enum.sum(scores) / length(scores), 3)
      else
        0.0
      end

    overall_status =
      cond do
        overall_score >= 0.9 -> :healthy
        overall_score >= 0.7 -> :degraded
        overall_score >= 0.5 -> :warning
        true -> :critical
      end

    active_signals =
      state.signals
      |> Enum.filter(fn s ->
        DateTime.diff(DateTime.utc_now(), s.timestamp, :second) < 3600
      end)
      |> length()

    %{
      overall_score: overall_score,
      overall_status: overall_status,
      domain_count: map_size(state.domains),
      domains: domain_healths,
      active_signals: active_signals,
      total_signals_processed: length(state.signals),
      cross_domain_drifts: length(state.cross_domain_drifts),
      learned_patterns:
        state.learned_patterns
        |> Enum.map(fn {domain, patterns} -> {domain, length(patterns)} end)
        |> Enum.into(%{}),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      generation: state.generation,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp build_topology(state) do
    # Build nodes from domains
    nodes =
      state.domains
      |> Enum.map(fn {id, config} ->
        %{
          id: id,
          type: :domain,
          status: config.status,
          priority: config.priority,
          sources: config.sources,
          health_score: config.health_score
        }
      end)

    # Build edges from signal propagation history
    edge_weights =
      state.propagation_log
      |> Enum.reduce(%{}, fn record, acc ->
        origin = record.origin

        Enum.reduce(record.successful, acc, fn target, inner_acc ->
          key = {origin, target}
          Map.update(inner_acc, key, 1, &(&1 + 1))
        end)
      end)

    edges =
      edge_weights
      |> Enum.map(fn {{from, to}, weight} ->
        %{from: from, to: to, weight: weight, type: :signal_flow}
      end)

    # Hub node (self)
    hub_node = %{
      id: :hub,
      type: :hub,
      status: :active,
      priority: :critical,
      sources: 0,
      health_score: 1.0
    }

    # Hub-to-domain edges
    hub_edges =
      Enum.map(nodes, fn node ->
        %{from: :hub, to: node.id, weight: 1, type: :coordination}
      end)

    %{
      nodes: [hub_node | nodes],
      edges: edges ++ hub_edges,
      total_nodes: length(nodes) + 1,
      total_edges: length(edges) + length(hub_edges),
      density: calculate_density(length(nodes) + 1, length(edges) + length(hub_edges)),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_density(node_count, _edge_count) when node_count <= 1, do: 0.0

  defp calculate_density(node_count, edge_count) do
    max_edges = node_count * (node_count - 1)

    if max_edges > 0 do
      Float.round(edge_count / max_edges, 3)
    else
      0.0
    end
  end

  defp update_ets_state(state) do
    :ets.insert(
      @ets_table,
      {:hub_state,
       %{
         domain_count: map_size(state.domains),
         domains: Map.keys(state.domains),
         signal_count: length(state.signals),
         generation: state.generation,
         updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  defp schedule_cross_domain_check do
    Process.send_after(self(), :cross_domain_check, @cross_domain_check_interval)
  end

  defp emit_signal(topic, signal) do
    broadcast_safe(fn ->
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, signal)
    end)
  end

  defp broadcast_safe(fun) do
    try do
      fun.()
    rescue
      _ in [ArgumentError, RuntimeError] -> :ok
    end
  end
end
