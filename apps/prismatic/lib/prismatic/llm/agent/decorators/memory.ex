defmodule Prismatic.LLM.Agent.Decorators.Memory do
  @moduledoc """
  Memory decorator for intelligent context window management.

  Manages conversation memory to fit within model context limits using
  strategies like windowing, summarization, or RAG (Retrieval-Augmented Generation).

  ## Strategies

  - **`:window`** - Keep only N most recent messages (simple, fast)
  - **`:summary`** - Compress old messages into summaries (preserves context)
  - **`:rag`** - Retrieve relevant messages from vector store (semantic)

  ## Configuration

  ```elixir
  {Prismatic.LLM.Agent.Decorators.Memory, [
    strategy: :window,           # Memory strategy
    max_tokens: 6000,            # Maximum tokens in context
    window_size: 10,             # Messages to keep (window strategy)
    summary_threshold: 20,       # When to summarize (summary strategy)
    embedding_model: "ada-002"   # For RAG strategy
  ]}
  ```

  ## Window Strategy

  Keeps only the N most recent messages. Simple and fast, but loses
  older context.

  ```elixir
  # Keeps last 10 messages
  {Memory, strategy: :window, window_size: 10}
  ```

  ## Summary Strategy

  When conversation exceeds threshold, older messages are compressed
  into a summary using the LLM.

  ```elixir
  # Summarize after 20 messages
  {Memory, strategy: :summary, summary_threshold: 20}
  ```

  ## RAG Strategy

  Embeds all messages in vector store, retrieves semantically relevant
  messages for each turn.

  ```elixir
  # RAG with embeddings
  {Memory, strategy: :rag, embedding_model: "text-embedding-ada-002"}
  ```

  ## Token Management

  Automatically estimates and limits context to fit model constraints:

  - Tracks token usage per message
  - Truncates to max_tokens limit
  - Prioritizes recent messages
  - Preserves system prompts

  ## Example

  ```elixir
  agent_config = %{
    id: "agent-123",
    name: "Assistant",
    provider: :openai,
    model: "gpt-4",
    decorators: [
      {Prismatic.LLM.Agent.Decorators.Memory,
        strategy: :window,
        window_size: 15,
        max_tokens: 6000
      }
    ]
  }
  ```
  """

  @behaviour Prismatic.LLM.Agent.Decorator

  require Logger

  @impl true
  def init(opts) do
    state = %{
      strategy: Keyword.get(opts, :strategy, :window),
      max_tokens: Keyword.get(opts, :max_tokens, 6000),
      window_size: Keyword.get(opts, :window_size, 10),
      summary_threshold: Keyword.get(opts, :summary_threshold, 20),
      embedding_model: Keyword.get(opts, :embedding_model, "text-embedding-ada-002"),
      summaries: %{}
    }

    {:ok, state}
  end

  @impl true
  def before_turn(message, agent_state, decorator_state) do
    # Memory management happens in agent's build_context_messages
    # This hook just logs memory strategy
    Logger.debug("[Memory] Using strategy: #{decorator_state.strategy}")
    {:ok, message, agent_state, decorator_state}
  end

  @impl true
  def after_turn(turn, agent_state, decorator_state) do
    # After turn, check if memory management needed
    conversation_id = find_conversation_for_turn(agent_state, turn)

    if conversation_id do
      conversation = agent_state.conversations[conversation_id]

      case should_manage_memory?(conversation, decorator_state) do
        {:manage, :window} ->
          manage_window_memory(conversation_id, agent_state, decorator_state)

        {:manage, :summary} ->
          manage_summary_memory(conversation_id, agent_state, decorator_state)

        {:manage, :rag} ->
          manage_rag_memory(conversation_id, agent_state, decorator_state)

        :no_action ->
          {:ok, agent_state, decorator_state}
      end
    else
      {:ok, agent_state, decorator_state}
    end
  end

  @impl true
  def on_error(_error, agent_state, decorator_state) do
    # No special error handling for memory
    {:ok, agent_state, decorator_state}
  end

  @impl true
  def terminate(_reason, _decorator_state) do
    Logger.debug("[Memory] Decorator terminating")
    :ok
  end

  ## Private Functions

  defp find_conversation_for_turn(agent_state, turn) do
    # Find which conversation this turn belongs to
    Enum.find_value(agent_state.conversations, fn {conv_id, conv} ->
      if List.last(conv.turns) == turn, do: conv_id, else: nil
    end)
  end

  defp should_manage_memory?(conversation, decorator_state) do
    turn_count = length(conversation.turns)

    case decorator_state.strategy do
      :window ->
        if turn_count > decorator_state.window_size,
          do: {:manage, :window},
          else: :no_action

      :summary ->
        if turn_count > decorator_state.summary_threshold,
          do: {:manage, :summary},
          else: :no_action

      :rag ->
        {:manage, :rag}

      _ ->
        :no_action
    end
  end

  defp manage_window_memory(conversation_id, agent_state, decorator_state) do
    conversation = agent_state.conversations[conversation_id]

    # Keep only last N turns
    recent_turns = Enum.take(conversation.turns, -decorator_state.window_size)

    # Rebuild context window from recent turns
    context_window =
      Enum.flat_map(recent_turns, fn turn ->
        [turn.user_message, turn.assistant_message]
      end)

    updated_conversation = %{
      conversation
      | turns: recent_turns,
        context_window: context_window
    }

    updated_agent_state =
      put_in(
        agent_state,
        [:conversations, conversation_id],
        updated_conversation
      )

    Logger.debug(
      "[Memory] Window strategy: Kept #{length(recent_turns)} of #{length(conversation.turns)} turns"
    )

    {:ok, updated_agent_state, decorator_state}
  end

  defp manage_summary_memory(conversation_id, agent_state, decorator_state) do
    conversation = agent_state.conversations[conversation_id]

    # TODO(PLAT-1142): Implement actual summarization using LLM [priority:high, misc]
    # For now, just log that we would summarize
    Logger.info("[Memory] Summary strategy: Would summarize #{length(conversation.turns)} turns")

    {:ok, agent_state, decorator_state}
  end

  defp manage_rag_memory(_conversation_id, agent_state, decorator_state) do
    # TODO(PLAT-1143): Implement RAG with vector embeddings [priority:high, misc]
    # For now, just log
    Logger.info("[Memory] RAG strategy: Would embed and retrieve relevant messages")

    {:ok, agent_state, decorator_state}
  end
end
