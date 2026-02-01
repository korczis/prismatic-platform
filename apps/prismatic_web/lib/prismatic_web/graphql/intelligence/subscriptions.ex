defmodule PrismaticWeb.GraphQL.Intelligence.Subscriptions do
  @moduledoc """
  Real-time subscription handling for Intelligence dashboard updates.

  Bridges PrismaticSafety PubSub events to GraphQL subscription clients
  via Phoenix PubSub. Each subscription corresponds to a specific PubSub
  topic already published by the intelligence GenServers.

  ## PubSub Topics Consumed

  | Topic | Source System | Subscription Field |
  |-------|-------------|-------------------|
  | `quality:predictions` | QualityPredictionEngine | `predictionUpdated` |
  | `quality:prediction_alert` | QualityPredictionEngine | `alertTriggered` |
  | `quality:auto_evolution` | QualityFloorGuardian | `autoEvolutionTriggered` |
  | `quality:emergency` | QualityFloorGuardian | `emergencyBlockActivated` |
  | `intelligence:health_check` | SelfHealingCoordinator | `healthCheckCompleted` |
  | `intelligence:healing_event` | SelfHealingCoordinator | `healingEventOccurred` |

  ## Architecture

  ```
  GenServer --> Phoenix.PubSub.broadcast --> SubscriptionServer (this module)
                                                    |
                                        GraphQL subscription push
                                                    |
                                              WebSocket client
  ```

  ## Usage

  The `SubscriptionServer` GenServer subscribes to all relevant PubSub
  topics at startup. When events arrive, they are serialized and dispatched
  to all active GraphQL subscription clients via `Absinthe.Subscription.publish`.

  For the current non-Absinthe implementation, events are broadcast on
  dedicated subscription channels that LiveView clients can subscribe to.
  """

  use GenServer

  alias PrismaticWeb.GraphQL.Intelligence.Serializer

  require Logger

  @pubsub_topics [
    "quality:predictions",
    "quality:prediction_alert",
    "quality:auto_evolution",
    "quality:emergency"
  ]

  @subscription_topic "graphql:intelligence"

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Starts the subscription server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Subscribe a process to intelligence GraphQL subscription events.

  The subscribing process will receive messages of the form:
  `{:intelligence_event, event_type, serialized_data}`
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @subscription_topic)
  end

  @doc """
  Unsubscribe from intelligence GraphQL subscription events.
  """
  @spec unsubscribe() :: :ok | {:error, term()}
  def unsubscribe do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @subscription_topic)
  end

  @doc """
  Returns the list of available subscription fields and their descriptions.
  """
  @spec available_subscriptions() :: [map()]
  def available_subscriptions do
    [
      %{
        field: "predictionUpdated",
        description: "Emitted when quality predictions are refreshed",
        source_topic: "quality:predictions",
        payload_type: "QualityPrediction"
      },
      %{
        field: "alertTriggered",
        description: "Emitted when alert level changes based on predictions",
        source_topic: "quality:predictions",
        payload_type: "AlertStatus"
      },
      %{
        field: "autoEvolutionTriggered",
        description: "Emitted when auto-evolution is triggered by quality guardian",
        source_topic: "quality:auto_evolution",
        payload_type: "AutoEvolutionEvent"
      },
      %{
        field: "emergencyBlockActivated",
        description: "Emitted when emergency commit blocks are activated",
        source_topic: "quality:emergency",
        payload_type: "EmergencyEvent"
      },
      %{
        field: "qualityAlertReceived",
        description: "Emitted when prediction alert thresholds are crossed",
        source_topic: "quality:prediction_alert",
        payload_type: "QualityAlert"
      }
    ]
  end

  @doc """
  Returns the GraphQL subscription schema definitions.
  """
  @spec subscription_definitions() :: [map()]
  def subscription_definitions do
    [
      %{
        name: "predictionUpdated",
        type: {:object, "QualityPrediction"},
        description: "Subscribe to quality prediction updates. Emitted every 15 minutes.",
        args: [
          %{
            name: "horizon",
            type: :string,
            description: "Filter by prediction horizon (HOUR_1, HOUR_4, HOUR_24, DAY_7)",
            default: nil
          }
        ]
      },
      %{
        name: "alertLevelChanged",
        type: {:object, "AlertLevelChangeEvent"},
        description: "Subscribe to alert level transitions across all prediction horizons.",
        args: []
      },
      %{
        name: "qualityAlertReceived",
        type: {:object, "QualityAlertEvent"},
        description: "Subscribe to quality prediction alert threshold crossings.",
        args: [
          %{
            name: "minSeverity",
            type: :string,
            description: "Minimum severity filter (WARNING, CRITICAL, EMERGENCY)",
            default: nil
          }
        ]
      },
      %{
        name: "autoEvolutionTriggered",
        type: {:object, "AutoEvolutionEvent"},
        description: "Subscribe to auto-evolution trigger events.",
        args: []
      },
      %{
        name: "emergencyBlockActivated",
        type: {:object, "EmergencyBlockEvent"},
        description: "Subscribe to emergency commit block activations.",
        args: []
      },
      %{
        name: "intelligenceHeartbeat",
        type: {:object, "IntelligenceHeartbeat"},
        description:
          "Periodic heartbeat with current system health summary. Emitted every 30 seconds.",
        args: []
      }
    ]
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(_opts) do
    # Subscribe to all intelligence PubSub topics
    for topic <- @pubsub_topics do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end

    # Schedule periodic heartbeat
    schedule_heartbeat()

    Logger.info("[Intelligence.Subscriptions] Subscription server started, listening on #{length(@pubsub_topics)} topics")

    {:ok, %{event_count: 0, started_at: DateTime.utc_now()}}
  end

  # Handle prediction updates
  @impl GenServer
  def handle_info({:alert_level_changed, payload}, state) do
    serialized = serialize_alert_level_change(payload)
    broadcast_event(:alert_level_changed, serialized)
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Handle quality prediction alerts
  @impl GenServer
  def handle_info({:quality_alert, payload}, state) do
    serialized = serialize_quality_alert(payload)
    broadcast_event(:quality_alert_received, serialized)
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Handle auto-evolution triggers
  @impl GenServer
  def handle_info({:auto_evolution_triggered, payload}, state) do
    serialized = serialize_auto_evolution(payload)
    broadcast_event(:auto_evolution_triggered, serialized)
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Handle emergency block activations
  @impl GenServer
  def handle_info({:emergency_block_activated, payload}, state) do
    serialized = serialize_emergency_block(payload)
    broadcast_event(:emergency_block_activated, serialized)
    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  # Periodic heartbeat
  @impl GenServer
  def handle_info(:heartbeat, state) do
    heartbeat = build_heartbeat(state)
    broadcast_event(:intelligence_heartbeat, heartbeat)
    schedule_heartbeat()
    {:noreply, state}
  end

  # Catch-all for unrecognized PubSub messages
  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ==========================================================================
  # Private - Event Serialization
  # ==========================================================================

  @spec serialize_alert_level_change(map()) :: map()
  defp serialize_alert_level_change(payload) when is_map(payload) do
    %{
      "eventType" => "ALERT_LEVEL_CHANGED",
      "from" => to_string(Map.get(payload, :from)),
      "to" => to_string(Map.get(payload, :to)),
      "predictions" =>
        payload
        |> Map.get(:predictions, [])
        |> Enum.map(&Serializer.serialize_prediction/1),
      "timestamp" => serialize_event_timestamp(Map.get(payload, :timestamp))
    }
  end

  @spec serialize_quality_alert(map()) :: map()
  defp serialize_quality_alert(payload) when is_map(payload) do
    %{
      "eventType" => "QUALITY_ALERT",
      "severity" => to_string(Map.get(payload, :severity)),
      "predictions" =>
        payload
        |> Map.get(:predictions, [])
        |> Enum.map(&Serializer.serialize_prediction/1),
      "timestamp" => serialize_event_timestamp(Map.get(payload, :timestamp))
    }
  end

  @spec serialize_auto_evolution(map()) :: map()
  defp serialize_auto_evolution(payload) when is_map(payload) do
    %{
      "eventType" => "AUTO_EVOLUTION_TRIGGERED",
      "reason" => to_string(Map.get(payload, :reason)),
      "score" => Map.get(payload, :score),
      "timestamp" => serialize_event_timestamp(Map.get(payload, :timestamp))
    }
  end

  @spec serialize_emergency_block(map()) :: map()
  defp serialize_emergency_block(payload) when is_map(payload) do
    %{
      "eventType" => "EMERGENCY_BLOCK_ACTIVATED",
      "reason" => Map.get(payload, :reason),
      "timestamp" => serialize_event_timestamp(Map.get(payload, :timestamp))
    }
  end

  @spec build_heartbeat(map()) :: map()
  defp build_heartbeat(state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    %{
      "eventType" => "HEARTBEAT",
      "eventCount" => state.event_count,
      "uptimeSeconds" => uptime,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # ==========================================================================
  # Private - Helpers
  # ==========================================================================

  @spec broadcast_event(atom(), map()) :: :ok
  defp broadcast_event(event_type, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @subscription_topic,
      {:intelligence_event, event_type, data}
    )
  end

  @spec schedule_heartbeat() :: reference()
  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, :timer.seconds(30))
  end

  @spec serialize_event_timestamp(DateTime.t() | nil) :: String.t()
  defp serialize_event_timestamp(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp serialize_event_timestamp(_), do: DateTime.utc_now() |> DateTime.to_iso8601()
end
