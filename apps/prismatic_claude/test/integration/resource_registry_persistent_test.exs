defmodule PrismaticClaude.ResourceRegistry.PersistentIntegrationTest do
  # async: false — isolated registry instance over globally-named ETS/DETS tables.
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.Store

  setup do
    store_dir = Path.join(System.tmp_dir!(), "rr_int_store_#{System.unique_integer([:positive])}")
    root = Path.join(System.tmp_dir!(), "rr_int_root_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(root, "agents"))

    on_exit(fn ->
      File.rm_rf(store_dir)
      File.rm_rf(root)
    end)

    {:ok, store_dir: store_dir, root: root}
  end

  defp write_agent(root, name, body) do
    path = Path.join([root, "agents", name])
    File.write!(path, body)
    path
  end

  defp start_registry(store_dir, root, extra \\ []) do
    opts =
      [
        name: :"rr_int_#{System.unique_integer([:positive])}",
        persistent_cache?: true,
        reconcile_on_start?: false,
        snapshot_dir: store_dir,
        scan_roots: [{root, :aiad}]
      ] ++ extra

    {:ok, pid} = start_supervised({ResourceRegistry, opts}, restart: :temporary)
    pid
  end

  test "first boot starts cold and reconcile_sync builds + persists the snapshot", %{store_dir: dir, root: root} do
    path = write_agent(root, "alpha.md", "# Alpha")

    pid = start_registry(dir, root)
    assert GenServer.call(pid, :status) in [:cold, :warm]

    {:ok, stats} = GenServer.call(pid, :reconcile_sync, 60_000)
    assert stats.files_new == 1

    assert GenServer.call(pid, :status) == :ready
    assert {:ok, %{type: :agent}} = Store.get_entry(path)
  end

  test "warm boot loads the persisted snapshot (no full parse) and reports ready/warm", %{store_dir: dir, root: root} do
    write_agent(root, "warm.md", "# Warm")

    # Cold instance builds + persists the snapshot, then stops.
    cold = start_registry(dir, root)
    {:ok, _} = GenServer.call(cold, :reconcile_sync, 60_000)
    :ok = stop_supervised(ResourceRegistry)

    # Fresh instance over the same persistent store — warm boot.
    warm = start_registry(dir, root)
    assert GenServer.call(warm, :status) in [:warm, :ready]
    assert GenServer.call(warm, :warm?) == true

    cache_stats = GenServer.call(warm, :cache_stats)
    assert cache_stats.snapshot_entries >= 1
    assert cache_stats.persistent_cache_enabled == true
  end

  test "force_rebuild clears and rebuilds from scratch", %{store_dir: dir, root: root} do
    write_agent(root, "one.md", "# One")
    write_agent(root, "two.md", "# Two")

    pid = start_registry(dir, root)
    {:ok, _} = GenServer.call(pid, :reconcile_sync, 60_000)

    {:ok, rebuilt} = GenServer.call(pid, :force_rebuild, 60_000)
    assert rebuilt.files_new == 2
    assert GenServer.call(pid, :status) == :ready
  end

  test "a deleted file is removed on the next reconcile", %{store_dir: dir, root: root} do
    keep = write_agent(root, "keep.md", "# Keep")
    drop = write_agent(root, "drop.md", "# Drop")

    pid = start_registry(dir, root)
    {:ok, _} = GenServer.call(pid, :reconcile_sync, 60_000)
    assert {:ok, _} = Store.get_entry(drop)

    File.rm!(drop)
    {:ok, stats} = GenServer.call(pid, :reconcile_sync, 60_000)

    assert stats.files_deleted == 1
    assert {:error, :not_found} = Store.get_entry(drop)
    assert {:ok, _} = Store.get_entry(keep)
  end

  test "stats/cache_stats expose the new observability fields", %{store_dir: dir, root: root} do
    write_agent(root, "obs.md", "# Obs")
    pid = start_registry(dir, root)
    {:ok, _} = GenServer.call(pid, :reconcile_sync, 60_000)

    stats = GenServer.call(pid, :stats, 15_000)
    assert stats.persistent_cache_enabled == true
    assert stats.status == :ready
    assert is_integer(stats.snapshot_entries)
    assert Map.has_key?(stats, :last_reconcile_duration_ms)

    cache_stats = GenServer.call(pid, :cache_stats, 15_000)
    assert cache_stats.store_initialized == true
    assert is_map(cache_stats.store)
  end
end
