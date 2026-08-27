defmodule Prismatic.Dev.Cache.GC do
  @moduledoc """
  Garbage collection planner and executor for the artifact store.

  `plan/1` is pure with respect to the store (it only reads) and returns an
  explicit keep/evict decision with a reason per artifact. `run/2` executes a
  plan and defaults to `dry_run: true`.

  Never evicted: keys in `protect`, keys in `referenced` (active worktrees),
  artifacts whose lock is held by a live owner, and staging dirs under `tmp/`
  that are younger than one hour or whose owner pid is alive.

  Eviction ranking (first to go): lowest trust level, then least recently
  used, then largest.
  """

  alias Prismatic.Dev.Cache.{Layout, Lock, Store, Trust}

  @tmp_min_age_ms 60 * 60 * 1000

  @typedoc "One artifact as seen by the planner."
  @type candidate :: %{
          kind: String.t(),
          key: String.t(),
          trust: String.t(),
          last_used_at: String.t() | nil,
          bytes: non_neg_integer(),
          locked?: boolean(),
          corrupt?: boolean()
        }

  @typedoc "A GC plan."
  @type plan :: %{
          keep: [candidate()],
          evict: [candidate()],
          tmp_evict: [Path.t()],
          reasons: %{String.t() => atom()},
          bytes_before: non_neg_integer(),
          bytes_after: non_neg_integer(),
          over_budget: boolean(),
          pinned_bytes: non_neg_integer()
        }

  @doc """
  Build a plan. Options:

    * `keep_generations` — per kind, keep at most this many unprotected
      artifacts, chosen purely by recency of use (`last_used_at`, newest first;
      trust is NOT a factor here — it ranks the `max_bytes` eviction below).
      Default: unlimited
    * `protect` — keys never evicted
    * `referenced` — keys referenced by active worktrees, never evicted
    * `max_bytes` — evict lowest-ranked artifacts until the total fits
    * `now_ms` — override wall clock (tests)
  """
  @spec plan(keyword()) :: plan()
  def plan(opts \\ []) do
    protect = MapSet.new(Keyword.get(opts, :protect, []))
    referenced = MapSet.new(Keyword.get(opts, :referenced, []))
    keep_generations = Keyword.get(opts, :keep_generations)
    max_bytes = Keyword.get(opts, :max_bytes)

    candidates = candidates()

    {pinned, free} =
      Enum.split_with(candidates, fn c ->
        MapSet.member?(protect, c.key) or MapSet.member?(referenced, c.key) or c.locked?
      end)

    reasons =
      Map.new(pinned, fn c ->
        {ref(c),
         cond do
           MapSet.member?(protect, c.key) -> :protected
           MapSet.member?(referenced, c.key) -> :referenced
           true -> :locked
         end}
      end)

    {corrupt, healthy} = Enum.split_with(free, & &1.corrupt?)
    reasons = Enum.reduce(corrupt, reasons, &Map.put(&2, ref(&1), :corrupt))

    {gen_evict, gen_keep} = apply_generations(healthy, keep_generations)
    reasons = Enum.reduce(gen_evict, reasons, &Map.put(&2, ref(&1), :generation_limit))

    pinned_bytes = Enum.sum(Enum.map(pinned, & &1.bytes))
    {size_evict, size_keep} = apply_budget(gen_keep, max_bytes, pinned_bytes)
    reasons = Enum.reduce(size_evict, reasons, &Map.put(&2, ref(&1), :size_budget))
    reasons = Enum.reduce(size_keep, reasons, &Map.put_new(&2, ref(&1), :retained))

    evict = corrupt ++ gen_evict ++ size_evict
    keep = pinned ++ size_keep
    before = Enum.sum(Enum.map(candidates, & &1.bytes))

    after_bytes = before - Enum.sum(Enum.map(evict, & &1.bytes))

    %{
      keep: keep,
      evict: evict,
      tmp_evict: orphan_tmp_dirs(Keyword.get(opts, :now_ms)),
      reasons: reasons,
      bytes_before: before,
      bytes_after: after_bytes,
      # Protected, referenced and locked artifacts are never evicted, so a
      # budget smaller than their sum cannot be met. Say so instead of
      # returning a plan that silently leaves the cache over budget.
      over_budget: is_integer(max_bytes) and after_bytes > max_bytes,
      pinned_bytes: pinned_bytes
    }
  end

  @doc """
  Execute a plan. `dry_run: true` (default) reports without deleting.
  Each eviction re-checks the lock and skips artifacts that became locked.
  """
  @spec run(plan(), keyword()) :: %{
          dry_run: boolean(),
          evicted: [String.t()],
          skipped: %{String.t() => term()},
          tmp_removed: [Path.t()]
        }
  def run(plan, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, true)

    {evicted, skipped} =
      Enum.reduce(plan.evict, {[], %{}}, fn c, {ok, bad} ->
        case evict_one(c, dry_run) do
          :ok -> {[ref(c) | ok], bad}
          {:error, reason} -> {ok, Map.put(bad, ref(c), reason)}
        end
      end)

    tmp_removed =
      Enum.filter(plan.tmp_evict, fn dir ->
        dry_run or match?({:ok, _}, File.rm_rf(dir))
      end)

    %{
      dry_run: dry_run,
      evicted: Enum.reverse(evicted),
      skipped: skipped,
      tmp_removed: tmp_removed
    }
  end

  @doc "Candidates as the planner sees them (reads manifests, locks, access files)."
  @spec candidates() :: [candidate()]
  def candidates do
    Enum.map(Store.list(), fn {kind, key} ->
      {trust, bytes, corrupt?} =
        case Store.read_manifest(kind, key) do
          {:ok, m} -> {m.producer.validation_level, m.payload.logical_bytes, false}
          {:error, _} -> {"LOCAL_UNVERIFIED", 0, true}
        end

      %{
        kind: kind,
        key: key,
        trust: trust,
        last_used_at: Store.last_used_at(kind, key),
        bytes: bytes,
        locked?: Lock.held_for_gc?(kind, key),
        corrupt?: corrupt?
      }
    end)
  end

  @doc """
  Staging dirs under `tmp/` that are orphaned: older than one hour AND whose
  owner pid is dead (or unrecorded).
  """
  @spec orphan_tmp_dirs(non_neg_integer() | nil) :: [Path.t()]
  def orphan_tmp_dirs(now_ms \\ nil) do
    now = now_ms || System.os_time(:millisecond)

    case File.ls(Layout.tmp_dir()) do
      {:ok, names} ->
        names
        |> Enum.map(&Path.join(Layout.tmp_dir(), &1))
        |> Enum.filter(&File.dir?/1)
        |> Enum.filter(fn dir -> age_ms(dir, now) >= @tmp_min_age_ms and owner_dead?(dir) end)
        |> Enum.sort()

      {:error, _} ->
        []
    end
  end

  @doc "Stable eviction order: lowest trust, oldest use, largest first."
  @spec eviction_order([candidate()]) :: [candidate()]
  def eviction_order(candidates) do
    Enum.sort_by(candidates, fn c -> {Trust.rank(c.trust), c.last_used_at || "", -c.bytes} end)
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp ref(c), do: "#{c.kind}/#{c.key}"

  defp evict_one(_c, true), do: :ok
  defp evict_one(c, false), do: Store.delete(c.kind, c.key)

  defp apply_generations(candidates, nil), do: {[], candidates}

  defp apply_generations(candidates, n) when is_integer(n) and n >= 0 do
    candidates
    |> Enum.group_by(& &1.kind)
    |> Enum.reduce({[], []}, fn {_kind, group}, {evict, keep} ->
      ordered = Enum.sort_by(group, fn c -> c.last_used_at || "" end, :desc)
      {kept, dropped} = Enum.split(ordered, n)
      {dropped ++ evict, kept ++ keep}
    end)
  end

  defp apply_budget(candidates, nil, _pinned), do: {[], candidates}

  defp apply_budget(candidates, max_bytes, pinned_bytes) do
    total = pinned_bytes + Enum.sum(Enum.map(candidates, & &1.bytes))

    candidates
    |> eviction_order()
    |> Enum.reduce({[], [], total}, fn c, {evict, keep, running} ->
      if running > max_bytes,
        do: {[c | evict], keep, running - c.bytes},
        else: {evict, [c | keep], running}
    end)
    |> then(fn {evict, keep, _} -> {Enum.reverse(evict), Enum.reverse(keep)} end)
  end

  defp age_ms(dir, now) do
    case File.stat(dir, time: :posix) do
      {:ok, %File.Stat{mtime: mtime}} -> max(now - mtime * 1000, 0)
      {:error, _} -> 0
    end
  end

  defp owner_dead?(dir) do
    case Lock.read_owner(dir) do
      {:ok, owner} -> not Lock.owner_alive?(owner)
      :none -> true
    end
  end
end
