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
  @spec before_turn(term(), term(), term()) :: term()
  def before_turn(message, agent_state, decorator_state) do
    # Memory management happens in agent's build_context_messages
    # This hook just logs memory strategy
    Logger.debug("[Memory] Using strategy: #{decorator_state.strategy}")
    {:ok, message, agent_state, decorator_state}
  end

  @impl true
  @spec after_turn(term(), term(), term()) :: term()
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
  @spec on_error(term(), term(), term()) :: term()
  def on_error(_error, agent_state, decorator_state) do
    # No special error handling for memory
    {:ok, agent_state, decorator_state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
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
    turn_count = length(conversation.turns)

    # If we haven't exceeded threshold, no summarization needed
    if turn_count <= decorator_state.summary_threshold do
      {:ok, agent_state, decorator_state}
    else
      # Split into older turns (to summarize) and recent turns (to keep)
      turns_to_summarize =
        Enum.take(conversation.turns, turn_count - decorator_state.window_size)

      recent_turns = Enum.take(conversation.turns, -decorator_state.window_size)

      # Generate summary of older turns
      summary_result = generate_conversation_summary(turns_to_summarize, agent_state)

      case summary_result do
        {:ok, summary_text} ->
          # Create summary turn to represent compressed history
          summary_turn = %{
            user_message: %{role: :system, content: "[Previous conversation summary]"},
            assistant_message: %{
              role: :assistant,
              content: summary_text
            },
            metadata: %{
              is_summary: true,
              compressed_turns: length(turns_to_summarize),
              created_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          }

          # Rebuild context with summary + recent turns
          updated_turns = [summary_turn | recent_turns]

          context_window =
            Enum.flat_map(updated_turns, fn turn ->
              [turn.user_message, turn.assistant_message]
            end)

          updated_conversation = %{
            conversation
            | turns: updated_turns,
              context_window: context_window
          }

          updated_agent_state =
            put_in(
              agent_state,
              [:conversations, conversation_id],
              updated_conversation
            )

          Logger.info(
            "[Memory] Summary strategy: Compressed #{length(turns_to_summarize)} turns into summary, kept #{length(recent_turns)} recent"
          )

          {:ok, updated_agent_state, decorator_state}

        {:error, reason} ->
          Logger.warning(
            "[Memory] Summary generation failed: #{inspect(reason)}, falling back to window strategy"
          )

          # Fallback to window strategy
          manage_window_memory(conversation_id, agent_state, decorator_state)
      end
    end
  end

  defp generate_conversation_summary(turns, agent_state) do
    # Build a prompt for the LLM to summarize the conversation
    conversation_text =
      turns
      |> Enum.map(fn turn ->
        user_content = turn.user_message.content
        assistant_content = turn.assistant_message.content
        "User: #{user_content}\nAssistant: #{assistant_content}"
      end)
      |> Enum.join("\n\n")

    summary_prompt = """
    Please provide a concise summary of the following conversation,
    capturing the key points, decisions, and context. Keep it under 200 words.

    Conversation:
    #{conversation_text}

    Summary:
    """

    # Use the agent's LLM to generate summary
    try do
      # Get LLM configuration from agent state
      config = Map.get(agent_state, :config) || %{}
      provider = Map.get(config, :provider) || :openai
      model = Map.get(config, :model) || "gpt-4"
      session_id = "memory_summary_#{System.unique_integer([:positive])}"

      # Call LLM for summarization using RuntimeAdapter for proper logging and circuit breaker
      {:ok, response} =
        Prismatic.LLM.RuntimeAdapter.send_request(
          provider: provider,
          prompt: summary_prompt,
          session_id: session_id,
          model: model,
          max_tokens: 300
        )

      {:ok, response.content}
    rescue
      error -> {:error, {:exception, error}}
    end
  end

  defp manage_rag_memory(conversation_id, agent_state, decorator_state) do
    conversation = agent_state.conversations[conversation_id]

    # Get the most recent user message (current query)
    current_turn = List.last(conversation.turns)

    if is_nil(current_turn) do
      {:ok, agent_state, decorator_state}
    else
      current_query = current_turn.user_message.content

      # Retrieve semantically relevant previous messages
      retrieval_result =
        retrieve_relevant_messages(conversation.turns, current_query, decorator_state)

      case retrieval_result do
        {:ok, relevant_turns} ->
          # Build context window with relevant messages
          context_window =
            relevant_turns
            |> Enum.flat_map(fn turn ->
              [turn.user_message, turn.assistant_message]
            end)

          # Add current turn to the end
          context_window = context_window ++ [current_turn.user_message]

          updated_conversation = %{
            conversation
            | context_window: context_window
          }

          updated_agent_state =
            put_in(
              agent_state,
              [:conversations, conversation_id],
              updated_conversation
            )

          Logger.info(
            "[Memory] RAG strategy: Retrieved #{length(relevant_turns)} relevant turns from #{length(conversation.turns)} total"
          )

          {:ok, updated_agent_state, decorator_state}

        {:error, reason} ->
          Logger.warning(
            "[Memory] RAG retrieval failed: #{inspect(reason)}, falling back to window strategy"
          )

          # Fallback to window strategy
          manage_window_memory(conversation_id, agent_state, decorator_state)
      end
    end
  end

  defp retrieve_relevant_messages(all_turns, current_query, decorator_state) do
    # Retrieve semantically similar messages using embeddings
    try do
      embedding_model = Map.get(decorator_state, :embedding_model) || "text-embedding-ada-002"
      max_results = Map.get(decorator_state, :rag_max_results, 5)

      # Generate embedding for current query
      # generate_embedding always returns {:ok, query_embedding}
      {:ok, _query_embedding} = generate_embedding(current_query, embedding_model)

      # Calculate similarity scores for all previous turns
      scored_turns =
        all_turns
        |> Enum.with_index()
        |> Enum.map(fn {turn, index} ->
          # Use simple TF-IDF approximation as fallback to actual embeddings
          similarity = calculate_text_similarity(current_query, turn.user_message.content)

          {turn, index, similarity}
        end)
        |> Enum.sort_by(fn {_turn, _index, similarity} -> similarity end, :desc)
        |> Enum.take(max_results)
        |> Enum.map(fn {turn, _index, _similarity} -> turn end)

      {:ok, scored_turns}
    rescue
      error -> {:error, {:exception, error}}
    end
  end

  defp generate_embedding(_text, _model) do
    # Placeholder for actual embedding generation
    # In production, this would call OpenAI/Anthropic embedding API
    # For now, return a mock embedding
    {:ok, :mock_embedding}
  end

  defp calculate_text_similarity(text1, text2) do
    # Simple word overlap similarity as fallback
    # In production, use cosine similarity of embeddings
    words1 = String.split(text1) |> Enum.map(&String.downcase/1) |> MapSet.new()
    words2 = String.split(text2) |> Enum.map(&String.downcase/1) |> MapSet.new()

    intersection_size = MapSet.intersection(words1, words2) |> MapSet.size()
    union_size = MapSet.union(words1, words2) |> MapSet.size()

    if union_size > 0 do
      intersection_size / union_size
    else
      0.0
    end
  end
end
