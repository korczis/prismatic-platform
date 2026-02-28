defmodule PrismaticBlackboard.Persistence do
  @moduledoc """
  Persistent Storage Adapter for Blackboard System.

  Provides durable storage capabilities for the blackboard's in-memory state,
  enabling state recovery after restarts and maintaining an append-only log
  for complete audit trails.

  ## Storage Formats

  - **Snapshots**: Full state captures using `:erlang.term_to_binary/2` with
    compression for efficient disk usage
  - **Append-Only Log (AOL)**: Sequential operation log for point-in-time
    recovery and complete audit trails
  - **Log Compaction**: Periodic reduction of log size by consolidating
    operations into snapshots

  ## Architecture

      ┌──────────────────────────────────────────┐
      │           Blackboard (ETS)                │
      │    Hot | Warm | Cold | Pattern | Stats    │
      └────────┬──────────────────┬───────────────┘
               │                  │
      ┌────────▼──────┐   ┌──────▼──────────┐
      │  Snapshots    │   │  Append-Only    │
      │  (Binary)     │   │  Log (AOL)      │
      │  .snapshot    │   │  .aol           │
      └───────────────┘   └─────────────────┘

  ## Usage

      # Save a snapshot
      :ok = Persistence.save_snapshot(blackboard, "/path/to/snapshot")

      # Load from snapshot
      {:ok, frames} = Persistence.load_snapshot("/path/to/snapshot")

      # Append operation to log
      :ok = Persistence.append_log("/path/to/log", {:put, frame})

      # Replay log to reconstruct state
      {:ok, operations} = Persistence.replay_log("/path/to/log")

      # Compact log into snapshot
      :ok = Persistence.compact_log("/path/to/log")

  ## Configuration

      config :prismatic_blackboard, :persistence,
        snapshot_dir: "/var/lib/prismatic/blackboard/snapshots",
        log_dir: "/var/lib/prismatic/blackboard/logs",
        compression_level: 6,
        max_log_size_bytes: 100_000_000,
        auto_compact_threshold: 10_000
  """

  require Logger

  alias PrismaticBlackboard.{Memory, Telemetry}

  @type snapshot_path :: String.t()
  @type log_path :: String.t()
  @type operation :: {:put, map()} | {:delete, String.t()} | {:clear, atom()}
  @type log_entry :: %{
          operation: operation(),
          timestamp: DateTime.t(),
          sequence: non_neg_integer()
        }

  @default_compression_level 6
  @snapshot_magic_bytes <<0x50, 0x42, 0x53, 0x4E>>
  @snapshot_version 1
  # Reserved for WAL format (not yet implemented):
  # @log_magic_bytes <<0x50, 0x42, 0x4C, 0x47>>
  # @log_version 1

  # Snapshot Operations

  @doc """
  Save a complete snapshot of the blackboard state to disk.

  Captures all frames from hot, warm, and cold memory tiers and serializes
  them using `:erlang.term_to_binary/2` with configurable compression.

  ## Parameters

  - `blackboard` - The blackboard PID or name to snapshot
  - `path` - File path where the snapshot will be saved

  ## Options

  - `:compression` - Compression level 0-9 (default: 6)
  - `:include_tiers` - List of tiers to include (default: [:hot, :warm, :cold])

  ## Returns

  - `:ok` - Snapshot saved successfully
  - `{:error, reason}` - Failed to save snapshot

  ## Examples

      :ok = Persistence.save_snapshot(:my_blackboard, "/tmp/blackboard.snapshot")
  """
  @spec save_snapshot(GenServer.server(), snapshot_path(), keyword()) :: :ok | {:error, term()}
  def save_snapshot(blackboard, path, opts \\ []) do
    compression = Keyword.get(opts, :compression, @default_compression_level)
    include_tiers = Keyword.get(opts, :include_tiers, [:hot, :warm, :cold])

    start_time = System.monotonic_time(:microsecond)

    try do
      # Collect frames from specified tiers
      tables = Memory.get_tables(blackboard)

      frames =
        include_tiers
        |> Enum.flat_map(fn tier ->
          table = Map.get(tables, tier)

          if table do
            :ets.tab2list(table)
            |> Enum.map(fn {_id, frame} -> frame end)
          else
            []
          end
        end)

      # Build snapshot structure
      snapshot = %{
        version: @snapshot_version,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        node: node(),
        tiers: include_tiers,
        frame_count: length(frames),
        frames: frames,
        stats: Memory.get_statistics(blackboard)
      }

      # Serialize with compression
      binary = :erlang.term_to_binary(snapshot, [:compressed, {:compressed, compression}])

      # Write with magic bytes header for validation
      content = <<@snapshot_magic_bytes::binary, @snapshot_version::8, binary::binary>>

      # Ensure directory exists
      path |> Path.dirname() |> File.mkdir_p!()

      case File.write(path, content) do
        :ok ->
          duration = System.monotonic_time(:microsecond) - start_time

          Telemetry.execute(
            [:blackboard, :persistence, :snapshot_saved],
            %{duration_us: duration, frame_count: length(frames), bytes: byte_size(content)},
            %{path: path}
          )

          Logger.info("Blackboard snapshot saved",
            path: path,
            frames: length(frames),
            bytes: byte_size(content),
            duration_us: duration
          )

          :ok

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    rescue
      e ->
        {:error, {:snapshot_failed, Exception.message(e)}}
    end
  end

  @doc """
  Load a blackboard state snapshot from disk.

  Reads and deserializes a previously saved snapshot, returning the
  stored frames for reinsertion into a blackboard instance.

  ## Parameters

  - `path` - File path to the snapshot

  ## Returns

  - `{:ok, snapshot}` - Snapshot loaded successfully with metadata and frames
  - `{:error, reason}` - Failed to load snapshot

  ## Examples

      {:ok, snapshot} = Persistence.load_snapshot("/tmp/blackboard.snapshot")
      # snapshot.frames contains the list of frames
      # snapshot.frame_count, snapshot.created_at, etc.
  """
  @spec load_snapshot(snapshot_path()) :: {:ok, map()} | {:error, term()}
  def load_snapshot(path) do
    start_time = System.monotonic_time(:microsecond)

    with {:ok, content} <- File.read(path),
         {:ok, snapshot} <- decode_snapshot(content) do
      duration = System.monotonic_time(:microsecond) - start_time

      Telemetry.execute(
        [:blackboard, :persistence, :snapshot_loaded],
        %{duration_us: duration, frame_count: snapshot.frame_count},
        %{path: path}
      )

      Logger.info("Blackboard snapshot loaded",
        path: path,
        frames: snapshot.frame_count,
        created_at: snapshot.created_at,
        duration_us: duration
      )

      {:ok, snapshot}
    else
      {:error, :enoent} ->
        {:error, :file_not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Restore a snapshot directly into a blackboard instance.

  Loads the snapshot and inserts all frames into the target blackboard.

  ## Parameters

  - `blackboard` - Target blackboard PID or name
  - `path` - Path to the snapshot file

  ## Options

  - `:clear_first` - Whether to clear existing data before restoring (default: true)

  ## Returns

  - `{:ok, restored_count}` - Number of frames restored
  - `{:error, reason}` - Restore failed
  """
  @spec restore_snapshot(GenServer.server(), snapshot_path(), keyword()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def restore_snapshot(blackboard, path, opts \\ []) do
    clear_first = Keyword.get(opts, :clear_first, true)

    with {:ok, snapshot} <- load_snapshot(path) do
      if clear_first do
        Memory.clear_all(blackboard)
      end

      restored =
        snapshot.frames
        |> Enum.reduce(0, fn frame, count ->
          case Memory.put(blackboard, frame) do
            :ok -> count + 1
            _ -> count
          end
        end)

      Logger.info("Blackboard snapshot restored",
        path: path,
        restored: restored,
        total: snapshot.frame_count
      )

      {:ok, restored}
    end
  end

  # Append-Only Log Operations

  @doc """
  Append an operation to the append-only log.

  Records a blackboard operation (put, delete, clear) with timestamp
  and sequence number for ordered replay.

  ## Parameters

  - `path` - Path to the log file
  - `operation` - The operation to log

  ## Returns

  - `:ok` - Operation logged successfully
  - `{:error, reason}` - Failed to write log entry

  ## Examples

      frame = %{id: "frame-1", type: :task, data: %{}, created_at: DateTime.utc_now()}
      :ok = Persistence.append_log("/tmp/blackboard.aol", {:put, frame})
      :ok = Persistence.append_log("/tmp/blackboard.aol", {:delete, "frame-1"})
  """
  @spec append_log(log_path(), operation()) :: :ok | {:error, term()}
  def append_log(path, operation) do
    entry = %{
      operation: operation,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      sequence: System.unique_integer([:positive, :monotonic])
    }

    binary = :erlang.term_to_binary(entry)
    entry_size = byte_size(binary)

    # Format: [size:32][entry_binary]
    log_line = <<entry_size::32, binary::binary>>

    # Ensure directory exists on first write
    path |> Path.dirname() |> File.mkdir_p!()

    case File.open(path, [:append, :binary]) do
      {:ok, file} ->
        result =
          case IO.binwrite(file, log_line) do
            :ok -> :ok
            {:error, reason} -> {:error, {:write_failed, reason}}
          end

        File.close(file)
        result

      {:error, reason} ->
        {:error, {:open_failed, reason}}
    end
  rescue
    e ->
      {:error, {:append_failed, Exception.message(e)}}
  end

  @doc """
  Replay the append-only log to reconstruct state.

  Reads all entries from the log file in order and returns them
  as a list of operations that can be applied to a blackboard instance.

  ## Parameters

  - `path` - Path to the log file

  ## Options

  - `:since` - Only replay entries after this datetime
  - `:limit` - Maximum number of entries to replay

  ## Returns

  - `{:ok, entries}` - List of log entries in chronological order
  - `{:error, reason}` - Failed to read log

  ## Examples

      {:ok, entries} = Persistence.replay_log("/tmp/blackboard.aol")
      Enum.each(entries, fn entry ->
        apply_operation(blackboard, entry.operation)
      end)
  """
  @spec replay_log(log_path(), keyword()) :: {:ok, [log_entry()]} | {:error, term()}
  def replay_log(path, opts \\ []) do
    since = Keyword.get(opts, :since)
    limit = Keyword.get(opts, :limit)

    start_time = System.monotonic_time(:microsecond)

    case File.read(path) do
      {:ok, content} ->
        entries =
          decode_log_entries(content, [])
          |> Enum.reverse()
          |> maybe_filter_since(since)
          |> maybe_apply_limit(limit)

        duration = System.monotonic_time(:microsecond) - start_time

        Telemetry.execute(
          [:blackboard, :persistence, :log_replayed],
          %{duration_us: duration, entry_count: length(entries)},
          %{path: path}
        )

        Logger.info("Blackboard log replayed",
          path: path,
          entries: length(entries),
          duration_us: duration
        )

        {:ok, entries}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  end

  @doc """
  Replay log entries directly into a blackboard instance.

  Reads the log and applies all operations to the target blackboard.

  ## Parameters

  - `blackboard` - Target blackboard PID or name
  - `path` - Path to the log file

  ## Returns

  - `{:ok, applied_count}` - Number of operations applied
  - `{:error, reason}` - Replay failed
  """
  @spec replay_log_into(GenServer.server(), log_path(), keyword()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def replay_log_into(blackboard, path, opts \\ []) do
    with {:ok, entries} <- replay_log(path, opts) do
      applied =
        entries
        |> Enum.reduce(0, fn entry, count ->
          case apply_operation(blackboard, entry.operation) do
            :ok -> count + 1
            _ -> count
          end
        end)

      {:ok, applied}
    end
  end

  @doc """
  Compact the append-only log by consolidating operations.

  Reads the entire log, resolves all operations to their final state
  (applying puts, deletes, and clears in order), and writes a new
  compacted log containing only the final state operations.

  This reduces log file size significantly by eliminating superseded
  operations (e.g., multiple updates to the same frame are reduced
  to a single put with the latest value).

  ## Parameters

  - `path` - Path to the log file to compact

  ## Options

  - `:backup` - Whether to keep a backup of the original log (default: true)

  ## Returns

  - `:ok` - Log compacted successfully
  - `{:error, reason}` - Compaction failed

  ## Examples

      :ok = Persistence.compact_log("/tmp/blackboard.aol")
  """
  @spec compact_log(log_path(), keyword()) :: :ok | {:error, term()}
  def compact_log(path, opts \\ []) do
    backup = Keyword.get(opts, :backup, true)

    start_time = System.monotonic_time(:microsecond)

    with {:ok, entries} <- replay_log(path) do
      # Resolve operations to final state
      final_state = resolve_operations(entries)

      # Optionally backup original log
      if backup do
        backup_path = "#{path}.bak.#{System.os_time(:second)}"
        File.cp(path, backup_path)
      end

      # Write compacted log
      File.rm(path)

      Enum.each(final_state, fn {_id, frame} ->
        append_log(path, {:put, frame})
      end)

      original_count = length(entries)
      compacted_count = map_size(final_state)
      duration = System.monotonic_time(:microsecond) - start_time

      Telemetry.execute(
        [:blackboard, :persistence, :log_compacted],
        %{
          duration_us: duration,
          original_entries: original_count,
          compacted_entries: compacted_count
        },
        %{path: path}
      )

      Logger.info("Blackboard log compacted",
        path: path,
        original: original_count,
        compacted: compacted_count,
        reduction_percent:
          if(original_count > 0, do: round((1 - compacted_count / original_count) * 100), else: 0),
        duration_us: duration
      )

      :ok
    end
  end

  # Private Implementation

  defp decode_snapshot(<<@snapshot_magic_bytes::binary, @snapshot_version::8, rest::binary>>) do
    try do
      snapshot = :erlang.binary_to_term(rest, [:safe])
      {:ok, snapshot}
    rescue
      e ->
        {:error, {:decode_failed, Exception.message(e)}}
    end
  end

  defp decode_snapshot(<<@snapshot_magic_bytes::binary, version::8, _rest::binary>>) do
    {:error, {:unsupported_version, version}}
  end

  defp decode_snapshot(_) do
    {:error, :invalid_snapshot_format}
  end

  defp decode_log_entries(<<>>, acc), do: acc

  defp decode_log_entries(<<size::32, entry_binary::binary-size(size), rest::binary>>, acc) do
    try do
      entry = :erlang.binary_to_term(entry_binary, [:safe])
      decode_log_entries(rest, [entry | acc])
    rescue
      _ ->
        Logger.warning("Blackboard log: Skipping corrupted entry")
        decode_log_entries(rest, acc)
    end
  end

  defp decode_log_entries(_corrupted, acc) do
    Logger.warning("Blackboard log: Truncated data at end of log")
    acc
  end

  defp maybe_filter_since(entries, nil), do: entries

  defp maybe_filter_since(entries, %DateTime{} = since) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, since) != :lt
    end)
  end

  defp maybe_apply_limit(entries, nil), do: entries
  defp maybe_apply_limit(entries, limit) when is_integer(limit), do: Enum.take(entries, limit)

  defp resolve_operations(entries) do
    Enum.reduce(entries, %{}, fn entry, state ->
      case entry.operation do
        {:put, frame} ->
          Map.put(state, frame.id, frame)

        {:delete, frame_id} ->
          Map.delete(state, frame_id)

        {:clear, _tier} ->
          %{}

        _ ->
          state
      end
    end)
  end

  defp apply_operation(blackboard, {:put, frame}) do
    Memory.put(blackboard, frame)
  end

  defp apply_operation(blackboard, {:delete, frame_id}) do
    Memory.delete(blackboard, frame_id)
  end

  defp apply_operation(blackboard, {:clear, _tier}) do
    Memory.clear_all(blackboard)
  end

  defp apply_operation(_blackboard, _operation), do: :ok
end
