defmodule PrismaticWeb.SessionCollaborationPresence do
  @moduledoc """
  Phoenix Presence for tracking users in collaborative session editing.

  Provides real-time tracking of:
  - Active users in a collaboration session
  - User metadata (name, cursor position, active section)
  - Connection timestamps
  - User activity status

  ## Usage

      # Track a user in a collaboration session
      SessionCollaborationPresence.track(socket, user_id, %{
        user_id: user_id,
        name: "User Name",
        joined_at: DateTime.utc_now(),
        cursor_position: nil,
        active_section: nil
      })

      # Update user metadata (e.g., cursor position)
      SessionCollaborationPresence.update(socket, user_id, fn meta ->
        Map.put(meta, :cursor_position, 150)
      end)

      # List all users in a session
      SessionCollaborationPresence.list("session_collaboration:session-123")

      # Get user count
      SessionCollaborationPresence.count("session_collaboration:session-123")

  ## Integration with SessionCollaboration Schema

  This Presence module works alongside the `PrismaticIrPvm.Schemas.SessionCollaboration`
  schema to provide:
  - Real-time user tracking (Presence)
  - Persistent collaboration data (Schema)
  - Live cursor and activity updates (Presence)
  - Historical collaboration records (Schema)
  """

  use Phoenix.Presence,
    otp_app: :prismatic_web,
    pubsub_server: Prismatic.PubSub

  alias Phoenix.PubSub

  @presence_topic "session_collaboration_presence"

  @doc """
  Track a user in a collaboration session.
  """
  @spec track_user(Phoenix.Socket.t(), String.t(), map()) :: {:ok, binary()} | {:error, term()}
  def track_user(socket, user_id, meta \\ %{}) do
    meta =
      Map.merge(
        %{
          user_id: user_id,
          session_id: Map.get(socket.assigns, :session_id),
          name: Map.get(socket.assigns, :user_name, "Unknown User"),
          joined_at: DateTime.truncate(DateTime.utc_now(), :second),
          online_at: System.system_time(:second),
          cursor_position: nil,
          active_section: nil
        },
        meta
      )

    track(socket, user_id, meta)
  end

  @doc """
  Update user presence metadata (e.g., cursor position, active section).
  """
  @spec update_user(Phoenix.Socket.t(), String.t(), (map() -> map())) ::
          {:ok, binary()} | {:error, term()}
  def update_user(socket, user_id, fun) when is_function(fun, 1) do
    update(socket, user_id, fun)
  end

  @doc """
  Update user presence metadata with a map.
  """
  @spec update_user_meta(Phoenix.Socket.t(), String.t(), map()) ::
          {:ok, binary()} | {:error, term()}
  def update_user_meta(socket, user_id, meta) do
    update(socket, user_id, fn existing_meta ->
      Map.merge(existing_meta, meta)
    end)
  end

  @doc """
  List all users in a collaboration session topic.
  """
  @spec list_users(String.t()) :: map()
  def list_users(topic) do
    list(topic)
  end

  @doc """
  Count users in a collaboration session.
  """
  @spec count_users(String.t()) :: non_neg_integer()
  def count_users(topic) do
    topic
    |> list()
    |> Enum.count()
  end

  @doc """
  Get a specific user's presence in a session.
  """
  @spec get_user(String.t(), String.t()) :: map() | nil
  def get_user(topic, user_id) do
    topic
    |> list()
    |> Map.get(user_id)
  end

  @doc """
  Check if a user is present in a session.
  """
  @spec user_present?(String.t(), String.t()) :: boolean()
  def user_present?(topic, user_id) do
    case get_user(topic, user_id) do
      nil -> false
      _ -> true
    end
  end

  @doc """
  Broadcast presence state to all subscribers.
  """
  @spec broadcast_presence_state(String.t()) :: :ok
  def broadcast_presence_state(topic) do
    presence_list = list(topic)

    PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
      :presence_state,
      %{
        topic: topic,
        users: presence_list,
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
  Initialize client state for presence tracking.

  Required when implementing handle_metas/4 callback.
  """
  def init(_opts), do: {:ok, %{}}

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
         user_id: key,
         metas: metas,
         meta: meta,
         connection_count: length(metas)
       }}
    end
  end

  @doc """
  Handle presence join/leave events.
  """
  def handle_metas(topic, %{joins: joins, leaves: leaves}, presences, state) do
    # Broadcast joins
    for {user_id, meta} <- joins do
      PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
        :user_joined_presence,
        %{
          topic: topic,
          user_id: user_id,
          meta: meta,
          total_count: map_size(presences),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      })
    end

    # Broadcast leaves
    for {user_id, meta} <- leaves do
      PubSub.broadcast(Prismatic.PubSub, @presence_topic, {
        :user_left_presence,
        %{
          topic: topic,
          user_id: user_id,
          meta: meta,
          total_count: map_size(presences),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      })
    end

    {:ok, state}
  end
end
