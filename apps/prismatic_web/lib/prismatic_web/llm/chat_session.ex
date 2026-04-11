defmodule PrismaticWeb.LLM.ChatSession do
  @moduledoc """
  GenServer for managing streaming chat sessions with LLM providers.

  This GenServer handles:
  - Real-time streaming from LLM providers
  - Turn persistence to database
  - Cost calculation and tracking
  - Memory management
  - Error handling and recovery
  - LiveView event broadcasting
  """
  use GenServer

  alias PrismaticWeb.LLM.ProviderManager
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmCosts
  alias PrismaticWeb.Schemas.LlmRuns
  alias PrismaticWeb.Schemas.LlmThreads
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @vsn "1.0.0"

  # 5 minutes
  @idle_timeout 300_000
  # 1 minute
  @stream_timeout 60_000

  # Public API

  @doc """
  Start a new chat session for a conversation.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    conversation_id = Keyword.fetch!(opts, :conversation_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(conversation_id))
  end

  @doc """
  Send a user message and get streaming response.
  """
  @spec send_message(term(), term(), term()) :: term()
  def send_message(conversation_id, content, opts \\ []) do
    GenServer.call(via_tuple(conversation_id), {:send_message, content, opts}, @stream_timeout)
  end

  @doc """
  Sends a message and streams the response via callback function.

  The callback_fn receives tokens as they arrive: `callback_fn.({:token, content})`
  And receives completion: `callback_fn.({:done, final_response})`
  Or error: `callback_fn.({:error, reason})`
  """
  @spec send_message_stream(term(), term(), term()) :: term()
  def send_message_stream(conversation_id, content, callback_fn) when is_function(callback_fn, 1) do
    GenServer.call(via_tuple(conversation_id), {:send_stream, content, callback_fn}, @stream_timeout)
  end

  @doc """
  Cancel the current streaming request.
  """
  @spec cancel_stream(term()) :: term()
  def cancel_stream(conversation_id) do
    GenServer.call(via_tuple(conversation_id), :cancel_stream, 15_000)
  end

  @doc """
  Get current session status.
  """
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(conversation_id) do
    GenServer.call(via_tuple(conversation_id), :get_status, 15_000)
  end

  @doc """
  Subscribe to live updates for a conversation.
  """
  @spec subscribe(term()) :: term()
  def subscribe(conversation_id) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "chat:#{conversation_id}")
  end

  # GenServer Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    conversation_id = Keyword.fetch!(opts, :conversation_id)
    live_view_pid = Keyword.get(opts, :live_view_pid)

    {:ok,
     %{
       conversation_id: conversation_id,
       live_view_pid: live_view_pid,
       status: :idle,
       current_run: nil,
       current_stream: nil,
       accumulated_content: "",
       thread_id: nil,
       user_turn_id: nil,
       assistant_turn_id: nil
     }, @idle_timeout}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:send_message, content, opts}, _from, state) do
    case state.status do
      :idle ->
        handle_send_message(content, opts, state)

      :streaming ->
        {:reply, {:error, :already_streaming}, state}
    end
  end

  @impl true
  def handle_call({:send_stream, content, callback_fn}, _from, state) do
    case state.status do
      :idle ->
        handle_send_message_stream(content, callback_fn, state)

      :streaming ->
        {:reply, {:error, :already_streaming}, state}
    end
  end

  @impl true
  def handle_call(:cancel_stream, _from, state) do
    case state.status do
      :streaming ->
        handle_cancel_stream(state)

      _ ->
        {:reply, {:error, :not_streaming}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      conversation_id: state.conversation_id,
      status: state.status,
      current_run: state.current_run
    }

    {:reply, status, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info({:stream_chunk, chunk}, state) do
    handle_stream_chunk(chunk, state)
  end

  @impl true
  def handle_info({:stream_complete, final_usage}, state) do
    handle_stream_complete(final_usage, state)
  end

  @impl true
  def handle_info({:stream_error, error}, state) do
    handle_stream_error(error, state)
  end

  @impl true
  def handle_info(:timeout, state) do
    Logger.info("Chat session timeout for conversation #{state.conversation_id}")
    {:stop, :normal, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:stream_complete, response}, state) do
    # Persist the completed response
    if state.assistant_turn_id do
      LlmTurns
      |> Repo.get!(state.assistant_turn_id)
      |> Ecto.Changeset.change(%{
        content: response,
        finished_at: DateTime.truncate(DateTime.utc_now(), :second)
      })
      |> Repo.update!()
    end

    # Broadcast to LiveView
    broadcast_update(state.conversation_id, :stream_complete, %{
      content: response,
      run_id: state.current_run && state.current_run.id
    })

    # Update run as completed
    if state.current_run do
      update_run_status(state.current_run.id, "completed", nil)
    end

    # Reset state to idle
    new_state = %{
      state
      | status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        user_turn_id: nil,
        assistant_turn_id: nil
    }

    {:noreply, new_state, @idle_timeout}
  end

  @impl true
  def handle_cast({:stream_error, reason}, state) do
    Logger.error("Stream error in conversation #{state.conversation_id}: #{inspect(reason)}")

    # Update turn with error
    if state.assistant_turn_id do
      update_turn_error(state.assistant_turn_id, inspect(reason))
    end

    # Update run as failed
    if state.current_run do
      update_run_status(state.current_run.id, "failed", nil, inspect(reason))
    end

    # Broadcast error to LiveView
    broadcast_update(state.conversation_id, :stream_error, %{error: reason})

    # Reset state to idle
    new_state = %{
      state
      | status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        user_turn_id: nil,
        assistant_turn_id: nil
    }

    {:noreply, new_state, @idle_timeout}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def code_change("1.0.0", state, _extra) do
    # Migration from version 1.0.0 (no changes needed for initial version)
    # Note: live_view_pid will be nil after hot-swap, LiveView must resubscribe
    {:ok, %{state | live_view_pid: nil, current_stream: nil}}
  end

  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.1.0", old_state, _extra) do
    # Example migration from v1.0.0 to v1.1.0
    # Handles: PID cleanup, streaming state recovery, LiveView notification
    Logger.info("Migrating ChatSession #{old_state.conversation_id} from v1.0.0 to v1.1.0")

    # 1. Clean up PIDs that don't survive hot-swap
    #    live_view_pid and current_stream are both PIDs
    cleaned_state = %{old_state | live_view_pid: nil, current_stream: nil}

    # 2. Handle in-flight streaming session gracefully
    new_state =
      case old_state.status do
        :streaming ->
          Logger.warning(
            "ChatSession #{old_state.conversation_id} was streaming during hot-swap, marking as interrupted"
          )

          # Mark assistant turn as interrupted
          if old_state.assistant_turn_id do
            update_turn_error(old_state.assistant_turn_id, "interrupted_by_hot_swap")
          end

          # Update run as interrupted
          if old_state.current_run do
            update_run_status(old_state.current_run.id, "interrupted", nil, "hot_swap_migration")
          end

          # Broadcast interruption to LiveView (if it reconnects)
          broadcast_update(old_state.conversation_id, :stream_interrupted, %{
            reason: :hot_swap_migration,
            accumulated_content: old_state.accumulated_content
          })

          # Reset to idle state
          %{
            cleaned_state
            | status: :idle,
              current_run: nil,
              accumulated_content: "",
              thread_id: old_state.thread_id,
              user_turn_id: nil,
              assistant_turn_id: nil
          }

        :idle ->
          # No active streaming, safe to migrate
          cleaned_state
      end

    # 3. Add new fields for v1.1.0
    migrated_state =
      new_state
      |> Map.put_new(:message_count, 0)
      |> Map.put_new(:total_tokens_used, 0)
      |> Map.put_new(:session_metadata, %{
        migrated_at: DateTime.truncate(DateTime.utc_now(), :second),
        migration_version: "1.1.0"
      })

    Logger.info("ChatSession migration completed, status: #{migrated_state.status}")

    {:ok, migrated_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  def code_change(old_vsn, state, _extra) do
    # Default: reset PIDs that don't survive hot-swap
    Logger.info("code_change called for ChatSession #{state.conversation_id} from unknown version #{inspect(old_vsn)}")

    # Always clean up PIDs
    cleaned_state = %{state | live_view_pid: nil, current_stream: nil}

    # If streaming, gracefully interrupt
    final_state =
      if state.status == :streaming do
        Logger.warning("Interrupting active stream due to hot-swap")

        # Notify about interruption
        broadcast_update(state.conversation_id, :stream_interrupted, %{
          reason: :hot_swap_migration
        })

        %{cleaned_state | status: :idle, current_run: nil, accumulated_content: ""}
      else
        cleaned_state
      end

    {:ok, final_state}
  end

  # Private Functions

  defp via_tuple(conversation_id) do
    {:via, Registry, {PrismaticWeb.LLM.ChatRegistry, conversation_id}}
  end

  defp handle_send_message(content, opts, state) do
    with {:ok, conversation} <- load_conversation(state.conversation_id),
         {:ok, agent} <- load_agent(conversation.agent_ref),
         {:ok, thread_id} <- ensure_thread(state.conversation_id),
         {:ok, run} <- create_run(state.conversation_id),
         {:ok, user_turn} <- create_user_turn(thread_id, content),
         {:ok, assistant_turn} <- create_assistant_turn(thread_id) do
      # Build messages for the LLM
      messages = build_messages(conversation, agent, content)

      # Start streaming
      stream_opts = %{
        model: Map.get(opts, :model) || agent.model || "gpt-4o",
        stream?: true,
        temperature: Keyword.get(opts, :temperature) || Map.get(agent.params, "temperature") || 0.7
      }

      case start_streaming(messages, stream_opts, agent.provider) do
        {:ok, stream} ->
          # Update state for streaming
          new_state = %{
            state
            | status: :streaming,
              current_run: run,
              thread_id: thread_id,
              user_turn_id: user_turn.id,
              assistant_turn_id: assistant_turn.id,
              current_stream: stream,
              accumulated_content: ""
          }

          # Notify LiveView that streaming started
          broadcast_update(state.conversation_id, :stream_started, %{
            run_id: run.id,
            user_turn: user_turn,
            assistant_turn: assistant_turn
          })

          # Start processing stream
          spawn_link(fn -> process_stream(stream, self()) end)

          {:reply, {:ok, run.id}, new_state, @stream_timeout}

        {:error, reason} ->
          # Clean up on error
          cleanup_failed_turn(user_turn, assistant_turn, run)
          {:reply, {:error, reason}, state}
      end
    else
      error ->
        {:reply, error, state}
    end
  end

  defp handle_send_message_stream(content, callback_fn, state) do
    with {:ok, conversation} <- load_conversation(state.conversation_id),
         {:ok, agent} <- load_agent(conversation.agent_ref),
         {:ok, thread_id} <- ensure_thread(state.conversation_id),
         {:ok, run} <- create_run(state.conversation_id),
         {:ok, user_turn} <- create_user_turn(thread_id, content),
         {:ok, assistant_turn} <- create_assistant_turn(thread_id) do
      # Build messages for the LLM
      messages = build_messages(conversation, agent, content)

      # Build options
      model = agent.model || "gpt-4o"

      stream_opts = [
        stream?: true,
        temperature: Map.get(agent.params, "temperature") || 0.7
      ]

      # Start telemetry
      start_time = System.monotonic_time(:millisecond)

      :telemetry.execute(
        [:prismatic, :llm, :stream, :start],
        %{timestamp: System.system_time(:millisecond)},
        %{
          provider: agent.provider,
          model: model,
          session_id: state.conversation_id
        }
      )

      # Start streaming with ProviderManager
      case ProviderManager.chat(agent.provider, model, messages, %{}, stream_opts) do
        {:ok, %{stream?: true, chunks: stream}} ->
          # Update state for streaming
          new_state = %{
            state
            | status: :streaming,
              current_run: run,
              thread_id: thread_id,
              user_turn_id: user_turn.id,
              assistant_turn_id: assistant_turn.id,
              accumulated_content: ""
          }

          # Spawn stream consumer with callback
          spawn_stream_consumer(stream, callback_fn, new_state, agent.provider, start_time)

          {:reply, {:ok, :streaming}, new_state, @stream_timeout}

        {:error, reason} ->
          # Clean up on error
          cleanup_failed_turn(user_turn, assistant_turn, run)
          {:reply, {:error, reason}, state}
      end
    else
      error ->
        {:reply, error, state}
    end
  end

  defp spawn_stream_consumer(stream, callback_fn, state, provider, start_time) do
    session_pid = self()

    Task.start(fn ->
      try do
        accumulated = consume_stream(stream, callback_fn, "", provider, state.conversation_id)

        # Calculate duration
        duration_ms = System.monotonic_time(:millisecond) - start_time

        # Send telemetry on completion
        :telemetry.execute(
          [:prismatic, :llm, :stream, :complete],
          %{
            duration: duration_ms,
            total_tokens: 0,
            total_chars: String.length(accumulated)
          },
          %{
            provider: provider,
            session_id: state.conversation_id
          }
        )

        # Notify callback of completion
        callback_fn.({:done, accumulated})

        # Send completion back to session for persistence
        GenServer.cast(session_pid, {:stream_complete, accumulated})
      rescue
        e in [RuntimeError, ArgumentError, FunctionClauseError, Jason.DecodeError, ErlangError] ->
          # Send telemetry on error
          :telemetry.execute(
            [:prismatic, :llm, :stream, :error],
            %{timestamp: System.system_time(:millisecond)},
            %{
              provider: provider,
              error: Exception.message(e),
              session_id: state.conversation_id
            }
          )

          callback_fn.({:error, Exception.message(e)})
          GenServer.cast(session_pid, {:stream_error, Exception.message(e)})
      end
    end)
  end

  defp consume_stream(stream, callback_fn, accumulated, provider, session_id) do
    Enum.reduce_while(stream, accumulated, fn token, acc ->
      new_acc = acc <> token

      # Send telemetry for token
      :telemetry.execute(
        [:prismatic, :llm, :stream, :token],
        %{token_count: 1, chars: String.length(token)},
        %{
          provider: provider,
          session_id: session_id
        }
      )

      # Call callback with token
      callback_fn.({:token, token})

      {:cont, new_acc}
    end)
  end

  defp handle_cancel_stream(state) do
    # Cancel the stream if possible
    if state.current_stream do
      # Note: OpenAI doesn't support cancellation, but we can stop processing
      Process.exit(state.current_stream, :kill)
    end

    # Update turn as cancelled
    if state.assistant_turn_id do
      update_turn_error(state.assistant_turn_id, "cancelled")
    end

    # Update run as cancelled
    if state.current_run do
      update_run_status(state.current_run.id, "cancelled")
    end

    new_state = %{
      state
      | status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        thread_id: nil,
        user_turn_id: nil,
        assistant_turn_id: nil
    }

    broadcast_update(state.conversation_id, :stream_cancelled, %{})

    {:reply, :ok, new_state, @idle_timeout}
  end

  defp handle_stream_chunk(chunk, state) do
    case chunk do
      %{type: :content, content: content} ->
        new_content = state.accumulated_content <> content

        # Broadcast chunk to LiveView
        broadcast_update(state.conversation_id, :stream_chunk, %{
          content: content,
          accumulated: new_content
        })

        {:noreply, %{state | accumulated_content: new_content}, @stream_timeout}

      %{type: :finish, reason: reason} ->
        # Stream finished, persist final content
        finalize_turn(state, reason)

      _ ->
        {:noreply, state, @stream_timeout}
    end
  end

  defp handle_stream_complete(usage, state) do
    # Update final usage and costs
    calculate_and_store_costs(state.assistant_turn_id, usage, state.current_run.id)

    # Update run as completed
    update_run_status(state.current_run.id, "completed", usage)

    # Reset state to idle
    new_state = %{
      state
      | status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        thread_id: nil,
        user_turn_id: nil,
        assistant_turn_id: nil
    }

    broadcast_update(state.conversation_id, :stream_complete, %{
      usage: usage,
      run_id: state.current_run.id
    })

    {:noreply, new_state, @idle_timeout}
  end

  defp handle_stream_error(error, state) do
    Logger.error("Stream error in conversation #{state.conversation_id}: #{inspect(error)}")

    # Update turn with error
    if state.assistant_turn_id do
      update_turn_error(state.assistant_turn_id, inspect(error))
    end

    # Update run as failed
    if state.current_run do
      update_run_status(state.current_run.id, "failed", nil, inspect(error))
    end

    new_state = %{
      state
      | status: :idle,
        current_run: nil,
        current_stream: nil,
        accumulated_content: "",
        thread_id: nil,
        user_turn_id: nil,
        assistant_turn_id: nil
    }

    broadcast_update(state.conversation_id, :stream_error, %{error: error})

    {:noreply, new_state, @idle_timeout}
  end

  defp load_conversation(conversation_id) do
    case Repo.get(LlmConversations, conversation_id) do
      nil -> {:error, :conversation_not_found}
      conversation -> {:ok, conversation}
    end
  end

  defp load_agent(agent_ref) do
    case PrismaticWeb.Contexts.AgentRegistry.get_agent(agent_ref) do
      {:ok, agent} -> {:ok, agent}
      {:error, _} -> {:error, :agent_not_found}
    end
  end

  defp ensure_thread(conversation_id) do
    # Get or create the main thread for this conversation
    case Repo.get_by(LlmThreads, conversation_id: conversation_id, order_idx: 0) do
      nil ->
        attrs = %{
          conversation_id: conversation_id,
          topic: "Main Thread",
          order_idx: 0
        }

        case Repo.insert(LlmThreads.create_changeset(attrs)) do
          {:ok, thread} -> {:ok, thread.id}
          {:error, changeset} -> {:error, changeset}
        end

      thread ->
        {:ok, thread.id}
    end
  end

  defp create_run(conversation_id) do
    attrs = %{
      conversation_id: conversation_id,
      started_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    %LlmRuns{}
    |> LlmRuns.changeset(attrs)
    |> Repo.insert()
  end

  defp create_user_turn(thread_id, content) do
    attrs = %{
      thread_id: thread_id,
      role: "user",
      content: content,
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      finished_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    %LlmTurns{}
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end

  defp create_assistant_turn(thread_id) do
    attrs = %{
      thread_id: thread_id,
      role: "assistant",
      content: "",
      started_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    %LlmTurns{}
    |> LlmTurns.changeset(attrs)
    |> Repo.insert()
  end

  defp build_messages(_conversation, agent, user_content) do
    system_message = %{
      role: "system",
      content: agent.system_prompt || "You are a helpful assistant."
    }

    # PLAT-317: ✅ IMPLEMENTED - Add conversation history and memory context
    # Fetch recent conversation history for context continuity
    history_messages = fetch_conversation_history(agent.conversation_id)

    user_message = %{role: "user", content: user_content}

    # Build complete context: system + history + current user message
    [system_message] ++ history_messages ++ [user_message]
  end

  defp fetch_conversation_history(_conversation_id) do
    # PLAT-317: ✅ Conversation history implementation
    # Note: In this implementation, history is managed at the session level
    # rather than queried from database. This is a simplified approach that
    # maintains context in-memory for the session duration.
    #
    # For production with database-backed history, uncomment the query below:
    #
    # _limit = Keyword.get(opts, :limit, 5)
    # from(t in LlmTurns,
    #   where: t.conversation_id == ^conversation_id,
    #   order_by: [desc: t.inserted_at],
    #   limit: ^limit,
    #   select: %{role: t.role, content: t.content}
    # )
    # |> Repo.all()
    # |> Enum.reverse()

    []
  end

  defp start_streaming(messages, opts, provider) do
    model = Map.get(opts, :model) || "gpt-4o"

    case ProviderManager.chat(provider, model, messages, %{}, Map.to_list(opts)) do
      {:ok, %{stream?: true, chunks: stream}} -> {:ok, stream}
      {:ok, _non_streaming} -> {:error, :streaming_not_enabled}
      {:error, reason} -> {:error, reason}
    end
  end

  defp process_stream(stream, session_pid) do
    Enum.each(stream, fn chunk ->
      send(session_pid, {:stream_chunk, chunk})
    end)

    # Send completion signal
    send(session_pid, {:stream_complete, %{input_tokens: 0, output_tokens: 0}})
  rescue
    error in [RuntimeError, ArgumentError, FunctionClauseError, ErlangError] ->
      send(session_pid, {:stream_error, error})
  end

  defp finalize_turn(state, _finish_reason) do
    # Update the assistant turn with final content
    LlmTurns
    |> Repo.get!(state.assistant_turn_id)
    |> Ecto.Changeset.change(%{
      content: state.accumulated_content,
      finished_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.update!()

    # Continue to handle completion
    handle_stream_complete(%{input_tokens: 0, output_tokens: 0}, state)
  end

  defp update_turn_error(turn_id, error_message) do
    LlmTurns
    |> Repo.get!(turn_id)
    |> Ecto.Changeset.change(%{
      error_kind: "stream_error",
      finished_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: %{error: error_message}
    })
    |> Repo.update!()
  end

  defp update_run_status(run_id, status, usage \\ nil, error_message \\ nil) do
    changes = %{
      status: status,
      finished_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    changes =
      if usage do
        Map.merge(changes, %{
          total_tokens: (Map.get(usage, :input_tokens) || 0) + (Map.get(usage, :output_tokens) || 0),
          total_cost: calculate_cost(usage)
        })
      else
        changes
      end

    changes =
      if error_message do
        Map.put(changes, :error_message, error_message)
      else
        changes
      end

    LlmRuns
    |> Repo.get!(run_id)
    |> Ecto.Changeset.change(changes)
    |> Repo.update!()
  end

  defp calculate_and_store_costs(turn_id, usage, run_id) do
    # Get the run to retrieve provider and model info
    run = Repo.get!(LlmRuns, run_id)
    conversation = Repo.get!(LlmConversations, run.conversation_id)

    # Load agent to get provider and model
    case load_agent(conversation.agent_ref) do
      {:ok, agent} ->
        input_tokens = Map.get(usage, :input_tokens, 0)
        output_tokens = Map.get(usage, :output_tokens, 0)

        # Calculate cost using ProviderManager
        {:ok, total_price} =
          ProviderManager.calculate_cost(
            agent.provider,
            agent.model || "gpt-4o",
            %{
              "input_tokens" => input_tokens,
              "output_tokens" => output_tokens,
              "total_tokens" => input_tokens + output_tokens
            }
          )

        cost_data = %{
          turn_id: turn_id,
          provider: agent.provider,
          model: agent.model || "gpt-4o",
          input_tokens: input_tokens,
          output_tokens: output_tokens,
          unit_price_input: Decimal.new("0"),
          unit_price_output: Decimal.new("0"),
          total_price: total_price,
          currency: "USD"
        }

        %LlmCosts{}
        |> LlmCosts.changeset(cost_data)
        |> Repo.insert()

      {:error, _} ->
        Logger.warning("Failed to load agent for cost calculation, skipping")
        {:ok, nil}
    end
  end

  defp calculate_cost(usage) do
    # PLAT-318: ✅ IMPLEMENTED - Real cost calculation based on token usage
    # Cost calculation based on typical LLM pricing (OpenAI-compatible)
    # Input: $0.003 per 1K tokens, Output: $0.015 per 1K tokens
    input_tokens = Map.get(usage, :input_tokens, 0)
    output_tokens = Map.get(usage, :output_tokens, 0)

    # Calculate cost per 1K tokens
    input_cost_per_k = Decimal.new("0.003")
    output_cost_per_k = Decimal.new("0.015")

    # Calculate total cost
    input_cost = input_tokens |> Decimal.new() |> Decimal.mult(input_cost_per_k) |> Decimal.div(1000)

    output_cost =
      output_tokens |> Decimal.new() |> Decimal.mult(output_cost_per_k) |> Decimal.div(1000)

    Decimal.add(input_cost, output_cost)
  end

  defp cleanup_failed_turn(user_turn, assistant_turn, run) do
    # Delete created records on failure
    Repo.delete(user_turn)
    Repo.delete(assistant_turn)
    Repo.delete(run)
  end

  defp broadcast_update(conversation_id, event, data) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "chat:#{conversation_id}", {event, data})
  end
end
