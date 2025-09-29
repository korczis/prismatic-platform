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
        target: "example.com",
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
  - `:performance_alert` - Performance threshold crossed
  - `:business_insight` - New business intelligence generated
  - `:risk_assessment` - Risk evaluation completed
  - `:market_analysis` - Market data analysis finished

  ### Legal Performance Events
  - `:case_status_changed` - Legal case status update
  - `:compliance_alert` - Compliance issue detected
  - `:document_analyzed` - Legal document analysis completed
  - `:evidence_correlated` - Evidence correlation identified
  - `:investigation_milestone` - Investigation progress milestone

  ### Storage Health Events
  - `:backend_health_changed` - Storage backend health status change
  - `:performance_degraded` - Storage performance issues
  - `:capacity_warning` - Storage capacity threshold reached
  - `:migration_completed` - Data migration finished
  - `:backup_completed` - Backup operation finished

  ### AI Agent Events
  - `:conversation_completed` - Agent conversation finished
  - `:memory_updated` - Agent memory state changed
  - `:task_completed` - Agent task execution finished
  - `:coordination_required` - Multi-agent coordination needed
  - `:learning_updated` - Agent learning model updated

  """

  use GenServer
  require Logger

  alias Phoenix.PubSub
  alias PrismaticWeb.Telemetry

  @pubsub_name PrismaticWeb.PubSub

  # Domain-specific topic prefixes
  @domain_topics %{
    osint: "cross_domain:osint",
    enterprise: "cross_domain:enterprise",
    legal: "cross_domain:legal",
    storage: "cross_domain:storage",
    ai: "cross_domain:ai",
    coordination: "cross_domain:coordination",
    metrics: "cross_domain:metrics"
  }

  # Event type classifications for intelligent routing
  @critical_events [
    :threat_detected,
    :breach_detected,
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

  @doc """
  Starts the CrossDomainPubSub GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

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
  @spec subscribe_domains([atom()], keyword()) :: :ok
  def subscribe_domains(domains, opts \\ []) do
    caller_pid = self()
    GenServer.cast(__MODULE__, {:subscribe_domains, caller_pid, domains, opts})
  end

  @doc """
  Broadcasts an OSINT intelligence event to interested subscribers.

  ## Parameters

  - `event_data` - Event data including type and intelligence findings
  - `opts` - Broadcasting options including correlation ID and priority

  ## Examples

      CrossDomainPubSub.broadcast_intelligence(%{
        type: :threat_detected,
        target: "malicious.example.com",
        threat_level: :high,
        findings: %{
          reputation: :malicious,
          threat_types: [:malware, :phishing],
          confidence: 0.95
        }
      })

  """
  @spec broadcast_intelligence(map(), keyword()) :: :ok
  def broadcast_intelligence(event_data, opts \\ []) do
    enhanced_event = enhance_event(event_data, :osint, opts)
    broadcast_event(:osint, enhanced_event)
  end

  @doc """
  Broadcasts an enterprise analytics event to interested subscribers.

  ## Parameters

  - `event_data` - Enterprise event data including metrics and insights
  - `opts` - Broadcasting options

  ## Examples

      CrossDomainPubSub.broadcast_enterprise(%{
        type: :performance_alert,
        metric: :revenue_growth,
        threshold: 10.0,
        current_value: 8.5,
        trend: :declining
      })

  """
  @spec broadcast_enterprise(map(), keyword()) :: :ok
  def broadcast_enterprise(event_data, opts \\ []) do
    enhanced_event = enhance_event(event_data, :enterprise, opts)
    broadcast_event(:enterprise, enhanced_event)
  end

  @doc """
  Broadcasts a legal performance event to interested subscribers.

  ## Parameters

  - `event_data` - Legal event data including case information and status
  - `opts` - Broadcasting options

  ## Examples

      CrossDomainPubSub.broadcast_legal(%{
        type: :compliance_alert,
        case_id: "CASE-2024-001",
        compliance_issue: :data_retention,
        severity: :high,
        remediation_required: true
      })

  """
  @spec broadcast_legal(map(), keyword()) :: :ok
  def broadcast_legal(event_data, opts \\ []) do
    enhanced_event = enhance_event(event_data, :legal, opts)
    broadcast_event(:legal, enhanced_event)
  end

  @doc """
  Broadcasts a storage health event to interested subscribers.

  ## Parameters

  - `event_data` - Storage event data including backend status and metrics
  - `opts` - Broadcasting options

  ## Examples

      CrossDomainPubSub.broadcast_storage(%{
        type: :backend_health_changed,
        backend: :postgresql,
        previous_status: :healthy,
        current_status: :degraded,
        metrics: %{
          response_time: 150,
          error_rate: 0.05
        }
      })

  """
  @spec broadcast_storage(map(), keyword()) :: :ok
  def broadcast_storage(event_data, opts \\ []) do
    enhanced_event = enhance_event(event_data, :storage, opts)
    broadcast_event(:storage, enhanced_event)
  end

  @doc """
  Broadcasts an AI agent event to interested subscribers.

  ## Parameters

  - `event_data` - AI agent event data including agent information and status
  - `opts` - Broadcasting options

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
    enhanced_event = enhance_event(event_data, :ai, opts)
    broadcast_event(:ai, enhanced_event)
  end

  @doc """
  Broadcasts a cross-domain coordination event.

  These events are used for platform-wide coordination that affects multiple domains.

  ## Parameters

  - `event_data` - Coordination event data
  - `opts` - Broadcasting options

  ## Examples

      CrossDomainPubSub.broadcast_coordination(%{
        type: :platform_maintenance,
        maintenance_window: %{
          start: ~U[2024-01-15 02:00:00Z],
          end: ~U[2024-01-15 04:00:00Z]
        },
        affected_domains: [:all]
      })

  """
  @spec broadcast_coordination(map(), keyword()) :: :ok
  def broadcast_coordination(event_data, opts \\ []) do
    enhanced_event = enhance_event(event_data, :coordination, opts)
    broadcast_event(:coordination, enhanced_event)
  end

  @doc """
  Gets current PubSub metrics and statistics.

  Returns comprehensive metrics including:
  - Event broadcast rates by domain
  - Subscriber counts by domain
  - Event type distributions
  - Performance metrics

  ## Returns

  - `{:ok, metrics}` - Current PubSub metrics
  - `{:error, reason}` - Metrics retrieval failure

  """
  @spec get_pubsub_metrics() :: {:ok, map()} | {:error, term()}
  def get_pubsub_metrics do
    GenServer.call(__MODULE__, :get_pubsub_metrics)
  end

  @doc """
  Gets current domain subscription information.

  Returns detailed information about current subscriptions:
  - Active subscribers by domain
  - Subscription filters and options
  - Event delivery statistics

  ## Returns

  - `{:ok, subscriptions}` - Current subscription information
  - `{:error, reason}` - Subscription retrieval failure

  """
  @spec get_subscription_info() :: {:ok, map()} | {:error, term()}
  def get_subscription_info do
    GenServer.call(__MODULE__, :get_subscription_info)
  end

  @doc """
  Correlates events across domains for intelligent analysis.

  This function identifies related events across different domains and
  provides correlation insights for better decision making.

  ## Parameters

  - `event` - The event to find correlations for
  - `time_window` - Time window for correlation search (default: 5 minutes)
  - `domains` - Domains to search for correlations (default: all)

  ## Returns

  - `{:ok, correlations}` - List of correlated events
  - `{:error, reason}` - Correlation analysis failure

  """
  @spec correlate_events(map(), integer(), [atom()]) :: {:ok, [map()]} | {:error, term()}
  def correlate_events(event, time_window \\ 300, domains \\ [:all]) do
    GenServer.call(__MODULE__, {:correlate_events, event, time_window, domains})
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting CrossDomainPubSub with options: #{inspect(opts)}")

    state = %{
      subscribers: %{},
      metrics: init_metrics(),
      event_history: [],
      correlation_cache: %{},
      started_at: DateTime.utc_now()
    }

    # Schedule periodic metrics publishing and cache cleanup
    schedule_metrics_publish()
    schedule_cache_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_cast({:subscribe_domains, caller_pid, domains, opts}, state) do
    subscription = %{
      pid: caller_pid,
      domains: domains,
      opts: opts,
      subscribed_at: DateTime.utc_now()
    }

    # Subscribe to PubSub topics for requested domains
    Enum.each(domains, fn domain ->
      if topic = @domain_topics[domain] do
        PubSub.subscribe(@pubsub_name, topic)
      end
    end)

    updated_subscribers = Map.put(state.subscribers, caller_pid, subscription)
    updated_state = %{state | subscribers: updated_subscribers}

    Logger.debug("Added cross-domain subscription for #{inspect(caller_pid)}: #{inspect(domains)}")

    {:noreply, updated_state}
  end

  @impl true
  def handle_call(:get_pubsub_metrics, _from, state) do
    metrics = get_current_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call(:get_subscription_info, _from, state) do
    subscription_info = %{
      total_subscribers: map_size(state.subscribers),
      subscriptions: state.subscribers,
      domain_distribution: calculate_domain_distribution(state.subscribers)
    }
    {:reply, {:ok, subscription_info}, state}
  end

  @impl true
  def handle_call({:correlate_events, event, time_window, domains}, _from, state) do
    correlations = find_event_correlations(event, time_window, domains, state)
    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_info({:pubsub_event, domain, event}, state) do
    # Handle incoming PubSub events and route to subscribers
    route_to_subscribers(domain, event, state)
    updated_state = update_event_metrics(state, domain, event)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:publish_metrics, state) do
    publish_current_metrics(state)
    schedule_metrics_publish()
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_cache, state) do
    updated_state = cleanup_correlation_cache(state)
    schedule_cache_cleanup()
    {:noreply, updated_state}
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
      |> Map.put(:timestamp, DateTime.utc_now())
      |> Map.put(:broadcast_id, generate_broadcast_id())

    # Add tracing information if enabled
    if Keyword.get(opts, :trace, false) do
      Map.put(enhanced_event, :trace_id, generate_trace_id())
    else
      enhanced_event
    end
  end

  defp broadcast_event(domain, event) do
    topic = @domain_topics[domain]

    if topic do
      # Broadcast to PubSub
      PubSub.broadcast(@pubsub_name, topic, {:cross_domain_event, domain, event})

      # Record telemetry
      :telemetry.execute(
        [:prismatic_web, :cross_domain_pubsub, :event_broadcast],
        %{count: 1, priority: event.priority},
        %{domain: domain, event_type: event.type}
      )

      # Store in event history for correlation analysis
      GenServer.cast(__MODULE__, {:store_event_history, domain, event})

      Logger.debug("Broadcast cross-domain event: #{domain}/#{event.type}")
    else
      Logger.warning("Unknown domain for broadcasting: #{domain}")
    end

    :ok
  end

  defp route_to_subscribers(domain, event, state) do
    relevant_subscribers =
      state.subscribers
      |> Enum.filter(fn {_pid, subscription} ->
        domain in subscription.domains and
        event_matches_filters(event, subscription.opts)
      end)

    Enum.each(relevant_subscribers, fn {pid, subscription} ->
      if process_alive?(pid) do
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

    # Check priority filter
    priority_match =
      case Keyword.get(opts, :priority) do
        nil -> true
        min_priority -> priority_level(event.priority) >= priority_level(min_priority)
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
    cutoff_time = DateTime.add(DateTime.utc_now(), -time_window)

    state.event_history
    |> Enum.filter(fn {timestamp, domain, historical_event} ->
      DateTime.compare(timestamp, cutoff_time) == :gt and
      (domains == [:all] or domain in domains) and
      events_correlated?(event, historical_event)
    end)
    |> Enum.map(fn {timestamp, domain, historical_event} ->
      %{
        event: historical_event,
        domain: domain,
        timestamp: timestamp,
        correlation_score: calculate_correlation_score(event, historical_event)
      }
    end)
    |> Enum.sort_by(& &1.correlation_score, :desc)
  end

  defp events_correlated?(event1, event2) do
    # Simple correlation logic - can be enhanced with ML
    same_correlation_id = event1[:correlation_id] == event2[:correlation_id]
    similar_entities = entities_overlap?(event1, event2)
    related_types = event_types_related?(event1.type, event2.type)

    same_correlation_id or similar_entities or related_types
  end

  defp entities_overlap?(event1, event2) do
    entities1 = extract_entities(event1)
    entities2 = extract_entities(event2)

    MapSet.intersection(entities1, entities2) |> MapSet.size() > 0
  end

  defp extract_entities(event) do
    # Extract entity identifiers from event
    entities = []
    entities = if event[:target], do: [event.target | entities], else: entities
    entities = if event[:case_id], do: [event.case_id | entities], else: entities
    entities = if event[:agent_id], do: [event.agent_id | entities], else: entities
    entities = if event[:backend], do: [event.backend | entities], else: entities

    MapSet.new(entities)
  end

  defp event_types_related?(type1, type2) do
    # Define related event types
    related_groups = [
      [:threat_detected, :breach_detected, :security_alert],
      [:financial_update, :performance_alert, :business_insight],
      [:case_status_changed, :compliance_alert, :investigation_milestone],
      [:backend_health_changed, :performance_degraded, :capacity_warning],
      [:conversation_completed, :memory_updated, :task_completed]
    ]

    Enum.any?(related_groups, fn group ->
      type1 in group and type2 in group
    end)
  end

  defp calculate_correlation_score(event1, event2) do
    # Simple scoring - can be enhanced with more sophisticated algorithms
    score = 0.0

    score = if event1[:correlation_id] == event2[:correlation_id], do: score + 1.0, else: score
    score = if entities_overlap?(event1, event2), do: score + 0.5, else: score
    score = if event_types_related?(event1.type, event2.type), do: score + 0.3, else: score

    score
  end

  defp init_metrics do
    %{
      events_broadcast: %{},
      events_received: %{},
      subscribers_by_domain: %{},
      correlation_requests: 0,
      last_metrics_published: nil
    }
  end

  defp update_event_metrics(state, domain, event) do
    updated_metrics =
      state.metrics
      |> update_in([:events_received, domain], &((&1 || 0) + 1))
      |> update_in([:events_received, event.type], &((&1 || 0) + 1))

    %{state | metrics: updated_metrics}
  end

  defp get_current_metrics(state) do
    Map.merge(state.metrics, %{
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      total_subscribers: map_size(state.subscribers),
      event_history_size: length(state.event_history),
      correlation_cache_size: map_size(state.correlation_cache)
    })
  end

  defp calculate_domain_distribution(subscribers) do
    subscribers
    |> Enum.flat_map(fn {_pid, subscription} -> subscription.domains end)
    |> Enum.frequencies()
  end

  defp publish_current_metrics(state) do
    metrics = get_current_metrics(state)

    # Publish to telemetry
    :telemetry.execute(
      [:prismatic_web, :cross_domain_pubsub, :metrics],
      metrics,
      %{pubsub: __MODULE__}
    )

    # Broadcast metrics event
    broadcast_event(:metrics, %{
      type: :pubsub_metrics,
      metrics: metrics,
      timestamp: DateTime.utc_now()
    })
  end

  defp cleanup_correlation_cache(state) do
    # Remove cache entries older than 1 hour
    cutoff_time = DateTime.add(DateTime.utc_now(), -3600)

    cleaned_cache =
      state.correlation_cache
      |> Enum.reject(fn {_key, %{timestamp: timestamp}} ->
        DateTime.compare(timestamp, cutoff_time) == :lt
      end)
      |> Map.new()

    # Also clean old event history
    cleaned_history =
      state.event_history
      |> Enum.reject(fn {timestamp, _domain, _event} ->
        DateTime.compare(timestamp, cutoff_time) == :lt
      end)

    %{state | correlation_cache: cleaned_cache, event_history: cleaned_history}
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_broadcast_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp generate_trace_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp process_alive?(pid) do
    Process.alive?(pid)
  end

  defp schedule_metrics_publish do
    Process.send_after(self(), :publish_metrics, 60_000) # Every minute
  end

  defp schedule_cache_cleanup do
    Process.send_after(self(), :cleanup_cache, 300_000) # Every 5 minutes
  end
end