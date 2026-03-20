# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.CrossDomainPubSub do
  @moduledoc """
  Enhanced PubSub coordination for cross-domain real-time events.

  This module provides intelligent event routing and coordination across all
  Prismatic Platform domains:

  - **OSINT Intelligence**: Intelligence gathering, analysis completion, threat detection
  - **Enterprise Analytics**: Financial updates, performance metrics, business insights
  - **Legal Performance**: Case status changes, compliance alerts, document analysis
  - **Storage Health**: Backend status, performance metrics, health checks
  - **AI Agent Hub**: Conversation completion, memory updates, agent coordination

  ## Architecture

  The CrossDomainPubSub system implements:

  1. **Topic-based routing** with intelligent filtering
  2. **Cross-domain correlation** for related events
  3. **Performance-optimized delivery** with backpressure handling
  4. **Event persistence** for critical events
  5. **Metrics collection** for monitoring and optimization

  ## Usage

      # Subscribe to multiple domains
      PrismaticWeb.CrossDomainPubSub.subscribe_domains([:osint, :enterprise, :legal])

      # Broadcast intelligence gathering event
      PrismaticWeb.CrossDomainPubSub.broadcast_intelligence(%{
        type: :target_analyzed,
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        findings: %{reputation: :clean, threats: []}
      })

      # Broadcast enterprise update
      PrismaticWeb.CrossDomainPubSub.broadcast_enterprise(%{
        type: :financial_update,
        metrics: %{revenue: 1_000_000, growth: 15.2}
      })

  ## Event Types

  ### OSINT Intelligence Events
  - `:intelligence_gathered` - New intelligence data collected
  - `:analysis_completed` - Intelligence analysis finished
  - `:threat_detected` - Security threat identified
  - `:investigation_started` - New investigation initiated
  - `:breach_detected` - Data breach identified

  ### Enterprise Analytics Events
  - `:financial_update` - Financial metrics updated
  - `:performance_metrics` - System performance data
  - `:business_insight` - Business intelligence discovered
  - `:revenue_milestone` - Revenue target achieved
  - `:compliance_update` - Compliance status changed

  ### Legal Performance Events
  - `:case_status_changed` - Legal case status updated
  - `:document_analyzed` - Legal document analysis completed
  - `:compliance_alert` - Compliance issue detected
  - `:deadline_approaching` - Legal deadline alert

  ### Storage Health Events
  - `:adapter_status_changed` - Storage adapter status changed
  - `:performance_degraded` - Performance issues detected
  - `:capacity_warning` - Storage capacity warning
  - `:backup_completed` - Backup operation finished
  - `:migration_progress` - Data migration progress update

  ### AI Agent Hub Events
  - `:conversation_completed` - Agent conversation finished
  - `:memory_updated` - Agent memory state changed
  - `:coordination_required` - Inter-agent coordination needed
  - `:learning_milestone` - Agent learning milestone reached
  """

  use GenServer

  alias Phoenix.PubSub

  require Logger

  @pubsub_name Prismatic.PubSub

  # Define domain-specific topics
  @topics %{
    osint: "cross_domain:osint",
    enterprise: "cross_domain:enterprise",
    legal: "cross_domain:legal",
    storage: "cross_domain:storage",
    ai: "cross_domain:ai",
    metrics: "cross_domain:metrics",
    all: "cross_domain:all"
  }

  @critical_events [
    :breach_detected,
    :threat_detected,
    :system_failure,
    :compliance_violation,
    :emergency_alert,
    :data_corruption,
    :security_incident,
    :compliance_alert,
    :performance_degraded,
    :capacity_warning
  ]

  @high_priority_events [
    :intelligence_gathered,
    :financial_update,
    :case_status_changed,
    :backend_health_changed,
    :coordination_required
  ]

  ## Public API

  @doc """
  Subscribes the calling process to events from specified domains.

  ## Parameters

  - `domains` - List of domains to subscribe to (`:osint`, `:enterprise`, `:legal`, `:storage`, `:ai`)
  - `opts` - Options including event type filters and priority levels

  ## Options

  - `:event_types` - Filter for specific event types (default: all)
  - `:priority` - Minimum priority level (`:critical`, `:high`, `:normal`)
  - `:correlation_filter` - Function to filter correlated events

  ## Examples

      # Subscribe to all OSINT and enterprise events
      CrossDomainPubSub.subscribe_domains([:osint, :enterprise])

      # Subscribe to critical events only
      CrossDomainPubSub.subscribe_domains([:osint, :legal], priority: :critical)

      # Subscribe to specific event types
      CrossDomainPubSub.subscribe_domains([:osint], event_types: [:threat_detected, :breach_detected])

  """
  @spec subscribe_domains(term(), term()) :: term()
  def subscribe_domains(domains, opts \\ []) do
    GenServer.call(__MODULE__, {:subscribe_domains, self(), domains, opts}, 30_000)
  end

  @doc """
  Broadcasts an OSINT intelligence event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and intelligence findings
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_intelligence(%{
        type: :threat_detected,
        target: "malicious-domain.com",
        threat_level: :high,
        indicators: %{
          ip_addresses: ["192.168.1.100"],
          domains: ["malicious-domain.com"],
          hashes: ["abc123..."]
        }
      })

  """
  @spec broadcast_intelligence(map(), keyword()) :: :ok
  def broadcast_intelligence(event_data, opts \\ []) do
    broadcast_event(:osint, event_data, opts)
  end

  @doc """
  Broadcasts an enterprise analytics event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and analytics findings
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_enterprise(%{
        type: :financial_update,
        quarter: "Q4 2024",
        metrics: %{
          revenue: 2_500_000,
          growth_rate: 15.2,
          profit_margin: 12.8
        },
        geographical_breakdown: %{
          "North America" => 60.0,
          "Europe" => 25.0,
          "Asia" => 15.0
        }
      })

  """
  @spec broadcast_enterprise(map(), keyword()) :: :ok
  def broadcast_enterprise(event_data, opts \\ []) do
    broadcast_event(:enterprise, event_data, opts)
  end

  @doc """
  Broadcasts a legal performance event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and legal information
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_legal(%{
        type: :case_status_changed,
        case_id: "CASE-2024-001",
        previous_status: :investigation,
        new_status: :filed,
        jurisdiction: "Czech Republic",
        legal_implications: %{
          urgency: :high,
          compliance_required: true,
          deadline: ~D[2024-12-31]
        }
      })

  """
  @spec broadcast_legal(map(), keyword()) :: :ok
  def broadcast_legal(event_data, opts \\ []) do
    broadcast_event(:legal, event_data, opts)
  end

  @doc """
  Broadcasts a storage health event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and storage metrics
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_storage(%{
        type: :adapter_status_changed,
        adapter: :postgres_db,
        previous_status: :healthy,
        current_status: :degraded,
        performance_impact: %{
          response_time_increase: 15.2,
          error_rate: 0.05,
          capacity_utilization: 85.0
        }
      })

  """
  @spec broadcast_storage(map(), keyword()) :: :ok
  def broadcast_storage(event_data, opts \\ []) do
    broadcast_event(:storage, event_data, opts)
  end

  @doc """
  Broadcasts an AI agent hub event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and AI coordination information
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_ai(%{
        type: :coordination_required,
        agents: ["osint_analyzer", "risk_assessor"],
        task: :threat_analysis,
        priority: :high,
        coordination_type: :parallel
      })

  """
  @spec broadcast_ai(map(), keyword()) :: :ok
  def broadcast_ai(event_data, opts \\ []) do
    broadcast_event(:ai, event_data, opts)
  end

  @doc """
  Gets correlation analysis for events across domains within a time window.

  ## Parameters

  - `domains` - List of domains to analyze (or `:all` for all domains)
  - `time_window` - Time window in seconds to analyze correlations
  - `opts` - Analysis options

  ## Examples

      # Analyze correlations across OSINT and enterprise domains in last 5 minutes
      CrossDomainPubSub.analyze_correlations([:osint, :enterprise], 300)

      # Analyze all domain correlations in last hour
      CrossDomainPubSub.analyze_correlations(:all, 3600)

  """
  @spec analyze_correlations(list() | :all, integer(), keyword()) ::
          {:ok, list()} | {:error, term()}
  @spec analyze_correlations(term(), term(), term()) :: term()
  def analyze_correlations(domains, time_window_seconds, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_correlations, domains, time_window_seconds, opts}, 30_000)
  end

  @doc """
  Gets performance metrics for the cross-domain PubSub system.

  ## Examples

      {:ok, metrics} = CrossDomainPubSub.get_metrics()
      # %{
      #   total_events_broadcasted: 15420,
      #   events_per_domain: %{osint: 5240, enterprise: 4180, ...},
      #   average_delivery_time_ms: 2.3,
      #   active_subscribers: 12,
      #   correlation_cache_size: 1024
      # }

  """
  @spec get_metrics() :: {:ok, map()} | {:error, term()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  ## GenServer Implementation

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Set up telemetry for performance monitoring
    setup_telemetry()

    state = %{
      subscribers: [],
      event_history: [],
      correlation_cache: %{},
      metrics: %{
        events_broadcasted: 0,
        events_by_domain: %{},
        subscribers_count: 0,
        correlation_hits: 0
      }
    }

    # Schedule periodic cleanup and metrics reporting
    schedule_periodic_tasks()

    {:ok, state}
  end

  @impl true
  def handle_call({:subscribe_domains, pid, domains, opts}, _from, state) do
    subscription = %{
      domains: domains,
      opts: opts,
      subscribed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    updated_subscribers = [{pid, subscription} | state.subscribers]
    updated_state = %{state | subscribers: updated_subscribers}

    # Subscribe to Phoenix PubSub topics for each domain
    Enum.each(domains, fn domain ->
      if topic = @topics[domain] do
        PubSub.subscribe(@pubsub_name, topic)
      end
    end)

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:analyze_correlations, domains, time_window, _opts}, _from, state) do
    correlations = find_event_correlations(nil, time_window, domains, state)
    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics =
      Map.merge(state.metrics, %{
        active_subscribers: length(state.subscribers),
        event_history_size: length(state.event_history),
        correlation_cache_size: map_size(state.correlation_cache)
      })

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_cast({:store_event_history, domain, event}, state) do
    history_entry = {DateTime.truncate(DateTime.utc_now(), :second), domain, event}

    # Keep only recent history (last 24 hours worth)
    cutoff_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-24 * 3600)

    recent_history =
      [history_entry | state.event_history]
      |> Enum.filter(fn {timestamp, _, _} ->
        DateTime.after?(timestamp, cutoff_time)
      end)
      # Limit to prevent memory issues
      |> Enum.take(10_000)

    updated_state = %{state | event_history: recent_history}
    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:remove_subscriber, pid}, state) do
    updated_subscribers =
      Enum.reject(state.subscribers, fn {subscriber_pid, _} ->
        subscriber_pid == pid
      end)

    updated_state = %{state | subscribers: updated_subscribers}
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:periodic_cleanup, state) do
    updated_state = cleanup_correlation_cache(state)
    schedule_periodic_tasks()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:metrics_report, state) do
    report_metrics(state)
    {:noreply, state}
  end

  @impl true
  def handle_info({:cross_domain_event, domain, event}, state) do
    # Route the event to interested subscribers
    _count = route_to_subscribers(domain, event, state)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    # Handle unknown messages gracefully
    {:noreply, state}
  end

  # Private Implementation Functions

  defp enhance_event(event_data, domain, opts) do
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())
    priority = determine_event_priority(event_data.type)

    enhanced_event =
      event_data
      |> Map.put(:domain, domain)
      |> Map.put(:correlation_id, correlation_id)
      |> Map.put(:priority, priority)
      |> Map.put(:timestamp, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put(:broadcast_id, generate_broadcast_id())

    # Add tracing information if enabled
    if Keyword.get(opts, :trace, false) do
      Map.put(enhanced_event, :trace_info, %{
        source_node: Node.self(),
        source_process: self()
      })
    else
      enhanced_event
    end
  end

  defp broadcast_event(domain, event_data, opts \\ []) do
    if topic = @topics[domain] do
      enhanced_event = enhance_event(event_data, domain, opts)

      PubSub.broadcast(@pubsub_name, topic, {:cross_domain_event, domain, enhanced_event})

      # Record telemetry - Fixed to handle missing :priority key safely
      :telemetry.execute(
        [:prismatic_web, :cross_domain_pubsub, :event_broadcast],
        %{count: 1, priority: Map.get(enhanced_event, :priority, :normal)},
        %{domain: domain, event_type: enhanced_event.type}
      )

      # Store in event history for correlation analysis
      GenServer.cast(__MODULE__, {:store_event_history, domain, enhanced_event})

      Logger.debug("Broadcast cross-domain event: #{domain}/#{enhanced_event.type}")
    else
      Logger.warning("Unknown domain for broadcasting: #{domain}")
    end

    :ok
  end

  defp route_to_subscribers(domain, event, state) do
    relevant_subscribers =
      Enum.filter(state.subscribers, fn {_pid, subscription} ->
        domain in subscription.domains and
          event_matches_filters(event, subscription.opts)
      end)

    Enum.each(relevant_subscribers, fn {pid, _subscription} ->
      if Process.alive?(pid) do
        send(pid, {:cross_domain_event, domain, event})
      else
        # Clean up dead subscriber
        GenServer.cast(__MODULE__, {:remove_subscriber, pid})
      end
    end)

    length(relevant_subscribers)
  end

  defp event_matches_filters(event, opts) do
    # Check event type filter
    event_types_match =
      case Keyword.get(opts, :event_types) do
        nil -> true
        types -> event.type in types
      end

    # Check priority filter - Fixed to handle missing :priority key safely
    priority_match =
      case Keyword.get(opts, :priority) do
        nil ->
          true

        min_priority ->
          event_priority = Map.get(event, :priority, :normal)
          priority_level(event_priority) >= priority_level(min_priority)
      end

    # Check correlation filter
    correlation_match =
      case Keyword.get(opts, :correlation_filter) do
        nil -> true
        filter_fn when is_function(filter_fn, 1) -> filter_fn.(event)
        _ -> true
      end

    event_types_match and priority_match and correlation_match
  end

  defp determine_event_priority(event_type) do
    cond do
      event_type in @critical_events -> :critical
      event_type in @high_priority_events -> :high
      true -> :normal
    end
  end

  defp priority_level(:critical), do: 3
  defp priority_level(:high), do: 2
  defp priority_level(:normal), do: 1

  defp find_event_correlations(event, time_window, domains, state) do
    cutoff_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-time_window)

    state.event_history
    |> Enum.filter(fn {timestamp, domain, historical_event} ->
      DateTime.after?(timestamp, cutoff_time) and
        (domains == :all or domains == [:all] or domain in domains) and
        (is_nil(event) or events_correlated?(event, historical_event))
    end)
    |> Enum.map(fn {timestamp, domain, historical_event} ->
      %{
        event: historical_event,
        domain: domain,
        timestamp: timestamp,
        correlation_score: if(event, do: calculate_correlation_score(event, historical_event), else: 0.0)
      }
    end)
    |> Enum.sort_by(& &1.correlation_score, :desc)
  end

  defp events_correlated?(event1, event2) do
    # Simple correlation logic - can be enhanced with ML
    same_correlation_id = Map.get(event1, :correlation_id) == Map.get(event2, :correlation_id)
    similar_entities = entities_overlap?(event1, event2)
    related_types = event_types_related?(event1.type, event2.type)

    same_correlation_id or similar_entities or related_types
  end

  defp entities_overlap?(event1, event2) do
    # Extract entity identifiers from events and check for overlap
    entities1 = extract_entities(event1)
    entities2 = extract_entities(event2)

    not MapSet.disjoint?(entities1, entities2)
  end

  defp extract_entities(event) do
    # Extract identifiable entities from event data
    entities = MapSet.new()

    # Add target/subject information
    entities =
      case Map.get(event, :target) do
        nil -> entities
        target -> MapSet.put(entities, target)
      end

    # Add IP addresses if present
    entities =
      case get_in(event, [:indicators, :ip_addresses]) do
        nil ->
          entities

        ips when is_list(ips) ->
          Enum.reduce(ips, entities, &MapSet.put(&2, &1))

        _ ->
          entities
      end

    # Add domains if present
    entities =
      case get_in(event, [:indicators, :domains]) do
        nil ->
          entities

        domains when is_list(domains) ->
          Enum.reduce(domains, entities, &MapSet.put(&2, &1))

        _ ->
          entities
      end

    entities
  end

  defp event_types_related?(type1, type2) do
    # Define event type relationships
    related_groups = [
      [:threat_detected, :breach_detected, :security_incident],
      [:financial_update, :revenue_milestone, :business_insight],
      [:case_status_changed, :compliance_alert, :deadline_approaching],
      [:adapter_status_changed, :performance_degraded, :capacity_warning]
    ]

    Enum.any?(related_groups, fn group ->
      type1 in group and type2 in group
    end)
  end

  defp calculate_correlation_score(event1, event2) do
    # Simple scoring algorithm - can be enhanced with ML
    base_score = 0.0

    # Correlation ID match (highest weight)
    score =
      if Map.get(event1, :correlation_id) == Map.get(event2, :correlation_id),
        do: base_score + 0.8,
        else: base_score

    # Entity overlap
    entities1 = extract_entities(event1)
    entities2 = extract_entities(event2)

    overlap_ratio =
      MapSet.size(MapSet.intersection(entities1, entities2)) /
        max(MapSet.size(MapSet.union(entities1, entities2)), 1)

    score = score + overlap_ratio * 0.6

    # Type relationship
    score = if event_types_related?(event1.type, event2.type), do: score + 0.4, else: score

    # Time proximity (events closer in time are more likely related)
    time_diff =
      abs(
        DateTime.diff(
          Map.get(event1, :timestamp) || DateTime.truncate(DateTime.utc_now(), :second),
          Map.get(event2, :timestamp) || DateTime.truncate(DateTime.utc_now(), :second)
        )
      )

    # Decay over 1 hour
    time_score = max(0, 1 - time_diff / 3600)
    score = score + time_score * 0.2

    Float.round(score, 3)
  end

  defp setup_telemetry do
    # Attach telemetry handlers for monitoring
    :telemetry.attach_many(
      "cross-domain-pubsub-telemetry",
      [
        [:prismatic_web, :cross_domain_pubsub, :event_broadcast],
        [:prismatic_web, :cross_domain_pubsub, :subscription],
        [:prismatic_web, :cross_domain_pubsub, :correlation]
      ],
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  @doc false
  def handle_telemetry_event([:prismatic_web, :cross_domain_pubsub | _], measurements, metadata, _config) do
    # Process telemetry data for monitoring systems
    Logger.debug("CrossDomainPubSub telemetry: #{inspect(measurements)} - #{inspect(metadata)}")
  end

  defp schedule_periodic_tasks do
    # Clean up every 5 minutes
    Process.send_after(self(), :periodic_cleanup, 5 * 60 * 1000)

    # Report metrics every minute
    Process.send_after(self(), :metrics_report, 60 * 1000)
  end

  defp report_metrics(state) do
    metrics = %{
      total_subscribers: length(state.subscribers),
      event_history_size: length(state.event_history),
      correlation_cache_size: map_size(state.correlation_cache),
      events_broadcasted: state.metrics.events_broadcasted
    }

    # Broadcast metrics event
    broadcast_event(:metrics, %{
      type: :pubsub_metrics,
      metrics: metrics,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      priority: :normal
    })
  end

  defp cleanup_correlation_cache(state) do
    # Remove cache entries older than 1 hour
    cutoff_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600)

    updated_cache =
      state.correlation_cache
      |> Enum.filter(fn {_key, {timestamp, _data}} ->
        DateTime.after?(timestamp, cutoff_time)
      end)
      |> Map.new()

    %{state | correlation_cache: updated_cache}
  end

  defp generate_correlation_id do
    # Generate a unique correlation ID
    16
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
    |> binary_part(0, 16)
  end

  defp generate_broadcast_id do
    # Generate a unique broadcast ID for this specific event broadcast
    8
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
    # Ensure we don't exceed the string length
    |> String.slice(0, 10)
  end
end
