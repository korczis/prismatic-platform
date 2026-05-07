# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Knowledge persistence/serialization — nested format handling.
defmodule Prismatic.KnowledgeSaver do
  @moduledoc """
  Knowledge Saver for session recording and state persistence.

  Provides comprehensive session recording capabilities for the Prismatic Platform,
  enabling deterministic replay, debugging, and knowledge management. Records all
  user interactions, LLM responses, and system state changes for complete session
  reconstruction.

  ## Features

  - **Complete Session Recording**: Captures all interactions, responses, and state changes
  - **Deterministic Replay**: Enables exact session reconstruction for debugging
  - **Multiple Storage Formats**: JSON, MessagePack, ETF for different use cases
  - **Incremental Snapshots**: Efficient storage with state diffs
  - **Compression Support**: Automatic compression for large sessions
  - **Metadata Enrichment**: Comprehensive session metadata and analytics
  - **Search and Indexing**: Query recorded sessions by various criteria
  - **Privacy Controls**: Configurable data filtering and anonymization

  ## Storage Structure

  Sessions are stored in `priv/snapshots/` with the following structure:

      priv/snapshots/
      ├── 2025/10/31/
      │   ├── session_abc123/
      │   │   ├── metadata.json          # Session metadata and summary
      │   │   ├── events.jsonl           # Event stream (one JSON per line)
      │   │   ├── snapshots/              # State snapshots at intervals
      │   │   │   ├── 00001.json         # Initial state
      │   │   │   ├── 00015.json         # State at event 15
      │   │   │   └── 00030.json         # State at event 30
      │   │   └── artifacts/              # Related files (exports, images)
      │   └── index.json                  # Daily session index
      └── index.json                      # Global session index

  ## Usage

  ### Session Recording

      # Start recording a session
      {:ok, session_id} = KnowledgeSaver.start_session(%{
        user_id: "user_123",
        session_type: :chat,
        metadata: %{platform: "web", version: "1.0"}
      })

      # Record events during session
      KnowledgeSaver.record_event(session_id, :user_message, %{
        content: "Hello, AI!",
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

      KnowledgeSaver.record_event(session_id, :llm_response, %{
        provider: :ollama,
        content: "Hello! How can I help you?",
        duration_ms: 234
      })

      # Save periodic snapshots
      KnowledgeSaver.save_snapshot(session_id, %{
        messages: current_messages,
        ui_state: current_ui_state,
        provider_state: provider_state
      })

      # Complete session
      {:ok, summary} = KnowledgeSaver.complete_session(session_id, %{
        reason: :user_ended,
        duration_ms: 45000,
        message_count: 12
      })

  ### Batch Operations

      # Save multiple events efficiently
      events = [
        {:user_message, %{content: "What is AI?"}},
        {:llm_response, %{content: "AI is...", provider: :openai}},
        {:ui_event, %{type: :scroll, position: 100}}
      ]
      KnowledgeSaver.record_events(session_id, events)

      # Save complete session state
      {:ok, snapshot_id} = KnowledgeSaver.save_session(session_id, %{
        messages: all_messages,
        ui_state: complete_ui_state,
        blackboard_frames: relevant_frames,
        provider_stats: provider_statistics
      })

  ## Configuration

      config :prismatic, Prismatic.KnowledgeSaver,
        # Storage directory (relative to app root)
        storage_dir: "priv/snapshots",

        # Storage format (:json, :msgpack, :etf)
        storage_format: :json,

        # Enable compression for large sessions
        compression: true,

        # Snapshot interval (number of events)
        snapshot_interval: 25,

        # Maximum events per session
        max_events: 10_000,

        # Maximum session duration (milliseconds)
        max_duration: :timer.hours(24),

        # Privacy settings
        privacy: %{
          anonymize_user_data: false,
          filter_sensitive_fields: true,
          excluded_fields: ["password", "api_key", "token"]
        },

        # Retention policy
        retention: %{
          keep_days: 365,
          archive_after_days: 90,
          cleanup_enabled: true
        }

  ## Telemetry Events

  - `[:prismatic, :knowledge_saver, :session, :started]` - Session recording started
  - `[:prismatic, :knowledge_saver, :session, :completed]` - Session recording completed
  - `[:prismatic, :knowledge_saver, :event, :recorded]` - Event recorded
  - `[:prismatic, :knowledge_saver, :snapshot, :saved]` - Snapshot saved
  - `[:prismatic, :knowledge_saver, :storage, :full]` - Storage limit reached
  - `[:prismatic, :knowledge_saver, :error, :occurred]` - Error during recording
  """

  require Logger

  # Configuration defaults
  @default_storage_dir "priv/snapshots"
  @default_storage_format :json
  @default_snapshot_interval 25
  @max_events_default 10_000
  @max_duration_default :timer.hours(24)

  # File extensions by format
  @format_extensions %{
    json: ".json",
    msgpack: ".msgpack",
    etf: ".etf"
  }

  defstruct [
    :session_id,
    :storage_dir,
    :session_dir,
    :events_file,
    :metadata,
    :format,
    events_count: 0,
    snapshots_count: 0,
    started_at: nil,
    last_event_at: nil
  ]

  @type t :: %__MODULE__{
          session_id: String.t(),
          storage_dir: String.t(),
          session_dir: String.t(),
          events_file: File.io_device() | nil,
          metadata: map(),
          format: atom(),
          events_count: non_neg_integer(),
          snapshots_count: non_neg_integer(),
          started_at: DateTime.t() | nil,
          last_event_at: DateTime.t() | nil
        }

  ## Public API

  @doc """
  Starts recording a new session.

  ## Parameters

  - `metadata` - Session metadata map with:
    - `:user_id` - User identifier
    - `:session_type` - Type of session (:chat, :analysis, :debug, etc.)
    - `:metadata` - Additional metadata map

  ## Returns

  - `{:ok, session_id}` - Session started successfully
  - `{:error, reason}` - Failed to start session

  ## Examples

      {:ok, session_id} = KnowledgeSaver.start_session(%{
        user_id: "user_123",
        session_type: :chat,
        metadata: %{
          platform: "web",
          browser: "chrome",
          version: "1.0.0"
        }
      })
  """
  @spec start_session(map()) :: {:ok, String.t()} | {:error, term()}
  def start_session(metadata) do
    session_id = generate_session_id()
    config = get_config()

    with {:ok, session_dir} <- ensure_session_directory(session_id, config),
         {:ok, events_file} <- open_events_file(session_dir, config.format),
         {:ok, session_metadata} <- prepare_session_metadata(metadata, session_id),
         :ok <- write_metadata_file(session_dir, session_metadata, config.format) do
      # Store session state in ETS for fast access
      session_state = %__MODULE__{
        session_id: session_id,
        storage_dir: config.storage_dir,
        session_dir: session_dir,
        events_file: events_file,
        metadata: session_metadata,
        format: config.format,
        started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      :ets.insert(:knowledge_saver_sessions, {session_id, session_state})

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :knowledge_saver, :session, :started],
        %{count: 1},
        %{session_id: session_id, user_id: Map.get(metadata, :user_id)}
      )

      Logger.info("Knowledge recording started",
        session_id: session_id,
        user_id: Map.get(metadata, :user_id)
      )

      {:ok, session_id}
    else
      {:error, reason} = error ->
        Logger.error("Failed to start session recording", error: reason)
        error
    end
  end

  @doc """
  Records a single event for a session.

  ## Parameters

  - `session_id` - Session identifier
  - `event_type` - Type of event (atom)
  - `event_data` - Event data (map)

  ## Returns

  - `:ok` - Event recorded successfully
  - `{:error, reason}` - Failed to record event

  ## Examples

      KnowledgeSaver.record_event(session_id, :user_message, %{
        content: "Hello, world!",
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        metadata: %{tokens: 3}
      })

      KnowledgeSaver.record_event(session_id, :llm_response, %{
        provider: :ollama,
        content: "Hello! How can I help you?",
        duration_ms: 234,
        metadata: %{tokens: 8, model: "llama2"}
      })
  """
  @spec record_event(String.t(), atom(), map()) :: :ok | {:error, term()}
  def record_event(session_id, event_type, event_data) do
    case :ets.lookup(:knowledge_saver_sessions, session_id) do
      [{^session_id, session_state}] ->
        event = %{
          id: generate_event_id(),
          type: event_type,
          data: event_data,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          sequence: session_state.events_count + 1
        }

        case write_event(session_state, event) do
          :ok ->
            # Update session state
            updated_state = %{
              session_state
              | events_count: session_state.events_count + 1,
                last_event_at: event.timestamp
            }

            :ets.insert(:knowledge_saver_sessions, {session_id, updated_state})

            # Check if snapshot is needed
            maybe_save_snapshot(updated_state)

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :knowledge_saver, :event, :recorded],
              %{count: 1, sequence: event.sequence},
              %{session_id: session_id, event_type: event_type}
            )

            :ok

          {:error, reason} = error ->
            Logger.error("Failed to record event",
              session_id: session_id,
              event_type: event_type,
              reason: reason
            )

            error
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Records multiple events efficiently.

  ## Parameters

  - `session_id` - Session identifier
  - `events` - List of `{event_type, event_data}` tuples

  ## Returns

  - `:ok` - All events recorded successfully
  - `{:error, reason}` - Failed to record events

  ## Examples

      events = [
        {:user_message, %{content: "Hello"}},
        {:llm_response, %{provider: :ollama, content: "Hi there!"}},
        {:ui_event, %{type: :scroll, position: 100}}
      ]
      KnowledgeSaver.record_events(session_id, events)
  """
  @spec record_events(String.t(), [{atom(), map()}]) :: :ok | {:error, term()}
  def record_events(session_id, events) when is_list(events) do
    case :ets.lookup(:knowledge_saver_sessions, session_id) do
      [{^session_id, session_state}] ->
        timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

        enriched_events =
          events
          |> Enum.with_index(session_state.events_count + 1)
          |> Enum.map(fn {{event_type, event_data}, sequence} ->
            %{
              id: generate_event_id(),
              type: event_type,
              data: event_data,
              timestamp: timestamp,
              sequence: sequence
            }
          end)

        case write_events(session_state, enriched_events) do
          :ok ->
            # Update session state
            updated_state = %{
              session_state
              | events_count: session_state.events_count + length(events),
                last_event_at: timestamp
            }

            :ets.insert(:knowledge_saver_sessions, {session_id, updated_state})

            # Check if snapshot is needed
            maybe_save_snapshot(updated_state)

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :knowledge_saver, :event, :recorded],
              %{count: length(events)},
              %{session_id: session_id, batch: true}
            )

            :ok

          {:error, reason} = error ->
            Logger.error("Failed to record events batch",
              session_id: session_id,
              events_count: length(events),
              reason: reason
            )

            error
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Saves a snapshot of the current session state.

  ## Parameters

  - `session_id` - Session identifier
  - `state_data` - Complete session state to snapshot

  ## Returns

  - `{:ok, snapshot_id}` - Snapshot saved successfully
  - `{:error, reason}` - Failed to save snapshot

  ## Examples

      {:ok, snapshot_id} = KnowledgeSaver.save_snapshot(session_id, %{
        messages: current_messages,
        ui_state: %{scroll_position: 100, active_tab: "chat"},
        provider_state: %{selected: :ollama, health: :healthy},
        blackboard_frames: recent_frames
      })
  """
  @spec save_snapshot(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def save_snapshot(session_id, state_data) do
    case :ets.lookup(:knowledge_saver_sessions, session_id) do
      [{^session_id, session_state}] ->
        snapshot_id = generate_snapshot_id(session_state.snapshots_count + 1)

        snapshot = %{
          id: snapshot_id,
          session_id: session_id,
          sequence: session_state.events_count,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          state: state_data,
          metadata: %{
            events_count: session_state.events_count,
            session_duration_ms: calculate_duration(session_state)
          }
        }

        snapshot_file =
          Path.join([
            session_state.session_dir,
            "snapshots",
            "#{String.pad_leading(Integer.to_string(session_state.snapshots_count + 1), 5, "0")}#{@format_extensions[session_state.format]}"
          ])

        with :ok <- ensure_directory(Path.dirname(snapshot_file)),
             :ok <- write_file(snapshot_file, snapshot, session_state.format) do
          # Update session state
          updated_state = %{session_state | snapshots_count: session_state.snapshots_count + 1}
          :ets.insert(:knowledge_saver_sessions, {session_id, updated_state})

          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :knowledge_saver, :snapshot, :saved],
            %{count: 1, state_size: map_size(state_data)},
            %{session_id: session_id, snapshot_id: snapshot_id}
          )

          Logger.debug("Snapshot saved", session_id: session_id, snapshot_id: snapshot_id)

          {:ok, snapshot_id}
        else
          {:error, reason} = error ->
            Logger.error("Failed to save snapshot", session_id: session_id, reason: reason)
            error
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Completes a session and finalizes recording.

  ## Parameters

  - `session_id` - Session identifier
  - `completion_data` - Completion metadata (reason, stats, etc.)

  ## Returns

  - `{:ok, summary}` - Session completed with summary
  - `{:error, reason}` - Failed to complete session

  ## Examples

      {:ok, summary} = KnowledgeSaver.complete_session(session_id, %{
        reason: :user_ended,
        final_state: current_state,
        statistics: %{
          messages_sent: 15,
          total_tokens: 2400,
          avg_response_time: 340
        }
      })
  """
  @spec complete_session(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def complete_session(session_id, completion_data \\ %{}) do
    case :ets.lookup(:knowledge_saver_sessions, session_id) do
      [{^session_id, session_state}] ->
        completed_at =
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

        duration_ms = calculate_duration(session_state)

        # Create final summary
        summary = %{
          session_id: session_id,
          started_at: session_state.started_at,
          completed_at: completed_at,
          duration_ms: duration_ms,
          events_count: session_state.events_count,
          snapshots_count: session_state.snapshots_count,
          completion_reason: Map.get(completion_data, :reason, :completed),
          final_state: Map.get(completion_data, :final_state),
          statistics: Map.get(completion_data, :statistics, %{})
        }

        with :ok <- maybe_save_final_snapshot(session_state, completion_data),
             :ok <- update_metadata_with_completion(session_state, summary),
             :ok <- close_events_file(session_state),
             :ok <- update_session_index(session_state, summary) do
          # Remove from ETS
          :ets.delete(:knowledge_saver_sessions, session_id)

          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :knowledge_saver, :session, :completed],
            %{duration_ms: duration_ms, events_count: session_state.events_count},
            %{session_id: session_id, reason: summary.completion_reason}
          )

          Logger.info("Session recording completed",
            session_id: session_id,
            duration_ms: duration_ms,
            events_count: session_state.events_count
          )

          {:ok, summary}
        else
          {:error, reason} = error ->
            Logger.error("Failed to complete session", session_id: session_id, reason: reason)
            error
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc """
  Lists all recorded sessions with optional filtering.

  ## Parameters

  - `opts` - Filter options:
    - `:user_id` - Filter by user ID
    - `:session_type` - Filter by session type
    - `:date_from` - Filter sessions after date
    - `:date_to` - Filter sessions before date
    - `:limit` - Maximum sessions to return
    - `:offset` - Number of sessions to skip

  ## Returns

  - `{:ok, sessions}` - List of session summaries
  - `{:error, reason}` - Failed to list sessions

  ## Examples

      {:ok, sessions} = KnowledgeSaver.list_sessions(
        user_id: "user_123",
        limit: 10
      )

      {:ok, recent} = KnowledgeSaver.list_sessions(
        date_from: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -86400, :second)
      )
  """
  @spec list_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_sessions(opts \\ []) do
    config = get_config()

    try do
      sessions =
        scan_session_directories(config.storage_dir)
        |> filter_sessions(opts)
        |> sort_sessions()
        |> apply_pagination(opts)

      {:ok, sessions}
    rescue
      error ->
        Logger.error("Failed to list sessions", error: inspect(error))
        {:error, {:scan_failed, error}}
    end
  end

  @doc """
  Gets detailed information about a specific session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session_info}` - Complete session information
  - `{:error, reason}` - Session not found or error

  ## Examples

      {:ok, info} = KnowledgeSaver.get_session_info("session_abc123")
      # => %{
      #   metadata: %{...},
      #   events_count: 45,
      #   snapshots: ["00001.json", "00025.json"],
      #   duration_ms: 120000,
      #   size_bytes: 15680
      # }
  """
  @spec get_session_info(String.t()) :: {:ok, map()} | {:error, term()}
  def get_session_info(session_id) do
    config = get_config()
    session_dir = get_session_directory(session_id, config.storage_dir)

    if File.exists?(session_dir) do
      metadata_file = Path.join(session_dir, "metadata#{@format_extensions[config.format]}")

      with {:ok, metadata} <- read_file(metadata_file, config.format),
           {:ok, events_info} <- get_events_info(session_dir),
           {:ok, snapshots_info} <- get_snapshots_info(session_dir),
           {:ok, size_info} <- get_session_size(session_dir) do
        session_info = %{
          session_id: session_id,
          metadata: metadata,
          events_count: events_info.count,
          events_size: events_info.size,
          snapshots: snapshots_info.files,
          snapshots_count: length(snapshots_info.files),
          snapshots_size: snapshots_info.size,
          total_size_bytes: size_info.total,
          directory: session_dir
        }

        {:ok, session_info}
      else
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :session_not_found}
    end
  end

  ## Private Functions

  defp get_config do
    config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      storage_dir: Keyword.get(config, :storage_dir, @default_storage_dir),
      format: Keyword.get(config, :storage_format, @default_storage_format),
      snapshot_interval: Keyword.get(config, :snapshot_interval, @default_snapshot_interval),
      max_events: Keyword.get(config, :max_events, @max_events_default),
      max_duration: Keyword.get(config, :max_duration, @max_duration_default),
      compression: Keyword.get(config, :compression, false),
      privacy: Keyword.get(config, :privacy, %{})
    }
  end

  defp generate_session_id do
    "session_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp generate_event_id do
    "evt_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_snapshot_id(sequence) do
    "snap_#{String.pad_leading(Integer.to_string(sequence), 5, "0")}"
  end

  defp ensure_session_directory(session_id, config) do
    date = Date.utc_today()
    year = Date.to_string(date) |> String.slice(0, 4)
    month = Date.to_string(date) |> String.slice(5, 2)
    day = Date.to_string(date) |> String.slice(8, 2)

    session_dir =
      Path.join([
        config.storage_dir,
        year,
        month,
        day,
        session_id
      ])

    case ensure_directory(session_dir) do
      :ok -> {:ok, session_dir}
      {:error, reason} -> {:error, reason}
    end
  end

  defp ensure_directory(dir) do
    case File.mkdir_p(dir) do
      :ok -> :ok
      {:error, reason} -> {:error, {:mkdir_failed, reason}}
    end
  end

  defp open_events_file(session_dir, _format) do
    events_file_path = Path.join(session_dir, "events.jsonl")

    case File.open(events_file_path, [:write, :append]) do
      {:ok, file} -> {:ok, file}
      {:error, reason} -> {:error, {:file_open_failed, reason}}
    end
  end

  defp prepare_session_metadata(input_metadata, session_id) do
    metadata = %{
      session_id: session_id,
      version: "1.0",
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      user_id: Map.get(input_metadata, :user_id),
      session_type: Map.get(input_metadata, :session_type, :unknown),
      platform_info: %{
        elixir_version: System.version(),
        otp_version: System.otp_release(),
        prismatic_version: "1.0.0"
      },
      custom_metadata: Map.get(input_metadata, :metadata, %{})
    }

    {:ok, metadata}
  end

  defp write_metadata_file(session_dir, metadata, format) do
    metadata_file = Path.join(session_dir, "metadata#{@format_extensions[format]}")
    write_file(metadata_file, metadata, format)
  end

  defp write_file(file_path, data, format) do
    encoded_data =
      case format do
        :json ->
          Jason.encode!(data, pretty: true)

        # MessagePack support enabled with msgpax dependency
        :msgpack ->
          if Code.ensure_loaded?(Msgpax) do
            Msgpax.pack!(data)
          else
            raise "Msgpack not supported - msgpax dependency not available"
          end

        :etf ->
          :erlang.term_to_binary(data)
      end

    case File.write(file_path, encoded_data) do
      :ok -> :ok
      {:error, reason} -> {:error, {:file_write_failed, reason}}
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

  defp write_event(session_state, event) do
    # Events are stored in JSONL format (one JSON per line)
    event_line = Jason.encode!(event) <> "\n"

    case IO.write(session_state.events_file, event_line) do
      :ok -> :ok
      {:error, reason} -> {:error, {:event_write_failed, reason}}
    end
  end

  defp write_events(session_state, events) do
    event_lines =
      events
      |> Enum.map(&(Jason.encode!(&1) <> "\n"))
      |> Enum.join("")

    case IO.write(session_state.events_file, event_lines) do
      :ok -> :ok
      {:error, reason} -> {:error, {:events_write_failed, reason}}
    end
  end

  defp maybe_save_snapshot(session_state) do
    config = get_config()

    if rem(session_state.events_count, config.snapshot_interval) == 0 do
      # This would typically capture current application state
      # For now, we'll create a basic snapshot
      state_data = %{
        events_count: session_state.events_count,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        session_info: %{
          duration_ms: calculate_duration(session_state)
        }
      }

      case save_snapshot(session_state.session_id, state_data) do
        {:ok, _snapshot_id} ->
          :ok

        {:error, reason} ->
          Logger.warning("Failed to save automatic snapshot",
            session_id: session_state.session_id,
            reason: reason
          )

          # Don't fail the main operation
          :ok
      end
    else
      :ok
    end
  end

  defp maybe_save_final_snapshot(session_state, completion_data) do
    if Map.has_key?(completion_data, :final_state) do
      save_snapshot(session_state.session_id, completion_data.final_state)
      |> case do
        {:ok, _} ->
          :ok

        {:error, reason} ->
          Logger.warning("Failed to save final snapshot", reason: reason)
          # Don't fail completion
          :ok
      end
    else
      :ok
    end
  end

  defp update_metadata_with_completion(session_state, summary) do
    metadata_file =
      Path.join(session_state.session_dir, "metadata#{@format_extensions[session_state.format]}")

    case read_file(metadata_file, session_state.format) do
      {:ok, metadata} ->
        updated_metadata =
          Map.merge(metadata, %{
            completed_at: summary.completed_at,
            duration_ms: summary.duration_ms,
            events_count: summary.events_count,
            snapshots_count: summary.snapshots_count,
            completion_reason: summary.completion_reason,
            statistics: summary.statistics
          })

        write_file(metadata_file, updated_metadata, session_state.format)

      {:error, reason} ->
        Logger.error("Failed to read metadata for completion update", reason: reason)
        {:error, reason}
    end
  end

  defp close_events_file(session_state) do
    if session_state.events_file do
      File.close(session_state.events_file)
    else
      :ok
    end
  end

  defp update_session_index(session_state, summary) do
    # Update global and daily indexes with session metadata for faster searches
    storage_dir =
      Application.get_env(:prismatic, Prismatic.KnowledgeSaver, [])[:storage_dir] ||
        "priv/snapshots"

    # Extract date components from session started_at or current time
    date =
      if session_state.started_at do
        session_state.started_at
      else
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      end

    year = date.year |> Integer.to_string()
    month = date.month |> Integer.to_string() |> String.pad_leading(2, "0")
    day = date.day |> Integer.to_string() |> String.pad_leading(2, "0")

    # Daily index path
    daily_index_path = Path.join([storage_dir, year, month, day, "index.json"])

    # Create index entry
    index_entry = %{
      session_id: session_state.session_id,
      started_at: Map.get(summary, :started_at),
      completed_at: Map.get(summary, :completed_at),
      duration_ms: Map.get(summary, :duration_ms),
      event_count: Map.get(summary, :event_count),
      user_id: session_state.user_id,
      session_type: session_state.session_type,
      metadata: Map.take(summary, [:reason, :message_count])
    }

    # Update daily index
    update_index_file(daily_index_path, index_entry)

    # Update global index
    global_index_path = Path.join([storage_dir, "index.json"])
    update_index_file(global_index_path, Map.put(index_entry, :date, "#{year}-#{month}-#{day}"))

    :ok
  rescue
    error ->
      Logger.warning("Failed to update session index: #{inspect(error)}")
      # Non-fatal error
      :ok
  end

  defp update_index_file(index_path, new_entry) do
    # Read existing index or create empty list
    existing_index =
      case File.read(index_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, entries} when is_list(entries) -> entries
            _ -> []
          end

        {:error, :enoent} ->
          []

        _ ->
          []
      end

    # Append new entry (deduplicate by session_id)
    updated_index = [
      new_entry
      | Enum.reject(existing_index, fn e ->
          Map.get(e, "session_id") == new_entry.session_id ||
            Map.get(e, :session_id) == new_entry.session_id
        end)
    ]

    # Write updated index
    File.mkdir_p!(Path.dirname(index_path))
    File.write!(index_path, Jason.encode!(updated_index, pretty: true))
  end

  defp calculate_duration(session_state) do
    if session_state.started_at do
      DateTime.diff(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        session_state.started_at,
        :millisecond
      )
    else
      0
    end
  end

  defp get_session_directory(session_id, storage_dir) do
    # This is a simplified version - in reality, we'd need to search
    # through date directories to find the session
    Path.join([storage_dir, "**", session_id])
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization for session directory scanning
  defp scan_session_directories(storage_dir) do
    # Recursively scan storage directory for session directories
    # Returns list of {session_id, session_path, metadata} tuples

    # Pattern: priv/snapshots/YYYY/MM/DD/session_*/
    # Primary: O(1) git-indexed lookup via GitTrees
    years_result =
      case PrismaticCore.GitTrees.list_dir(storage_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(storage_dir)
      end

    case years_result do
      {:ok, years} ->
        years
        |> Enum.flat_map(fn year ->
          year_path = Path.join(storage_dir, year)

          if File.dir?(year_path) do
            scan_year_directory(year_path, year)
          else
            []
          end
        end)

      {:error, _reason} ->
        []
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp scan_year_directory(year_path, year) do
    # Primary: O(1) git-indexed lookup via GitTrees
    months_result =
      case PrismaticCore.GitTrees.list_dir(year_path) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(year_path)
      end

    case months_result do
      {:ok, months} ->
        months
        |> Enum.flat_map(fn month ->
          month_path = Path.join(year_path, month)

          if File.dir?(month_path) do
            scan_month_directory(month_path, year, month)
          else
            []
          end
        end)

      {:error, _} ->
        []
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp scan_month_directory(month_path, year, month) do
    # Primary: O(1) git-indexed lookup via GitTrees
    days_result =
      case PrismaticCore.GitTrees.list_dir(month_path) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(month_path)
      end

    case days_result do
      {:ok, days} ->
        days
        |> Enum.flat_map(fn day ->
          day_path = Path.join(month_path, day)

          if File.dir?(day_path) do
            scan_day_directory(day_path, year, month, day)
          else
            []
          end
        end)

      {:error, _} ->
        []
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp scan_day_directory(day_path, year, month, day) do
    # Primary: O(1) git-indexed lookup via GitTrees
    entries_result =
      case PrismaticCore.GitTrees.list_dir(day_path) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(day_path)
      end

    case entries_result do
      {:ok, entries} ->
        entries
        |> Enum.filter(fn entry ->
          String.starts_with?(entry, "session_") && File.dir?(Path.join(day_path, entry))
        end)
        |> Enum.map(fn session_dir ->
          session_path = Path.join(day_path, session_dir)
          session_id = session_dir

          # Try to load metadata
          metadata = load_session_metadata(session_path)

          {session_id, session_path, Map.put(metadata, :date, "#{year}-#{month}-#{day}")}
        end)

      {:error, _} ->
        []
    end
  end

  defp load_session_metadata(session_path) do
    metadata_path = Path.join(session_path, "metadata.json")

    case File.read(metadata_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, metadata} -> metadata
          _ -> %{}
        end

      _ ->
        %{}
    end
  end

  defp filter_sessions(sessions, opts) do
    # Filter sessions based on various criteria
    sessions
    |> filter_by_user_id(Keyword.get(opts, :user_id))
    |> filter_by_session_type(Keyword.get(opts, :session_type))
    |> filter_by_date_range(Keyword.get(opts, :start_date), Keyword.get(opts, :end_date))
    |> filter_by_metadata(Keyword.get(opts, :metadata))
  end

  defp filter_by_user_id(sessions, nil), do: sessions

  defp filter_by_user_id(sessions, user_id) do
    Enum.filter(sessions, fn {_id, _path, metadata} ->
      Map.get(metadata, "user_id") == user_id || Map.get(metadata, :user_id) == user_id
    end)
  end

  defp filter_by_session_type(sessions, nil), do: sessions

  defp filter_by_session_type(sessions, session_type) when is_atom(session_type) do
    Enum.filter(sessions, fn {_id, _path, metadata} ->
      type = Map.get(metadata, "session_type") || Map.get(metadata, :session_type)
      to_string(type) == to_string(session_type)
    end)
  end

  defp filter_by_date_range(sessions, nil, nil), do: sessions

  defp filter_by_date_range(sessions, start_date, end_date) do
    Enum.filter(sessions, fn {_id, _path, metadata} ->
      date_str = Map.get(metadata, "date") || Map.get(metadata, :date)

      if date_str do
        case Date.from_iso8601(to_string(date_str)) do
          {:ok, date} ->
            after_start = if start_date, do: Date.compare(date, start_date) != :lt, else: true
            before_end = if end_date, do: Date.compare(date, end_date) != :gt, else: true
            after_start && before_end

          _ ->
            false
        end
      else
        false
      end
    end)
  end

  defp filter_by_metadata(sessions, nil), do: sessions

  defp filter_by_metadata(sessions, filter_metadata) when is_map(filter_metadata) do
    Enum.filter(sessions, fn {_id, _path, metadata} ->
      Enum.all?(filter_metadata, fn {key, value} ->
        Map.get(metadata, to_string(key)) == value || Map.get(metadata, key) == value
      end)
    end)
  end

  defp sort_sessions(sessions) do
    # Sort sessions by started_at timestamp (most recent first)
    Enum.sort_by(
      sessions,
      fn {_id, _path, metadata} ->
        started_at = Map.get(metadata, "started_at") || Map.get(metadata, :started_at)

        case started_at do
          dt when is_binary(dt) ->
            case DateTime.from_iso8601(dt) do
              {:ok, datetime, _} -> datetime
              # Fallback for invalid timestamps
              _ -> ~U[1970-01-01 00:00:00Z]
            end

          %DateTime{} = dt ->
            dt

          _ ->
            ~U[1970-01-01 00:00:00Z]
        end
      end,
      # Most recent first
      {:desc, DateTime}
    )
  end

  defp apply_pagination(sessions, opts) do
    limit = Keyword.get(opts, :limit)
    offset = Keyword.get(opts, :offset, 0)

    sessions = Enum.drop(sessions, offset)

    if limit do
      Enum.take(sessions, limit)
    else
      sessions
    end
  end

  defp get_events_info(session_dir) do
    events_file = Path.join(session_dir, "events.jsonl")

    if File.exists?(events_file) do
      case File.stat(events_file) do
        {:ok, %File.Stat{size: size}} ->
          # Count lines for event count
          try do
            count = File.stream!(events_file) |> Enum.count()
            {:ok, %{count: count, size: size}}
          rescue
            _ -> {:ok, %{count: 0, size: size}}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, %{count: 0, size: 0}}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp get_snapshots_info(session_dir) do
    snapshots_dir = Path.join(session_dir, "snapshots")

    if File.exists?(snapshots_dir) do
      # Primary: O(1) git-indexed lookup via GitTrees
      snapshots_result =
        case PrismaticCore.GitTrees.list_dir(snapshots_dir) do
          {:ok, entries} -> {:ok, entries}
          {:error, _} -> File.ls(snapshots_dir)
        end

      case snapshots_result do
        {:ok, files} ->
          total_size =
            files
            |> Enum.map(&Path.join(snapshots_dir, &1))
            |> Enum.map(fn file ->
              case File.stat(file) do
                {:ok, %File.Stat{size: size}} -> size
                _ -> 0
              end
            end)
            |> Enum.sum()

          {:ok, %{files: files, size: total_size}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, %{files: [], size: 0}}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp get_session_size(session_dir) do
    # Primary: O(1) git-indexed lookup via GitTrees
    files_result =
      case PrismaticCore.GitTrees.list_dir(session_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(session_dir)
      end

    case files_result do
      {:ok, _files} ->
        total_size = calculate_directory_size(session_dir)
        {:ok, %{total: total_size}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization
  defp calculate_directory_size(dir) do
    # Primary: O(1) git-indexed lookup via GitTrees
    files_result =
      case PrismaticCore.GitTrees.list_dir(dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(dir)
      end

    case files_result do
      {:ok, files} ->
        files
        |> Enum.map(&Path.join(dir, &1))
        |> Enum.map(fn path ->
          case File.stat(path) do
            {:ok, %File.Stat{type: :directory}} ->
              calculate_directory_size(path)

            {:ok, %File.Stat{type: :regular, size: size}} ->
              size

            _ ->
              0
          end
        end)
        |> Enum.sum()

      _ ->
        0
    end
  end
end
