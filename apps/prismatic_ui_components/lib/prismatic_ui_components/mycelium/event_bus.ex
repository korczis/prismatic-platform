# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticUiComponents.Mycelium.EventBus do
  @moduledoc """
  Event Bus for UI Component Communication

  Provides pub/sub messaging system for real-time communication between
  UI components and the Prismatic platform ecosystem.
  """

  use GenServer

  @doc """
  Start the event bus service.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Subscribe to events for a component.
  """
  def subscribe(component_id, event_types) do
    GenServer.call(__MODULE__, {:subscribe, component_id, event_types})
  end

  @doc """
  Unsubscribe from all events for a component.
  """
  def unsubscribe_all(subscriptions) do
    GenServer.cast(__MODULE__, {:unsubscribe_all, subscriptions})
  end

  @doc """
  Publish an event to the bus.
  """
  def publish(event_type, data, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:publish, event_type, data, metadata})
  end

  @doc """
  Get event statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Implementation

  @impl true
  def init(opts) do
    state = %{
      subscriptions: %{},
      event_history: :queue.new(),
      stats: %{
        events_published: 0,
        events_delivered: 0,
        active_subscriptions: 0
      },
      opts: opts
    }

    # Start periodic event simulation
    schedule_event_simulation()

    {:ok, state}
  end

  @impl true
  def handle_call({:subscribe, component_id, event_types}, _from, state) do
    subscriptions = do_subscribe(component_id, event_types, state)
    updated_state = update_subscriptions(component_id, event_types, state)
    {:reply, subscriptions, updated_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_cast({:unsubscribe_all, subscriptions}, state) do
    updated_state = do_unsubscribe_all(subscriptions, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:publish, event_type, data, metadata}, state) do
    updated_state = do_publish_event(event_type, data, metadata, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:simulate_events, state) do
    updated_state = simulate_platform_events(state)
    schedule_event_simulation()
    {:noreply, updated_state}
  end

  # Private Implementation

  defp do_subscribe(component_id, event_types, _state) do
    Enum.map(event_types, fn event_type ->
      subscription_id = "#{component_id}_#{event_type}_#{:rand.uniform(10000)}"
      %{
        id: subscription_id,
        component_id: component_id,
        event_type: event_type,
        created_at: DateTime.utc_now()
      }
    end)
  end

  defp update_subscriptions(component_id, event_types, state) do
    current_subs = get_in(state, [:subscriptions, component_id]) || []

    new_subs = Enum.map(event_types, fn event_type ->
      subscription_id = "#{component_id}_#{event_type}_#{:rand.uniform(10000)}"
      %{
        id: subscription_id,
        component_id: component_id,
        event_type: event_type,
        created_at: DateTime.utc_now()
      }
    end)

    updated_subs = current_subs ++ new_subs
    updated_subscriptions = put_in(state, [:subscriptions, component_id], updated_subs)

    # Update stats
    total_subs = Map.values(updated_subscriptions.subscriptions)
                 |> List.flatten()
                 |> length()

    put_in(updated_subscriptions, [:stats, :active_subscriptions], total_subs)
  end

  defp do_unsubscribe_all(subscriptions, state) when is_list(subscriptions) do
    # Remove subscriptions by component IDs
    component_ids = subscriptions
                    |> Enum.map(fn
                      %{component_id: id} -> id
                      %{"component_id" => id} -> id
                      id when is_binary(id) -> id
                    end)
                    |> Enum.uniq()

    updated_subscriptions = Enum.reduce(component_ids, state.subscriptions, fn component_id, acc ->
      Map.delete(acc, component_id)
    end)

    # Update stats
    total_subs = Map.values(updated_subscriptions)
                 |> List.flatten()
                 |> length()

    state
    |> put_in([:subscriptions], updated_subscriptions)
    |> put_in([:stats, :active_subscriptions], total_subs)
  end

  defp do_unsubscribe_all(_subscriptions, state), do: state

  defp do_publish_event(event_type, data, metadata, state) do
    event = %{
      id: "event_#{:rand.uniform(100000)}",
      type: event_type,
      data: data,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    # Find matching subscriptions and notify components
    delivery_count = notify_subscribers(event, state)

    # Add to event history
    updated_history = add_to_history(event, state.event_history)

    # Update stats
    updated_stats = state.stats
                    |> Map.update!(:events_published, &(&1 + 1))
                    |> Map.update!(:events_delivered, &(&1 + delivery_count))

    state
    |> Map.put(:event_history, updated_history)
    |> Map.put(:stats, updated_stats)
  end

  defp notify_subscribers(event, state) do
    matching_subscriptions =
      state.subscriptions
      |> Enum.flat_map(fn {_component_id, subscriptions} -> subscriptions end)
      |> Enum.filter(fn subscription ->
        matches_event_type?(subscription.event_type, event.type)
      end)

    Enum.each(matching_subscriptions, fn subscription ->
      send_event_to_component(subscription.component_id, event)
    end)

    length(matching_subscriptions)
  end

  defp matches_event_type?(subscription_type, event_type) do
    cond do
      subscription_type == event_type -> true
      String.ends_with?(subscription_type, "*") ->
        prefix = String.trim_trailing(subscription_type, "*")
        String.starts_with?(event_type, prefix)
      true -> false
    end
  end

  defp send_event_to_component(component_id, event) do
    # In a real implementation, this would send via Phoenix channels
    # or other real-time communication mechanism
    require Logger
    Logger.debug("Event sent to component #{component_id}: #{event.type}")

    # Simulate sending to frontend via Phoenix PubSub
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "component:#{component_id}",
      {:ui_event, event}
    )
  end

  defp add_to_history(event, history) do
    updated_history = :queue.in(event, history)

    # Keep only last 100 events
    if :queue.len(updated_history) > 100 do
      {_oldest, trimmed_history} = :queue.out(updated_history)
      trimmed_history
    else
      updated_history
    end
  end

  defp schedule_event_simulation do
    Process.send_after(self(), :simulate_events, 5000 + :rand.uniform(10000))
  end

  defp simulate_platform_events(state) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate various platform events
    events_to_simulate = [
      {"security.rating.updated", generate_security_event()},
      {"intelligence.indicator.new", generate_intelligence_event()},
      {"risk.assessment.updated", generate_risk_event()},
      {"network.topology.updated", generate_network_event()},
      {"platform.component.update", generate_component_event()},
      {"threat.feed.updated", generate_threat_feed_event()}
    ]

    # Randomly select and publish 1-3 events
    num_events = :rand.uniform(3)
    selected_events = Enum.take_random(events_to_simulate, num_events)

    Enum.reduce(selected_events, state, fn {event_type, data}, acc_state ->
      do_publish_event(event_type, data, %{source: "platform_simulation"}, acc_state)
    end)
  end

  # Event Data Generators

  defp generate_security_event do
    %{
      domain: "example-#{:rand.uniform(100)}.com",
      old_grade: Enum.random(["A", "B", "C", "D", "F"]),
      new_grade: Enum.random(["A", "B", "C", "D", "F"]),
      score_change: :rand.uniform(100) - 50,
      factors_updated: :rand.uniform(5) + 1
    }
  end

  defp generate_intelligence_event do
    types = ["ip", "domain", "hash", "email"]
    type = Enum.random(types)

    %{
      indicator: %{
        value: generate_indicator_value(type),
        type: type,
        threat_score: :rand.uniform(100),
        confidence: :rand.uniform(100) / 100
      },
      source: Enum.random(["virustotal", "shodan", "censys", "internal"]),
      detection_time: DateTime.utc_now()
    }
  end

  defp generate_risk_event do
    %{
      category: Enum.random(["Web Apps", "Network", "Email", "Cloud", "Mobile"]),
      risk_type: Enum.random(["Vulnerabilities", "Misconfigurations", "Threats", "Compliance"]),
      old_score: :rand.uniform(100),
      new_score: :rand.uniform(100),
      affected_assets: :rand.uniform(10) + 1
    }
  end

  defp generate_network_event do
    %{
      change_type: Enum.random(["node_added", "node_removed", "edge_added", "edge_removed"]),
      node_id: "node_#{:rand.uniform(100)}",
      node_type: Enum.random(["server", "database", "api", "service"]),
      impact_score: :rand.uniform(10)
    }
  end

  defp generate_component_event do
    %{
      component_type: Enum.random(["SecurityRatingCard", "IntelligenceGrid", "RiskHeatmap", "NetworkGraph"]),
      action: Enum.random(["data_refresh", "config_update", "error", "reconnect"]),
      component_id: "component_#{:rand.uniform(1000)}",
      details: %{
        refresh_reason: Enum.random(["scheduled", "user_requested", "error_recovery"]),
        data_source: Enum.random(["osint", "perimeter", "agents", "storage"])
      }
    }
  end

  defp generate_threat_feed_event do
    %{
      feed_name: Enum.random(["global_threats", "targeted_attacks", "malware_signatures", "botnet_activity"]),
      new_indicators_count: :rand.uniform(50) + 10,
      high_priority_indicators: :rand.uniform(10),
      update_type: Enum.random(["full_refresh", "incremental", "emergency"])
    }
  end

  defp generate_indicator_value(type) do
    case type do
      "ip" -> "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
      "domain" -> "malicious-#{:rand.uniform(1000)}.com"
      "hash" -> "sha256:#{Base.encode16(:crypto.strong_rand_bytes(16))}"
      "email" -> "attacker#{:rand.uniform(1000)}@evil.com"
    end
  end
end