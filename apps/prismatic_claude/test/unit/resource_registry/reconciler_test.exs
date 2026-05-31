defmodule PrismaticClaude.ResourceRegistry.ReconcilerTest do
  # async: false — uses the globally-named ETS + DETS tables.
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry.{Reconciler, Store, Tables}

  setup do
    # Ensure the ETS lookup tables exist independent of application boot.
    Enum.each(Tables.tables(), fn table ->
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:set, :named_table, :public, read_concurrency: true])
      else
        :ets.delete_all_objects(table)
      end
    end)

    store_dir = Path.join(System.tmp_dir!(), "rr_recon_store_#{System.unique_integer([:positive])}")
    {:ok, _} = Store.init(snapshot_dir: store_dir, force_rebuild: true)

    root = Path.join(System.tmp_dir!(), "rr_recon_root_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(root, "agents"))

    on_exit(fn ->
      Store.close()
      File.rm_rf(store_dir)
      File.rm_rf(root)
    end)

    {:ok, root: root, roots: [{root, :aiad}]}
  end

  defp write_agent(root, name, body) do
    path = Path.join([root, "agents", name])
    File.write!(path, body)
    path
  end

  test "a new file is read and parsed exactly once", %{root: root, roots: roots} do
    write_agent(root, "alpha.md", "# Alpha\ncontent")

    {:ok, stats} = Reconciler.reconcile(roots: roots)

    assert stats.files_new == 1
    assert stats.files_read == 1
    assert stats.files_parsed == 1
    assert stats.files_unchanged == 0
  end

  test "an unchanged file is NOT re-read on the second reconcile (warm boot)", %{root: root, roots: roots} do
    write_agent(root, "beta.md", "# Beta")

    {:ok, _first} = Reconciler.reconcile(roots: roots)
    {:ok, second} = Reconciler.reconcile(roots: roots)

    assert second.files_unchanged == 1
    assert second.files_read == 0
    assert second.files_new == 0
  end

  test "exactly one changed file causes exactly one read", %{root: root, roots: roots} do
    path = write_agent(root, "gamma.md", "# Gamma v1")
    write_agent(root, "stable.md", "# Stable")

    {:ok, _first} = Reconciler.reconcile(roots: roots)

    File.write!(path, "# Gamma v2 — content changed and longer")
    File.touch!(path, System.os_time(:second) + 5)

    {:ok, second} = Reconciler.reconcile(roots: roots)

    assert second.files_changed == 1
    assert second.files_read == 1
    assert second.files_unchanged == 1
  end

  test "a deleted file removes the stale entry from store and ETS", %{root: root, roots: roots} do
    path = write_agent(root, "delta.md", "# Delta")

    {:ok, _first} = Reconciler.reconcile(roots: roots)
    {:ok, entry} = Store.get_entry(path)
    assert [{_, _}] = :ets.lookup(Tables.table_for(:agent), entry.id)

    File.rm!(path)
    {:ok, second} = Reconciler.reconcile(roots: roots)

    assert second.files_deleted == 1
    assert {:error, :not_found} = Store.get_entry(path)
    assert [] = :ets.lookup(Tables.table_for(:agent), entry.id)
  end

  test "reconcile is idempotent (repeats with no changes stay all-unchanged)", %{root: root, roots: roots} do
    write_agent(root, "epsilon.md", "# E")

    {:ok, _first} = Reconciler.reconcile(roots: roots)
    {:ok, second} = Reconciler.reconcile(roots: roots)
    {:ok, third} = Reconciler.reconcile(roots: roots)

    assert second.files_unchanged == 1 and second.files_read == 0
    assert third.files_unchanged == 1 and third.files_read == 0
  end

  test "parser_version bump invalidates entries and forces a re-read", %{root: root, roots: roots} do
    write_agent(root, "zeta.md", "# Zeta")

    {:ok, _first} = Reconciler.reconcile(roots: roots, parser_version: 1)
    {:ok, second} = Reconciler.reconcile(roots: roots, parser_version: 2)

    assert second.files_changed == 1
    assert second.files_read == 1
  end
end
