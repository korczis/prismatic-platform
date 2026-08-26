defmodule Prismatic.Dev.Cache.Doctor do
  @moduledoc """
  Health checks and conservative repair for the cache root.

    * `quick/1` — root exists, schema matches, writable, free space, stale
      lock count, orphan tmp count, manifests decode for a sample of artifacts
    * `deep/1`  — `quick/1` plus a full checksum verify of every artifact
    * `repair/1` — removes ONLY stale locks with dead owners, orphan tmp dirs
      with dead owners, and artifacts that fail verification (quarantined to
      `tmp/quarantine-<key>` first, then reported)

  The doctor never touches source trees or git.
  """

  alias Prismatic.Dev.Cache.{Layout, Lock, Store}

  @default_sample 20

  @typedoc "A single check outcome."
  @type check :: %{name: atom(), status: :ok | :warn | :fail, detail: term()}

  @typedoc "Doctor report."
  @type report :: %{status: :ok | :warn | :fail, checks: [check()], root: Path.t()}

  @doc "Run the quick checks. Option `sample:` caps manifest decoding (default 20)."
  @spec quick(keyword()) :: report()
  def quick(opts \\ []) do
    checks =
      [
        root_check(),
        schema_check(),
        writable_check(),
        free_space_check(),
        stale_locks_check(),
        orphan_tmp_check(),
        manifests_check(Keyword.get(opts, :sample, @default_sample))
      ]

    finish(checks)
  end

  @doc "Quick checks plus full checksum verification of every artifact."
  @spec deep(keyword()) :: report()
  def deep(opts \\ []) do
    base = quick(opts)
    finish(base.checks ++ [verify_all_check()])
  end

  @doc """
  Repair: remove stale locks (dead owner), orphan tmp dirs (dead owner),
  and quarantine artifacts that fail verification. Returns what was done.
  """
  @spec repair(keyword()) :: %{
          stale_locks_removed: [Path.t()],
          orphan_tmp_removed: [Path.t()],
          quarantined: [%{kind: String.t(), key: String.t(), to: Path.t(), reason: term()}],
          report: report()
        }
  def repair(opts \\ []) do
    locks = stale_lock_dirs()
    Enum.each(locks, &File.rm_rf/1)

    orphans = orphan_tmp_dirs() |> Enum.filter(&removable_orphan?/1)
    Enum.each(orphans, &File.rm_rf/1)

    quarantined =
      Store.list()
      |> Enum.flat_map(fn {kind, key} ->
        case Store.verify(kind, key) do
          :ok -> []
          :miss -> []
          {:corrupt, reason} -> quarantine(kind, key, reason)
        end
      end)

    %{
      stale_locks_removed: locks,
      orphan_tmp_removed: orphans,
      quarantined: quarantined,
      report: deep(opts)
    }
  end

  @doc "Lock dirs whose owner is dead on this host (or unrecorded past grace)."
  @spec stale_lock_dirs() :: [Path.t()]
  def stale_lock_dirs do
    Layout.locks_dir()
    |> subdirs()
    |> Enum.filter(&match?({:stale, _}, Lock.dir_status(&1, nil)))
  end

  @doc """
  Staging dirs under `tmp/` whose owner is dead or unrecorded — interrupted
  publishes. (GC additionally requires a one-hour age before removal; the
  doctor counts them immediately so an interrupted publish is visible.)
  """
  @spec orphan_tmp_dirs() :: [Path.t()]
  def orphan_tmp_dirs do
    Layout.tmp_dir()
    |> subdirs()
    |> Enum.filter(fn dir ->
      case Lock.read_owner(dir) do
        {:ok, owner} -> not Lock.owner_alive?(owner)
        :none -> true
      end
    end)
  end

  # ── checks ─────────────────────────────────────────────────────────────────

  defp root_check do
    if File.dir?(Layout.root()),
      do: check(:root_exists, :ok, Layout.root()),
      else: check(:root_exists, :fail, {:missing, Layout.root()})
  end

  defp schema_check do
    case Layout.check_schema() do
      :ok -> check(:schema, :ok, Layout.schema_version())
      {:error, reason} -> check(:schema, :fail, reason)
    end
  end

  defp writable_check do
    probe = Path.join(Layout.root(), ".doctor-write-#{System.pid()}")

    case File.write(probe, "ok") do
      :ok ->
        _ = File.rm(probe)
        check(:writable, :ok, nil)

      {:error, posix} ->
        check(:writable, :fail, posix)
    end
  end

  defp free_space_check do
    case free_kib(Layout.root()) do
      {:ok, kib} when kib < 1_048_576 -> check(:free_space, :warn, %{free_kib: kib})
      {:ok, kib} -> check(:free_space, :ok, %{free_kib: kib})
      {:error, reason} -> check(:free_space, :warn, reason)
    end
  end

  defp stale_locks_check do
    stale = stale_lock_dirs()
    status = if stale == [], do: :ok, else: :warn
    check(:stale_locks, status, %{count: length(stale), dirs: stale})
  end

  defp orphan_tmp_check do
    orphans = orphan_tmp_dirs()
    status = if orphans == [], do: :ok, else: :warn
    check(:orphan_tmp, status, %{count: length(orphans), dirs: orphans})
  end

  defp manifests_check(sample) do
    refs = Store.list()

    bad =
      refs
      |> Enum.take(sample)
      |> Enum.flat_map(fn {kind, key} ->
        case Store.read_manifest(kind, key) do
          {:ok, _} -> []
          {:error, reason} -> [%{kind: kind, key: key, reason: reason}]
        end
      end)

    status = if bad == [], do: :ok, else: :fail

    check(:manifests, status, %{total: length(refs), sampled: min(sample, length(refs)), bad: bad})
  end

  defp verify_all_check do
    bad =
      Store.list()
      |> Enum.flat_map(fn {kind, key} ->
        case Store.verify(kind, key) do
          :ok -> []
          other -> [%{kind: kind, key: key, result: other}]
        end
      end)

    status = if bad == [], do: :ok, else: :fail
    check(:verify_all, status, %{bad: bad})
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp check(name, status, detail), do: %{name: name, status: status, detail: detail}

  defp finish(checks) do
    status =
      cond do
        Enum.any?(checks, &(&1.status == :fail)) -> :fail
        Enum.any?(checks, &(&1.status == :warn)) -> :warn
        true -> :ok
      end

    %{status: status, checks: checks, root: Layout.root()}
  end

  defp subdirs(dir) do
    case File.ls(dir) do
      {:ok, names} ->
        names |> Enum.sort() |> Enum.map(&Path.join(dir, &1)) |> Enum.filter(&File.dir?/1)

      {:error, _} ->
        []
    end
  end

  # Ownerless dirs may be mid-creation; only remove them past the lock grace.
  defp removable_orphan?(dir) do
    case Lock.read_owner(dir) do
      {:ok, _} -> true
      :none -> match?({:stale, _}, Lock.dir_status(dir, nil))
    end
  end

  defp quarantine(kind, key, reason) do
    to = Path.join(Layout.tmp_dir(), "quarantine-#{key}")
    _ = File.rm_rf(to)

    case File.rename(Layout.artifact_dir(kind, key), to) do
      :ok ->
        [%{kind: kind, key: key, to: to, reason: reason}]

      {:error, posix} ->
        [%{kind: kind, key: key, to: nil, reason: {:rename_failed, posix, reason}}]
    end
  end

  defp free_kib(path) do
    case System.find_executable("df") do
      nil ->
        {:error, :no_df}

      df ->
        case System.cmd(df, ["-k", path], stderr_to_stdout: true) do
          {out, 0} -> parse_df(out)
          {out, code} -> {:error, {:df, code, String.trim(out)}}
        end
    end
  end

  defp parse_df(out) do
    with [_header, line | _] <- String.split(out, "\n", trim: true),
         fields when length(fields) >= 4 <- String.split(line),
         {kib, ""} <- Integer.parse(Enum.at(fields, 3)) do
      {:ok, kib}
    else
      _ -> {:error, {:df_unparseable, out}}
    end
  end
end
