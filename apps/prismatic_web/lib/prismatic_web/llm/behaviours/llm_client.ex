defmodule PrismaticWeb.LLM.Behaviours.LLMClient do
  @moduledoc """
  Behaviour for LLM client operations in IRC-style chat interface.

  This behaviour defines the contract for sending messages to LLM providers,
  managing conversations, and retrieving agent information.

  ## Implementation

  Implementations should handle:
  - Message delivery to LLM providers
  - Conversation context management
  - Agent lifecycle and discovery
  - Error handling and retries

  ## Stub Implementation

  A stub implementation is provided for offline development and testing:

      PrismaticWeb.LLM.Client.Stub

  ## Configuration

  Configure via Application environment:

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        llm_client: PrismaticWeb.LLM.Client.Stub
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
          timestamp: DateTime.t()
        }

  @type agent :: %{
          id: String.t(),
          name: String.t(),
          status: :active | :idle | :offline,
          model: String.t()
        }

  @doc """
  Sends a message to the LLM provider for processing.

  This function delivers the message to the appropriate LLM provider,
  which may trigger AI responses, agent activations, or other processing.

  ## Parameters

  - `provider` - Provider atom (e.g., :openai, :anthropic)
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier
  - `message` - Message struct to send

  ## Returns

  - `{:ok, message}` on successful delivery
  - `{:error, reason}` on failure

  ## Examples

      message = %{
        id: "msg_123",
        role: :user,
        content: "Hello, AI!",
        author: "user_name",
        author_id: "user_123",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, _} = LLMClient.send(:openai, "society_1", "general", message)
  """
  @callback send(provider(), society_id(), channel_id(), message()) ::
              {:ok, message()} | {:error, term()}

  @doc """
  Lists active agents for a specific channel.

  Returns information about AI agents currently active or available
  in the specified channel.

  ## Parameters

  - `provider` - Provider atom
  - `society_id` - Society identifier
  - `channel_id` - Channel identifier

  ## Returns

  - `{:ok, [agent()]}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, agents} = LLMClient.list_agents(:openai, "society_1", "general")
      # => [%{id: "agent_1", name: "GPT-4", status: :active, model: "gpt-4"}]
  """
  @callback list_agents(provider(), society_id(), channel_id()) ::
              {:ok, [agent()]} | {:error, term()}

  @doc """
  Cancels an ongoing message request.

  Attempts to cancel an in-flight message request to prevent unnecessary
  processing or cost.

  ## Parameters

  - `provider` - Provider atom
  - `message_id` - Message identifier to cancel

  ## Returns

  - `:ok` on successful cancellation
  - `{:error, reason}` on failure or if cancellation is not supported

  ## Examples

      :ok = LLMClient.cancel(:openai, "msg_123")
  """
  @callback cancel(provider(), message_id :: String.t()) :: :ok | {:error, term()}

  @optional_callbacks [cancel: 2]
end
