defmodule PrismaticClaude.ResourceRegistry.Store.Dets do
  @moduledoc """
  DETS implementation of the `PrismaticClaude.ResourceRegistry.Store` behaviour.

  Two local DETS tables provide a rebuildable, restart-surviving snapshot:

    * `entries`      - resource entries keyed by **path** (path is unique; `id` is not,
                       e.g. `.aiad/agents/foo.md` and `.aiad/commands/foo.md` both yield
                       id `foo` but land in different ETS tables)
    * `fingerprints` - file fingerprints keyed by path, used for change detection

  DETS is the default backend deliberately: no schema creation, no `wait_for_tables`
  startup cost, no CWD schema-directory pollution, and zero new dependencies (DETS is part
  of OTP). The snapshot is a *cache*, never the source of truth — on corruption or open
  failure the registry degrades to an ETS-only full rebuild from the filesystem.

  All operations fail soft: a closed/unavailable table logs a structured warning and
  returns a safe fallback rather than crashing the registry. Swapping in a Mnesia/Cachex
  backend later means implementing the same behaviour — no registry/reconciler changes.
  """

  @behaviour PrismaticClaude.ResourceRegistry.Store

  alias PrismaticClaude.ResourceRegistry.Fingerprint

  require Logger

  @entries_table :prismatic_claude_resource_entries
  @fingerprints_table :prismatic_claude_resource_fingerprints

  @default_dir ".cache/prismatic_claude/resource_registry"

  @impl true
  def init(opts \\ []) do
    dir = Keyword.get(opts, :snapshot_dir, default_dir())
    force_rebuild = Keyword.get(opts, :force_rebuild, false)

    with :ok <- ensure_dir(dir),
         {:ok, _} <- open_table(@entries_table, table_path(dir, "entries")),
         {:ok, _} <- open_table(@fingerprints_table, table_path(dir, "fingerprints")) do
      if force_rebuild do
        clear!()
        {:ok, :rebuilt}
      else
        {:ok, :initialized}
      end
    else
      {:error, reason} ->
        Logger.warning("ResourceRegistry.Store.Dets init failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def load_snapshot do
    safe(
      fn ->
        entries = :dets.foldl(fn {_path, entry}, acc -> [entry | acc] end, [], @entries_table)
        {:ok, entries}
      end,
      {:ok, []}
    )
  end

  @impl true
  def load_fingerprints do
    safe(
      fn ->
        map = :dets.foldl(fn {path, fp}, acc -> Map.put(acc, path, fp) end, %{}, @fingerprints_table)
        {:ok, map}
      end,
      {:ok, %{}}
    )
  end

  @impl true
  def put_entry(%{path: path} = entry) when is_binary(path), do: write(@entries_table, {path, entry})
  def put_entry(_entry), do: {:error, :missing_path}

  @impl true
  def get_entry(path) when is_binary(path) do
    safe(
      fn ->
        case :dets.lookup(@entries_table, path) do
          [{^path, entry}] -> {:ok, entry}
          [] -> {:error, :not_found}
        end
      end,
      {:error, :not_found}
    )
  end

  @impl true
  def put_fingerprint(%Fingerprint{path: path} = fingerprint) when is_binary(path) do
    write(@fingerprints_table, {path, fingerprint})
  end

  @impl true
  def get_fingerprint(path) when is_binary(path) do
    safe(
      fn ->
        case :dets.lookup(@fingerprints_table, path) do
          [{^path, fingerprint}] -> {:ok, fingerprint}
          [] -> {:error, :not_found}
        end
      end,
      {:error, :not_found}
    )
  end

  @impl true
  def delete_path(path) when is_binary(path) do
    safe(
      fn ->
        :dets.delete(@entries_table, path)
        :dets.delete(@fingerprints_table, path)
        :ok
      end,
      :ok
    )
  end

  @impl true
  def list_paths do
    safe(
      fn ->
        paths = :dets.foldl(fn {path, _fp}, acc -> [path | acc] end, [], @fingerprints_table)
        {:ok, paths}
      end,
      {:ok, []}
    )
  end

  @impl true
  def clear! do
    safe(
      fn ->
        :dets.delete_all_objects(@entries_table)
        :dets.delete_all_objects(@fingerprints_table)
        :ok
      end,
      :ok
    )
  end

  @impl true
  def sync do
    safe(
      fn ->
        :dets.sync(@entries_table)
        :dets.sync(@fingerprints_table)
        :ok
      end,
      :ok
    )
  end

  @impl true
  def close do
    safe(
      fn ->
        :dets.close(@entries_table)
        :dets.close(@fingerprints_table)
        :ok
      end,
      :ok
    )
  end

  @impl true
  def stats do
    %{
      entries: table_size(@entries_table),
      fingerprints: table_size(@fingerprints_table)
    }
  end

  ## Private

  defp default_dir do
    :prismatic_claude
    |> Application.get_env(PrismaticClaude.ResourceRegistry, [])
    |> Keyword.get(:snapshot_dir, @default_dir)
  end

  defp ensure_dir(dir) do
    case File.mkdir_p(dir) do
      :ok -> :ok
      {:error, reason} -> {:error, {:mkdir_failed, reason}}
    end
  end

  defp table_path(dir, name), do: Path.join(dir, "#{name}.dets")

  defp open_table(name, path) do
    :dets.open_file(name, file: String.to_charlist(path), type: :set, auto_save: 60_000)
  end

  defp write(table, object) do
    safe(
      fn ->
        case :dets.insert(table, object) do
          :ok -> :ok
          {:error, reason} -> {:error, reason}
        end
      end,
      {:error, :write_failed}
    )
  end

  defp table_size(table) do
    case :dets.info(table, :size) do
      n when is_integer(n) -> n
      _ -> 0
    end
  end

  # Wrap a DETS operation. A closed/unopened table raises ArgumentError; corrupt access
  # may raise ErlangError. We catch only those specific types (ZERO: no bare rescue),
  # log structured context, and return the caller's safe fallback.
  defp safe(fun, fallback) do
    fun.()
  rescue
    error in [ArgumentError, ErlangError] ->
      Logger.warning("ResourceRegistry.Store.Dets operation failed: #{Exception.message(error)}")
      fallback
  end
end
