defmodule Prismatic.Safety.SafetyAuditLog do
  @moduledoc """
  Persistent audit log for safety-critical incidents.

  Provides append-only, tamper-evident logging backed by DETS for durability.
  Each entry includes a SHA-256 hash chain linking it to the previous entry,
  enabling integrity verification of the full audit trail.

  ## Storage

  Uses DETS (Disk-based Erlang Term Storage) for persistence without
  requiring an external database. The log file is stored at
  `priv/safety_audit.dets` relative to the application root.

  ## Entry Structure

  Each audit entry contains:
  - `:id` - Monotonically increasing integer
  - `:timestamp` - UTC datetime of the event
  - `:severity` - `:info | :warning | :critical | :emergency`
  - `:category` - Event category atom
  - `:source` - Module that generated the event
  - `:message` - Human-readable description
  - `:metadata` - Arbitrary map of event-specific data
  - `:hash` - SHA-256 hash chaining this entry to the previous one

  ## Usage

      # Log a safety incident
      :ok = SafetyAuditLog.log(:critical, :quality_breach, MyModule, "Score dropped below floor",
        %{score: 89, threshold: 95})

      # Query recent entries
      entries = SafetyAuditLog.recent(20)

      # Verify audit trail integrity
      {:ok, :valid} = SafetyAuditLog.verify_integrity()
  """

  use GenServer
  require Logger

  @type severity :: :info | :warning | :critical | :emergency
  @type entry :: %{
          id: pos_integer(),
          timestamp: DateTime.t(),
          severity: severity(),
          category: atom(),
          source: module(),
          message: String.t(),
          metadata: map(),
          hash: binary()
        }

  @dets_table :prismatic_safety_audit_log

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Append a safety incident to the persistent audit log.
  """
  @spec log(severity(), atom(), module(), String.t(), map()) :: :ok
  def log(severity, category, source, message, metadata \\ %{})
      when severity in [:info, :warning, :critical, :emergency] and
             is_atom(category) and is_atom(source) and is_binary(message) and is_map(metadata) do
    GenServer.cast(__MODULE__, {:log, severity, category, source, message, metadata})
  end

  @doc """
  Retrieve the most recent N audit entries (newest first).
  """
  @spec recent(pos_integer()) :: [entry()]
  def recent(count \\ 50) when is_integer(count) and count > 0 do
    GenServer.call(__MODULE__, {:recent, count}, 15_000)
  end

  @doc """
  Retrieve entries matching a severity filter.
  """
  @spec by_severity(severity()) :: [entry()]
  def by_severity(severity) when severity in [:info, :warning, :critical, :emergency] do
    GenServer.call(__MODULE__, {:by_severity, severity}, 15_000)
  end

  @doc """
  Retrieve entries matching a category filter.
  """
  @spec by_category(atom()) :: [entry()]
  def by_category(category) when is_atom(category) do
    GenServer.call(__MODULE__, {:by_category, category}, 15_000)
  end

  @doc """
  Verify the integrity of the audit trail hash chain.
  Returns `{:ok, :valid}` if all entries form a consistent chain,
  or `{:error, {:broken_at, id}}` if tampering is detected.
  """
  @spec verify_integrity() :: {:ok, :valid} | {:error, {:broken_at, pos_integer()}}
  def verify_integrity do
    GenServer.call(__MODULE__, :verify_integrity, :timer.seconds(30))
  end

  @doc """
  Return the total number of audit entries.
  """
  @spec count() :: non_neg_integer()
  def count do
    GenServer.call(__MODULE__, :count, 15_000)
  end

  # ---------------------------------------------------------------------------
  # GenServer Implementation
  # ---------------------------------------------------------------------------

  @impl GenServer
  def init(opts) do
    dets_path = Keyword.get(opts, :dets_path, default_dets_path())

    # Ensure directory exists
    dets_path |> Path.dirname() |> File.mkdir_p!()

    case :dets.open_file(@dets_table, file: String.to_charlist(dets_path), type: :set) do
      {:ok, table} ->
        next_id = compute_next_id(table)

        Logger.info(
          "[SafetyAuditLog] Opened audit log at #{dets_path} with #{next_id - 1} existing entries"
        )

        {:ok, %{table: table, next_id: next_id, dets_path: dets_path}}

      {:error, reason} ->
        Logger.error("[SafetyAuditLog] Failed to open DETS: #{inspect(reason)}")
        {:stop, {:dets_open_failed, reason}}
    end
  end

  @impl GenServer
  def handle_cast({:log, severity, category, source, message, metadata}, state) do
    entry = build_entry(state, severity, category, source, message, metadata)

    :dets.insert(state.table, {entry.id, entry})
    # Removed per-entry :dets.sync - batch sync via :flush_dets timer instead
    # Only sync immediately for critical/emergency entries
    if severity in [:critical, :emergency] do
      :dets.sync(state.table)
      Logger.warning("[SafetyAuditLog] #{severity} incident logged: #{message}")
    end

    # Schedule periodic flush if not already scheduled
    state =
      if Map.get(state, :flush_timer) do
        state
      else
        timer = Process.send_after(self(), :flush_dets, 5_000)
        Map.put(state, :flush_timer, timer)
      end

    {:noreply, %{state | next_id: state.next_id + 1}}
  end

  @impl GenServer
  def handle_info(:flush_dets, state) do
    :dets.sync(state.table)
    {:noreply, Map.delete(state, :flush_timer)}
  end

  @impl GenServer
  def handle_call({:recent, count}, _from, state) do
    start_id = max(1, state.next_id - count)

    entries =
      start_id..(state.next_id - 1)//1
      |> Enum.flat_map(fn id ->
        case :dets.lookup(state.table, id) do
          [{^id, entry}] -> [entry]
          _ -> []
        end
      end)
      |> Enum.reverse()

    {:reply, entries, state}
  end

  @impl GenServer
  def handle_call({:by_severity, severity}, _from, state) do
    entries = scan_entries(state.table, fn entry -> entry.severity == severity end)
    {:reply, entries, state}
  end

  @impl GenServer
  def handle_call({:by_category, category}, _from, state) do
    entries = scan_entries(state.table, fn entry -> entry.category == category end)
    {:reply, entries, state}
  end

  @impl GenServer
  def handle_call(:verify_integrity, _from, state) do
    result = do_verify_integrity(state.table, state.next_id)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:count, _from, state) do
    {:reply, state.next_id - 1, state}
  end

  @impl GenServer
  def terminate(_reason, state) do
    :dets.close(state.table)
    :ok
  end

  # ---------------------------------------------------------------------------
  # Private
  # ---------------------------------------------------------------------------

  defp default_dets_path do
    app_dir = Application.app_dir(:prismatic_safety)
    Path.join([app_dir, "priv", "safety_audit.dets"])
  rescue
    _ ->
      Path.join(["priv", "safety_audit.dets"])
  end

  defp compute_next_id(table) do
    case :dets.info(table, :size) do
      0 ->
        1

      _size ->
        # Find the maximum key
        :dets.foldl(fn {id, _entry}, acc -> max(id, acc) end, 0, table) + 1
    end
  end

  defp build_entry(state, severity, category, source, message, metadata) do
    now = DateTime.utc_now() |> DateTime.truncate(:microsecond)
    prev_hash = get_previous_hash(state)

    entry_data = %{
      id: state.next_id,
      timestamp: now,
      severity: severity,
      category: category,
      source: source,
      message: message,
      metadata: metadata
    }

    hash = compute_hash(entry_data, prev_hash)

    Map.put(entry_data, :hash, hash)
  end

  defp get_previous_hash(state) do
    prev_id = state.next_id - 1

    if prev_id >= 1 do
      case :dets.lookup(state.table, prev_id) do
        [{^prev_id, entry}] -> entry.hash
        _ -> <<0::256>>
      end
    else
      <<0::256>>
    end
  end

  defp compute_hash(entry_data, prev_hash) do
    data =
      :erlang.term_to_binary({
        entry_data.id,
        entry_data.timestamp,
        entry_data.severity,
        entry_data.category,
        entry_data.source,
        entry_data.message,
        entry_data.metadata,
        prev_hash
      })

    :crypto.hash(:sha256, data)
  end

  defp do_verify_integrity(table, next_id) do
    verify_chain(table, 1, next_id, <<0::256>>)
  end

  defp verify_chain(_table, current_id, next_id, _prev_hash) when current_id >= next_id do
    {:ok, :valid}
  end

  defp verify_chain(table, current_id, next_id, prev_hash) do
    case :dets.lookup(table, current_id) do
      [{^current_id, entry}] ->
        entry_without_hash = Map.delete(entry, :hash)
        expected_hash = compute_hash(entry_without_hash, prev_hash)

        if expected_hash == entry.hash do
          verify_chain(table, current_id + 1, next_id, entry.hash)
        else
          {:error, {:broken_at, current_id}}
        end

      _ ->
        {:error, {:broken_at, current_id}}
    end
  end

  defp scan_entries(table, filter_fn) do
    :dets.foldl(
      fn {_id, entry}, acc ->
        if filter_fn.(entry), do: [entry | acc], else: acc
      end,
      [],
      table
    )
    |> Enum.sort_by(& &1.id, :desc)
  end
end
