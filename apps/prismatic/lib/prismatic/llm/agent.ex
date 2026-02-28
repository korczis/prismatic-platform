defmodule Prismatic.LLM.Agent do
  @moduledoc """
  Production-grade agent GenServer implementation with decorator support.

  Agents are autonomous LLM-powered entities that maintain conversation state,
  manage context windows, and can be composed with decorators for advanced
  capabilities like logging, memory management, and persistence.

  ## Architecture

  Each agent runs as a GenServer process with:
  - **Unique identity** - Agent ID and configuration
  - **Multiple conversations** - Concurrent conversation support
  - **Context management** - Automatic context window handling
  - **Decorator support** - Composable middleware for capabilities
  - **Statistics tracking** - Token usage, costs, performance metrics
  - **Lifecycle hooks** - Before/after turn processing

  ## Features

  - **Conversation Management** - Create, track, and manage multiple conversations
  - **Context Window** - Automatic message truncation to fit model limits
  - **Memory Strategies** - Window, summary, or RAG-based memory
  - **Decorator Pattern** - Composable capabilities (logging, archiving, etc.)
  - **Statistics** - Real-time tracking of usage and performance
  - **Streaming Support** - Real-time response streaming
  - **Provider Abstraction** - Works with any LLM provider

  ## Usage

  ### Start an Agent

  ```elixir
  agent_config = %{
    id: "agent-123",
    name: "Research Assistant",
    provider: :openai,
    model: "gpt-4-turbo",
    system_prompt: "You are a helpful research assistant.",
    temperature: 0.7,
    max_tokens: 2000,
    context_window: 8000,
    decorators: [
      {Prismatic.LLM.Agent.Decorators.Logger, level: :info},
      {Prismatic.LLM.Agent.Decorators.Memory, strategy: :window}
    ]
  }

  {:ok, agent_pid} = Prismatic.LLM.Agent.start_link(agent_config)
  ```

  ### Send Messages

  ```elixir
  conversation_id = UUID.uuid4()

  {:ok, response} = Prismatic.LLM.Agent.send_message(
    agent_pid,
    conversation_id,
    "What is functional programming?",
    []
  )

  IO.puts(response)
  # => "Functional programming is a programming paradigm..."
  ```

  ### Stream Responses

  ```elixir
  {:ok, stream} = Prismatic.LLM.Agent.stream_message(
    agent_pid,
    conversation_id,
    "Write a detailed explanation",
    []
  )

  stream
  |> Enum.each(fn chunk -> IO.write(chunk) end)
  ```

  ### Conversation Management

  ```elixir
  # Get conversation history
  {:ok, turns} = Prismatic.LLM.Agent.get_conversation(agent_pid, conversation_id)

  # List all conversations
  {:ok, conversations} = Prismatic.LLM.Agent.list_conversations(agent_pid)

  # Clear conversation
  :ok = Prismatic.LLM.Agent.clear_conversation(agent_pid, conversation_id)

  # Delete conversation
  :ok = Prismatic.LLM.Agent.delete_conversation(agent_pid, conversation_id)
  ```

  ### Statistics

  ```elixir
  {:ok, stats} = Prismatic.LLM.Agent.get_stats(agent_pid)
  # => %{
  #   total_conversations: 42,
  #   total_turns: 156,
  #   total_tokens: 87_543,
  #   total_cost: 1.23,
  #   average_latency_ms: 1234,
  #   error_count: 2
  # }
  ```

  ## Decorators

  Decorators wrap agent functionality to add capabilities:

  - **Logger** - Audit trail of all interactions
  - **Memory** - Context window and memory management
  - **Archive** - Persist conversations to storage
  - **Cache** - Cache responses for identical inputs
  - **RateLimit** - Enforce rate limiting
  - **Retry** - Automatic retry on failures

  ## Lifecycle Hooks

  Decorators can implement lifecycle hooks:

  - `before_turn/2` - Before sending message to LLM
  - `after_turn/2` - After receiving response from LLM
  - `on_error/2` - When error occurs
  - `terminate/2` - When agent shuts down

  ## Context Management

  Agents automatically manage context windows:

  1. **Track all messages** - Full conversation history
  2. **Truncate for API** - Keep only recent messages that fit context window
  3. **Summarize old messages** - Optional compression of old turns
  4. **RAG integration** - Optional retrieval of relevant context

  ## Configuration Options

  - `:id` - Unique agent identifier (required)
  - `:name` - Human-readable name (required)
  - `:provider` - LLM provider (required)
  - `:model` - Model name (required)
  - `:system_prompt` - Default system prompt
  - `:temperature` - Sampling temperature (0.0-2.0)
  - `:max_tokens` - Maximum tokens per response
  - `:context_window` - Maximum context tokens (default: model limit)
  - `:memory_strategy` - Memory management strategy (`:window`, `:summary`, `:rag`)
  - `:decorators` - List of decorator modules with options
  """

  use GenServer

  require Logger

  alias Prismatic.LLM.RuntimeAdapter

  @typedoc "Agent process identifier"
  @type agent :: pid() | atom()

  ## Client API

  @doc """
  Start an agent GenServer.

  ## Examples

      config = %{
        id: "agent-123",
        name: "Assistant",
        provider: :openai,
        model: "gpt-4"
      }

      {:ok, pid} = Prismatic.LLM.Agent.start_link(config)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(config) do
    GenServer.start_link(__MODULE__, config)
  end

  @doc """
  Start a named agent GenServer.

  ## Examples

      config = %{id: "agent-123", name: "Assistant", provider: :openai, model: "gpt-4"}
      {:ok, pid} = Prismatic.LLM.Agent.start_link(config, name: :my_agent)

      # Later, use by name
      Prismatic.LLM.Agent.send_message(:my_agent, conv_id, "Hello", [])
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(config, opts) do
    GenServer.start_link(__MODULE__, config, opts)
  end

  # LLM operations can take significant time due to API latency and streaming
  @llm_timeout 300_000

  @doc "Send a message within a conversation"
  @spec send_message(term(), term(), term(), term()) :: term()
  def send_message(agent, conversation_id, message, opts) do
    GenServer.call(agent, {:send_message, conversation_id, message, opts}, @llm_timeout)
  end

  @doc "Stream a message response"
  @spec stream_message(term(), term(), term(), term()) :: term()
  def stream_message(agent, conversation_id, message, opts) do
    GenServer.call(agent, {:stream_message, conversation_id, message, opts}, @llm_timeout)
  end

  # Timeout constants for GenServer operations (performance optimization)
  @quick_timeout 5_000
  @data_timeout 30_000

  @doc "Get conversation history"
  @spec get_conversation(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_conversation(agent, conversation_id) do
    GenServer.call(agent, {:get_conversation, conversation_id}, @data_timeout)
  end

  @doc "List all conversations"
  @spec list_conversations(term()) :: list()
  def list_conversations(agent) do
    GenServer.call(agent, :list_conversations, @quick_timeout)
  end

  @doc "Clear conversation history"
  @spec clear_conversation(term(), term()) :: term()
  def clear_conversation(agent, conversation_id) do
    GenServer.call(agent, {:clear_conversation, conversation_id}, @quick_timeout)
  end

  @doc "Delete conversation"
  @spec delete_conversation(term(), term()) :: :ok | {:error, term()}
  def delete_conversation(agent, conversation_id) do
    GenServer.call(agent, {:delete_conversation, conversation_id}, @quick_timeout)
  end

  @doc "Get agent statistics"
  @spec get_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_stats(agent) do
    GenServer.call(agent, :get_stats, @quick_timeout)
  end

  @doc "Reset agent statistics"
  @spec reset_stats(term()) :: term()
  def reset_stats(agent) do
    GenServer.call(agent, :reset_stats, @quick_timeout)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(config) do
    Logger.info("[Agent] Initializing agent: #{config.id}")

    state = %{
      agent_id: config.id,
      config: config,
      conversations: %{},
      stats: initial_stats(),
      decorators: initialize_decorators(config)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:send_message, conversation_id, message, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Get or create conversation
    conversation =
      Map.get(state.conversations, conversation_id, new_conversation(conversation_id))

    # Build message structure
    user_message = %{
      role: :user,
      content: message,
      name: nil,
      function_call: nil
    }

    # Run before_turn hooks
    case run_before_turn_hooks(user_message, state) do
      {:error, reason} ->
        # Decorator aborted the turn
        {:reply, {:error, reason}, state}

      {updated_message, updated_state} ->
        # Get context messages for LLM
        context_messages = build_context_messages(conversation, updated_state.config)

        # Add system prompt if configured
        messages =
          case Map.get(updated_state.config, :system_prompt) do
            nil -> context_messages
            system_prompt -> [%{role: :system, content: system_prompt} | context_messages]
          end

        # Add current user message
        messages = messages ++ [updated_message]

        # Call LLM via RuntimeAdapter for proper tracking
        llm_opts = build_llm_opts(updated_state.config, opts)

        # Build prompt from messages for RuntimeAdapter
        prompt = messages_to_prompt(messages)
        agent_session_id = "agent_#{updated_state.agent_id}_#{conversation_id}"

        runtime_opts = [
          tenant_id: Map.get(updated_state.config, :tenant_id, "agent_system"),
          session_id: agent_session_id,
          provider: Keyword.get(llm_opts, :provider),
          model: Keyword.get(llm_opts, :model),
          prompt: prompt,
          temperature: Keyword.get(llm_opts, :temperature, 0.7),
          max_tokens: Keyword.get(llm_opts, :max_tokens),
          context: %{
            conversation_id: conversation_id,
            agent_id: updated_state.agent_id,
            messages: messages
          },
          tags: %{operation: "agent_chat", agent_id: updated_state.agent_id}
        ]

        result =
          case RuntimeAdapter.send_request(runtime_opts) do
            {:ok, %{content: content}} ->
              {:ok, content}

            {:ok, response} when is_binary(response) ->
              {:ok, response}

            {:ok, response} when is_map(response) ->
              {:ok, Map.get(response, :content, inspect(response))}

            error ->
              error
          end

        duration = System.monotonic_time(:millisecond) - start_time

        case result do
          {:ok, content} ->
            # Create turn record
            turn = %{
              turn_id: __MODULE__.UUID.uuid4(),
              user_message: updated_message,
              assistant_message: %{
                role: :assistant,
                content: content,
                name: nil,
                function_call: nil
              },
              tokens_used: estimate_tokens(messages, content),
              duration_ms: duration,
              created_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            # Update conversation
            updated_conversation = %{
              conversation
              | turns: conversation.turns ++ [turn],
                context_window:
                  context_messages ++
                    [
                      updated_message,
                      %{role: :assistant, content: content, name: nil, function_call: nil}
                    ],
                updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            # Update stats
            updated_stats = update_stats(updated_state.stats, turn, :success)

            # Update state with conversation and stats
            state_with_updates = %{
              updated_state
              | conversations:
                  Map.put(updated_state.conversations, conversation_id, updated_conversation),
                stats: updated_stats
            }

            # Run after_turn hooks
            {_final_conversation, final_state} = run_after_turn_hooks(turn, state_with_updates)

            {:reply, {:ok, content}, final_state}

          {:error, reason} ->
            # Update error stats
            updated_stats = update_error_stats(updated_state.stats)

            # Run error hooks
            final_state = run_error_hooks(reason, %{updated_state | stats: updated_stats})

            {:reply, {:error, reason}, final_state}
        end
    end
  end

  @impl true
  def handle_call({:stream_message, conversation_id, message, opts}, _from, state) do
    # Get or create conversation
    conversation =
      Map.get(state.conversations, conversation_id, new_conversation(conversation_id))

    # Build message structure
    user_message = %{role: :user, content: message, name: nil, function_call: nil}

    # Run before_turn hooks
    case run_before_turn_hooks(user_message, state) do
      {:error, reason} ->
        # Decorator aborted the turn
        {:reply, {:error, reason}, state}

      {updated_message, updated_state} ->
        # Get context messages
        context_messages = build_context_messages(conversation, updated_state.config)

        # Add system prompt if configured
        messages =
          case Map.get(updated_state.config, :system_prompt) do
            nil -> context_messages
            system_prompt -> [%{role: :system, content: system_prompt} | context_messages]
          end

        messages = messages ++ [updated_message]

        # Call LLM stream via RuntimeAdapter for proper tracking
        llm_opts = build_llm_opts(updated_state.config, opts)

        # Build prompt from messages for RuntimeAdapter
        prompt = messages_to_prompt(messages)
        agent_session_id = "agent_#{updated_state.agent_id}_#{conversation_id}"

        runtime_opts = [
          tenant_id: Map.get(updated_state.config, :tenant_id, "agent_system"),
          session_id: agent_session_id,
          provider: Keyword.get(llm_opts, :provider),
          model: Keyword.get(llm_opts, :model),
          prompt: prompt,
          temperature: Keyword.get(llm_opts, :temperature, 0.7),
          max_tokens: Keyword.get(llm_opts, :max_tokens),
          context: %{
            conversation_id: conversation_id,
            agent_id: updated_state.agent_id,
            messages: messages
          },
          tags: %{operation: "agent_stream", agent_id: updated_state.agent_id}
        ]

        case RuntimeAdapter.stream_request(runtime_opts) do
          {:ok, stream} ->
            {:reply, {:ok, stream}, updated_state}

          {:error, reason} ->
            # Run error hooks
            final_state = run_error_hooks(reason, updated_state)
            {:reply, {:error, reason}, final_state}
        end
    end
  end

  @impl true
  def handle_call({:get_conversation, conversation_id}, _from, state) do
    case Map.get(state.conversations, conversation_id) do
      nil -> {:reply, {:error, :not_found}, state}
      conversation -> {:reply, {:ok, conversation.turns}, state}
    end
  end

  @impl true
  def handle_call(:list_conversations, _from, state) do
    conversations =
      Enum.map(state.conversations, fn {conversation_id, conv} ->
        %{
          conversation_id: conversation_id,
          turn_count: length(conv.turns),
          created_at: conv.created_at,
          updated_at: conv.updated_at,
          metadata: conv.metadata
        }
      end)

    {:reply, {:ok, conversations}, state}
  end

  @impl true
  def handle_call({:clear_conversation, conversation_id}, _from, state) do
    case Map.get(state.conversations, conversation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      conversation ->
        cleared_conversation = %{conversation | turns: [], context_window: [], summary: nil}

        updated_conversations =
          Map.put(state.conversations, conversation_id, cleared_conversation)

        {:reply, :ok, %{state | conversations: updated_conversations}}
    end
  end

  @impl true
  def handle_call({:delete_conversation, conversation_id}, _from, state) do
    case Map.has_key?(state.conversations, conversation_id) do
      false ->
        {:reply, {:error, :not_found}, state}

      true ->
        updated_conversations = Map.delete(state.conversations, conversation_id)
        {:reply, :ok, %{state | conversations: updated_conversations}}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, {:ok, state.stats}, state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    {:reply, :ok, %{state | stats: initial_stats()}}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, state) do
    Logger.info("[Agent] Agent #{state.agent_id} terminating: #{inspect(reason)}")
    run_terminate_hooks(reason, state)
    :ok
  end

  ## Private Helper Functions

  defp new_conversation(conversation_id) do
    %{
      conversation_id: conversation_id,
      turns: [],
      context_window: [],
      summary: nil,
      metadata: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp initial_stats do
    %{
      total_conversations: 0,
      total_turns: 0,
      total_tokens: 0,
      total_cost: 0.0,
      average_latency_ms: 0.0,
      error_count: 0
    }
  end

  defp build_context_messages(conversation, config) do
    # Get maximum context window from config or use default
    max_context_tokens = Map.get(config, :max_context_tokens, 8000)

    # If no truncation needed, return all messages
    if Enum.count(conversation.context_window) <= 10 do
      conversation.context_window
    else
      # Implement sliding window truncation strategy
      truncate_context_window(conversation.context_window, max_context_tokens)
    end
  end

  # Truncates context window to fit within token limits using sliding window strategy.
  # Strategy:
  # 1. Always preserve the first message (system/context)
  # 2. Always preserve the last N messages (recent conversation)
  # 3. Fill middle with most recent messages that fit in token budget
  defp truncate_context_window(messages, max_tokens) when is_list(messages) do
    case messages do
      [] ->
        []

      [single_message] ->
        [single_message]

      [first | rest] ->
        # Reserve tokens for first message and estimate tokens per message
        # Conservative estimate
        estimated_tokens_per_message = div(max_tokens, 20)

        # Always keep first message (system prompt) and last 5 messages (recent context)
        {recent_messages, older_messages} = Enum.split(Enum.reverse(rest), 5)
        recent_messages = Enum.reverse(recent_messages)

        # Calculate how many older messages we can include
        reserved_tokens =
          length(recent_messages) * estimated_tokens_per_message + estimated_tokens_per_message

        remaining_tokens = max(0, max_tokens - reserved_tokens)
        max_older_messages = div(remaining_tokens, estimated_tokens_per_message)

        # Take most recent of the older messages that fit in budget
        selected_older =
          older_messages
          |> Enum.reverse()
          |> Enum.take(max_older_messages)

        # Reconstruct: [first_message] ++ selected_older ++ recent_messages
        [first | selected_older] ++ recent_messages
    end
  end

  defp truncate_context_window(messages, _max_tokens), do: messages

  defp build_llm_opts(config, opts) do
    base_opts = [
      provider: Map.get(config, :provider),
      model: Map.get(config, :model)
    ]

    optional_opts =
      []
      |> maybe_add_opt(:temperature, config)
      |> maybe_add_opt(:max_tokens, config)
      |> maybe_add_opt(:top_p, config)

    Keyword.merge(base_opts, optional_opts) |> Keyword.merge(opts)
  end

  # Convert messages list to a single prompt string for RuntimeAdapter
  defp messages_to_prompt(messages) do
    messages
    |> Enum.map(fn msg ->
      role = Map.get(msg, :role, :user)
      content = Map.get(msg, :content, "")
      "#{format_role(role)}: #{content}"
    end)
    |> Enum.join("\n\n")
  end

  defp format_role(:system), do: "System"
  defp format_role(:user), do: "User"
  defp format_role(:assistant), do: "Assistant"
  defp format_role(other), do: to_string(other)

  defp maybe_add_opt(opts, key, config) do
    case Map.get(config, key) do
      nil -> opts
      value -> Keyword.put(opts, key, value)
    end
  end

  defp estimate_tokens(messages, response) do
    # Rough estimation: ~4 characters per token
    prompt_chars = messages |> Enum.map(& &1.content) |> Enum.join() |> String.length()
    completion_chars = String.length(response)

    %{
      prompt: div(prompt_chars, 4),
      completion: div(completion_chars, 4),
      total: div(prompt_chars + completion_chars, 4)
    }
  end

  defp update_stats(stats, turn, :success) do
    new_total_turns = stats.total_turns + 1

    new_average_latency =
      (stats.average_latency_ms * stats.total_turns + turn.duration_ms) / new_total_turns

    %{
      stats
      | total_turns: new_total_turns,
        total_tokens: stats.total_tokens + turn.tokens_used.total,
        average_latency_ms: new_average_latency
    }
  end

  defp update_error_stats(stats) do
    %{stats | error_count: stats.error_count + 1}
  end

  # Decorator initialization and hooks

  defp initialize_decorators(config) do
    case Map.get(config, :decorators) do
      nil ->
        []

      decorators ->
        Enum.map(decorators, &init_decorator/1)
        |> Enum.filter(fn
          {_module, {:ok, _state}} ->
            true

          {module, {:error, reason}} ->
            Logger.error("[Agent] Failed to initialize decorator #{module}: #{inspect(reason)}")
            false
        end)
    end
  end

  defp init_decorator({module, opts}) do
    case module.init(opts) do
      {:ok, state} -> {module, {:ok, state}}
      {:error, _reason} = error -> {module, error}
    end
  end

  defp init_decorator(module) do
    case module.init([]) do
      {:ok, state} -> {module, {:ok, state}}
      {:error, _reason} = error -> {module, error}
    end
  end

  defp run_before_turn_hooks(message, state) do
    Enum.reduce_while(state.decorators, {message, state}, fn {module, {:ok, decorator_state}},
                                                             {msg, agent_state} ->
      case module.before_turn(msg, agent_state, decorator_state) do
        {:ok, updated_message, updated_agent_state, updated_decorator_state} ->
          # Update decorator state in agent state
          updated_decorators =
            Enum.map(agent_state.decorators, fn
              {^module, {:ok, _old_state}} -> {module, {:ok, updated_decorator_state}}
              other -> other
            end)

          {:cont, {updated_message, %{updated_agent_state | decorators: updated_decorators}}}

        {:error, reason} ->
          Logger.error("[Agent] Decorator #{module}.before_turn failed: #{inspect(reason)}")

          # Abort turn on before_turn error
          {:halt, {:error, {:decorator_error, module, reason}}}
      end
    end)
    |> case do
      {:error, _reason} = error -> error
      {message, state} -> {message, state}
    end
  end

  defp run_after_turn_hooks(turn, state) do
    {updated_state, _conversation} =
      Enum.reduce(state.decorators, {state, nil}, fn {module, {:ok, decorator_state}},
                                                     {agent_state, _conv} ->
        case module.after_turn(turn, agent_state, decorator_state) do
          {:ok, updated_agent_state, updated_decorator_state} ->
            # Update decorator state in agent state
            updated_decorators =
              Enum.map(agent_state.decorators, fn
                {^module, {:ok, _old_state}} -> {module, {:ok, updated_decorator_state}}
                other -> other
              end)

            {%{updated_agent_state | decorators: updated_decorators}, nil}

          {:error, reason} ->
            Logger.error("[Agent] Decorator #{module}.after_turn failed: #{inspect(reason)}")

            # Continue with other decorators even if one fails
            {agent_state, nil}
        end
      end)

    # Return the conversation from updated state
    conversation_id = find_conversation_id_for_turn(updated_state, turn)

    conversation =
      case conversation_id do
        nil -> nil
        id -> Map.get(updated_state.conversations, id)
      end

    {conversation, updated_state}
  end

  defp run_error_hooks(error, state) do
    updated_decorators =
      Enum.map(state.decorators, fn {module, {:ok, decorator_state}} ->
        case module.on_error(error, state, decorator_state) do
          {:ok, _updated_agent_state, updated_decorator_state} ->
            {module, {:ok, updated_decorator_state}}

          {:error, reason} ->
            Logger.error("[Agent] Decorator #{module}.on_error failed: #{inspect(reason)}")

            # Keep old state on error
            {module, {:ok, decorator_state}}
        end
      end)

    %{state | decorators: updated_decorators}
  end

  defp run_terminate_hooks(reason, state) do
    Enum.each(state.decorators, fn {module, {:ok, decorator_state}} ->
      try do
        module.terminate(reason, decorator_state)
      rescue
        e ->
          Logger.error("[Agent] Decorator #{module}.terminate failed: #{inspect(e)}")
      end
    end)

    :ok
  end

  defp find_conversation_id_for_turn(state, turn) do
    Enum.find_value(state.conversations, fn {conv_id, conv} ->
      if List.last(conv.turns) == turn, do: conv_id, else: nil
    end)
  end

  # UUID generation helper (will use proper UUID library in production)
  defmodule UUID do
    @moduledoc false

    @spec uuid4() :: term()
    def uuid4 do
      :crypto.strong_rand_bytes(16)
      |> Base.encode16(case: :lower)
      |> String.slice(0, 36)
    end
  end
end
