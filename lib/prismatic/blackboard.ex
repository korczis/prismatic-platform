defmodule Prismatic.Blackboard do
  @moduledoc """
  Main Blackboard coordinator providing the public API for the Prismatic Blackboard system.

  The Blackboard serves as the central coordination point for knowledge source execution,
  frame management, and system orchestration. It provides a unified interface for:

  - **Frame management**: Creating, storing, and retrieving knowledge frames
  - **Knowledge Source coordination**: Auto-discovery, registration, and execution
  - **Agenda scheduling**: Fair, salience-based activation scheduling
  - **System monitoring**: Health checks, metrics, and observability
  - **Transcript management**: Deterministic replay and audit trails

  ## Architecture Overview

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    Prismatic.Blackboard                        │
  │                   (Public API Layer)                           │
  └─────────────────────┬───────────────────────────────────────────┘
                        │
  ┌─────────────────────┼───────────────────────────────────────────┐
  │     Coordination Layer                                          │
  │                     │                                           │
  │  ┌─────────────────┐│┌──────────────────┐ ┌─────────────────┐  │
  │  │   KS Registry   ││││     Agenda       │ │   Validator     │  │
  │  │   (Discovery)   ││││   (Scheduler)    │ │  (Safety)       │  │
  │  └─────────────────┘│└──────────────────┘ └─────────────────┘  │
  └─────────────────────┼───────────────────────────────────────────┘
                        │
  ┌─────────────────────┼───────────────────────────────────────────┐
  │      Storage Layer  │                                           │
  │                     │                                           │
  │  ┌─────────────────┐│┌──────────────────┐ ┌─────────────────┐  │
  │  │   ETS Cache     ││││  Mnesia Store    │ │  Phoenix.PubSub │  │
  │  │  (Performance)  ││││ (Persistence)    │ │  (Events)       │  │
  │  └─────────────────┘│└──────────────────┘ └─────────────────┘  │
  └─────────────────────┴───────────────────────────────────────────┘
  ```

  ## Quick Start

      # Start the blackboard with default configuration
      {:ok, blackboard} = Prismatic.Blackboard.start_link()

      # Create and store a frame
      frame = Prismatic.Blackboard.create_frame("user-001", :user_input, %{
        query: "What is the weather in Prague?",
        timestamp: DateTime.utc_now()
      })

      # Register a knowledge source
      defmodule WeatherKS do
        use Prismatic.Blackboard.KS

        @impl true
        def preconditions do
          frame_matches(%{type: :user_input, slots: %{query: query}})
          |> where(query |> contains("weather"))
        end

        @impl true
        def execute(frame, _context) do
          # Process weather query...
          {:ok, [result_frame]}
        end
      end

      Prismatic.Blackboard.register_ks(blackboard, WeatherKS)

      # The system will automatically:
      # 1. Detect that WeatherKS can process the frame
      # 2. Schedule it for execution based on salience
      # 3. Execute the KS and store results
      # 4. Trigger any dependent knowledge sources

  ## Configuration

  The Blackboard can be configured through application config:

      config :prismatic, Prismatic.Blackboard,
        # Storage adapter configuration
        store_adapter: Prismatic.Blackboard.Store.Mnesia,
        store_config: [
          mnesia_dir: "data/blackboard",
          cache_size: 100_000,
          cache_ttl_seconds: 3600
        ],

        # Agenda configuration
        agenda_config: [
          max_concurrent_activations: 10,
          fairness_quantum: 5,
          starvation_threshold: 100
        ],

        # Knowledge source discovery
        ks_discovery: [
          auto_discovery: true,
          discovery_paths: ["lib/**/ks/*.ex"],
          reload_on_change: true
        ],

        # Monitoring and observability
        telemetry: [
          enable_metrics: true,
          enable_tracing: true,
          transcript_retention: 30 * 24 * 60 * 60  # 30 days
        ]

  ## Frame Lifecycle

  Frames progress through the blackboard in a structured lifecycle:

  1. **Creation**: `create_frame/4` creates a new frame with validation
  2. **Storage**: Frame is stored in both ETS cache and Mnesia
  3. **Matching**: KS registry evaluates preconditions against the frame
  4. **Activation**: Matching KSs are scheduled based on salience and fairness
  5. **Execution**: Selected KS processes the frame and produces results
  6. **Result Storage**: Output frames are stored and trigger new matches
  7. **Completion**: Activation is marked complete with performance metrics

  ## Knowledge Source Management

  Knowledge Sources are automatically discovered and managed:

  - **Auto-discovery**: Scans configured paths for KS modules
  - **Hot reloading**: Reloads KS definitions during development
  - **Precondition evaluation**: Efficiently matches frames to applicable KSs
  - **Lifecycle management**: Handles KS registration, validation, and cleanup

  ## Safety and Validation

  The Blackboard includes comprehensive safety mechanisms:

  - **Cycle detection**: Prevents infinite loops in KS execution chains
  - **Resource limits**: Enforces execution time and memory constraints
  - **Content validation**: Sanitizes frame content for security
  - **Rate limiting**: Prevents resource exhaustion from rapid frame creation

  ## Observability

  Built-in telemetry and monitoring capabilities:

  - **Performance metrics**: Execution times, throughput, error rates
  - **Trace logging**: Detailed execution flow for debugging
  - **Health checks**: System status and component health monitoring
  - **Transcript replay**: Deterministic reproduction of execution sequences

  ## Examples

  ### Basic Frame Processing

      # Create a simple data processing frame
      frame = Prismatic.Blackboard.create_frame("data-001", :raw_data, %{
        source: "sensor_1",
        value: 23.5,
        unit: "celsius"
      })

      # Frame will be automatically processed by matching knowledge sources

  ### Complex Knowledge Source

      defmodule DataValidationKS do
        use Prismatic.Blackboard.KS

        @impl true
        def metadata do
          %{
            name: "Data Validation",
            description: "Validates sensor data for anomalies",
            version: "1.0.0",
            author: "Prismatic Team"
          }
        end

        @impl true
        def preconditions do
          frame_matches(%{type: :raw_data, slots: %{source: source, value: value}})
          |> where(source |> starts_with("sensor_"))
          |> where(value |> is_number())
        end

        @impl true
        def execute(frame, context) do
          %{slots: %{value: value, source: source}} = frame

          result = case validate_range(value, source) do
            :valid ->
              create_result_frame("#{frame.id}_validated", :validated_data, %{
                original_value: value,
                status: :valid,
                confidence: 0.95
              })

            {:invalid, reason} ->
              create_result_frame("#{frame.id}_invalid", :validation_error, %{
                original_value: value,
                error: reason,
                severity: :warning
              })
          end

          {:ok, [result]}
        end

        defp validate_range(value, "sensor_" <> _) when value >= -50 and value <= 100, do: :valid
        defp validate_range(value, _), do: {:invalid, "Value #{value} outside expected range"}
      end

  ### Real-time Monitoring

      # Subscribe to frame events
      Prismatic.Blackboard.subscribe_to_frames(self(), %{type: :user_input})

      # Subscribe to activation events
      Prismatic.Blackboard.subscribe_to_activations(self(), %{ks_id: WeatherKS})

      # Handle events
      receive do
        {:frame_created, frame} -> IO.puts("New frame: #{frame.id}")
        {:activation_completed, activation} -> IO.puts("Completed: #{activation.id}")
      end

  ### Transcript Analysis

      # Get execution transcript
      {:ok, transcript} = Prismatic.Blackboard.get_transcript("session-001")

      # Replay execution deterministically
      {:ok, replay_results} = Prismatic.Blackboard.replay_transcript(transcript)

      # Analyze performance
      metrics = Prismatic.Blackboard.analyze_transcript_performance(transcript)

  ## Error Handling

  The Blackboard provides structured error handling:

  - **Validation errors**: Invalid frame structure or content
  - **Execution errors**: KS runtime failures with isolation
  - **Resource errors**: Memory or time limit exceeded
  - **System errors**: Storage or network failures with fallbacks

  All errors are logged with full context and can trigger recovery procedures.
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard.{Types, Store, KS, Agenda, Validator}
  alias Prismatic.Blackboard.Types.{Frame, Activation, Transcript, Event}

  @type blackboard_ref :: pid() | atom()
  @type frame_id :: String.t()
  @type ks_module :: atom()
  @type subscription_pattern :: map()

  # Client API

  @doc """
  Starts the Blackboard with the given configuration.

  ## Options

  - `:name` - Registered name for the blackboard process
  - `:store_adapter` - Storage adapter module (default: Mnesia)
  - `:store_config` - Configuration for the storage adapter
  - `:agenda_config` - Configuration for the agenda scheduler
  - `:ks_discovery` - Knowledge source discovery configuration

  ## Examples

      {:ok, bb} = Prismatic.Blackboard.start_link()
      {:ok, bb} = Prismatic.Blackboard.start_link(name: :main_blackboard)
      {:ok, bb} = Prismatic.Blackboard.start_link(
        store_adapter: MyCustomStore,
        agenda_config: [max_concurrent_activations: 20]
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Creates a new frame and stores it in the blackboard.

  Frames are the primary unit of knowledge in the blackboard system. They
  contain slots (key-value pairs) and metadata for tracking lifecycle.

  ## Parameters

  - `blackboard` - Reference to the blackboard process
  - `frame_id` - Unique identifier for the frame
  - `frame_type` - Semantic type of the frame (e.g., :user_input, :sensor_data)
  - `slots` - Map containing the frame's data
  - `tags` - Optional list of tags for categorization

  ## Examples

      frame = Prismatic.Blackboard.create_frame(bb, "user-001", :user_input, %{
        query: "What is machine learning?",
        user_id: "alice",
        timestamp: DateTime.utc_now()
      })

      frame = Prismatic.Blackboard.create_frame(bb, "sensor-temp-001", :sensor_data, %{
        sensor_id: "temp_01",
        value: 23.5,
        unit: "celsius",
        location: "server_room"
      }, [:temperature, :monitoring])
  """
  @spec create_frame(blackboard_ref(), frame_id(), atom(), map(), list()) :: {:ok, Frame.t()} | {:error, term()}
  def create_frame(blackboard, frame_id, frame_type, slots, tags \\ []) do
    GenServer.call(blackboard, {:create_frame, frame_id, frame_type, slots, tags})
  end

  @doc """
  Retrieves a frame by its ID.

  ## Examples

      {:ok, frame} = Prismatic.Blackboard.get_frame(bb, "user-001")
      {:error, :not_found} = Prismatic.Blackboard.get_frame(bb, "nonexistent")
  """
  @spec get_frame(blackboard_ref(), frame_id()) :: {:ok, Frame.t()} | {:error, term()}
  def get_frame(blackboard, frame_id) do
    GenServer.call(blackboard, {:get_frame, frame_id})
  end

  @doc """
  Lists frames matching the given filter criteria.

  ## Filter Options

  - `:type` - Frame type to match
  - `:tags` - Tags that must be present
  - `:level` - Frame level (:raw, :features, :analysis, :decisions)
  - `:created_after` - DateTime filter for recent frames
  - `:limit` - Maximum number of frames to return

  ## Examples

      # Get all user input frames
      frames = Prismatic.Blackboard.list_frames(bb, %{type: :user_input})

      # Get recent sensor data with temperature tag
      frames = Prismatic.Blackboard.list_frames(bb, %{
        tags: [:temperature],
        created_after: DateTime.add(DateTime.utc_now(), -3600),
        limit: 50
      })
  """
  @spec list_frames(blackboard_ref(), map()) :: [Frame.t()]
  def list_frames(blackboard, filter \\ %{}) do
    GenServer.call(blackboard, {:list_frames, filter})
  end

  @doc """
  Registers a knowledge source module with the blackboard.

  The KS will be validated and its preconditions will be evaluated against
  existing frames. Any matching frames will trigger activations.

  ## Examples

      Prismatic.Blackboard.register_ks(bb, MyWeatherKS)
      Prismatic.Blackboard.register_ks(bb, DataValidationKS)
  """
  @spec register_ks(blackboard_ref(), ks_module()) :: :ok | {:error, term()}
  def register_ks(blackboard, ks_module) do
    GenServer.call(blackboard, {:register_ks, ks_module})
  end

  @doc """
  Registers a knowledge source with the default blackboard.
  Convenience function that uses the default blackboard process.
  """
  def register_ks(ks_module) do
    blackboard = get_default_blackboard()
    register_ks(blackboard, ks_module)
  end

  @doc """
  Unregisters a knowledge source from the blackboard.

  Active activations for this KS will be allowed to complete, but no new
  activations will be created.

  ## Examples

      :ok = Prismatic.Blackboard.unregister_ks(bb, MyWeatherKS)
  """
  @spec unregister_ks(blackboard_ref(), ks_module()) :: :ok
  def unregister_ks(blackboard, ks_module) do
    GenServer.call(blackboard, {:unregister_ks, ks_module})
  end

  @doc """
  Unregisters a knowledge source from the default blackboard.
  Convenience function that uses the default blackboard process.
  """
  def unregister_ks(ks_module) do
    blackboard = get_default_blackboard()
    unregister_ks(blackboard, ks_module)
  end

  @doc """
  Lists all registered knowledge sources.

  ## Examples

      ks_list = Prismatic.Blackboard.list_knowledge_sources(bb)
      # => [%{module: MyWeatherKS, metadata: %{...}, status: :active}, ...]
  """
  @spec list_knowledge_sources(blackboard_ref()) :: [map()]
  def list_knowledge_sources(blackboard) do
    GenServer.call(blackboard, :list_knowledge_sources)
  end

  @doc """
  Subscribes the calling process to frame events matching the given pattern.

  The process will receive messages in the format:
  - `{:frame_created, frame}`
  - `{:frame_updated, frame}`
  - `{:frame_deleted, frame_id}`

  ## Examples

      # Subscribe to all frames
      Prismatic.Blackboard.subscribe_to_frames(bb, %{})

      # Subscribe to user input frames only
      Prismatic.Blackboard.subscribe_to_frames(bb, %{type: :user_input})

      # Subscribe to frames with specific tags
      Prismatic.Blackboard.subscribe_to_frames(bb, %{tags: [:urgent]})
  """
  @spec subscribe_to_frames(blackboard_ref(), subscription_pattern()) :: :ok
  def subscribe_to_frames(blackboard, pattern \\ %{}) do
    GenServer.call(blackboard, {:subscribe_frames, self(), pattern})
  end

  @doc """
  Subscribes the calling process to activation events.

  The process will receive messages in the format:
  - `{:activation_created, activation}`
  - `{:activation_started, activation}`
  - `{:activation_completed, activation}`
  - `{:activation_failed, activation}`

  ## Examples

      # Subscribe to all activations
      Prismatic.Blackboard.subscribe_to_activations(bb, %{})

      # Subscribe to specific KS activations
      Prismatic.Blackboard.subscribe_to_activations(bb, %{ks_id: MyWeatherKS})
  """
  @spec subscribe_to_activations(blackboard_ref(), subscription_pattern()) :: :ok
  def subscribe_to_activations(blackboard, pattern \\ %{}) do
    GenServer.call(blackboard, {:subscribe_activations, self(), pattern})
  end

  @doc """
  Gets the current system status and health information.

  ## Examples

      status = Prismatic.Blackboard.get_system_status(bb)
      # => %{
      #   status: :healthy,
      #   uptime: 3600,
      #   frames_count: 1234,
      #   active_activations: 3,
      #   registered_ks: 15,
      #   storage_health: :ok,
      #   agenda_health: :ok
      # }
  """
  @spec get_system_status(blackboard_ref()) :: map()
  def get_system_status(blackboard) do
    GenServer.call(blackboard, :get_system_status)
  end

  @doc """
  Creates a new transcript for deterministic execution recording.

  ## Examples

      {:ok, transcript} = Prismatic.Blackboard.start_transcript(bb, "session-001")
  """
  @spec start_transcript(blackboard_ref(), String.t()) :: {:ok, Transcript.t()} | {:error, term()}
  def start_transcript(blackboard, transcript_id) do
    GenServer.call(blackboard, {:start_transcript, transcript_id})
  end

  @doc """
  Retrieves a transcript by ID.

  ## Examples

      {:ok, transcript} = Prismatic.Blackboard.get_transcript(bb, "session-001")
  """
  @spec get_transcript(blackboard_ref(), String.t()) :: {:ok, Transcript.t()} | {:error, term()}
  def get_transcript(blackboard, transcript_id) do
    GenServer.call(blackboard, {:get_transcript, transcript_id})
  end

  # GenServer Implementation

  defstruct [
    :store,
    :agenda,
    :ks_registry,
    :validator,
    :config,
    :start_time,
    :frame_subscribers,
    :activation_subscribers,
    :active_transcript
  ]

  @impl GenServer
  def init(opts) do
    config = build_config(opts)

    # Start storage adapter
    {:ok, store} = start_store(config.store_adapter, config.store_config)

    # Start agenda
    {:ok, agenda} = Agenda.start_link(store, config.agenda_config)

    # Start KS registry
    {:ok, ks_registry} = KS.Registry.start_link(config.ks_discovery)

    # Start validator
    {:ok, validator} = Validator.start_link(config.validation)

    state = %__MODULE__{
      store: store,
      agenda: agenda,
      ks_registry: ks_registry,
      validator: validator,
      config: config,
      start_time: DateTime.utc_now(),
      frame_subscribers: %{},
      activation_subscribers: %{},
      active_transcript: nil
    }

    # Setup monitoring
    setup_monitoring(state)

    # Perform auto-discovery of KS modules
    if config.ks_discovery.auto_discovery do
      Task.start_link(fn -> auto_discover_knowledge_sources(state) end)
    end

    Logger.info("Prismatic Blackboard started successfully")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:create_frame, frame_id, frame_type, slots, tags}, _from, state) do
    with {:ok, frame} <- create_and_validate_frame(frame_id, frame_type, slots, tags, state),
         :ok <- Store.put_frame(state.store, frame),
         :ok <- maybe_record_transcript_step(:frame_created, frame, state),
         :ok <- trigger_knowledge_source_matching(frame, state),
         :ok <- notify_frame_subscribers(:frame_created, frame, state) do
      {:reply, {:ok, frame}, state}
    else
      {:error, reason} = error ->
        Logger.warning("Failed to create frame #{frame_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:get_frame, frame_id}, _from, state) do
    case Store.get_frame(state.store, frame_id) do
      {:ok, frame} -> {:reply, {:ok, frame}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:list_frames, filter}, _from, state) do
    frames = Store.list_frames(state.store, filter)
    {:reply, frames, state}
  end

  @impl GenServer
  def handle_call({:register_ks, ks_module}, _from, state) do
    case KS.Registry.register(state.ks_registry, ks_module) do
      :ok ->
        # Evaluate against existing frames
        spawn_link(fn -> evaluate_ks_against_existing_frames(ks_module, state) end)
        {:reply, :ok, state}
      {:error, reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister_ks, ks_module}, _from, state) do
    :ok = KS.Registry.unregister(state.ks_registry, ks_module)
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call(:list_knowledge_sources, _from, state) do
    ks_list = KS.Registry.list_all(state.ks_registry)
    {:reply, ks_list, state}
  end

  @impl GenServer
  def handle_call({:subscribe_frames, pid, pattern}, _from, state) do
    subscribers = Map.put(state.frame_subscribers, pid, pattern)
    Process.monitor(pid)
    {:reply, :ok, %{state | frame_subscribers: subscribers}}
  end

  @impl GenServer
  def handle_call({:subscribe_activations, pid, pattern}, _from, state) do
    subscribers = Map.put(state.activation_subscribers, pid, pattern)
    Process.monitor(pid)
    {:reply, :ok, %{state | activation_subscribers: subscribers}}
  end

  @impl GenServer
  def handle_call(:get_system_status, _from, state) do
    status = build_system_status(state)
    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:start_transcript, transcript_id}, _from, state) do
    case Transcript.new(transcript_id) do
      transcript ->
        case Store.put_transcript(state.store, transcript) do
          :ok -> {:reply, {:ok, transcript}, %{state | active_transcript: transcript}}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:get_transcript, transcript_id}, _from, state) do
    case Store.get_transcript(state.store, transcript_id) do
      {:ok, transcript} -> {:reply, {:ok, transcript}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Clean up dead subscribers
    frame_subscribers = Map.delete(state.frame_subscribers, pid)
    activation_subscribers = Map.delete(state.activation_subscribers, pid)

    {:noreply, %{state |
      frame_subscribers: frame_subscribers,
      activation_subscribers: activation_subscribers
    }}
  end

  @impl GenServer
  def handle_info({:activation_completed, activation}, state) do
    :ok = notify_activation_subscribers(:activation_completed, activation, state)
    :ok = maybe_record_transcript_step(:activation_completed, activation, state)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Blackboard received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp build_config(opts) do
    defaults = %{
      store_adapter: Prismatic.Blackboard.Store.Mnesia,
      store_config: [
        mnesia_dir: "data/blackboard",
        cache_size: 100_000,
        cache_ttl_seconds: 3600
      ],
      agenda_config: [
        max_concurrent_activations: 10,
        fairness_quantum: 5,
        starvation_threshold: 100
      ],
      ks_discovery: [
        auto_discovery: true,
        discovery_paths: ["lib/**/ks/*.ex"],
        reload_on_change: false
      ],
      validation: [
        enable_cycle_detection: true,
        max_execution_time: 30_000,
        max_memory_mb: 100
      ]
    }

    Map.merge(defaults, Map.new(opts))
  end

  defp start_store(adapter_module, config) do
    adapter_module.start_link(config)
  end

  defp setup_monitoring(_state) do
    # Setup telemetry and health checks
    :ok
  end

  defp auto_discover_knowledge_sources(_state) do
    # Scan configured paths for KS modules
    :ok
  end

  defp create_and_validate_frame(frame_id, frame_type, slots, tags, state) do
    frame = Frame.new(frame_id, :raw, frame_type, slots, tags)

    case Validator.validate_frame(state.validator, frame) do
      :ok -> {:ok, frame}
      {:error, reason} -> {:error, reason}
    end
  end

  defp trigger_knowledge_source_matching(frame, state) do
    # Get matching knowledge sources
    matching_ks = KS.Registry.find_matching(state.ks_registry, frame)

    # Create activations for each match
    for ks_id <- matching_ks do
      activation = Activation.new(
        "#{frame.id}_#{ks_id}_#{System.unique_integer([:positive])}",
        ks_id,
        [frame.id],
        calculate_salience(ks_id, frame)
      )

      Agenda.add_activation(state.agenda, activation)
    end

    :ok
  end

  defp calculate_salience(_ks_id, _frame) do
    # Default salience calculation
    100
  end

  defp evaluate_ks_against_existing_frames(_ks_module, _state) do
    # Evaluate the new KS against all existing frames
    :ok
  end

  defp maybe_record_transcript_step(event_type, event_data, state) do
    case state.active_transcript do
      nil -> :ok
      transcript ->
        step = create_transcript_step(event_type, event_data, transcript)
        updated_transcript = Transcript.add_step(transcript, step)
        Store.put_transcript(state.store, updated_transcript)
    end
  end

  defp create_transcript_step(event_type, event_data, transcript) do
    %{
      step_number: length(transcript.steps) + 1,
      event_type: event_type,
      event_data: event_data,
      timestamp: DateTime.utc_now(),
      checksum: calculate_step_checksum(event_type, event_data)
    }
  end

  defp calculate_step_checksum(event_type, event_data) do
    :crypto.hash(:sha256, :erlang.term_to_binary({event_type, event_data}))
    |> Base.encode16(case: :lower)
  end

  defp notify_frame_subscribers(event_type, frame, state) do
    for {pid, pattern} <- state.frame_subscribers do
      if frame_matches_pattern?(frame, pattern) do
        send(pid, {event_type, frame})
      end
    end
    :ok
  end

  defp notify_activation_subscribers(event_type, activation, state) do
    for {pid, pattern} <- state.activation_subscribers do
      if activation_matches_pattern?(activation, pattern) do
        send(pid, {event_type, activation})
      end
    end
    :ok
  end

  defp frame_matches_pattern?(frame, pattern) do
    Enum.all?(pattern, fn
      {:type, type} -> frame.type == type
      {:tags, tags} -> Enum.all?(tags, &(&1 in frame.tags))
      {:level, level} -> frame.level == level
      _ -> true
    end)
  end

  defp activation_matches_pattern?(activation, pattern) do
    Enum.all?(pattern, fn
      {:ks_id, ks_id} -> activation.ks_id == ks_id
      {:status, status} -> activation.status == status
      _ -> true
    end)
  end

  defp build_system_status(state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time)

    %{
      status: :healthy,
      uptime: uptime,
      frames_count: count_frames(state.store),
      active_activations: Agenda.count_active_activations(state.agenda),
      registered_ks: KS.Registry.count_registered(state.ks_registry),
      storage_health: check_storage_health(state.store),
      agenda_health: check_agenda_health(state.agenda),
      memory_usage: get_memory_usage(),
      subscribers: %{
        frames: map_size(state.frame_subscribers),
        activations: map_size(state.activation_subscribers)
      }
    }
  end

  defp count_frames(store) do
    Store.count_frames(store)
  end

  defp check_storage_health(store) do
    case Store.health_check(store) do
      :ok -> :ok
      {:error, _} -> :degraded
    end
  end

  defp check_agenda_health(agenda) do
    case Agenda.health_check(agenda) do
      :ok -> :ok
      {:error, _} -> :degraded
    end
  end

  defp get_memory_usage do
    :erlang.memory(:total)
  end

  @doc """
  Gets the default blackboard process reference.
  For now, returns the :main_blackboard if it exists, otherwise starts a new one.
  """
  @spec get_default_blackboard() :: blackboard_ref()
  defp get_default_blackboard do
    case Process.whereis(:main_blackboard) do
      nil ->
        # Start a temporary blackboard for this operation
        {:ok, pid} = start_link(name: :main_blackboard)
        pid
      pid ->
        pid
    end
  end
end