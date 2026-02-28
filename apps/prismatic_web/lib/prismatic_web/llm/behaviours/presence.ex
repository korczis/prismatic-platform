defmodule PrismaticWeb.LLM.Behaviours.Presence do
  @moduledoc """
  Behaviour for tracking user presence and activity.

  This behaviour defines the contract for tracking which users are online,
  typing indicators, and other presence-related features.

  ## Implementation

  Implementations should handle:
  - User online/offline tracking
  - Typing indicators
  - Presence metadata (idle, active, etc.)
  - Efficient presence updates

  ## Stub Implementation

  A stub implementation is provided for offline development and testing:

      PrismaticWeb.LLM.Presence.Stub

  ## Configuration

  Configure via Application environment:

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        presence: PrismaticWeb.LLM.Presence.Stub
  """

  @type provider :: atom()
  @type society_id :: String.t()
  @type channel_id :: String.t()

  @type user :: %{
          id: String.t(),
          name: String.t(),
          status: :online | :idle | :offline,
          joined_at: DateTime.t()
        }

  @type presence_meta :: %{
          user_id: String.t(),
          joined_at: DateTime.t(),
          status: atom() | nil
        }

  @doc """
  Tracks a user's presence in a channel.

  This should be called when a user joins a channel to register their presence.

  ## Parameters

  - `pid` - Process ID to track
  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier
  - `meta` - Presence metadata

  ## Returns

  - `{:ok, ref}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, ref} = Presence.track(
        self(),
        :openai,
        "society_1",
        "general",
        %{user_id: "user_123", joined_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      )
  """
  @callback track(pid(), provider(), society_id(), channel_id(), presence_meta()) ::
              {:ok, reference()} | {:error, term()}

  @doc """
  Lists all users present in a channel.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier

  ## Returns

  - `{:ok, [user()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, users} = Presence.list(:openai, "society_1", "general")
      # => [%{id: "user_123", name: "Alice", status: :online, ...}]
  """
  @callback list(provider(), society_id(), channel_id()) ::
              {:ok, [user()]} | {:error, term()}

  @doc """
  Updates presence metadata for a tracked process.

  ## Parameters

  - `pid` - Process ID to update
  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier
  - `meta` - Updated metadata

  ## Returns

  - `{:ok, ref}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, ref} = Presence.update(
        self(),
        :openai,
        "society_1",
        "general",
        %{status: :idle}
      )
  """
  @callback update(pid(), provider(), society_id(), channel_id(), presence_meta()) ::
              {:ok, reference()} | {:error, term()}

  @doc """
  Untracks a user's presence.

  This should be called when a user leaves a channel or disconnects.

  ## Parameters

  - `pid` - Process ID to untrack
  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      :ok = Presence.untrack(self(), :openai, "society_1", "general")
  """
  @callback untrack(pid(), provider(), society_id(), channel_id()) ::
              :ok | {:error, term()}

  @optional_callbacks [update: 5, untrack: 4]
end
