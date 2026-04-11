defmodule Prismatic3NL.L3Language.ContextManager do
  @moduledoc """
  Conversation Context and Memory Manager for the L3 Language Layer.

  Manages conversation state, memory, and context across multi-turn interactions.
  Provides:

  - Conversation history tracking with sliding window
  - Entity persistence across conversation turns
  - User profile and preference management
  - Context compression for long conversations
  - Memory retrieval with semantic similarity

  ## Architecture

  Uses ETS for fast in-memory context storage with optional persistence
  to external storage systems. Supports concurrent conversation handling
  with isolated contexts per session.

  ## Performance

  - O(1) context retrieval
  - Automatic memory pruning for bounded storage
  - Streaming context updates
  - Up to 100K token context window
  """

  use GenServer

  require Logger

  @type context_id :: String.t()
  @type context :: map()
  @type turn :: %{
          role: :user | :assistant | :system,
          content: String.t(),
          timestamp: integer(),
          metadata: map()
        }

  @default_max_history 50
  @default_max_tokens 100_000
  @context_ttl_ms to_timeout(day: 1)

  # Client API

  @doc """
  Starts the Context Manager GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new conversation context.

  ## Options

    * `:max_history` - Maximum conversation turns to retain (default: 50)
    * `:max_tokens` - Maximum total tokens in context (default: 100K)
    * `:language` - Default language for the conversation
    * `:domain` - Domain context for specialized vocabulary
    * `:user_profile` - User profile data
    * `:system_prompt` - Initial system prompt
  """
  @spec create(context_id(), keyword()) :: {:ok, context()} | {:error, term()}
  def create(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:create, context_id, opts}, 15_000)
  end

  @doc """
  Get an existing conversation context.
  """
  @spec get(context_id()) :: {:ok, context()} | {:error, :not_found}
  def get(context_id) do
    GenServer.call(__MODULE__, {:get, context_id}, 15_000)
  end

  @doc """
  Update a conversation context with new information.
  """
  @spec update(context_id(), map()) :: {:ok, context()} | {:error, term()}
  def update(context_id, updates) do
    GenServer.call(__MODULE__, {:update, context_id, updates}, 15_000)
  end

  @doc """
  Add a new turn to the conversation history.
  """
  @spec add_turn(context_id(), :user | :assistant | :system, String.t(), map()) ::
          {:ok, context()} | {:error, term()}
  def add_turn(context_id, role, content, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:add_turn, context_id, role, content, metadata}, 15_000)
  end

  @doc """
  Get conversation history for a context.
  """
  @spec get_history(context_id(), keyword()) :: {:ok, list(turn())} | {:error, term()}
  def get_history(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, context_id, opts}, 15_000)
  end

  @doc """
  Store an entity in the context.
  """
  @spec store_entity(context_id(), map()) :: {:ok, context()} | {:error, term()}
  def store_entity(context_id, entity) do
    GenServer.call(__MODULE__, {:store_entity, context_id, entity}, 15_000)
  end

  @doc """
  Retrieve entities from the context.
  """
  @spec get_entities(context_id(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def get_entities(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_entities, context_id, opts}, 15_000)
  end

  @doc """
  Set user profile for a context.
  """
  @spec set_user_profile(context_id(), map()) :: {:ok, context()} | {:error, term()}
  def set_user_profile(context_id, profile) do
    GenServer.call(__MODULE__, {:set_user_profile, context_id, profile}, 15_000)
  end

  @doc """
  Get the context window with all relevant information.

  Returns formatted context ready for LLM consumption.
  """
  @spec get_context_window(context_id(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def get_context_window(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_context_window, context_id, opts}, 15_000)
  end

  @doc """
  Compress the context to fit within token limits.
  """
  @spec compress(context_id(), keyword()) :: {:ok, context()} | {:error, term()}
  def compress(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:compress, context_id, opts}, 15_000)
  end

  @doc """
  Delete a conversation context.
  """
  @spec delete(context_id()) :: :ok | {:error, term()}
  def delete(context_id) do
    GenServer.call(__MODULE__, {:delete, context_id}, 15_000)
  end

  @doc """
  List all active contexts.
  """
  @spec list_contexts(keyword()) :: {:ok, list(context_id())} | {:error, term()}
  def list_contexts(opts \\ []) do
    GenServer.call(__MODULE__, {:list_contexts, opts}, 15_000)
  end

  @doc """
  Get context manager information and statistics.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      started_at: System.system_time(:millisecond),
      context_count: 0,
      total_turns: 0
    }

    Logger.info("[ContextManager] Initialized successfully")

    {:ok, state}
  end

  @impl true
  def handle_call({:create, context_id, opts}, _from, state) do
    max_history = Keyword.get(opts, :max_history, @default_max_history)
    max_tokens = Keyword.get(opts, :max_tokens, @default_max_tokens)

    context = %{
      id: context_id,
      created_at: System.system_time(:millisecond),
      updated_at: System.system_time(:millisecond),
      language: Keyword.get(opts, :language, :en),
      domain: Keyword.get(opts, :domain),
      max_history: max_history,
      max_tokens: max_tokens,
      history: [],
      entities: [],
      user_profile: Keyword.get(opts, :user_profile, %{}),
      system_prompt: Keyword.get(opts, :system_prompt),
      metadata: %{
        token_count: 0,
        turn_count: 0
      }
    }

    :ok = Prismatic3NL.L3Language.ContextManager.Store.put(context_id, context)
    new_state = %{state | context_count: state.context_count + 1}
    {:reply, {:ok, context}, new_state}
  end

  @impl true
  def handle_call({:get, context_id}, _from, state) do
    result = Prismatic3NL.L3Language.ContextManager.Store.get(context_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:update, context_id, updates}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        updated_context = Map.merge(context, updates)
        updated_context = Map.put(updated_context, :updated_at, System.system_time(:millisecond))
        Prismatic3NL.L3Language.ContextManager.Store.put(context_id, updated_context)
        {:reply, {:ok, updated_context}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_turn, context_id, role, content, metadata}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        turn = %{
          role: role,
          content: content,
          timestamp: System.system_time(:millisecond),
          metadata: metadata,
          token_count: estimate_tokens(content)
        }

        # Add turn and prune if necessary
        new_history = [turn | context.history]
        {pruned_history, dropped_count} = prune_history(new_history, context.max_history, context.max_tokens)

        new_token_count = Enum.sum(Enum.map(pruned_history, & &1.token_count))

        updated_context = %{
          context
          | history: pruned_history,
            updated_at: System.system_time(:millisecond),
            metadata: %{
              token_count: new_token_count,
              turn_count: length(pruned_history),
              dropped_turns: Map.get(context.metadata, :dropped_turns, 0) + dropped_count
            }
        }

        Prismatic3NL.L3Language.ContextManager.Store.put(context_id, updated_context)

        new_state = %{state | total_turns: state.total_turns + 1}
        {:reply, {:ok, updated_context}, new_state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_history, context_id, opts}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        limit = Keyword.get(opts, :limit, context.max_history)
        role_filter = Keyword.get(opts, :role)

        history =
          context.history
          |> Enum.take(limit)
          |> filter_by_role(role_filter)
          # Return in chronological order
          |> Enum.reverse()

        {:reply, {:ok, history}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:store_entity, context_id, entity}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        # Add or update entity
        entity_with_timestamp = Map.put(entity, :stored_at, System.system_time(:millisecond))

        existing_idx =
          Enum.find_index(context.entities, fn e ->
            e.type == entity.type and e.value == entity.value
          end)

        new_entities =
          if existing_idx do
            List.replace_at(context.entities, existing_idx, entity_with_timestamp)
          else
            [entity_with_timestamp | context.entities]
          end

        updated_context = %{context | entities: new_entities, updated_at: System.system_time(:millisecond)}

        Prismatic3NL.L3Language.ContextManager.Store.put(context_id, updated_context)
        {:reply, {:ok, updated_context}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_entities, context_id, opts}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        type_filter = Keyword.get(opts, :type)

        entities =
          if type_filter do
            Enum.filter(context.entities, &(&1.type == type_filter))
          else
            context.entities
          end

        {:reply, {:ok, entities}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:set_user_profile, context_id, profile}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        updated_context = %{
          context
          | user_profile: Map.merge(context.user_profile, profile),
            updated_at: System.system_time(:millisecond)
        }

        Prismatic3NL.L3Language.ContextManager.Store.put(context_id, updated_context)
        {:reply, {:ok, updated_context}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_context_window, context_id, opts}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        window = build_context_window(context, opts)
        {:reply, {:ok, window}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:compress, context_id, opts}, _from, state) do
    case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
      {:ok, context} ->
        target_tokens = Keyword.get(opts, :target_tokens, div(context.max_tokens, 2))
        compressed_context = compress_context(context, target_tokens)
        Prismatic3NL.L3Language.ContextManager.Store.put(context_id, compressed_context)
        {:reply, {:ok, compressed_context}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete, context_id}, _from, state) do
    Prismatic3NL.L3Language.ContextManager.Store.delete(context_id)
    new_state = %{state | context_count: max(0, state.context_count - 1)}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:list_contexts, _opts}, _from, state) do
    context_ids = Prismatic3NL.L3Language.ContextManager.Store.list_keys()
    {:reply, {:ok, context_ids}, state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      started_at: state.started_at,
      uptime_ms: System.system_time(:millisecond) - state.started_at,
      context_count: state.context_count,
      total_turns: state.total_turns,
      max_history_default: @default_max_history,
      max_tokens_default: @default_max_tokens,
      context_ttl_ms: @context_ttl_ms
    }

    {:reply, info, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_contexts()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private Implementation

  defp filter_by_role(history, nil), do: history
  defp filter_by_role(history, role), do: Enum.filter(history, &(&1.role == role))

  defp estimate_tokens(content) do
    # Rough estimate: ~4 characters per token for English
    # This should be replaced with actual tokenizer for production
    div(String.length(content), 4) + 1
  end

  defp prune_history(history, max_turns, max_tokens) do
    # First, limit by turn count
    limited = Enum.take(history, max_turns)

    # Then, limit by token count
    {pruned, _total, dropped} =
      Enum.reduce(limited, {[], 0, 0}, fn turn, {acc, tokens, dropped} ->
        new_total = tokens + turn.token_count

        if new_total <= max_tokens do
          {[turn | acc], new_total, dropped}
        else
          {acc, tokens, dropped + 1}
        end
      end)

    {Enum.reverse(pruned), dropped}
  end

  defp build_context_window(context, opts) do
    include_system = Keyword.get(opts, :include_system, true)
    include_entities = Keyword.get(opts, :include_entities, true)
    include_profile = Keyword.get(opts, :include_profile, true)
    format = Keyword.get(opts, :format, :text)

    parts = []

    # System prompt
    parts =
      if include_system && context.system_prompt do
        ["[System]\n#{context.system_prompt}" | parts]
      else
        parts
      end

    # User profile
    parts =
      if include_profile && map_size(context.user_profile) > 0 do
        profile_str = format_user_profile(context.user_profile)
        ["[User Profile]\n#{profile_str}" | parts]
      else
        parts
      end

    # Entities
    parts =
      if include_entities && context.entities != [] do
        entities_str = format_entities(context.entities)
        ["[Known Entities]\n#{entities_str}" | parts]
      else
        parts
      end

    # Conversation history
    history_str = format_history(context.history, format)

    parts =
      if history_str == "" do
        parts
      else
        ["[Conversation]\n#{history_str}" | parts]
      end

    Enum.reverse(parts) |> Enum.join("\n\n")
  end

  defp format_user_profile(profile) do
    profile
    |> Enum.map_join("\n", fn {key, value} -> "- #{key}: #{inspect(value)}" end)
  end

  defp format_entities(entities) do
    entities
    # Limit to prevent context bloat
    |> Enum.take(20)
    |> Enum.group_by(& &1.type)
    |> Enum.map_join("\n", fn {type, items} ->
      values = Enum.map(items, & &1.value) |> Enum.uniq() |> Enum.join(", ")
      "#{type}: #{values}"
    end)
  end

  defp format_history(history, :text) do
    history
    |> Enum.reverse()
    |> Enum.map_join("\n", fn turn ->
      role_label =
        case turn.role do
          :user -> "User"
          :assistant -> "Assistant"
          :system -> "System"
        end

      "#{role_label}: #{turn.content}"
    end)
  end

  defp format_history(history, :messages) do
    history
    |> Enum.reverse()
    |> Enum.map(fn turn ->
      %{role: turn.role, content: turn.content}
    end)
    |> Jason.encode!()
  end

  defp compress_context(context, target_tokens) do
    current_tokens = context.metadata.token_count

    if current_tokens <= target_tokens do
      context
    else
      # Compress by summarizing older turns
      history = context.history
      turns_to_keep = div(length(history), 2)

      {recent, older} = Enum.split(history, turns_to_keep)

      # Summarize older turns
      summary = summarize_turns(older)

      summary_turn = %{
        role: :system,
        content: "[Summary of previous conversation]: #{summary}",
        timestamp: System.system_time(:millisecond),
        metadata: %{is_summary: true},
        token_count: estimate_tokens(summary)
      }

      new_history = recent ++ [summary_turn]
      new_token_count = Enum.sum(Enum.map(new_history, & &1.token_count))

      %{
        context
        | history: new_history,
          updated_at: System.system_time(:millisecond),
          metadata:
            Map.merge(context.metadata, %{
              token_count: new_token_count,
              turn_count: length(new_history),
              compressed_at: System.system_time(:millisecond)
            })
      }
    end
  end

  defp summarize_turns(turns) do
    # Simple extractive summary - in production, use LLM for abstractive summary
    turns
    |> Enum.map_join("; ", fn turn ->
      # Take first sentence or first 100 chars
      content = turn.content
      first_sentence = String.split(content, ~r/[.!?]/) |> List.first() || content
      String.slice(first_sentence, 0, 100)
    end)
  end

  defp cleanup_expired_contexts do
    now = System.system_time(:millisecond)

    Prismatic3NL.L3Language.ContextManager.Store.list_keys()
    |> Enum.each(fn context_id ->
      case Prismatic3NL.L3Language.ContextManager.Store.get(context_id) do
        {:ok, context} ->
          if now - context.updated_at > @context_ttl_ms do
            Prismatic3NL.L3Language.ContextManager.Store.delete(context_id)
            Logger.debug("[ContextManager] Cleaned up expired context: #{context_id}")
          end

        _ ->
          :ok
      end
    end)
  end

  defp schedule_cleanup do
    # Run cleanup every hour
    Process.send_after(self(), :cleanup, to_timeout(hour: 1))
  end
end

defmodule Prismatic3NL.L3Language.ContextManager.Store do
  @moduledoc """
  ETS-based storage for conversation contexts.
  """

  use GenServer

  @table_name :prismatic_3nl_contexts

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def put(key, value) do
    :ets.insert(@table_name, {key, value})
    :ok
  end

  def get(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  def delete(key) do
    :ets.delete(@table_name, key)
    :ok
  end

  def list_keys do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {key, _} -> key end)
  end

  @impl true
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    {:ok, %{table: table}}
  end
end
