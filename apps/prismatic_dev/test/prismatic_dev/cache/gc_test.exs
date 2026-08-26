defmodule Prismatic.Dev.Cache.GCTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{GC, Layout, Lock, Store}

  @kind "beam-build-seed"

  defp publish!(tmp, seed, opts \\ []) do
    size = Keyword.get(opts, :size, 16)
    level = Keyword.get(opts, :level, "LOCAL_UNVERIFIED")
    src = fixture_tree(tmp, "src-#{seed}", %{"f" => String.duplicate("x", size)})
    k = key(seed)
    {:ok, _} = Store.publish(@kind, k, src, fields(level: level))
    k
  end

  defp touch!(k, iso) do
    File.write!(Layout.access_path(@kind, k), JSON.encode!(%{accessed_at: iso}))
  end

  test "plan never evicts protected, referenced or locked artifacts even under a zero budget", %{
    tmp_dir: tmp
  } do
    protected = publish!(tmp, :protected)
    referenced = publish!(tmp, :referenced)
    locked = publish!(tmp, :locked)
    free = publish!(tmp, :free)
    {:ok, lock} = Lock.acquire(@kind, locked, timeout_ms: 100)

    plan = GC.plan(protect: [protected], referenced: [referenced], max_bytes: 0)
    keep = MapSet.new(plan.keep, & &1.key)
    evict = MapSet.new(plan.evict, & &1.key)

    assert MapSet.member?(keep, protected)
    assert MapSet.member?(keep, referenced)
    assert MapSet.member?(keep, locked)
    assert evict == MapSet.new([free])
    assert plan.reasons["#{@kind}/#{protected}"] == :protected
    assert plan.reasons["#{@kind}/#{referenced}"] == :referenced
    assert plan.reasons["#{@kind}/#{locked}"] == :locked
    assert plan.reasons["#{@kind}/#{free}"] == :size_budget

    outcome = GC.run(plan, dry_run: false)
    assert outcome.evicted == ["#{@kind}/#{free}"]
    assert :miss = Store.lookup(@kind, free)
    assert {:hit, _} = Store.lookup(@kind, protected)
    assert {:hit, _} = Store.lookup(@kind, locked)
    Lock.release(lock)
  end

  test "run defaults to dry_run and deletes nothing", %{tmp_dir: tmp} do
    k = publish!(tmp, :dry)
    plan = GC.plan(max_bytes: 0)
    assert [%{key: ^k}] = plan.evict
    assert %{dry_run: true, evicted: [_]} = GC.run(plan)
    assert {:hit, _} = Store.lookup(@kind, k)
  end

  test "ranking evicts lowest trust, then least recently used, then largest first", %{
    tmp_dir: tmp
  } do
    low_old = publish!(tmp, :low_old, level: "LOCAL_UNVERIFIED", size: 10)
    low_new = publish!(tmp, :low_new, level: "LOCAL_UNVERIFIED", size: 10)
    high_big = publish!(tmp, :high_big, level: "CI_VALIDATED", size: 100)
    high_small = publish!(tmp, :high_small, level: "CI_VALIDATED", size: 20)

    touch!(low_old, "2026-01-01T00:00:00Z")
    touch!(low_new, "2026-06-01T00:00:00Z")
    touch!(high_big, "2026-03-01T00:00:00Z")
    touch!(high_small, "2026-03-01T00:00:00Z")

    order = GC.candidates() |> GC.eviction_order() |> Enum.map(& &1.key)
    assert order == [low_old, low_new, high_big, high_small]

    # Budget fits only the two CI-validated artifacts minus the big one.
    plan = GC.plan(max_bytes: 25)
    assert Enum.map(plan.evict, & &1.key) == [low_old, low_new, high_big]
    assert Enum.map(plan.keep, & &1.key) == [high_small]
    assert plan.bytes_after == 20
  end

  test "keep_generations keeps the N most recently used per kind", %{tmp_dir: tmp} do
    keys = for i <- 1..4, do: publish!(tmp, "gen#{i}")
    Enum.with_index(keys, fn k, i -> touch!(k, "2026-0#{i + 1}-01T00:00:00Z") end)

    plan = GC.plan(keep_generations: 2)
    assert Enum.sort(Enum.map(plan.keep, & &1.key)) == Enum.sort(Enum.take(keys, -2))
    assert Enum.all?(plan.evict, &(plan.reasons["#{@kind}/#{&1.key}"] == :generation_limit))
  end

  test "corrupt artifacts (no manifest) are always eviction candidates", %{tmp_dir: tmp} do
    k = publish!(tmp, :corrupt)
    File.rm!(Layout.manifest_path(@kind, k))
    plan = GC.plan()
    assert [%{key: ^k, corrupt?: true}] = plan.evict
    assert plan.reasons["#{@kind}/#{k}"] == :corrupt
  end

  test "tmp dirs are evicted only when older than one hour AND the owner is dead" do
    :ok = Layout.ensure()
    young_dead = Path.join(Layout.tmp_dir(), "publish-young")
    old_dead = Path.join(Layout.tmp_dir(), "publish-old-dead")
    old_alive = Path.join(Layout.tmp_dir(), "publish-old-alive")
    {pid, close} = spawn_sleeper()
    on_exit(close)

    write_owner!(young_dead, dead_pid())
    write_owner!(old_dead, dead_pid())
    write_owner!(old_alive, pid)

    assert GC.orphan_tmp_dirs() == []
    two_hours_ago = System.os_time(:second) - 2 * 60 * 60
    File.touch!(old_dead, two_hours_ago)
    File.touch!(old_alive, two_hours_ago)
    assert GC.orphan_tmp_dirs() == [old_dead]

    plan = GC.plan()
    assert plan.tmp_evict == [old_dead]
    assert %{tmp_removed: [^old_dead]} = GC.run(plan, dry_run: false)
    refute File.exists?(old_dead)
    assert File.exists?(old_alive)
    assert File.exists?(young_dead)
  end

  test "run skips an artifact that became locked between plan and run", %{tmp_dir: tmp} do
    k = publish!(tmp, :late_lock)
    plan = GC.plan(max_bytes: 0)
    {:ok, lock} = Lock.acquire(@kind, k, timeout_ms: 100)
    assert %{evicted: [], skipped: %{}} = outcome = GC.run(plan, dry_run: false)
    assert outcome.skipped["#{@kind}/#{k}"] == :locked
    Lock.release(lock)
  end

  test "a budget below the pinned total is reported as over_budget, never silently unmet", %{
    tmp_dir: tmp
  } do
    protected = publish!(tmp, :big_protected, size: 4096)
    free = publish!(tmp, :small_free, size: 16)

    plan = GC.plan(protect: [protected], max_bytes: 1024)
    assert Enum.map(plan.evict, & &1.key) == [free]
    assert plan.over_budget
    assert plan.pinned_bytes >= 4096
    assert plan.bytes_after > 1024

    relaxed = GC.plan(protect: [protected], max_bytes: 1_000_000)
    refute relaxed.over_budget
  end
end
