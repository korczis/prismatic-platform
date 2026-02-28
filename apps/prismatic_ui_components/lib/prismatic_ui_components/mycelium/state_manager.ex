defmodule PrismaticUiComponents.Mycelium.StateManager do
  @moduledoc """
  State Manager for UI Components

  Manages cross-component state synchronization and provides
  centralized state management for the mycelialized UI ecosystem.
  """

  use GenServer

  @doc """
  Start the state manager service.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Set state for a component.
  """
  def set_component_state(component_id, state) do
    GenServer.cast(__MODULE__, {:set_state, component_id, state})
  end

  @doc """
  Get state for a component.
  """
  def get_component_state(component_id) do
    GenServer.call(__MODULE__, {:get_state, component_id})
  end

  @doc """
  Update partial state for a component.
  """
  def update_component_state(component_id, updates) do
    GenServer.cast(__MODULE__, {:update_state, component_id, updates})
  end

  @doc """
  Subscribe to state changes for a component.
  """
  def subscribe_to_state_changes(component_id, subscriber_pid) do
    GenServer.call(__MODULE__, {:subscribe_state, component_id, subscriber_pid})
  end

  @doc """
  Get global application state.
  """
  def get_global_state do
    GenServer.call(__MODULE__, :get_global_state)
  end

  # Server Implementation

  @impl true
  def init(opts) do
    state = %{
      component_states: %{},
      state_subscribers: %{},
      global_state: initialize_global_state(),
      state_history: :queue.new(),
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:set_state, component_id, component_state}, state) do
    updated_state = do_set_component_state(component_id, component_state, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:update_state, component_id, updates}, state) do
    updated_state = do_update_component_state(component_id, updates, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_call({:get_state, component_id}, _from, state) do
    component_state = Map.get(state.component_states, component_id, %{})
    {:reply, component_state, state}
  end

  @impl true
  def handle_call({:subscribe_state, component_id, subscriber_pid}, _from, state) do
    updated_state = do_subscribe_to_state(component_id, subscriber_pid, state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_global_state, _from, state) do
    {:reply, state.global_state, state}
  end

  # Private Implementation

  defp initialize_global_state do
    %{
      platform: %{
        status: "active",
        version: "0.6.0",
        uptime: DateTime.utc_now()
      },
      user: %{
        theme: "dark",
        language: "en",
        timezone: "UTC"
      },
      dashboard: %{
        layout: "grid",
        refresh_interval: 30_000,
        auto_refresh: true
      },
      security: %{
        threat_level: "medium",
        active_incidents: 0,
        last_scan: DateTime.utc_now()
      },
      intelligence: %{
        feed_status: "active",
        indicators_processed_today: 1250,
        high_confidence_alerts: 15
      }
    }
  end

  defp do_set_component_state(component_id, component_state, state) do
    # Store previous state for history
    previous_state = Map.get(state.component_states, component_id)

    # Update component state
    updated_component_states = Map.put(state.component_states, component_id, component_state)

    # Add to history
    state_change = %{
      component_id: component_id,
      previous_state: previous_state,
      new_state: component_state,
      timestamp: DateTime.utc_now()
    }

    updated_history = add_to_state_history(state_change, state.state_history)

    # Notify subscribers
    notify_state_subscribers(component_id, component_state, state)

    # Update global state based on component changes
    updated_global_state = update_global_state_from_component(
      component_id,
      component_state,
      state.global_state
    )

    state
    |> Map.put(:component_states, updated_component_states)
    |> Map.put(:state_history, updated_history)
    |> Map.put(:global_state, updated_global_state)
  end

  defp do_update_component_state(component_id, updates, state) do
    current_state = Map.get(state.component_states, component_id, %{})
    updated_state = deep_merge(current_state, updates)

    do_set_component_state(component_id, updated_state, state)
  end

  defp do_subscribe_to_state(component_id, subscriber_pid, state) do
    current_subscribers = get_in(state, [:state_subscribers, component_id]) || MapSet.new()
    updated_subscribers = MapSet.put(current_subscribers, subscriber_pid)

    put_in(state, [:state_subscribers, component_id], updated_subscribers)
  end

  defp add_to_state_history(state_change, history) do
    updated_history = :queue.in(state_change, history)

    # Keep only last 50 state changes
    if :queue.len(updated_history) > 50 do
      {_oldest, trimmed_history} = :queue.out(updated_history)
      trimmed_history
    else
      updated_history
    end
  end

  defp notify_state_subscribers(component_id, new_state, state) do
    subscribers = get_in(state, [:state_subscribers, component_id]) || MapSet.new()

    Enum.each(subscribers, fn subscriber_pid ->
      send(subscriber_pid, {:state_change, component_id, new_state})
    end)
  end

  defp update_global_state_from_component(component_id, component_state, global_state) do
    # Update global state based on component changes
    case determine_component_type(component_id) do
      "SecurityRatingCard" ->
        update_security_global_state(component_state, global_state)

      "IntelligenceGrid" ->
        update_intelligence_global_state(component_state, global_state)

      "RiskHeatmap" ->
        update_risk_global_state(component_state, global_state)

      _ ->
        global_state
    end
  end

  defp determine_component_type(component_id) do
    cond do
      String.contains?(component_id, "security") -> "SecurityRatingCard"
      String.contains?(component_id, "intelligence") -> "IntelligenceGrid"
      String.contains?(component_id, "risk") -> "RiskHeatmap"
      String.contains?(component_id, "network") -> "NetworkGraph"
      true -> "Unknown"
    end
  end

  defp update_security_global_state(component_state, global_state) do
    security_updates = %{
      last_scan: DateTime.utc_now(),
      threat_level: determine_threat_level_from_security_state(component_state)
    }

    put_in(global_state, [:security], Map.merge(global_state.security, security_updates))
  end

  defp update_intelligence_global_state(_component_state, global_state) do
    intelligence_updates = %{
      feed_status: "active",
      indicators_processed_today: global_state.intelligence.indicators_processed_today + 1,
      last_update: DateTime.utc_now()
    }

    put_in(global_state, [:intelligence], Map.merge(global_state.intelligence, intelligence_updates))
  end

  defp update_risk_global_state(component_state, global_state) do
    risk_updates = %{
      last_assessment: DateTime.utc_now(),
      risk_trend: determine_risk_trend_from_state(component_state)
    }

    current_security = global_state.security
    updated_security = Map.merge(current_security, risk_updates)

    put_in(global_state, [:security], updated_security)
  end

  defp determine_threat_level_from_security_state(component_state) do
    case Map.get(component_state, :grade) do
      "A" -> "low"
      "B" -> "low"
      "C" -> "medium"
      "D" -> "high"
      "F" -> "critical"
      _ -> "medium"
    end
  end

  defp determine_risk_trend_from_state(component_state) do
    # Simple heuristic based on risk scores
    case Map.get(component_state, :overall_risk_score, 50) do
      score when score < 30 -> "improving"
      score when score > 70 -> "worsening"
      _ -> "stable"
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, left_value, right_value ->
      case {left_value, right_value} do
        {left_map, right_map} when is_map(left_map) and is_map(right_map) ->
          deep_merge(left_map, right_map)

        {_left, right} ->
          right
      end
    end)
  end

  defp deep_merge(_left, right), do: right
end