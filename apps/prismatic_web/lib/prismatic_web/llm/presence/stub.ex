defmodule PrismaticWeb.LLM.Presence.Stub do
  @moduledoc """
  Stub implementation of Presence behaviour for offline development and testing.

  This implementation tracks user presence using Phoenix.Presence for
  realistic presence tracking without external dependencies.

  ## Features

  - Real Phoenix.Presence tracking
  - Automatic cleanup on process death
  - Presence metadata support
  - Cross-process coordination

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        presence: PrismaticWeb.LLM.Presence.Stub
  """

  @behaviour PrismaticWeb.LLM.Behaviours.Presence

  use Phoenix.Presence,
    otp_app: :prismatic_web,
    pubsub_server: Prismatic.PubSub

  require Logger

  # ----------------------------------------------------------------------------
  # Public API
  # ----------------------------------------------------------------------------

  @impl true
  @spec track(term(), term(), term(), term(), term()) :: term()
  def track(pid, provider, society_id, channel_id, meta) do
    topic = presence_topic(provider, society_id, channel_id)

    # Track user presence
    result =
      __MODULE__.track(pid, topic, meta.user_id, %{
        user_id: meta.user_id,
        joined_at: meta.joined_at,
        status: Map.get(meta, :status, :online)
      })

    # Broadcast presence update
    broadcast_presence_update(provider, society_id, channel_id)

    case result do
      {:ok, ref} -> {:ok, ref}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  @spec list(term(), term(), term()) :: term()
  def list(provider, society_id, channel_id) do
    topic = presence_topic(provider, society_id, channel_id)

    users =
      topic
      |> __MODULE__.list()
      |> Enum.map(fn {user_id, %{metas: [meta | _]}} ->
        %{
          id: user_id,
          name: fetch_user_name(user_id),
          status: Map.get(meta, :status, :online),
          joined_at: Map.get(meta, :joined_at, DateTime.truncate(DateTime.utc_now(), :second))
        }
      end)

    {:ok, users}
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to list presence: #{inspect(e)}")
      {:error, :list_failed}
  end

  @impl true
  @spec update(term(), term(), term(), term(), term()) :: term()
  def update(pid, provider, society_id, channel_id, meta) do
    topic = presence_topic(provider, society_id, channel_id)

    # Update metadata
    result =
      __MODULE__.update(pid, topic, meta.user_id, fn existing_meta ->
        Map.merge(existing_meta, meta)
      end)

    # Broadcast presence update
    broadcast_presence_update(provider, society_id, channel_id)

    case result do
      {:ok, ref} -> {:ok, ref}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  @spec untrack(term(), term(), term(), term()) :: term()
  def untrack(pid, provider, society_id, channel_id) do
    topic = presence_topic(provider, society_id, channel_id)

    # Untrack user
    __MODULE__.untrack(pid, topic)

    # Broadcast presence update
    broadcast_presence_update(provider, society_id, channel_id)

    :ok
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to untrack presence: #{inspect(e)}")
      {:error, :untrack_failed}
  end

  # ----------------------------------------------------------------------------
  # Callbacks (required by Phoenix.Presence)
  # ----------------------------------------------------------------------------

  @impl true
  def init(_opts) do
    {:ok, %{}}
  end

  @impl true
  @spec fetch(term(), term()) :: term()
  def fetch(_topic, presences) do
    # Optionally fetch additional user data here
    # For stub, we just return the presences as-is
    presences
  end

  @impl true
  @spec handle_metas(String.t(), map(), term(), map()) :: {:noreply, map()}
  def handle_metas(topic, %{joins: joins, leaves: leaves}, _presences, state) do
    # Log presence changes
    for {user_id, _meta} <- joins do
      Logger.debug("[Presence.Stub] User #{user_id} joined #{topic}")
    end

    for {user_id, _meta} <- leaves do
      Logger.debug("[Presence.Stub] User #{user_id} left #{topic}")
    end

    {:ok, state}
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp presence_topic(provider, society_id, channel_id) do
    "llm:presence:#{provider}:#{society_id}:#{channel_id}"
  end

  defp broadcast_presence_update(provider, society_id, channel_id) do
    topic = "llm:presence:#{provider}:#{society_id}:#{channel_id}"

    case list(provider, society_id, channel_id) do
      {:ok, users} ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          topic,
          {:presence_update, users}
        )

      {:error, _} ->
        :ok
    end
  end

  defp fetch_user_name(user_id) do
    # In a real implementation, fetch from user database
    # For stub, generate a name from the ID
    case String.split(user_id, "_") do
      ["user", id] -> "User #{id}"
      _ -> user_id
    end
  end

  # ----------------------------------------------------------------------------
  # Test Helpers
  # ----------------------------------------------------------------------------

  @doc """
  Gets the count of users in a channel.
  """
  @spec count_users(term(), term(), term()) :: non_neg_integer()
  def count_users(provider, society_id, channel_id) do
    case list(provider, society_id, channel_id) do
      {:ok, users} -> length(users)
      {:error, _} -> 0
    end
  end

  @doc """
  Checks if a specific user is present in a channel.
  """
  def user_present?(provider, society_id, channel_id, user_id) do
    case list(provider, society_id, channel_id) do
      {:ok, users} -> Enum.any?(users, &(&1.id == user_id))
      {:error, _} -> false
    end
  end
end
