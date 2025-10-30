defmodule Prismatic.Blackboard do
  @moduledoc """
  Production-ready Blackboard architecture implementation for knowledge source coordination.

  The Blackboard pattern provides a shared workspace where multiple knowledge sources (KS)
  collaborate to solve complex problems through opportunistic reasoning. This implementation
  is the "shared cortex" for the Prismatic Singularity - enabling autonomous agents to
  post insights, consume information, and produce collective intelligence.

  ## Architecture

  The Blackboard consists of:

  - **Frames**: Units of information posted to the blackboard (hypotheses, data, goals, plans, results, events)
  - **Knowledge Sources**: Independent reasoning modules that react to blackboard changes
  - **Control Strategy**: Determines which frame/KS to activate next (priority, FIFO, custom)
  - **Subscriptions**: Real-time notifications when frames of interest are posted

  ## Key Features

  - High-performance ETS-based frame storage
  - Dynamic knowledge source registration
  - Flexible control strategies (priority, FIFO, custom)
  - Real-time subscription system via Phoenix.PubSub
  - Frame lifecycle tracking with full history
  - Concurrent access with proper synchronization
  - Persistence to/from disk
  - Comprehensive statistics and monitoring
  - Telemetry events for observability

  ## Example

      # Register a knowledge source
      Blackboard.register_ks(MyReasoningKS)

      # Post a hypothesis
      Blackboard.post_frame(%{
        id: "hypothesis_001",
        type: :hypothesis,
        content: %{description: "User intends to search", confidence: 0.8},
        source: "intent_classifier"
      })

      # Subscribe to new hypotheses
      {:ok, ref} = Blackboard.subscribe(:hypothesis)

      # Get next frame based on control strategy
      frame = Blackboard.get_next_frame()

      # Update frame with new insights
      Blackboard.update_frame("hypothesis_001", %{
        content: %{confidence: 0.95, evidence: ["keyword match", "user history"]}
      })

  ## Telemetry Events

  - `[:prismatic, :blackboard, :frame, :posted]` - Frame posted to blackboard
  - `[:prismatic, :blackboard, :frame, :updated]` - Frame updated
  - `[:prismatic, :blackboard, :frame, :deleted]` - Frame deleted
  - `[:prismatic, :blackboard, :ks, :activated]` - Knowledge source activated
  - `[:prismatic, :blackboard, :subscription, :notified]` - Subscribers notified
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard.Persistence

  # Valid frame types
  @valid_frame_types [:hypothesis, :data, :goal, :plan, :result, :event, :task, :trigger_event]

  # ETS table names
  @frames_table :blackboard_frames
  @history_table :blackboard_history
  @metadata_table :blackboard_metadata
  @dependencies_table :blackboard_dependencies
  @messages_table :blackboard_messages
  @topics_table :blackboard_topics

  ## Client API

  @doc """
  Starts the Blackboard GenServer.

  ## Options

  - `:name` - Registered name (default: `Prismatic.Blackboard`)
  - `:control_strategy` - Initial control strategy (default: `:priority`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Posts a frame to the blackboard.

  ## Parameters

  - `frame` - Map with required keys: `:id`, `:type`, optional: `:content`, `:source`, etc.

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on validation failure

  ## Example

      Blackboard.post_frame(%{
        id: "frame_001",
        type: :hypothesis,
        content: %{description: "Initial hypothesis", confidence: 0.8},
        source: "agent_001"
      })
  """
  @spec post_frame(map()) :: :ok | {:error, term()}
  def post_frame(frame) do
    GenServer.call(__MODULE__, {:post_frame, frame})
  end

  @doc """
  Retrieves a frame by ID.

  Returns `nil` if frame doesn't exist.
  """
  @spec get_frame(String.t()) :: map() | nil
  def get_frame(frame_id) do
    case :ets.lookup(@frames_table, frame_id) do
      [{^frame_id, frame}] -> frame
      [] -> nil
    end
  end

  @doc """
  Retrieves all frames from the blackboard.
  """
  @spec get_all_frames() :: [map()]
  def get_all_frames do
    :ets.tab2list(@frames_table)
    |> Enum.map(fn {_id, frame} -> frame end)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
  end

  @doc """
  Updates an existing frame.

  ## Parameters

  - `frame_id` - ID of frame to update
  - `updates` - Map of fields to update (merged with existing frame)

  ## Example

      Blackboard.update_frame("frame_001", %{content: %{confidence: 0.95}})
  """
  @spec update_frame(String.t(), map()) :: :ok | {:error, term()}
  def update_frame(frame_id, updates) do
    GenServer.call(__MODULE__, {:update_frame, frame_id, updates})
  end

  @doc """
  Deletes a frame from the blackboard.
  """
  @spec delete_frame(String.t()) :: :ok
  def delete_frame(frame_id) do
    GenServer.call(__MODULE__, {:delete_frame, frame_id})
  end

  @doc """
  Filters frames by type.

  ## Example

      hypotheses = Blackboard.get_frames_by_type(:hypothesis)
  """
  @spec get_frames_by_type(atom()) :: [map()]
  def get_frames_by_type(type) do
    get_all_frames()
    |> Enum.filter(fn frame -> frame.type == type end)
  end

  @doc """
  Filters frames using a custom predicate function.

  ## Example

      high_confidence = Blackboard.filter_frames(fn frame ->
        frame[:confidence] && frame.confidence > 0.7
      end)
  """
  @spec filter_frames((map() -> boolean())) :: [map()]
  def filter_frames(predicate) when is_function(predicate, 1) do
    get_all_frames()
    |> Enum.filter(predicate)
  end

  @doc """
  Lists frames with optional filtering by keyword list.

  ## Parameters

  - `opts` - Keyword list of options:
    - `:limit` - Maximum number of frames to return (default: all)
    - `:offset` - Number of frames to skip (default: 0)
    - `:order` - Sort order, `:asc` or `:desc` (default: `:desc`)

  ## Example

      recent_frames = Blackboard.list_frames(limit: 100)
      older_frames = Blackboard.list_frames(limit: 50, offset: 100)
  """
  @spec list_frames(keyword()) :: [map()]
  def list_frames(opts \\ []) do
    limit = Keyword.get(opts, :limit)
    offset = Keyword.get(opts, :offset, 0)
    order = Keyword.get(opts, :order, :desc)

    frames =
      get_all_frames()
      |> Enum.drop(offset)

    frames = if limit, do: Enum.take(frames, limit), else: frames

    case order do
      :asc -> Enum.reverse(frames)
      _ -> frames
    end
  end

  @doc """
  Searches frames using a custom search function.

  Alias for `filter_frames/1` for semantic clarity.
  """
  @spec search_frames((map() -> boolean())) :: [map()]
  def search_frames(search_fn) when is_function(search_fn, 1) do
    filter_frames(search_fn)
  end

  @doc """
  Registers a knowledge source module.

  ## Example

      Blackboard.register_ks(MyReasoningKS)
  """
  @spec register_ks(module()) :: :ok
  def register_ks(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:register_ks, module})
  end

  @doc """
  Registers a knowledge source with configuration.

  ## Configuration

  - `:module` - Knowledge source module
  - `:trigger` - Function that determines when KS should activate

  ## Example

      Blackboard.register_ks_with_config(%{
        module: MyKS,
        trigger: fn frames -> Enum.any?(frames, &(&1.type == :goal)) end
      })
  """
  @spec register_ks_with_config(map()) :: :ok
  def register_ks_with_config(config) do
    GenServer.call(__MODULE__, {:register_ks_with_config, config})
  end

  @doc """
  Unregisters a knowledge source.
  """
  @spec unregister_ks(module()) :: :ok
  def unregister_ks(module) do
    GenServer.call(__MODULE__, {:unregister_ks, module})
  end

  @doc """
  Lists all registered knowledge sources.
  """
  @spec list_knowledge_sources() :: [module()]
  def list_knowledge_sources do
    GenServer.call(__MODULE__, :list_knowledge_sources)
  end

  @doc """
  Gets the current blackboard state.

  Includes control strategy, KS count, and other metadata.
  """
  @spec get_state() :: map()
  def get_state do
    GenServer.call(__MODULE__, :get_state)
  end

  @doc """
  Health check for Blackboard GenServer.
  Returns :ok if the process is alive and responsive.
  """
  @spec ping() :: :ok | {:error, term()}
  def ping do
    try do
      case GenServer.call(__MODULE__, :ping, 5000) do
        :pong -> :ok
        _ -> {:error, :unexpected_response}
      end
    catch
      :exit, reason -> {:error, {:process_exit, reason}}
    end
  end

  @doc """
  Sets the control strategy for frame/KS activation.

  ## Strategies

  - `:priority` - Highest priority frame first (requires `:priority` field)
  - `:fifo` - First-in-first-out based on timestamp
  - `{:custom, function}` - Custom selection function

  ## Example

      Blackboard.set_control_strategy(:priority)
      Blackboard.set_control_strategy({:custom, fn frames -> Enum.random(frames) end})
  """
  @spec set_control_strategy(atom() | {atom(), function()}) :: :ok
  def set_control_strategy(strategy) do
    GenServer.call(__MODULE__, {:set_control_strategy, strategy})
  end

  @doc """
  Gets the next frame based on the current control strategy.

  Returns `nil` if no frames available.
  """
  @spec get_next_frame() :: map() | nil
  def get_next_frame do
    GenServer.call(__MODULE__, :get_next_frame)
  end

  @doc """
  Adds metadata to a frame.

  Metadata is merged with existing metadata.

  ## Example

      Blackboard.add_metadata("frame_001", %{author: "agent_x", confidence: 0.95})
  """
  @spec add_metadata(String.t(), map()) :: :ok | {:error, term()}
  def add_metadata(frame_id, metadata) do
    GenServer.call(__MODULE__, {:add_metadata, frame_id, metadata})
  end

  @doc """
  Adds an annotation (reasoning trace) to a frame.

  Annotations are appended to the frame's annotation list.

  ## Example

      Blackboard.add_annotation("frame_001", "Initial hypothesis formed")
      Blackboard.add_annotation("frame_001", "Evidence gathered from source X")
  """
  @spec add_annotation(String.t(), String.t()) :: :ok | {:error, term()}
  def add_annotation(frame_id, annotation) do
    GenServer.call(__MODULE__, {:add_annotation, frame_id, annotation})
  end

  @doc """
  Subscribes the calling process to updates for a specific frame type.

  Returns a reference that can be used to unsubscribe.

  ## Example

      {:ok, ref} = Blackboard.subscribe(:hypothesis)

      receive do
        {:blackboard_update, :hypothesis, frame} ->
          IO.puts("New hypothesis received")
      end
  """
  @spec subscribe(atom()) :: {:ok, reference()}
  def subscribe(frame_type) do
    ref = make_ref()
    GenServer.call(__MODULE__, {:subscribe, frame_type, self(), ref})
    {:ok, ref}
  end

  @doc """
  Unsubscribes from blackboard updates.
  """
  @spec unsubscribe(reference()) :: :ok
  def unsubscribe(ref) do
    GenServer.call(__MODULE__, {:unsubscribe, ref})
  end

  @doc """
  Gets the modification history for a frame.

  Returns a list of frame versions in chronological order.
  """
  @spec get_frame_history(String.t()) :: [map()]
  def get_frame_history(frame_id) do
    case :ets.lookup(@history_table, frame_id) do
      [{^frame_id, history}] -> history
      [] -> []
    end
  end

  @doc """
  Gets the activation history for knowledge sources.

  Returns a list of activation events.
  """
  @spec get_activation_history() :: [map()]
  def get_activation_history do
    GenServer.call(__MODULE__, :get_activation_history)
  end

  @doc """
  Records a knowledge source activation.

  Used for statistics and monitoring.
  """
  @spec record_activation(module()) :: :ok
  def record_activation(ks_module) do
    GenServer.cast(__MODULE__, {:record_activation, ks_module})
  end

  @doc """
  Adds a dependency relationship between frames.

  ## Example

      Blackboard.add_dependency("child_frame", "parent_frame")
  """
  @spec add_dependency(String.t(), String.t()) :: :ok
  def add_dependency(frame_id, depends_on_id) do
    GenServer.call(__MODULE__, {:add_dependency, frame_id, depends_on_id})
  end

  @doc """
  Gets the direct dependencies for a frame.
  """
  @spec get_dependencies(String.t()) :: [String.t()]
  def get_dependencies(frame_id) do
    case :ets.lookup(@dependencies_table, frame_id) do
      [{^frame_id, deps}] -> deps
      [] -> []
    end
  end

  @doc """
  Gets the full dependency chain for a frame.

  Returns all frames in the dependency tree.
  """
  @spec get_dependency_chain(String.t()) :: [String.t()]
  def get_dependency_chain(frame_id) do
    get_dependency_chain_recursive(frame_id, MapSet.new())
    |> MapSet.to_list()
  end

  defp get_dependency_chain_recursive(frame_id, visited) do
    if MapSet.member?(visited, frame_id) do
      visited
    else
      visited = MapSet.put(visited, frame_id)
      deps = get_dependencies(frame_id)

      Enum.reduce(deps, visited, fn dep, acc ->
        get_dependency_chain_recursive(dep, acc)
      end)
    end
  end

  @doc """
  Gets comprehensive blackboard statistics.

  ## Returns

  - `:total_frames` - Total number of frames
  - `:frame_types` - Count by type
  - `:knowledge_sources_count` - Number of registered KS
  - `:activation_counts` - Activation count by KS
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Clears all frames from the blackboard.

  Knowledge sources remain registered.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  @doc """
  Saves the blackboard state to disk.

  Returns the path to the saved file.
  """
  @spec save_to_disk() :: {:ok, String.t()} | {:error, term()}
  def save_to_disk do
    GenServer.call(__MODULE__, :save_to_disk)
  end

  @doc """
  Loads blackboard state from disk.

  Returns the number of frames loaded.
  """
  @spec load_from_disk(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def load_from_disk(path) do
    GenServer.call(__MODULE__, {:load_from_disk, path})
  end

  ## Messaging API (for MCP tools)

  @doc """
  Lists all available message topics.

  Returns a sorted list of topic names.

  ## Examples

      iex> Blackboard.post("agents", %{type: "status"}, %{})
      iex> Blackboard.list_topics()
      ["agents"]

  """
  @spec list_topics() :: [String.t()]
  def list_topics do
    case :ets.whereis(@topics_table) do
      :undefined ->
        []

      _table ->
        :ets.tab2list(@topics_table)
        |> Enum.map(fn {topic, _count} -> topic end)
        |> Enum.sort()
    end
  end

  @doc """
  Lists messages for a specific topic with pagination support.

  ## Options

    * `:limit` - Maximum number of messages to return (default: 100)
    * `:offset` - Number of messages to skip (default: 0)

  ## Examples

      iex> Blackboard.list_messages("agents", limit: 10, offset: 0)
      [%{message_id: "msg_001", topic: "agents", content: %{}, ...}]

  """
  @spec list_messages(String.t(), keyword()) :: [map()]
  def list_messages(topic, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    case :ets.whereis(@messages_table) do
      :undefined ->
        []

      _table ->
        :ets.tab2list(@messages_table)
        |> Enum.map(fn {_id, message} -> message end)
        |> Enum.filter(fn message -> message.topic == topic end)
        |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
        |> Enum.drop(offset)
        |> Enum.take(limit)
    end
  end

  @doc """
  Gets a specific message by topic and message ID.

  ## Examples

      iex> Blackboard.get_message("agents", "msg_001")
      {:ok, %{message_id: "msg_001", topic: "agents", ...}}

      iex> Blackboard.get_message("agents", "nonexistent")
      {:error, :not_found}

  """
  @spec get_message(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_message(topic, message_id) do
    case :ets.whereis(@messages_table) do
      :undefined ->
        {:error, :not_found}

      _table ->
        case :ets.lookup(@messages_table, message_id) do
          [{^message_id, message}] ->
            if message.topic == topic do
              {:ok, message}
            else
              {:error, :not_found}
            end

          [] ->
            {:error, :not_found}
        end
    end
  end

  @doc """
  Posts a message to a topic.

  Messages are stored in ETS and broadcast via Phoenix.PubSub to subscribers.

  ## Examples

      iex> Blackboard.post("agents", %{status: "ready"}, %{author: "agent_001"})
      {:ok, "msg_abc123"}

  """
  @spec post(String.t(), map(), map()) :: {:ok, String.t()} | {:error, term()}
  def post(topic, content, metadata \\ %{}) do
    # Generate unique message ID
    message_id = "msg_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

    # Create message
    message = %{
      message_id: message_id,
      topic: topic,
      content: content,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    # Ensure tables exist
    ensure_messaging_tables()

    # Store message
    :ets.insert(@messages_table, {message_id, message})

    # Update topic counter
    case :ets.lookup(@topics_table, topic) do
      [{^topic, count}] ->
        :ets.insert(@topics_table, {topic, count + 1})

      [] ->
        :ets.insert(@topics_table, {topic, 1})
    end

    # Broadcast via PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:#{topic}",
      {:blackboard_message, topic, message}
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blackboard, :message, :posted],
      %{count: 1},
      %{topic: topic, message_id: message_id}
    )

    {:ok, message_id}
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Create ETS tables
    :ets.new(@frames_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@history_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@metadata_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@dependencies_table, [:named_table, :set, :public, read_concurrency: true])

    # Create messaging tables
    ensure_messaging_tables()

    # Initialize persistence layer (ADR-0010 implementation)
    persistence_opts = Keyword.get(opts, :persistence, [])
    # Persistence.init/1 always returns {:ok, config}
    {:ok, _config} = Persistence.init(persistence_opts)
    Logger.info("Blackboard persistence layer initialized successfully")

    control_strategy = Keyword.get(opts, :control_strategy, :priority)

    state = %{
      control_strategy: control_strategy,
      knowledge_sources: %{},
      subscriptions: %{},
      activation_history: [],
      activation_counts: %{},
      ks_configs: %{}
    }

    Logger.info("Blackboard started with control strategy: #{inspect(control_strategy)}")

    {:ok, state}
  end

  @impl true
  def handle_call(:ping, _from, state) do
    {:reply, :pong, state}
  end

  @impl true
  def handle_call({:post_frame, frame}, _from, state) do
    case validate_frame(frame) do
      :ok ->
        # Enrich frame with system fields
        enriched_frame =
          frame
          |> Map.put_new(:created_at, DateTime.utc_now())
          |> Map.put_new(:updated_at, DateTime.utc_now())
          |> Map.put_new(:metadata, %{})
          |> Map.put_new(:annotations, [])

        # Store frame in ETS (immediate hot cache - always first)
        :ets.insert(@frames_table, {frame.id, enriched_frame})

        # Initialize history
        :ets.insert(@history_table, {frame.id, [enriched_frame]})

        # Persist to storage adapters (async cascading writes per ADR-0010)
        # This happens in parallel without blocking the blackboard
        Task.Supervisor.start_child(Prismatic.Blackboard.TaskSupervisor, fn ->
          case Persistence.persist_frame(enriched_frame) do
            {:ok, _results} ->
              Logger.debug("Frame persisted to storage adapters", frame_id: enriched_frame.id)

            {:error, reason} ->
              Logger.error("Frame persistence failed",
                frame_id: enriched_frame.id,
                reason: reason
              )
          end
        end)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :blackboard, :frame, :posted],
          %{count: 1},
          %{frame_id: frame.id, type: frame.type}
        )

        # Notify subscribers
        notify_subscribers(state.subscriptions, frame.type, enriched_frame)

        # Check KS activation triggers
        new_state = check_and_activate_ks(state, enriched_frame)

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_frame, frame_id, updates}, _from, state) do
    case :ets.lookup(@frames_table, frame_id) do
      [{^frame_id, existing_frame}] ->
        updated_frame =
          existing_frame
          |> Map.merge(updates)
          |> Map.put(:updated_at, DateTime.utc_now())

        # Update in ETS (immediate hot cache)
        :ets.insert(@frames_table, {frame_id, updated_frame})

        # Append to history
        case :ets.lookup(@history_table, frame_id) do
          [{^frame_id, history}] ->
            :ets.insert(@history_table, {frame_id, history ++ [updated_frame]})

          [] ->
            :ets.insert(@history_table, {frame_id, [updated_frame]})
        end

        # Persist update to storage adapters (async)
        Task.Supervisor.start_child(Prismatic.Blackboard.TaskSupervisor, fn ->
          case Persistence.persist_frame(updated_frame) do
            {:ok, _results} ->
              Logger.debug("Frame update persisted", frame_id: frame_id)

            {:error, reason} ->
              Logger.error("Frame update persistence failed", frame_id: frame_id, reason: reason)
          end
        end)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :blackboard, :frame, :updated],
          %{count: 1},
          %{frame_id: frame_id}
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete_frame, frame_id}, _from, state) do
    # Delete from ETS (immediate)
    :ets.delete(@frames_table, frame_id)
    :ets.delete(@history_table, frame_id)
    :ets.delete(@metadata_table, frame_id)
    :ets.delete(@dependencies_table, frame_id)

    # Delete from storage adapters (async cascading deletes)
    Task.Supervisor.start_child(Prismatic.Blackboard.TaskSupervisor, fn ->
      # Persistence.delete_frame/1 always returns :ok
      :ok = Persistence.delete_frame(frame_id)
      Logger.debug("Frame deleted from storage adapters", frame_id: frame_id)
    end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blackboard, :frame, :deleted],
      %{count: 1},
      %{frame_id: frame_id}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:register_ks, module}, _from, state) do
    new_ks = Map.put(state.knowledge_sources, module, %{registered_at: DateTime.utc_now()})
    {:reply, :ok, %{state | knowledge_sources: new_ks}}
  end

  @impl true
  def handle_call({:register_ks_with_config, config}, _from, state) do
    module = config.module
    new_ks = Map.put(state.knowledge_sources, module, %{registered_at: DateTime.utc_now()})
    new_configs = Map.put(state.ks_configs, module, config)

    {:reply, :ok, %{state | knowledge_sources: new_ks, ks_configs: new_configs}}
  end

  @impl true
  def handle_call({:unregister_ks, module}, _from, state) do
    new_ks = Map.delete(state.knowledge_sources, module)
    new_configs = Map.delete(state.ks_configs, module)
    {:reply, :ok, %{state | knowledge_sources: new_ks, ks_configs: new_configs}}
  end

  @impl true
  def handle_call(:list_knowledge_sources, _from, state) do
    {:reply, Map.keys(state.knowledge_sources), state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    state_map = %{
      control_strategy: state.control_strategy,
      knowledge_sources_count: map_size(state.knowledge_sources),
      knowledge_sources: Map.keys(state.knowledge_sources),
      frames_count: :ets.info(@frames_table, :size),
      subscriptions_count: map_size(state.subscriptions)
    }

    {:reply, state_map, state}
  end

  @impl true
  def handle_call({:set_control_strategy, strategy}, _from, state) do
    {:reply, :ok, %{state | control_strategy: strategy}}
  end

  @impl true
  def handle_call(:get_next_frame, _from, state) do
    frames = get_all_frames()

    next_frame =
      case state.control_strategy do
        :priority ->
          frames
          |> Enum.filter(&Map.has_key?(&1, :priority))
          |> Enum.max_by(& &1.priority, fn -> nil end)

        :fifo ->
          frames
          |> Enum.min_by(& &1.created_at, DateTime, fn -> nil end)

        {:custom, strategy_fn} when is_function(strategy_fn, 1) ->
          if frames == [], do: nil, else: strategy_fn.(frames)

        _ ->
          List.first(frames)
      end

    {:reply, next_frame, state}
  end

  @impl true
  def handle_call({:add_metadata, frame_id, metadata}, _from, state) do
    case :ets.lookup(@frames_table, frame_id) do
      [{^frame_id, frame}] ->
        existing_meta = Map.get(frame, :metadata, %{})
        updated_frame = Map.put(frame, :metadata, Map.merge(existing_meta, metadata))
        :ets.insert(@frames_table, {frame_id, updated_frame})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_annotation, frame_id, annotation}, _from, state) do
    case :ets.lookup(@frames_table, frame_id) do
      [{^frame_id, frame}] ->
        existing_annotations = Map.get(frame, :annotations, [])
        updated_frame = Map.put(frame, :annotations, existing_annotations ++ [annotation])
        :ets.insert(@frames_table, {frame_id, updated_frame})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:subscribe, frame_type, pid, ref}, _from, state) do
    subscriptions =
      Map.update(
        state.subscriptions,
        frame_type,
        [{pid, ref}],
        fn subs -> [{pid, ref} | subs] end
      )

    {:reply, :ok, %{state | subscriptions: subscriptions}}
  end

  @impl true
  def handle_call({:unsubscribe, ref}, _from, state) do
    subscriptions =
      state.subscriptions
      |> Enum.map(fn {type, subs} ->
        {type, Enum.reject(subs, fn {_pid, sub_ref} -> sub_ref == ref end)}
      end)
      |> Enum.into(%{})

    {:reply, :ok, %{state | subscriptions: subscriptions}}
  end

  @impl true
  def handle_call(:get_activation_history, _from, state) do
    {:reply, state.activation_history, state}
  end

  @impl true
  def handle_call({:add_dependency, frame_id, depends_on_id}, _from, state) do
    existing_deps =
      case :ets.lookup(@dependencies_table, frame_id) do
        [{^frame_id, deps}] -> deps
        [] -> []
      end

    new_deps = Enum.uniq([depends_on_id | existing_deps])
    :ets.insert(@dependencies_table, {frame_id, new_deps})

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    frames = get_all_frames()

    frame_types =
      frames
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, frames_of_type} -> {type, length(frames_of_type)} end)
      |> Enum.into(%{})

    stats = %{
      total_frames: length(frames),
      frame_types: frame_types,
      knowledge_sources_count: map_size(state.knowledge_sources),
      activation_counts: state.activation_counts
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@frames_table)
    :ets.delete_all_objects(@history_table)
    :ets.delete_all_objects(@metadata_table)
    :ets.delete_all_objects(@dependencies_table)

    # Keep KS and subscriptions but reset activation history
    new_state = %{state | activation_history: [], activation_counts: %{}}

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:save_to_disk, _from, state) do
    frames = get_all_frames()
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    path = "/tmp/blackboard_#{timestamp}.etf"

    data = %{
      frames: frames,
      knowledge_sources: state.knowledge_sources,
      ks_configs: state.ks_configs,
      saved_at: DateTime.utc_now()
    }

    case File.write(path, :erlang.term_to_binary(data)) do
      :ok -> {:reply, {:ok, path}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:load_from_disk, path}, _from, state) do
    case File.read(path) do
      {:ok, binary} ->
        data = :erlang.binary_to_term(binary)

        # Clear current frames
        :ets.delete_all_objects(@frames_table)
        :ets.delete_all_objects(@history_table)

        # Load frames
        Enum.each(data.frames, fn frame ->
          :ets.insert(@frames_table, {frame.id, frame})
          :ets.insert(@history_table, {frame.id, [frame]})
        end)

        # Merge KS
        new_ks = Map.merge(state.knowledge_sources, data.knowledge_sources)
        new_configs = Map.merge(state.ks_configs, Map.get(data, :ks_configs, %{}))

        new_state = %{state | knowledge_sources: new_ks, ks_configs: new_configs}

        {:reply, {:ok, length(data.frames)}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_cast({:record_activation, ks_module}, state) do
    activation = %{
      module: ks_module,
      timestamp: DateTime.utc_now()
    }

    new_history = [activation | state.activation_history]

    new_counts =
      Map.update(state.activation_counts, ks_module, 1, fn count -> count + 1 end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blackboard, :ks, :activated],
      %{count: 1},
      %{module: ks_module}
    )

    {:noreply, %{state | activation_history: new_history, activation_counts: new_counts}}
  end

  ## Private Helpers

  defp validate_frame(frame) do
    cond do
      not is_map(frame) ->
        {:error, :invalid_frame}

      not Map.has_key?(frame, :id) ->
        {:error, :invalid_frame}

      not Map.has_key?(frame, :type) ->
        {:error, :invalid_frame}

      frame.type not in @valid_frame_types ->
        {:error, :invalid_type}

      true ->
        :ok
    end
  end

  defp notify_subscribers(subscriptions, frame_type, frame) do
    case Map.get(subscriptions, frame_type) do
      nil ->
        :ok

      subscribers ->
        Enum.each(subscribers, fn {pid, _ref} ->
          send(pid, {:blackboard_update, frame_type, frame})
        end)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :blackboard, :subscription, :notified],
          %{count: length(subscribers)},
          %{frame_type: frame_type}
        )
    end
  end

  defp check_and_activate_ks(state, _frame) do
    # Get all frames for KS trigger evaluation
    all_frames = get_all_frames()

    # Check each KS config for activation triggers and update state
    new_state =
      Enum.reduce(state.ks_configs, state, fn {module, config}, acc_state ->
        if config[:trigger] do
          try do
            if config.trigger.(all_frames) do
              # Record activation synchronously
              activation = %{
                module: module,
                timestamp: DateTime.utc_now()
              }

              new_history = [activation | acc_state.activation_history]

              new_counts =
                Map.update(acc_state.activation_counts, module, 1, fn count -> count + 1 end)

              # Emit telemetry
              :telemetry.execute(
                [:prismatic, :blackboard, :ks, :activated],
                %{count: 1},
                %{module: module}
              )

              %{acc_state | activation_history: new_history, activation_counts: new_counts}
            else
              acc_state
            end
          rescue
            error ->
              Logger.warning("KS trigger failed for #{inspect(module)}: #{inspect(error)}")
              acc_state
          end
        else
          acc_state
        end
      end)

    new_state
  end

  defp ensure_messaging_tables do
    case :ets.whereis(@messages_table) do
      :undefined ->
        :ets.new(@messages_table, [:named_table, :set, :public, read_concurrency: true])

      _table ->
        :ok
    end

    case :ets.whereis(@topics_table) do
      :undefined ->
        :ets.new(@topics_table, [:named_table, :set, :public, read_concurrency: true])

      _table ->
        :ok
    end
  end
end
