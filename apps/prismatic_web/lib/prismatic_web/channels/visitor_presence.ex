defmodule PrismaticWeb.VisitorPresence do
  @moduledoc """
  Phoenix Presence for tracking real-time visitor connections.

  Provides real-time tracking of:
  - Active visitor connections
  - Visitor metadata (fingerprint, user agent, IP)
  - Connection timestamps
  - Session information

  ## Usage

      # Track a visitor
      VisitorPresence.track(socket, socket.assigns.visitor_id, %{
        fingerprint_hash: socket.assigns.fingerprint_hash,
        user_agent: socket.assigns.user_agent,
        joined_at: DateTime.utc_now()
      })

      # List all visitors
      VisitorPresence.list("visitor:lobby")

      # Get visitor count
      VisitorPresence.count("visitor:lobby")

  ## Integration with Labs Dashboard

  The Labs tile subscribes to presence diff events to show:
  - Live connection count with animated badge
  - List of connected visitors
  - Real-time join/leave notifications
  """

  use Phoenix.Presence,
    otp_app: :prismatic_web,
    pubsub_server: Prismatic.PubSub

  alias Phoenix.PubSub

  @presence_topic "visitor_presence"

  @doc """
  Track a visitor in the presence system.
  """
  @spec track_visitor(Phoenix.Socket.t(), map()) :: {:ok, binary()} | {:error, term()}
  def track_visitor(socket, meta \\ %{}) do
    visitor_id = socket.assigns.visitor_id

    meta =
      Map.merge(
        %{
          visitor_id: visitor_id,
          session_id: Map.get(socket.assigns, :session_id),
          fingerprint_hash: Map.get(socket.assigns, :fingerprint_hash),
          user_agent: Map.get(socket.assigns, :user_agent),
          client_ip: Map.get(socket.assigns, :client_ip),
          joined_at: DateTime.truncate(DateTime.utc_now(), :second),
          online_at: System.system_time(:second)
        },
        meta
      )

    track(socket, visitor_id, meta)
  end

  @doc """
  Update visitor presence metadata.
  """
  @spec update_visitor(Phoenix.Socket.t(), map()) :: {:ok, binary()} | {:error, term()}
  def update_visitor(socket, meta) do
    visitor_id = socket.assigns.visitor_id

    update(socket, visitor_id, fn existing_meta ->
      Map.merge(existing_meta, meta)
    end)
  end

  @doc """
  List all visitors in a topic.
  """
  @spec list_visitors(String.t()) :: map()
  def list_visitors(topic \\ "visitor:lobby") do
    list(topic)
  end

  @doc """
  Count visitors in a topic.
  """
  @spec count_visitors(String.t()) :: non_neg_integer()
  def count_visitors(topic \\ "visitor:lobby") do
    topic
    |> list()
    |> Enum.count()
  end

  @doc """
  Get a specific visitor's presence.
  """
  @spec get_visitor(String.t(), String.t()) :: map() | nil
  def get_visitor(topic \\ "visitor:lobby", visitor_id) do
    topic
    |> list()
    |> Map.get(visitor_id)
  end

  @doc """
  Broadcast presence state to all subscribers.
  """
  @spec broadcast_presence_state(String.t()) :: :ok
  def broadcast_presence_state(topic \\ "visitor:lobby") do
    presence_list = list(topic)

    PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
      :presence_state,
      %{
        topic: topic,
        visitors: presence_list,
        count: Enum.count(presence_list),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    })
  end

  @doc """
  Subscribe to presence updates.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    PubSub.subscribe(Prismatic.PubSub, @presence_topic)
  end

  @doc """
  Unsubscribe from presence updates.
  """
  @spec unsubscribe() :: :ok
  def unsubscribe do
    PubSub.unsubscribe(Prismatic.PubSub, @presence_topic)
  end

  # ============================================================================
  # Presence Callbacks
  # ============================================================================

  @doc """
  Called when presence is fetched.
  Returns a map of presences to track.
  """
  def fetch(_topic, presences) do
    for {key, %{metas: metas}} <- presences, into: %{} do
      # Take the most recent meta
      meta = List.last(metas) || %{}

      {key,
       %{
         visitor_id: key,
         metas: metas,
         meta: meta,
         connection_count: length(metas)
       }}
    end
  end

  @doc """
  Handle presence join events.
  """
  def handle_metas(topic, %{joins: joins, leaves: leaves}, presences, state) do
    # Broadcast joins
    for {visitor_id, meta} <- joins do
      PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
        :visitor_joined_presence,
        %{
          topic: topic,
          visitor_id: visitor_id,
          meta: meta,
          total_count: map_size(presences),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      })
    end

    # Broadcast leaves
    for {visitor_id, meta} <- leaves do
      PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
        :visitor_left_presence,
        %{
          topic: topic,
          visitor_id: visitor_id,
          meta: meta,
          total_count: map_size(presences),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      })
    end

    {:ok, state}
  end
end
