defmodule PrismaticWeb.LLM.Behaviours.ChatLog do
  @moduledoc """
  Behaviour for chat message history and logging.

  This behaviour defines the contract for fetching message history,
  pagination, and message persistence.

  ## Implementation

  Implementations should handle:
  - Message retrieval with pagination
  - Efficient queries for large histories
  - Message filtering and search
  - Retention policies

  ## Stub Implementation

  A stub implementation is provided for offline development and testing:

      PrismaticWeb.LLM.ChatLog.Stub

  ## Configuration

  Configure via Application environment:

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        chat_log: PrismaticWeb.LLM.ChatLog.Stub
  """

  @type provider :: atom()
  @type society_id :: String.t()
  @type channel_id :: String.t()

  @type message :: %{
          id: String.t(),
          role: :user | :assistant | :system,
          content: String.t(),
          author: String.t() | nil,
          author_id: String.t() | nil,
          timestamp: DateTime.t(),
          provider: atom(),
          society_id: String.t(),
          channel_id: String.t()
        }

  @type fetch_opts :: [
          limit: pos_integer(),
          before: String.t() | nil,
          after: String.t() | nil
        ]

  @doc """
  Fetches message history for a specific channel.

  Returns messages in chronological order (oldest first) with pagination support.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier
  - `opts` - Fetch options:
    - `:limit` - Maximum number of messages to return (default: 50)
    - `:before` - Return messages before this message ID
    - `:after` - Return messages after this message ID

  ## Returns

  - `{:ok, [message()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      # Fetch last 50 messages
      {:ok, messages} = ChatLog.fetch(:openai, "society_1", "general")

      # Fetch 25 messages before a specific message
      {:ok, older} = ChatLog.fetch(:openai, "society_1", "general",
        before: "msg_123",
        limit: 25
      )

      # Fetch messages after a specific message
      {:ok, newer} = ChatLog.fetch(:openai, "society_1", "general",
        after: "msg_123"
      )
  """
  @callback fetch(provider(), society_id(), channel_id(), fetch_opts()) ::
              {:ok, [message()]} | {:error, term()}

  @doc """
  Fetches recent messages across all channels for a provider.

  Used for displaying recent activity in the hub view.

  ## Parameters

  - `provider` - Provider atom
  - `limit` - Maximum number of messages to return

  ## Returns

  - `{:ok, [message()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, recent} = ChatLog.fetch_recent(:openai, 50)
  """
  @callback fetch_recent(provider(), limit :: pos_integer()) ::
              {:ok, [message()]} | {:error, term()}

  @doc """
  Stores a message in the chat log.

  Persists a message for future retrieval.

  ## Parameters

  - `message` - Message struct to store

  ## Returns

  - `{:ok, message}` on success
  - `{:error, reason}` on failure

  ## Examples

      message = %{
        id: "msg_123",
        role: :user,
        content: "Hello",
        author: "user_name",
        author_id: "user_123",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        provider: :openai,
        society_id: "society_1",
        channel_id: "general"
      }

      {:ok, _} = ChatLog.store(message)
  """
  @callback store(message()) :: {:ok, message()} | {:error, term()}

  @optional_callbacks [store: 1]
end
