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

  ## Recovery from an unreadable log

  This process is an always-on child of `PrismaticSafety.Application`, so a
  failing `init/1` takes the whole application down. DETS repairs a file that
  was not closed properly by itself on open (the default `repair: true`). A file
  that DETS reports as corrupt - it refuses to open it (`:not_a_dets_file`,
  `:cannot_repair`, ...), or it opens and then fails traversal (`:bad_object`,
  `:premature_eof`, ...) - is **quarantined** rather than repaired or
  continued:

  1. the damaged file is renamed to `<path>.unreadable-<UTC basic ISO 8601>` and
     is never deleted or written to;
  2. a new log is opened at the original path;
  3. the first entry of the new log (id 1, category `:audit_log_quarantined`,
     severity `:critical`) records the quarantined path, the reason, and the
     SHA-256 digest and byte size of the quarantined file, so the new hash chain
     is bound to the evidence it replaced and a later swap of the quarantined
     file is detectable.

  If step 2 or 3 fails, the damaged file is moved back to the original path and
  `init/1` stops, so the next start quarantines it again. A new chain never
  starts without the entry that names the file it replaced.

  A forced repair (`repair: :force`) is not attempted because it can drop
  objects without reporting which. Environmental errors (`:eacces`, `:eisdir`,
  `:enospc`, a table already open with other arguments, ...) are not corruption:
  the file may be perfectly readable, so it is left in place and `init/1`
  returns `{:stop, reason}`.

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

  # DETS reasons that mean the file itself is damaged. See `corruption_reason?/1`.
  @corruption_reasons [
    :not_a_dets_file,
    :tooshort,
    :invalid_type_code,
    :bad_version,
    :bad_hash_bif,
    :format_8_no_longer_supported,
    :needs_repair,
    :cannot_repair,
    :bad_freelists,
    :premature_eof,
    :bad_object_header
  ]

  @digest_chunk_bytes 65_536

  # Bounds the content of a lost entry in the system log, so one oversized message or
  # metadata map cannot produce an unbounded log line.
  @lost_entry_inspect [limit: 50, printable_limit: 2_048]

  # The function that opens the DETS table (:dets.open_file/2 outside tests).
  @typep open_file_fun :: (atom(), keyword() -> {:ok, :dets.tab_name()} | {:error, term()})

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

  Returns `{:error, :ledger_damaged}` when any of those entries cannot be read from
  the table (for instance a `:bad_object` after the file was damaged while open),
  rather than a shorter or empty list that would read as a healthy log.
  """
  # The error tuple is new with #2119. Callers in the umbrella were audited for it:
  # PrismaticWeb.Admin.SafetyProofsLive.audit_status/0 accepts the reply only through
  # an is_list/1 guard and renders the log as unavailable otherwise; by_severity/1 and
  # by_category/1 have no caller outside tests.
  @spec recent(pos_integer()) :: [entry()] | {:error, :ledger_damaged}
  def recent(count \\ 50) when is_integer(count) and count > 0 do
    GenServer.call(__MODULE__, {:recent, count}, 15_000)
  end

  @doc """
  Retrieve entries matching a severity filter (newest first).

  Returns `{:error, :ledger_damaged}` when the table cannot be traversed (for
  instance a `:bad_object` after the file was damaged while open). An empty list
  always means the table was read and nothing matched, never that it was unread.
  """
  @spec by_severity(severity()) :: [entry()] | {:error, :ledger_damaged}
  def by_severity(severity) when severity in [:info, :warning, :critical, :emergency] do
    GenServer.call(__MODULE__, {:by_severity, severity}, 15_000)
  end

  @doc """
  Retrieve entries matching a category filter (newest first).

  Returns `{:error, :ledger_damaged}` when the table cannot be traversed, as
  `by_severity/1` does.
  """
  @spec by_category(atom()) :: [entry()] | {:error, :ledger_damaged}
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
    # Test seam (undocumented): the function that opens the DETS table, so a test can
    # make the reopen after a quarantine fail. Defaults to :dets.open_file/2.
    open_file = Keyword.get(opts, :open_file, &:dets.open_file/2)

    # Ensure directory exists
    dets_path |> Path.dirname() |> File.mkdir_p!()

    case open_file.(@dets_table, file: String.to_charlist(dets_path), type: :set) do
      {:ok, table} ->
        case compute_next_id(table) do
          {:ok, next_id} ->
            Logger.info(
              "[SafetyAuditLog] Opened audit log at #{dets_path} with " <>
                "#{next_id - 1} existing entries"
            )

            {:ok, %{table: table, next_id: next_id, dets_path: dets_path}}

          {:error, reason} ->
            # An unreadable log must not be silently continued - restarting the entry
            # sequence on top of one is the gap a tamper-evident trail exists to close.
            # But refusing to boot takes the whole application down over a local file
            # that any unclean shutdown can damage, so a corrupt log is quarantined: it
            # is preserved under a timestamped name, and the new log starts with an
            # entry that says so. An environmental error is not corruption - the file
            # may be readable once the cause is fixed - so it still stops.
            _ = :dets.close(table)
            handle_unreadable_log(dets_path, reason, open_file)
        end

      {:error, reason} ->
        # A file so damaged that :dets.open_file/2 refuses it (:not_a_dets_file on a
        # truncated or overwritten file) has the same consequence as one that opens and
        # then fails traversal, so it gets the same treatment rather than taking the
        # application down. eacces, eisdir, enospc and the like do not.
        handle_unreadable_log(dets_path, reason, open_file)
    end
  end

  @impl GenServer
  def handle_cast({:log, severity, category, source, message, metadata}, state) do
    entry = build_entry(state, severity, category, source, message, metadata)

    # An entry that did not reach the table must not consume its id: advancing next_id
    # anyway leaves a hole that verify_integrity/0 reports as tampering, and count/0
    # would claim an entry nobody can read. Keeping the id lets the next entry take it
    # and chain to the last one that was written.
    case :dets.insert(state.table, {entry.id, entry}) do
      :ok ->
        # Batch sync via the :flush_dets timer; only critical/emergency sync at once.
        if severity in [:critical, :emergency] do
          sync_critical_entry(state.table, entry)
          Logger.warning("[SafetyAuditLog] #{severity} incident logged: #{message}")
        end

        {:noreply, %{schedule_flush(state) | next_id: state.next_id + 1}}

      {:error, reason} ->
        # log/5 is a cast, so the caller cannot recover the entry: its content goes to
        # the system log, which is then the only remaining record of the incident.
        Logger.error(
          "[SafetyAuditLog] Could not write audit entry #{entry.id} " <>
            "(severity #{inspect(severity)}, category #{inspect(category)}, " <>
            "source #{inspect(source)}): #{inspect(reason)}. The entry is lost from the " <>
            "audit table and its id will be reused. Message: " <>
            "#{inspect(message, @lost_entry_inspect)}. " <>
            "Metadata: #{inspect(metadata, @lost_entry_inspect)}"
        )

        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(:flush_dets, state) do
    :dets.sync(state.table)
    {:noreply, Map.delete(state, :flush_timer)}
  end

  @impl GenServer
  def handle_call({:recent, count}, _from, state) do
    start_id = max(1, state.next_id - count)
    {:reply, read_entries(state.table, start_id..(state.next_id - 1)//1), state}
  end

  @impl GenServer
  def handle_call({:by_severity, severity}, _from, state) do
    reply = scan_reply(scan_entries(state.table, fn entry -> entry.severity == severity end))
    {:reply, reply, state}
  end

  @impl GenServer
  def handle_call({:by_category, category}, _from, state) do
    reply = scan_reply(scan_entries(state.table, fn entry -> entry.category == category end))
    {:reply, reply, state}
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

  # The public query API keeps its plain-list success shape.
  defp scan_reply({:ok, entries}), do: entries
  defp scan_reply({:error, :ledger_damaged} = error), do: error

  defp schedule_flush(state) do
    if Map.get(state, :flush_timer) do
      state
    else
      Map.put(state, :flush_timer, Process.send_after(self(), :flush_dets, 5_000))
    end
  end

  # The entry is in the table; a failed sync means it may not be on disk yet. It is not
  # rolled back (the next :flush_dets sync retries), but the failure must be visible.
  defp sync_critical_entry(table, entry) do
    case :dets.sync(table) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.error(
          "[SafetyAuditLog] Could not sync #{entry.severity} audit entry #{entry.id} " <>
            "(category #{inspect(entry.category)}) to disk: #{inspect(reason)}"
        )

        :error
    end
  end

  defp default_dets_path do
    app_dir = Application.app_dir(:prismatic_safety)
    Path.join([app_dir, "priv", "safety_audit.dets"])
  rescue
    _ ->
      Path.join(["priv", "safety_audit.dets"])
  end

  # Decides between quarantine (the file itself is damaged) and refusing to start
  # (anything else). Returns whatever `init/1` should.
  @spec handle_unreadable_log(String.t(), term(), open_file_fun()) ::
          {:ok, map()} | {:stop, term()}
  defp handle_unreadable_log(dets_path, reason, open_file) do
    if corruption_reason?(reason) do
      quarantine_unreadable_log(dets_path, reason, open_file)
    else
      Logger.error(
        "[SafetyAuditLog] Could not open the audit log at #{dets_path} (#{inspect(reason)}). " <>
          "This is not file corruption, so the file is left in place and the log refuses to " <>
          "start rather than begin a new chain beside one that may still be readable."
      )

      {:stop, {:dets_open_failed, reason}}
    end
  end

  @doc false
  # Public only so the classification can be tested without building every damaged
  # file by hand. DETS reports file damage as `{reason, file_name}` (see dets.erl,
  # dets_v9.erl and dets_utils.erl); `{:bad_object, where}` carries a third element
  # when DETS_DEBUG=true. Anything else - `{:file_error, file, posix}` (eacces, eisdir,
  # enospc, emfile), `:incompatible_arguments`, `{:type_mismatch, file}`,
  # `{:access_mode, file}` - says nothing about the bytes on disk.
  @spec corruption_reason?(term()) :: boolean()
  def corruption_reason?({reason, _file}) when reason in @corruption_reasons, do: true
  def corruption_reason?({{:bad_object, _where}, _file}), do: true
  def corruption_reason?({{:bad_object, _where, _extra}, _file}), do: true
  def corruption_reason?(_reason), do: false

  # Moves a damaged log aside, opens a fresh one, and records the quarantine as the
  # first entry of the new chain. Returns whatever `init/1` should.
  @spec quarantine_unreadable_log(String.t(), term(), open_file_fun()) ::
          {:ok, map()} | {:stop, term()}
  defp quarantine_unreadable_log(dets_path, reason, open_file) do
    # The table may never have opened; closing an unopened table is a no-op error.
    _ = :dets.close(@dets_table)
    quarantined_at = DateTime.utc_now()
    # Basic ISO 8601 has no ':' and is safe in a file name on every platform.
    quarantined = dets_path <> ".unreadable-" <> DateTime.to_iso8601(quarantined_at, :basic)

    # File.rename/2 replaces an existing destination, which would destroy an earlier
    # quarantined log. The name carries microseconds, so this needs a clash in the same
    # microsecond, but evidence is not overwritten on a bet.
    rename_result =
      if File.exists?(quarantined),
        do: {:error, {:quarantine_target_exists, quarantined}},
        else: File.rename(dets_path, quarantined)

    case rename_result do
      :ok ->
        Logger.error(
          "[SafetyAuditLog] Audit log at #{dets_path} was unreadable (#{inspect(reason)}) " <>
            "and has been preserved at #{quarantined}. A new log has been started whose " <>
            "first entry records the quarantine - entries written before this point are in " <>
            "the quarantined file, not in the new one."
        )

        quarantine = %{
          quarantined_path: quarantined,
          reason: inspect(reason),
          quarantined_at: quarantined_at
        }

        case open_after_quarantine(dets_path, quarantine, open_file) do
          {:ok, state} -> {:ok, state}
          {:stop, stop_reason} -> undo_quarantine(dets_path, quarantined, stop_reason)
        end

      {:error, rename_error} ->
        Logger.error(
          "[SafetyAuditLog] Audit log at #{dets_path} is unreadable (#{inspect(reason)}) " <>
            "and could not be moved aside (#{inspect(rename_error)}). Refusing to start rather " <>
            "than write new entries over a log that cannot be read."
        )

        {:stop, {:audit_log_unreadable, reason}}
    end
  end

  # The quarantine only counts once the genesis entry naming it is on disk. If the new
  # log cannot be opened or the genesis cannot be written, the damaged file goes back
  # to its original path: otherwise the next start - the supervisor restarts this
  # child at once, and PrismaticSafety.Application retries it in its fallback trees -
  # would find no file, or an empty valid one, and begin a chain with no record that
  # an earlier log existed. Moved back, the next start sees the same corruption and
  # quarantines it again, with a genesis entry.
  @spec undo_quarantine(String.t(), String.t(), term()) :: {:stop, term()}
  defp undo_quarantine(dets_path, quarantined, stop_reason) do
    _ = :dets.close(@dets_table)

    with :ok <- remove_new_log(dets_path),
         :ok <- File.rename(quarantined, dets_path) do
      Logger.error(
        "[SafetyAuditLog] Could not start a new log after quarantining #{quarantined} " <>
          "(#{inspect(stop_reason)}). The unreadable log was moved back to #{dets_path}; " <>
          "the next start will quarantine it again."
      )

      {:stop, stop_reason}
    else
      {:error, undo_error} ->
        Logger.error(
          "[SafetyAuditLog] Could not start a new log after quarantining #{quarantined} " <>
            "(#{inspect(stop_reason)}), and could not move it back to #{dets_path} " <>
            "(#{inspect(undo_error)}). Entries before this point are only in #{quarantined}."
        )

        {:stop, {:audit_log_quarantine_undo_failed, stop_reason, undo_error}}
    end
  end

  # Whatever the failed reopen left at the original path is ours: the damaged file was
  # renamed away first, so nothing else can be there.
  @spec remove_new_log(String.t()) :: :ok | {:error, term()}
  defp remove_new_log(dets_path) do
    case File.rm(dets_path) do
      :ok -> :ok
      {:error, :enoent} -> :ok
      {:error, reason} -> {:error, {:remove_new_log_failed, reason}}
    end
  end

  @spec open_after_quarantine(String.t(), map(), open_file_fun()) ::
          {:ok, map()} | {:stop, term()}
  defp open_after_quarantine(dets_path, quarantine, open_file) do
    case open_file.(@dets_table, file: String.to_charlist(dets_path), type: :set) do
      {:ok, table} ->
        write_quarantine_genesis(%{table: table, next_id: 1, dets_path: dets_path}, quarantine)

      {:error, open_error} ->
        {:stop, {:dets_open_failed, open_error}}
    end
  end

  # Entry 1 of the new log. Without it the new chain would start at id 1 with a zero
  # previous hash and nothing in it would show that an earlier log existed. The digest
  # and size bind the new chain to the quarantined bytes, so replacing or editing the
  # `.unreadable-*` file later is detectable from the tamper-evident log.
  @spec write_quarantine_genesis(map(), map()) :: {:ok, map()} | {:stop, term()}
  defp write_quarantine_genesis(state, quarantine) do
    metadata = Map.merge(quarantine, quarantined_file_facts(quarantine.quarantined_path))

    message =
      "Previous audit log was unreadable and was quarantined at #{quarantine.quarantined_path}; " <>
        "entries before this one are in that file, not in this log."

    entry =
      build_entry(state, :critical, :audit_log_quarantined, __MODULE__, message, metadata)

    with :ok <- :dets.insert(state.table, {entry.id, entry}),
         :ok <- :dets.sync(state.table) do
      {:ok, %{state | next_id: entry.id + 1}}
    else
      {:error, write_error} ->
        # A new log that cannot say it replaced a quarantined one would look like a
        # clean first boot. Stop instead; undo_quarantine/3 moves the damaged file back.
        _ = :dets.close(state.table)

        Logger.error(
          "[SafetyAuditLog] Could not record the quarantine of #{quarantine.quarantined_path} " <>
            "in the new log at #{state.dets_path} (#{inspect(write_error)}). Refusing to start."
        )

        {:stop, {:audit_log_genesis_failed, write_error}}
    end
  end

  # SHA-256 (lower-case hex) and byte size of the quarantined file, read in chunks so a
  # large log is not loaded into memory. A file that cannot be read is reported as
  # such, with nil facts, rather than with a digest of nothing.
  @spec quarantined_file_facts(String.t()) :: map()
  defp quarantined_file_facts(path) do
    case File.open(path, [:read, :binary], &digest_device(&1, :crypto.hash_init(:sha256), 0)) do
      {:ok, {:ok, sha256, size}} ->
        %{sha256: sha256, size_bytes: size}

      {:ok, {:error, reason}} ->
        unreadable_file_facts(path, reason)

      {:error, reason} ->
        unreadable_file_facts(path, reason)
    end
  end

  defp unreadable_file_facts(path, reason) do
    Logger.error(
      "[SafetyAuditLog] Could not digest the quarantined file #{path}: #{inspect(reason)}"
    )

    %{sha256: nil, size_bytes: nil, digest_error: inspect(reason)}
  end

  defp digest_device(device, hash, size) do
    case IO.binread(device, @digest_chunk_bytes) do
      :eof ->
        {:ok, hash |> :crypto.hash_final() |> Base.encode16(case: :lower), size}

      {:error, reason} ->
        {:error, reason}

      chunk when is_binary(chunk) ->
        digest_device(device, :crypto.hash_update(hash, chunk), size + byte_size(chunk))
    end
  end

  # `:dets.info/2` and `:dets.foldl/3` both answer {:error, reason} on a damaged table -
  # for instance a :premature_eof after the VM was killed mid-write. This used to add 1
  # to whatever came back, so a corrupt file raised ArithmeticError inside init/1 and
  # took the whole prismatic_safety application down with an error that named arithmetic
  # rather than the file. Match on integers only and report the real reason.
  @spec compute_next_id(:dets.tab_name()) :: {:ok, pos_integer()} | {:error, term()}
  defp compute_next_id(table) do
    case :dets.info(table, :size) do
      0 ->
        {:ok, 1}

      size when is_integer(size) ->
        case :dets.foldl(fn {id, _entry}, acc -> max(id, acc) end, 0, table) do
          max_id when is_integer(max_id) -> {:ok, max_id + 1}
          {:error, reason} -> {:error, reason}
          other -> {:error, {:unexpected_fold_result, other}}
        end

      {:error, reason} ->
        {:error, reason}

      other ->
        {:error, {:unexpected_dets_info, other}}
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

  # Looks up each id in `ids`, newest first. An id with no object is skipped - a gap is
  # verify_integrity/0's to report - but a lookup that answers {:error, reason} means
  # the table could not be read, and a list without that entry would read as a healthy
  # log with fewer recent incidents.
  @spec read_entries(:dets.tab_name(), Range.t()) :: [entry()] | {:error, :ledger_damaged}
  defp read_entries(table, ids) do
    lookup = fn id, acc ->
      case :dets.lookup(table, id) do
        [{^id, entry}] -> {:cont, [entry | acc]}
        [] -> {:cont, acc}
        {:error, reason} -> {:halt, {:unreadable, id, reason}}
        other -> {:halt, {:unreadable, id, {:unexpected_lookup_result, other}}}
      end
    end

    ids |> Enum.reduce_while([], lookup) |> entries_or_damage(table)
  end

  defp entries_or_damage(entries, _table) when is_list(entries), do: entries

  defp entries_or_damage({:unreadable, id, reason}, table) do
    Logger.error(
      "[SafetyAuditLog] Could not read audit entry #{id} from #{inspect(table)}: " <>
        inspect(reason)
    )

    {:error, :ledger_damaged}
  end

  # :dets.foldl/3 answers {:error, reason} on a table it cannot traverse. Piping that
  # into Enum.sort_by/3 raised Protocol.UndefinedError and crashed the server; returning
  # [] instead would report a damaged ledger as one with no matching entries.
  @spec scan_entries(:dets.tab_name(), (entry() -> boolean())) ::
          {:ok, [entry()]} | {:error, :ledger_damaged}
  defp scan_entries(table, filter_fn) do
    fold = fn {_id, entry}, acc -> if filter_fn.(entry), do: [entry | acc], else: acc end

    case :dets.foldl(fold, [], table) do
      entries when is_list(entries) ->
        {:ok, Enum.sort_by(entries, & &1.id, :desc)}

      {:error, reason} ->
        Logger.error(
          "[SafetyAuditLog] Could not traverse audit table #{inspect(table)}: #{inspect(reason)}"
        )

        {:error, :ledger_damaged}

      other ->
        Logger.error(
          "[SafetyAuditLog] Unexpected result traversing audit table #{inspect(table)}: " <>
            inspect(other)
        )

        {:error, :ledger_damaged}
    end
  end
end
