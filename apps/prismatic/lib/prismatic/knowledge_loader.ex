defmodule Prismatic.KnowledgeLoader do
  @moduledoc """
  Knowledge Loader for session replay and state reconstruction.

  Provides comprehensive session replay capabilities for the Prismatic Platform,
  enabling deterministic session reconstruction, debugging assistance, and knowledge
  analysis. Loads recorded sessions and provides various replay modes for different
  use cases.

  ## Features

  - **Complete Session Replay**: Reconstruct exact session state and timeline
  - **Step-by-Step Debugging**: Navigate through session events one by one
  - **Fast Forward/Rewind**: Jump to specific points in session timeline
  - **State Reconstruction**: Rebuild application state at any point
  - **Multiple Replay Modes**: Live, debug, analysis, and verification modes
  - **Event Filtering**: Focus on specific event types during replay
  - **Performance Analysis**: Measure timing and performance during replay
  - **Export Capabilities**: Export session data in various formats

  ## Replay Modes

  - **Live Mode**: Real-time replay with original timing intervals
  - **Debug Mode**: Step-by-step replay with detailed state inspection
  - **Fast Mode**: Accelerated replay for quick overview
  - **Analysis Mode**: Replay with analytics and performance metrics
  - **Verification Mode**: Validate session integrity and consistency

  ## Usage

  ### Basic Session Loading

      # Load a session for replay
      {:ok, session} = KnowledgeLoader.load_session("session_abc123")

      # Get session information
      {:ok, info} = KnowledgeLoader.get_session_info("session_abc123")

      # List available sessions
      {:ok, sessions} = KnowledgeLoader.list_sessions(limit: 10)

  ### Session Replay

      # Start live replay
      {:ok, replay_id} = KnowledgeLoader.start_replay("session_abc123", %{
        mode: :live,
        speed: 1.0,
        subscriber: self()
      })

      # Step through events manually
      {:ok, event} = KnowledgeLoader.next_event(replay_id)
      {:ok, event} = KnowledgeLoader.previous_event(replay_id)

      # Jump to specific event
      {:ok, state} = KnowledgeLoader.seek_to_event(replay_id, 25)

      # Get current replay state
      {:ok, state} = KnowledgeLoader.get_replay_state(replay_id)

  ### State Reconstruction

      # Reconstruct state at specific event
      {:ok, state} = KnowledgeLoader.reconstruct_state("session_abc123", 15)

      # Get state at specific timestamp
      {:ok, state} = KnowledgeLoader.reconstruct_state_at_time(
        "session_abc123",
        ~U[2025-10-31 15:30:00Z]
      )

      # Get complete session timeline
      {:ok, timeline} = KnowledgeLoader.get_session_timeline("session_abc123")

  ### Event Analysis

      # Get events by type
      {:ok, messages} = KnowledgeLoader.get_events_by_type(
        "session_abc123",
        :user_message
      )

      # Search events by content
      {:ok, events} = KnowledgeLoader.search_events(
        "session_abc123",
        query: "quantum computing",
        event_types: [:user_message, :llm_response]
      )

      # Get performance metrics
      {:ok, metrics} = KnowledgeLoader.analyze_performance("session_abc123")

  ## Configuration

      config :prismatic, Prismatic.KnowledgeLoader,
        # Storage directory (must match KnowledgeSaver)
        storage_dir: "priv/snapshots",

        # Default replay speed multiplier
        default_speed: 1.0,

        # Maximum concurrent replays
        max_concurrent_replays: 10,

        # Event cache size (number of events to keep in memory)
        event_cache_size: 1000,

        # Enable performance monitoring during replay
        performance_monitoring: true,

        # Preload snapshots for faster seeking
        preload_snapshots: true

  ## Telemetry Events

  - `[:prismatic, :knowledge_loader, :session, :loaded]` - Session loaded successfully
  - `[:prismatic, :knowledge_loader, :replay, :started]` - Replay started
  - `[:prismatic, :knowledge_loader, :replay, :stopped]` - Replay stopped
  - `[:prismatic, :knowledge_loader, :event, :replayed]` - Event replayed
  - `[:prismatic, :knowledge_loader, :state, :reconstructed]` - State reconstructed
  - `[:prismatic, :knowledge_loader, :seek, :performed]` - Seek operation performed
  """

  use GenServer
  require Logger
  alias Prismatic.KnowledgeSaver

  # Default configuration
  @default_storage_dir "priv/snapshots"
  @default_speed 1.0
  @max_concurrent_replays 10
  @event_cache_size 1000

  # Replay modes
  @replay_modes [:live, :debug, :fast, :analysis, :verification]

  # File extensions by format
  @format_extensions %{
    json: ".json",
    msgpack: ".msgpack",
    etf: ".etf"
  }

  defstruct [
    :session_id,
    :events,
    :snapshots,
    :metadata,
    :current_position,
    :replay_mode,
    :speed,
    :subscriber,
    :timer_ref,
    started_at: nil,
    paused: false,
    event_cache: %{}
  ]

  @type t :: %__MODULE__{
          session_id: String.t(),
          events: [map()],
          snapshots: [map()],
          metadata: map(),
          current_position: non_neg_integer(),
          replay_mode: atom(),
          speed: float(),
          subscriber: pid() | nil,
          timer_ref: reference() | nil,
          started_at: DateTime.t() | nil,
          paused: boolean(),
          event_cache: map()
        }

  ## Public API

  @doc """
  Loads a session from storage.

  ## Parameters

  - `session_id` - Session identifier to load

  ## Returns

  - `{:ok, session_data}` - Session loaded successfully
  - `{:error, reason}` - Failed to load session

  ## Examples

      {:ok, session} = KnowledgeLoader.load_session("session_abc123")
      # => %{
      #   session_id: "session_abc123",
      #   metadata: %{...},
      #   events_count: 45,
      #   snapshots_count: 3,
      #   duration_ms: 120000
      # }
  """
  @spec load_session(String.t()) :: {:ok, map()} | {:error, term()}
  def load_session(session_id) do
    case find_session_directory(session_id) do
      {:ok, session_dir} ->
        load_session_from_directory(session_id, session_dir)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Starts a replay session with specified mode and options.

  ## Parameters

  - `session_id` - Session to replay
  - `opts` - Replay options:
    - `:mode` - Replay mode (:live, :debug, :fast, :analysis, :verification)
    - `:speed` - Speed multiplier (1.0 = real-time, 2.0 = 2x speed)
    - `:subscriber` - PID to receive replay events
    - `:start_position` - Event number to start from (default: 0)
    - `:event_filter` - List of event types to include

  ## Returns

  - `{:ok, replay_id}` - Replay started successfully
  - `{:error, reason}` - Failed to start replay

  ## Examples

      {:ok, replay_id} = KnowledgeLoader.start_replay("session_abc123", %{
        mode: :debug,
        speed: 0.5,
        subscriber: self(),
        event_filter: [:user_message, :llm_response]
      })
  """
  @spec start_replay(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def start_replay(session_id, opts \\ %{}) do
    mode = Map.get(opts, :mode, :live)
    speed = Map.get(opts, :speed, @default_speed)
    subscriber = Map.get(opts, :subscriber)
    start_position = Map.get(opts, :start_position, 0)
    event_filter = Map.get(opts, :event_filter)

    if mode in @replay_modes do
      case load_session(session_id) do
        {:ok, session_data} ->
          replay_id = generate_replay_id()

          replay_state = %__MODULE__{
            session_id: session_id,
            events: filter_events(session_data.events, event_filter),
            snapshots: session_data.snapshots,
            metadata: session_data.metadata,
            current_position: start_position,
            replay_mode: mode,
            speed: speed,
            subscriber: subscriber,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          case GenServer.start_link(__MODULE__, replay_state, name: {:global, replay_id}) do
            {:ok, _pid} ->
              # Emit telemetry
              :telemetry.execute(
                [:prismatic, :knowledge_loader, :replay, :started],
                %{events_count: length(replay_state.events)},
                %{replay_id: replay_id, session_id: session_id, mode: mode}
              )

              Logger.info("Replay started",
                replay_id: replay_id,
                session_id: session_id,
                mode: mode,
                speed: speed
              )

              {:ok, replay_id}

            {:error, reason} ->
              {:error, {:replay_start_failed, reason}}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, {:invalid_mode, mode}}
    end
  end

  @doc """
  Stops a replay session.

  ## Parameters

  - `replay_id` - Replay identifier

  ## Returns

  - `:ok` - Replay stopped successfully
  - `{:error, reason}` - Failed to stop replay

  ## Examples

      :ok = KnowledgeLoader.stop_replay(replay_id)
  """
  @spec stop_replay(String.t()) :: :ok | {:error, term()}
  def stop_replay(replay_id) do
    try do
      case GenServer.call({:global, replay_id}, :stop, 5000) do
        :ok ->
          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :knowledge_loader, :replay, :stopped],
            %{count: 1},
            %{replay_id: replay_id}
          )

          :ok

        {:error, reason} ->
          {:error, reason}
      end
    catch
      :exit, _ -> {:error, :replay_not_found}
    end
  end

  @doc """
  Gets the next event in replay sequence.

  ## Parameters

  - `replay_id` - Replay identifier

  ## Returns

  - `{:ok, event}` - Next event retrieved
  - `{:error, reason}` - No more events or error

  ## Examples

      {:ok, event} = KnowledgeLoader.next_event(replay_id)
      # => %{
      #   id: "evt_abc123",
      #   type: :user_message,
      #   data: %{content: "Hello"},
      #   timestamp: ~U[2025-10-31 15:30:00Z],
      #   sequence: 5
      # }
  """
  @spec next_event(String.t()) :: {:ok, map()} | {:error, term()}
  def next_event(replay_id) do
    try do
      GenServer.call({:global, replay_id}, :next_event, 5000)
    catch
      :exit, _ -> {:error, :replay_not_found}
    end
  end

  @doc """
  Gets the previous event in replay sequence.

  ## Parameters

  - `replay_id` - Replay identifier

  ## Returns

  - `{:ok, event}` - Previous event retrieved
  - `{:error, reason}` - No previous events or error

  ## Examples

      {:ok, event} = KnowledgeLoader.previous_event(replay_id)
  """
  @spec previous_event(String.t()) :: {:ok, map()} | {:error, term()}
  def previous_event(replay_id) do
    try do
      GenServer.call({:global, replay_id}, :previous_event, 5000)
    catch
      :exit, _ -> {:error, :replay_not_found}
    end
  end

  @doc """
  Seeks to a specific event in the replay.

  ## Parameters

  - `replay_id` - Replay identifier
  - `position` - Event sequence number to seek to

  ## Returns

  - `{:ok, state}` - Seek completed, returns state at position
  - `{:error, reason}` - Invalid position or error

  ## Examples

      {:ok, state} = KnowledgeLoader.seek_to_event(replay_id, 25)
  """
  @spec seek_to_event(String.t(), non_neg_integer()) :: {:ok, map()} | {:error, term()}
  def seek_to_event(replay_id, position) do
    try do
      GenServer.call({:global, replay_id}, {:seek, position}, 5000)
    catch
      :exit, _ -> {:error, :replay_not_found}
    end
  end

  @doc """
  Gets the current replay state.

  ## Parameters

  - `replay_id` - Replay identifier

  ## Returns

  - `{:ok, state}` - Current replay state
  - `{:error, reason}` - Replay not found or error

  ## Examples

      {:ok, state} = KnowledgeLoader.get_replay_state(replay_id)
      # => %{
      #   session_id: "session_abc123",
      #   current_position: 15,
      #   total_events: 45,
      #   mode: :debug,
      #   paused: false,
      #   progress: 0.33
      # }
  """
  @spec get_replay_state(String.t()) :: {:ok, map()} | {:error, term()}
  def get_replay_state(replay_id) do
    try do
      GenServer.call({:global, replay_id}, :get_state, 5000)
    catch
      :exit, _ -> {:error, :replay_not_found}
    end
  end

  @doc """
  Reconstructs session state at a specific event position.

  ## Parameters

  - `session_id` - Session identifier
  - `position` - Event sequence number

  ## Returns

  - `{:ok, state}` - Reconstructed state
  - `{:error, reason}` - Failed to reconstruct state

  ## Examples

      {:ok, state} = KnowledgeLoader.reconstruct_state("session_abc123", 15)
  """
  @spec reconstruct_state(String.t(), non_neg_integer()) :: {:ok, map()} | {:error, term()}
  def reconstruct_state(session_id, position) do
    case load_session(session_id) do
      {:ok, session_data} ->
        events_up_to_position =
          session_data.events
          |> Enum.filter(fn event -> event.sequence <= position end)
          |> Enum.sort_by(& &1.sequence)

        # Find the latest snapshot before this position
        applicable_snapshot =
          session_data.snapshots
          |> Enum.filter(fn snapshot -> snapshot.sequence <= position end)
          |> Enum.max_by(& &1.sequence, fn -> nil end)

        state =
          if applicable_snapshot do
            # Start from snapshot and apply remaining events
            events_after_snapshot =
              Enum.filter(
                events_up_to_position,
                fn event -> event.sequence > applicable_snapshot.sequence end
              )

            apply_events_to_state(applicable_snapshot.state, events_after_snapshot)
          else
            # No snapshot, apply all events from empty state
            apply_events_to_state(%{}, events_up_to_position)
          end

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :knowledge_loader, :state, :reconstructed],
          %{position: position, events_applied: length(events_up_to_position)},
          %{session_id: session_id}
        )

        {:ok, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets events of a specific type from a session.

  ## Parameters

  - `session_id` - Session identifier
  - `event_type` - Type of events to retrieve

  ## Returns

  - `{:ok, events}` - List of matching events
  - `{:error, reason}` - Failed to get events

  ## Examples

      {:ok, messages} = KnowledgeLoader.get_events_by_type(
        "session_abc123",
        :user_message
      )
  """
  @spec get_events_by_type(String.t(), atom()) :: {:ok, [map()]} | {:error, term()}
  def get_events_by_type(session_id, event_type) do
    case load_session(session_id) do
      {:ok, session_data} ->
        matching_events =
          Enum.filter(session_data.events, fn event ->
            event.type == event_type
          end)

        {:ok, matching_events}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Searches events by content and criteria.

  ## Parameters

  - `session_id` - Session identifier
  - `opts` - Search options:
    - `:query` - Text to search for
    - `:event_types` - List of event types to search in
    - `:limit` - Maximum results to return

  ## Returns

  - `{:ok, events}` - List of matching events
  - `{:error, reason}` - Failed to search events

  ## Examples

      {:ok, events} = KnowledgeLoader.search_events("session_abc123", %{
        query: "quantum computing",
        event_types: [:user_message, :llm_response],
        limit: 10
      })
  """
  @spec search_events(String.t(), map()) :: {:ok, [map()]} | {:error, term()}
  def search_events(session_id, opts) do
    query = Map.get(opts, :query, "")
    event_types = Map.get(opts, :event_types)
    limit = Map.get(opts, :limit)

    case load_session(session_id) do
      {:ok, session_data} ->
        matching_events =
          session_data.events
          |> filter_by_types(event_types)
          |> filter_by_query(query)
          |> apply_limit(limit)

        {:ok, matching_events}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all available sessions with filtering.

  ## Parameters

  - `opts` - Filter options (same as KnowledgeSaver.list_sessions/1)

  ## Returns

  - `{:ok, sessions}` - List of available sessions
  - `{:error, reason}` - Failed to list sessions

  ## Examples

      {:ok, sessions} = KnowledgeLoader.list_sessions(limit: 10)
  """
  @spec list_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_sessions(opts \\ []) do
    KnowledgeSaver.list_sessions(opts)
  end

  @doc """
  Gets detailed information about a session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session_info}` - Detailed session information
  - `{:error, reason}` - Session not found or error

  ## Examples

      {:ok, info} = KnowledgeLoader.get_session_info("session_abc123")
  """
  @spec get_session_info(String.t()) :: {:ok, map()} | {:error, term()}
  def get_session_info(session_id) do
    KnowledgeSaver.get_session_info(session_id)
  end

  ## GenServer Implementation

  @impl true
  def init(replay_state) do
    {:ok, replay_state}
  end

  @impl true
  def handle_call(:next_event, _from, state) do
    if state.current_position < length(state.events) do
      event = Enum.at(state.events, state.current_position)
      new_state = %{state | current_position: state.current_position + 1}

      # Notify subscriber if present
      if state.subscriber do
        send(state.subscriber, {:replay_event, event})
      end

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :knowledge_loader, :event, :replayed],
        %{sequence: event.sequence},
        %{session_id: state.session_id, event_type: event.type}
      )

      {:reply, {:ok, event}, new_state}
    else
      {:reply, {:error, :end_of_session}, state}
    end
  end

  @impl true
  def handle_call(:previous_event, _from, state) do
    if state.current_position > 0 do
      new_position = state.current_position - 1
      event = Enum.at(state.events, new_position)
      new_state = %{state | current_position: new_position}

      # Notify subscriber if present
      if state.subscriber do
        send(state.subscriber, {:replay_event, event})
      end

      {:reply, {:ok, event}, new_state}
    else
      {:reply, {:error, :beginning_of_session}, state}
    end
  end

  @impl true
  def handle_call({:seek, position}, _from, state) do
    if position >= 0 and position <= length(state.events) do
      new_state = %{state | current_position: position}

      # Reconstruct state at this position
      case reconstruct_state(state.session_id, position) do
        {:ok, reconstructed_state} ->
          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :knowledge_loader, :seek, :performed],
            %{position: position},
            %{session_id: state.session_id}
          )

          # Notify subscriber if present
          if state.subscriber do
            send(state.subscriber, {:replay_seek, position, reconstructed_state})
          end

          {:reply, {:ok, reconstructed_state}, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, :invalid_position}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    replay_state = %{
      session_id: state.session_id,
      current_position: state.current_position,
      total_events: length(state.events),
      mode: state.replay_mode,
      speed: state.speed,
      paused: state.paused,
      progress:
        if state.events != [] do
          state.current_position / length(state.events)
        else
          0.0
        end,
      started_at: state.started_at
    }

    {:reply, {:ok, replay_state}, state}
  end

  @impl true
  def handle_call(:stop, _from, state) do
    {:stop, :normal, :ok, state}
  end

  ## Private Functions

  defp find_session_directory(session_id) do
    config = get_config()

    # Search through date directories to find the session
    case scan_for_session(config.storage_dir, session_id) do
      {:ok, session_dir} -> {:ok, session_dir}
      :not_found -> {:error, :session_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization for session scanning
  defp scan_for_session(storage_dir, session_id) do
    # Primary: O(1) git-indexed lookup via GitTrees
    year_dirs_result =
      case PrismaticCore.GitTrees.list_dir(storage_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(storage_dir)
      end

    case year_dirs_result do
      {:ok, year_dirs} ->
        scan_year_directories(storage_dir, year_dirs, session_id)

      {:error, reason} ->
        {:error, {:storage_scan_failed, reason}}
    end
  end

  defp scan_year_directories(storage_dir, year_dirs, session_id) do
    Enum.reduce_while(year_dirs, :not_found, fn year_dir, acc ->
      year_path = Path.join(storage_dir, year_dir)

      if File.dir?(year_path) do
        case scan_month_directories(year_path, session_id) do
          {:ok, session_dir} -> {:halt, {:ok, session_dir}}
          :not_found -> {:cont, acc}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      else
        {:cont, acc}
      end
    end)
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp scan_month_directories(year_path, session_id) do
    # Primary: O(1) git-indexed lookup via GitTrees
    month_result =
      case PrismaticCore.GitTrees.list_dir(year_path) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(year_path)
      end

    case month_result do
      {:ok, month_dirs} ->
        Enum.reduce_while(month_dirs, :not_found, fn month_dir, acc ->
          month_path = Path.join(year_path, month_dir)

          if File.dir?(month_path) do
            case scan_day_directories(month_path, session_id) do
              {:ok, session_dir} -> {:halt, {:ok, session_dir}}
              :not_found -> {:cont, acc}
              {:error, reason} -> {:halt, {:error, reason}}
            end
          else
            {:cont, acc}
          end
        end)

      {:error, reason} ->
        {:error, {:month_scan_failed, reason}}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp scan_day_directories(month_path, session_id) do
    # Primary: O(1) git-indexed lookup via GitTrees
    day_result =
      case PrismaticCore.GitTrees.list_dir(month_path) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(month_path)
      end

    case day_result do
      {:ok, day_dirs} ->
        Enum.reduce_while(day_dirs, :not_found, fn day_dir, acc ->
          day_path = Path.join(month_path, day_dir)

          if File.dir?(day_path) do
            session_path = Path.join(day_path, session_id)

            if File.exists?(session_path) and File.dir?(session_path) do
              {:halt, {:ok, session_path}}
            else
              {:cont, acc}
            end
          else
            {:cont, acc}
          end
        end)

      {:error, reason} ->
        {:error, {:day_scan_failed, reason}}
    end
  end

  defp load_session_from_directory(session_id, session_dir) do
    config = get_config()

    with {:ok, metadata} <- load_metadata(session_dir, config.format),
         {:ok, events} <- load_events(session_dir),
         {:ok, snapshots} <- load_snapshots(session_dir, config.format) do
      session_data = %{
        session_id: session_id,
        metadata: metadata,
        events: events,
        snapshots: snapshots,
        events_count: length(events),
        snapshots_count: length(snapshots),
        directory: session_dir
      }

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :knowledge_loader, :session, :loaded],
        %{events_count: length(events), snapshots_count: length(snapshots)},
        %{session_id: session_id}
      )

      Logger.debug("Session loaded",
        session_id: session_id,
        events_count: length(events),
        snapshots_count: length(snapshots)
      )

      {:ok, session_data}
    else
      {:error, reason} = error ->
        Logger.error("Failed to load session", session_id: session_id, reason: reason)
        error
    end
  end

  defp load_metadata(session_dir, format) do
    metadata_file = Path.join(session_dir, "metadata#{@format_extensions[format]}")

    case read_file(metadata_file, format) do
      {:ok, metadata} -> {:ok, metadata}
      {:error, reason} -> {:error, {:metadata_load_failed, reason}}
    end
  end

  defp load_events(session_dir) do
    events_file = Path.join(session_dir, "events.jsonl")

    if File.exists?(events_file) do
      try do
        events =
          File.stream!(events_file)
          |> Stream.map(&String.trim/1)
          |> Stream.reject(&(&1 == ""))
          |> Stream.map(fn line ->
            case Jason.decode(line) do
              {:ok, event} -> event
              {:error, _} -> nil
            end
          end)
          |> Stream.reject(&is_nil/1)
          |> Enum.to_list()
          |> Enum.sort_by(& &1["sequence"])

        {:ok, events}
      rescue
        error ->
          {:error, {:events_load_failed, error}}
      end
    else
      {:ok, []}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp load_snapshots(session_dir, format) do
    snapshots_dir = Path.join(session_dir, "snapshots")

    if File.exists?(snapshots_dir) do
      # Primary: O(1) git-indexed lookup via GitTrees
      snapshots_result =
        case PrismaticCore.GitTrees.list_dir(snapshots_dir) do
          {:ok, entries} -> {:ok, entries}
          {:error, _} -> File.ls(snapshots_dir)
        end

      case snapshots_result do
        {:ok, snapshot_files} ->
          snapshots =
            snapshot_files
            |> Enum.filter(&String.ends_with?(&1, @format_extensions[format]))
            |> Enum.sort()
            |> Enum.map(fn filename ->
              snapshot_file = Path.join(snapshots_dir, filename)

              case read_file(snapshot_file, format) do
                {:ok, snapshot} -> snapshot
                {:error, _} -> nil
              end
            end)
            |> Enum.reject(&is_nil/1)

          {:ok, snapshots}

        {:error, reason} ->
          {:error, {:snapshots_load_failed, reason}}
      end
    else
      {:ok, []}
    end
  end

  defp read_file(file_path, format) do
    case File.read(file_path) do
      {:ok, content} ->
        case format do
          :json ->
            Jason.decode(content)

          # MessagePack support enabled with msgpax dependency
          :msgpack ->
            if Code.ensure_loaded?(Msgpax) do
              Msgpax.unpack(content)
            else
              {:error, :msgpack_not_supported}
            end

          :etf ->
            {:ok, :erlang.binary_to_term(content, [:safe])}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  defp generate_replay_id do
    "replay_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp filter_events(events, nil), do: events

  defp filter_events(events, event_filter) when is_list(event_filter) do
    Enum.filter(events, fn event -> event.type in event_filter end)
  end

  defp apply_events_to_state(initial_state, events) do
    # This is a simplified state reconstruction
    # In a real implementation, this would apply each event to rebuild the actual state
    Enum.reduce(events, initial_state, fn event, state ->
      case event.type do
        :user_message ->
          messages = Map.get(state, :messages, [])
          Map.put(state, :messages, [event.data | messages])

        :llm_response ->
          messages = Map.get(state, :messages, [])
          Map.put(state, :messages, [event.data | messages])

        :ui_event ->
          ui_state = Map.get(state, :ui_state, %{})
          Map.put(state, :ui_state, Map.merge(ui_state, event.data))

        _ ->
          state
      end
    end)
  end

  defp filter_by_types(events, nil), do: events

  defp filter_by_types(events, types) when is_list(types) do
    Enum.filter(events, fn event -> event.type in types end)
  end

  defp filter_by_query(events, ""), do: events

  defp filter_by_query(events, query) when is_binary(query) do
    query_lower = String.downcase(query)

    Enum.filter(events, fn event ->
      event_text = inspect(event.data) |> String.downcase()
      String.contains?(event_text, query_lower)
    end)
  end

  defp apply_limit(events, nil), do: events

  defp apply_limit(events, limit) when is_integer(limit) do
    Enum.take(events, limit)
  end

  defp get_config do
    config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      storage_dir: Keyword.get(config, :storage_dir, @default_storage_dir),
      default_speed: Keyword.get(config, :default_speed, @default_speed),
      max_concurrent_replays:
        Keyword.get(config, :max_concurrent_replays, @max_concurrent_replays),
      event_cache_size: Keyword.get(config, :event_cache_size, @event_cache_size),
      performance_monitoring: Keyword.get(config, :performance_monitoring, true),
      preload_snapshots: Keyword.get(config, :preload_snapshots, true),
      # Always use JSON for compatibility
      format: :json
    }
  end
end
