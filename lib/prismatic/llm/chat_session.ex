defmodule Prismatic.LLM.ChatSession do
  @moduledoc """
  GenServer for managing streaming chat sessions with LLM providers.

  Handles:
  - Real-time streaming conversations with LLM providers
  - Message queuing and processing
  - Session state management
  - Error handling and recovery
  - Cost tracking per session
  - Memory management integration
  - PubSub event broadcasting

  ## Usage

      {:ok, session} = ChatSession.start_link(conversation_id: "conv_123")

      # Send message and stream response
      ChatSession.send_message(session, %{
        role: "user",
        content: "Hello, world!"
      })

      # Subscribe to streaming events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "chat_session:conv_123")

  ## Events

  The GenServer broadcasts events via PubSub:

  - `{:stream_chunk, session_id, chunk}` - New streaming chunk received
  - `{:stream_done, session_id, final_response}` - Stream completed
  - `{:stream_error, session_id, error}` - Stream error occurred
  - `{:message_queued, session_id, message}` - Message added to queue
  - `{:cost_update, session_id, cost}` - Cost tracking update

  """
  use GenServer
  require Logger

  alias Prismatic.LLM.{Router, MemoryManager, Contracts}
  alias Prismatic.LLM.Contracts.{Message, StreamChunk, Cost, TelemetryEvent}

  @type session_id :: String.t()
  @type message :: Contracts.Message.t()
  @type stream_chunk :: Contracts.StreamChunk.t()

  @type state :: %{
    session_id: session_id(),
    conversation_id: String.t(),
    thread_id: String.t() | nil,
    agent_id: String.t() | nil,
    provider: atom(),
    model: String.t(),
    messages: [message()],
    current_stream: pid() | nil,
    session_cost: Decimal.t(),
    config: map(),
    memory_manager: pid() | nil,
    started_at: DateTime.t(),
    last_activity: DateTime.t()
  }

  # Client API

  @doc """
  Start a new chat session.

  ## Options

  - `:conversation_id` - Required. The conversation this session belongs to
  - `:thread_id` - Optional. Specific thread within conversation
  - `:agent_id` - Optional. Agent handling this session
  - `:provider` - Optional. Preferred provider (will be routed if not specified)
  - `:model` - Optional. Specific model to use
  - `:memory_policies` - Optional. Memory management policies
  - `:name` - Optional. Process name for registration

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    {name, opts} = Keyword.pop(opts, :name)

    case name do
      nil -> GenServer.start_link(__MODULE__, opts)
      name -> GenServer.start_link(__MODULE__, opts, name: name)
    end
  end

  @doc """
  Send a message to the chat session and start streaming response.
  """
  @spec send_message(pid() | atom(), message()) :: :ok
  def send_message(session, message) do
    GenServer.cast(session, {:send_message, message})
  end

  @doc """
  Send a message and wait for completion (non-streaming).
  """
  @spec send_message_sync(pid() | atom(), message(), timeout()) ::
    {:ok, Message.t()} | {:error, term()}
  def send_message_sync(session, message, timeout \\ 30_000) do
    GenServer.call(session, {:send_message_sync, message}, timeout)
  end

  @doc """
  Cancel the current streaming operation.
  """
  @spec cancel_stream(pid() | atom()) :: :ok
  def cancel_stream(session) do
    GenServer.cast(session, :cancel_stream)
  end

  @doc """
  Get current session state.
  """
  @spec get_state(pid() | atom()) :: state()
  def get_state(session) do
    GenServer.call(session, :get_state)
  end

  @doc """
  Update session configuration.
  """
  @spec update_config(pid() | atom(), map()) :: :ok
  def update_config(session, config) do
    GenServer.cast(session, {:update_config, config})
  end

  @doc """
  Add message to session history (for replaying conversations).
  """
  @spec add_message_to_history(pid() | atom(), message()) :: :ok
  def add_message_to_history(session, message) do
    GenServer.cast(session, {:add_message_to_history, message})
  end

  @doc """
  Get session cost summary.
  """
  @spec get_cost_summary(pid() | atom()) :: Cost.t()
  def get_cost_summary(session) do
    GenServer.call(session, :get_cost_summary)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    conversation_id = Keyword.fetch!(opts, :conversation_id)
    session_id = generate_session_id(conversation_id)

    state = %{
      session_id: session_id,
      conversation_id: conversation_id,
      thread_id: Keyword.get(opts, :thread_id),
      agent_id: Keyword.get(opts, :agent_id),
      provider: Keyword.get(opts, :provider),
      model: Keyword.get(opts, :model, "gpt-4"),
      messages: [],
      current_stream: nil,
      session_cost: Decimal.new(0),
      config: %{
        max_tokens: 4096,
        temperature: 0.7,
        memory_policies: [:auto_inject, :include_recent],
        max_context_tokens: 32_000
      } |> Map.merge(Keyword.get(opts, :config, %{})),
      memory_manager: nil,
      started_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now()
    }

    # Start memory manager if needed
    state = maybe_start_memory_manager(state, opts)

    # Register for PubSub broadcasting
    topic = "chat_session:#{conversation_id}"
    Logger.info("Starting chat session #{session_id} for conversation #{conversation_id}")

    {:ok, state}
  end

  @impl true
  def handle_cast({:send_message, message}, state) do
    Logger.debug("Received message in session #{state.session_id}: #{inspect(message)}")

    # Add user message to history
    state = add_message_to_state(state, message)

    # Broadcast message queued event
    broadcast_event(state, {:message_queued, state.session_id, message})

    # Start streaming response
    state = start_streaming_response(state)

    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_cast({:add_message_to_history, message}, state) do
    state = add_message_to_state(state, message)
    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_cast(:cancel_stream, state) do
    state = cancel_current_stream(state)
    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_cast({:update_config, config}, state) do
    new_config = Map.merge(state.config, config)
    {:noreply, %{state | config: new_config}}
  end

  @impl true
  def handle_call({:send_message_sync, message}, from, state) do
    # Add user message to history
    state = add_message_to_state(state, message)

    # Start streaming and collect response
    state = start_streaming_response_sync(state, from)

    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:get_cost_summary, _from, state) do
    cost = %Cost{
      provider: state.provider || :unknown,
      model: state.model,
      input_tokens: calculate_input_tokens(state.messages),
      output_tokens: calculate_output_tokens(state.messages),
      total_cost: state.session_cost,
      currency: "USD",
      timestamp: DateTime.utc_now(),
      session_id: state.session_id
    }

    {:reply, cost, state}
  end

  @impl true
  def handle_info({:stream_chunk, chunk}, state) do
    Logger.debug("Received stream chunk in session #{state.session_id}")

    # Broadcast chunk to subscribers
    broadcast_event(state, {:stream_chunk, state.session_id, chunk})

    # Update cost tracking if chunk contains usage info
    state = maybe_update_cost(state, chunk)

    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_info({:stream_done, final_message}, state) do
    Logger.info("Stream completed for session #{state.session_id}")

    # Add assistant response to history
    state = add_message_to_state(state, final_message)

    # Clear current stream
    state = %{state | current_stream: nil}

    # Broadcast completion
    broadcast_event(state, {:stream_done, state.session_id, final_message})

    # Update memory if memory manager is available
    state = maybe_update_memory(state, final_message)

    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_info({:stream_error, error}, state) do
    Logger.error("Stream error in session #{state.session_id}: #{inspect(error)}")

    # Clear current stream
    state = %{state | current_stream: nil}

    # Broadcast error
    broadcast_event(state, {:stream_error, state.session_id, error})

    {:noreply, update_last_activity(state)}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    if pid == state.current_stream do
      Logger.warning("Stream process died: #{inspect(reason)}")
      state = %{state | current_stream: nil}
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:timeout, state) do
    Logger.info("Chat session #{state.session_id} timed out due to inactivity")
    {:stop, :timeout, state}
  end

  # Private Functions

  defp generate_session_id(conversation_id) do
    "session_#{conversation_id}_#{System.unique_integer([:positive])}"
  end

  defp maybe_start_memory_manager(state, opts) do
    case Keyword.get(opts, :memory_policies) do
      nil -> state
      policies when is_list(policies) ->
        {:ok, memory_manager} = MemoryManager.start_link(
          conversation_id: state.conversation_id,
          policies: policies
        )
        %{state | memory_manager: memory_manager}
    end
  end

  defp add_message_to_state(state, message) do
    %{state | messages: state.messages ++ [message]}
  end

  defp start_streaming_response(state) do
    case prepare_messages_for_provider(state) do
      {:ok, prepared_messages, selected_provider} ->
        # Start streaming task
        parent = self()

        stream_task = Task.async(fn ->
          Router.stream_chat(
            selected_provider,
            state.model,
            prepared_messages,
            state.config
          )
          |> Stream.each(fn chunk ->
            send(parent, {:stream_chunk, chunk})
          end)
          |> Stream.run()
        end)

        # Monitor the task
        Process.monitor(stream_task.pid)

        %{state |
          current_stream: stream_task.pid,
          provider: selected_provider
        }

      {:error, error} ->
        Logger.error("Failed to start streaming: #{inspect(error)}")
        broadcast_event(state, {:stream_error, state.session_id, error})
        state
    end
  end

  defp start_streaming_response_sync(state, from) do
    case prepare_messages_for_provider(state) do
      {:ok, prepared_messages, selected_provider} ->
        # Start streaming task that collects all chunks
        parent = self()

        stream_task = Task.async(fn ->
          chunks = Router.stream_chat(
            selected_provider,
            state.model,
            prepared_messages,
            state.config
          )
          |> Enum.to_list()

          # Send chunks to parent
          Enum.each(chunks, fn chunk ->
            send(parent, {:stream_chunk, chunk})
          end)

          # Create final message from chunks
          final_content = chunks
          |> Enum.map(& &1.content)
          |> Enum.join("")

          final_message = %Message{
            role: "assistant",
            content: final_content,
            timestamp: DateTime.utc_now(),
            metadata: %{
              provider: selected_provider,
              model: state.model,
              chunks_count: length(chunks)
            }
          }

          # Reply to caller
          GenServer.reply(from, {:ok, final_message})

          # Send completion to parent
          send(parent, {:stream_done, final_message})
        end)

        # Monitor the task
        Process.monitor(stream_task.pid)

        %{state |
          current_stream: stream_task.pid,
          provider: selected_provider
        }

      {:error, error} ->
        GenServer.reply(from, {:error, error})
        state
    end
  end

  defp prepare_messages_for_provider(state) do
    try do
      # Get memory context if memory manager is available
      memory_context = case state.memory_manager do
        nil -> []
        manager ->
          MemoryManager.get_context(manager, state.config.memory_policies)
      end

      # Prepare messages with memory context
      all_messages = memory_context ++ state.messages

      # Select provider using router
      selected_provider = case state.provider do
        nil -> Router.select_provider(all_messages, state.config)
        provider -> provider
      end

      # Apply router's prompt stacking
      prepared_messages = Router.prepare_messages(
        selected_provider,
        all_messages,
        state.config
      )

      {:ok, prepared_messages, selected_provider}
    rescue
      error -> {:error, error}
    end
  end

  defp cancel_current_stream(state) do
    case state.current_stream do
      nil -> state
      pid ->
        Process.exit(pid, :cancel)
        broadcast_event(state, {:stream_cancelled, state.session_id})
        %{state | current_stream: nil}
    end
  end

  defp maybe_update_cost(state, %StreamChunk{metadata: %{usage: usage}}) do
    cost_delta = calculate_chunk_cost(usage, state.provider, state.model)
    new_total = Decimal.add(state.session_cost, cost_delta)

    broadcast_event(state, {:cost_update, state.session_id, new_total})

    %{state | session_cost: new_total}
  end
  defp maybe_update_cost(state, _chunk), do: state

  defp maybe_update_memory(state, message) do
    case state.memory_manager do
      nil -> state
      manager ->
        MemoryManager.add_interaction(manager, state.messages, message)
        state
    end
  end

  defp calculate_chunk_cost(usage, provider, model) do
    # This would integrate with actual cost calculation logic
    # For now, return zero
    Decimal.new(0)
  end

  defp calculate_input_tokens(messages) do
    # Rough estimation - would use actual tokenizer
    messages
    |> Enum.map(fn msg -> String.length(msg.content) end)
    |> Enum.sum()
    |> div(4)  # Rough tokens estimation
  end

  defp calculate_output_tokens(messages) do
    messages
    |> Enum.filter(fn msg -> msg.role == "assistant" end)
    |> Enum.map(fn msg -> String.length(msg.content) end)
    |> Enum.sum()
    |> div(4)  # Rough tokens estimation
  end

  defp broadcast_event(state, event) do
    topic = "chat_session:#{state.conversation_id}"
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, event)
  end

  defp update_last_activity(state) do
    %{state | last_activity: DateTime.utc_now()}
  end
end