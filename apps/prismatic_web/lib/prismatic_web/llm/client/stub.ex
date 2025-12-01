defmodule PrismaticWeb.LLM.Client.Stub do
  @moduledoc """
  Stub implementation of LLMClient behaviour for offline development and testing.

  This implementation provides realistic fake responses without requiring
  actual LLM provider connections.

  ## Features

  - Simulates message delivery with realistic delays
  - Generates AI responses with canned content
  - Provides mock agent information
  - Broadcasts messages via PubSub for testing LiveView interactions
  - Supports error simulation for testing error handling paths (PLAT-LLM)

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        llm_client: PrismaticWeb.LLM.Client.Stub

      # Optional: Enable error simulation for testing (default: false)
      config :prismatic_web, :llm_stub_simulate_errors, true
  """

  @behaviour PrismaticWeb.LLM.Behaviours.LLMClient

  require Logger

  @ai_responses [
    "I understand. Let me help you with that.",
    "That's an interesting question! Here's what I think...",
    "Based on the context, I would suggest...",
    "Let me break this down for you:",
    "Great question! The key points are:",
    "I can help with that. Here's my approach:",
    "That reminds me of a similar situation where...",
    "From my analysis, the best course of action would be..."
  ]

  @agents [
    %{id: "agent_gpt4", name: "GPT-4 Assistant", status: :active, model: "gpt-4"},
    %{id: "agent_claude", name: "Claude Assistant", status: :active, model: "claude-3"},
    %{id: "agent_analyst", name: "Code Analyst", status: :idle, model: "gpt-4"},
    %{id: "agent_writer", name: "Technical Writer", status: :idle, model: "claude-3"}
  ]

  @impl true
  @spec send(term(), term(), term(), term()) :: term()
  def send(provider, society_id, channel_id, message) do
    Logger.debug("""
    [LLMClient.Stub] Sending message:
      Provider: #{provider}
      Society: #{society_id}
      Channel: #{channel_id}
      Content: #{String.slice(message.content, 0..100)}
    """)

    # PLAT-LLM: ✅ IMPLEMENTED - Error simulation for testing error handling
    if should_simulate_error?() do
      Logger.warning("[LLMClient.Stub] Simulating send error for testing")
      {:error, :simulated_failure}
    else
      # Broadcast user message
      broadcast_message(provider, society_id, channel_id, message)

      # ARCHER SUPREME: Async processing delay with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        Enum.random(100..500) -> :ok
      end

      # Generate AI response
      ai_message = generate_ai_response(provider, society_id, channel_id, message)

      # ARCHER SUPREME: Async AI thinking delay with cancellation support
      spawn(fn ->
        receive do
          {:cancel_operation} -> :ok
        after
          Enum.random(500..2000) -> :ok
        end

        broadcast_message(provider, society_id, channel_id, ai_message)
      end)

      {:ok, message}
    end
  end

  @impl true
  @spec list_agents(term(), term(), term()) :: list()
  def list_agents(_provider, _society_id, _channel_id) do
    # PLAT-LLM: ✅ IMPLEMENTED - Error simulation for testing error handling
    if should_simulate_error?() do
      Logger.warning("[LLMClient.Stub] Simulating list_agents error for testing")
      {:error, :simulated_failure}
    else
      # Return mock agents with randomized status
      agents =
        Enum.map(@agents, fn agent ->
          %{agent | status: Enum.random([:active, :idle, :offline])}
        end)

      {:ok, agents}
    end
  end

  @impl true
  @spec cancel(term(), term()) :: term()
  def cancel(_provider, message_id) do
    Logger.debug("[LLMClient.Stub] Cancelling message: #{message_id}")
    :ok
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp generate_ai_response(provider, society_id, channel_id, user_message) do
    response_content = generate_response_content(user_message.content)

    %{
      id: "msg_#{System.unique_integer([:positive, :monotonic])}",
      role: :assistant,
      content: response_content,
      author: "AI Assistant",
      author_id: "ai_assistant",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      provider: provider,
      society_id: society_id,
      channel_id: channel_id
    }
  end

  defp generate_response_content(user_content) do
    # Select a random response starter
    starter = Enum.random(@ai_responses)

    # Add context-aware content based on user message
    additional =
      cond do
        String.contains?(String.downcase(user_content), ["code", "implement", "function"]) ->
          """

          ```elixir
          @spec example_function(term()) :: term()
          def example_function(param) do
            # Implementation here
            {:ok, result}
          end
          ```
          """

        String.contains?(String.downcase(user_content), ["error", "bug", "issue"]) ->
          "\n\nCommon causes:\n1. Configuration mismatch\n2. Missing dependencies\n3. Invalid input data"

        String.contains?(String.downcase(user_content), ["how", "what", "why"]) ->
          "\n\nHere's a detailed explanation:\n- Point 1: Conceptual overview\n- Point 2: Technical details\n- Point 3: Best practices"

        String.contains?(String.downcase(user_content), ["help", "assist", "guide"]) ->
          "\n\nI'm here to help! Let me guide you through this step by step."

        true ->
          "\n\nLet me know if you need any clarification or have follow-up questions!"
      end

    starter <> additional
  end

  defp broadcast_message(provider, society_id, channel_id, message) do
    topic = "llm:#{provider}:#{society_id}:#{channel_id}"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:new_message, message}
    )
  end

  # PLAT-LLM: ✅ IMPLEMENTED - Error simulation helper
  # Returns true if errors should be simulated (for testing error handling)
  # Set config :prismatic_web, :llm_stub_simulate_errors, true to enable
  defp should_simulate_error? do
    Application.get_env(:prismatic_web, :llm_stub_simulate_errors, false)
  end
end
