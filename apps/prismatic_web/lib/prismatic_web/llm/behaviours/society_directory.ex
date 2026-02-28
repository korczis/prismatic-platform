defmodule PrismaticWeb.LLM.Behaviours.SocietyDirectory do
  @moduledoc """
  Behaviour for managing societies and channels.

  This behaviour defines the contract for organizing chat rooms into
  hierarchical societies and channels, similar to Discord servers.

  ## Concepts

  - **Society**: A top-level organization grouping related channels
  - **Channel**: A specific chat room within a society

  ## Implementation

  Implementations should handle:
  - Society and channel CRUD operations
  - Hierarchical organization
  - Permissions and access control
  - Channel discovery and search

  ## Stub Implementation

  A stub implementation is provided for offline development and testing:

      PrismaticWeb.LLM.SocietyDirectory.Stub

  ## Configuration

  Configure via Application environment:

      config :prismatic_web, PrismaticWeb.LLM.HubLive,
        society_directory: PrismaticWeb.LLM.SocietyDirectory.Stub
  """

  @type provider :: atom()
  @type society_id :: String.t()
  @type channel_id :: String.t()

  @type society :: %{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          icon: String.t() | nil,
          created_at: DateTime.t()
        }

  @type channel :: %{
          id: String.t(),
          society_id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          unread_count: non_neg_integer(),
          created_at: DateTime.t()
        }

  @doc """
  Lists all societies for a provider.

  ## Parameters

  - `provider` - Provider atom

  ## Returns

  - `{:ok, [society()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, societies} = SocietyDirectory.list_societies(:openai)
      # => [%{id: "soc_1", name: "General", ...}]
  """
  @callback list_societies(provider()) :: {:ok, [society()]} | {:error, term()}

  @doc """
  Lists all channels within a society.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier

  ## Returns

  - `{:ok, [channel()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, channels} = SocietyDirectory.list_channels(:openai, "soc_1")
      # => [%{id: "general", name: "general", society_id: "soc_1", ...}]
  """
  @callback list_channels(provider(), society_id()) ::
              {:ok, [channel()]} | {:error, term()}

  @doc """
  Creates a new society.

  ## Parameters

  - `provider` - Provider atom
  - `name` - Society name
  - `description` - Optional description

  ## Returns

  - `{:ok, society}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, society} = SocietyDirectory.create_society(
        :openai,
        "Development",
        "Development team workspace"
      )
  """
  @callback create_society(provider(), name :: String.t(), description :: String.t() | nil) ::
              {:ok, society()} | {:error, term()}

  @doc """
  Creates a new channel within a society.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `name` - Channel name

  ## Returns

  - `{:ok, channel}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, channel} = SocietyDirectory.create_channel(
        :openai,
        "soc_1",
        "announcements"
      )
  """
  @callback create_channel(provider(), society_id(), name :: String.t()) ::
              {:ok, channel()} | {:error, term()}

  @doc """
  Deletes a society and all its channels.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      :ok = SocietyDirectory.delete_society(:openai, "soc_1")
  """
  @callback delete_society(provider(), society_id()) :: :ok | {:error, term()}

  @doc """
  Deletes a channel.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      :ok = SocietyDirectory.delete_channel(:openai, "soc_1", "old_channel")
  """
  @callback delete_channel(provider(), society_id(), channel_id()) ::
              :ok | {:error, term()}

  @optional_callbacks [create_society: 3, create_channel: 3, delete_society: 2, delete_channel: 3]
end
