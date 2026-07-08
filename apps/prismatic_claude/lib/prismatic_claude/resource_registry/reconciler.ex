defmodule PrismaticClaude.ResourceRegistry.Reconciler do
  @moduledoc """
  Incremental filesystem reconciliation for the ResourceRegistry.

  Compares cheap `File.stat` fingerprints against the persisted snapshot and only reads
  and parses files that are new or changed. Unchanged files are never re-read. Deleted
  files are detected (present in the snapshot, absent on disk) and removed from both ETS
  and the DETS store. ETS is updated **per entry** — there is no global table wipe on the
  incremental path (that is reserved for `force_rebuild`).

  Entries are built via `Loader.load_file/3`, the single source of truth for entry shape
  and id generation, so warm-boot entries are identical to full-scan entries.
  """

  alias PrismaticClaude.ResourceRegistry.{Fingerprint, Loader, Store, Tables}

  require Logger

  @scan_roots [{".aiad", :aiad}, {".claude", :claude}]
  @resource_globs "**/*.{md,json,yaml,yml}"

  @type stats :: %{
          files_seen: non_neg_integer(),
          files_unchanged: non_neg_integer(),
          files_changed: non_neg_integer(),
          files_new: non_neg_integer(),
          files_deleted: non_neg_integer(),
          files_skipped: non_neg_integer(),
          files_read: non_neg_integer(),
          files_parsed: non_neg_integer(),
          errors: non_neg_integer(),
          duration_ms: non_neg_integer()
        }

  @doc """
  Reconcile filesystem state against the persisted snapshot.

  ## Options

    * `:parser_version` - parser contract version (default 1)
    * `:schema_version` - cache schema version (default 1)
    * `:roots` - list of `{dir, source}` tuples to scan (default `.aiad`/`.claude`);
      overridable for tests

  Returns `{:ok, stats}` or `{:error, reason}`. On error, the snapshot/ETS are left in
  their previous (still-serviceable) state. `stats` is a map of counters: `files_seen`,
  `files_unchanged`, `files_changed`, `files_new`, `files_deleted`, `files_skipped`,
  `files_read`, `files_parsed`, `errors`, `duration_ms`.
  """
  @spec reconcile(keyword()) :: {:ok, stats()} | {:error, term()}
  def reconcile(opts \\ []) do
    parser_version = Keyword.get(opts, :parser_version, 1)
    schema_version = Keyword.get(opts, :schema_version, 1)
    roots = Keyword.get(opts, :roots, @scan_roots)
    start = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic_claude, :resource_registry, :reconcile, :start],
      %{system_time: System.system_time()},
      %{parser_version: parser_version, schema_version: schema_version}
    )

    {:ok, stored} = Store.load_fingerprints()
    files = scan_files(roots)
    seen_paths = MapSet.new(files, fn {path, _source} -> path end)

    stats_after_scan =
      Enum.reduce(files, initial_stats(), fn {path, source}, acc ->
        process_one(path, source, stored, parser_version, schema_version, acc)
      end)

    stats_final =
      stored
      |> Map.keys()
      |> Enum.reject(&MapSet.member?(seen_paths, &1))
      |> Enum.reduce(stats_after_scan, &handle_deletion/2)

    duration = System.monotonic_time(:millisecond) - start
    result = Map.put(stats_final, :duration_ms, duration)

    Logger.debug("ResourceRegistry reconcile completed in #{duration}ms: #{inspect(result)}")

    :telemetry.execute(
      [:prismatic_claude, :resource_registry, :reconcile, :stop],
      result,
      %{}
    )

    {:ok, result}
  rescue
    error in [ArgumentError, ErlangError, File.Error] ->
      Logger.error("ResourceRegistry reconcile failed: #{Exception.message(error)}")

      :telemetry.execute(
        [:prismatic_claude, :resource_registry, :reconcile, :exception],
        %{},
        %{error: Exception.message(error)}
      )

      {:error, {:reconcile_failed, Exception.message(error)}}
  end

  ## Private

  defp initial_stats do
    %{
      files_seen: 0,
      files_unchanged: 0,
      files_changed: 0,
      files_new: 0,
      files_deleted: 0,
      files_skipped: 0,
      files_read: 0,
      files_parsed: 0,
      errors: 0
    }
  end

  defp scan_files(roots) do
    Enum.flat_map(roots, fn {dir, source} ->
      if File.dir?(dir) do
        Path.wildcard(Path.join(dir, @resource_globs))
        |> Enum.map(fn path -> {path, source} end)
      else
        Logger.debug("Reconcile: directory #{dir} missing, skipping")
        []
      end
    end)
  end

  defp process_one(path, source, stored, parser_version, schema_version, acc) do
    case Loader.resource_type(path, source) do
      nil ->
        acc |> bump(:files_seen) |> bump(:files_skipped)

      type ->
        acc = bump(acc, :files_seen)
        classify_and_apply(path, type, source, stored, parser_version, schema_version, acc)
    end
  end

  defp classify_and_apply(path, type, source, stored, parser_version, schema_version, acc) do
    case Fingerprint.create(path, source, type, parser_v: parser_version, schema_v: schema_version) do
      {:ok, current_fp} ->
        case Map.get(stored, path) do
          nil ->
            apply_change(path, type, source, current_fp, acc, :files_new)

          stored_fp ->
            case Fingerprint.changed?(stored_fp, current_fp) do
              :unchanged -> bump(acc, :files_unchanged)
              _changed -> apply_change(path, type, source, current_fp, acc, :files_changed)
            end
        end

      {:error, reason} ->
        Logger.warning("Reconcile: fingerprint failed for #{path}: #{inspect(reason)}")
        bump(acc, :errors)
    end
  end

  defp apply_change(path, type, source, current_fp, acc, counter) do
    case Loader.load_file(path, type, source) do
      {:ok, entry} ->
        fingerprint = attach_entry_hash(current_fp, entry)

        :ets.insert(Tables.table_for(type), {entry.id, entry})
        Store.put_entry(entry)
        Store.put_fingerprint(fingerprint)

        :telemetry.execute(
          [:prismatic_claude, :resource_registry, :file, :changed],
          %{size: current_fp.size},
          %{path: path, type: type, change: counter}
        )

        acc |> bump(counter) |> bump(:files_read) |> bump(:files_parsed)

      {:error, reason} ->
        Logger.warning("Reconcile: load/parse failed for #{path}: #{inspect(reason)}")
        bump(acc, :errors)
    end
  end

  defp handle_deletion(path, acc) do
    case Store.get_entry(path) do
      {:ok, %{id: id, type: type}} ->
        case Tables.table_for(type) do
          nil -> :noop
          table -> :ets.delete(table, id)
        end

      _missing ->
        :noop
    end

    Store.delete_path(path)
    bump(acc, :files_deleted)
  end

  # Reuse the hex hash the loader already computed so future content comparisons work
  # without a second read.
  defp attach_entry_hash(fingerprint, %{hash: hash}) when is_binary(hash) do
    Fingerprint.with_hash(fingerprint, hash)
  end

  defp attach_entry_hash(fingerprint, _entry), do: fingerprint

  defp bump(acc, key), do: Map.update!(acc, key, &(&1 + 1))
end
