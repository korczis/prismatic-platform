defmodule PrismaticClaude.ResourceRegistry.ReconcilerPropertyTest do
  @moduledoc """
  Property-style convergence tests for the reconciler: after any random sequence of
  create/update/delete operations, the persisted snapshot must exactly match the
  filesystem, and a subsequent reconcile must read nothing (idempotence).

  Uses a fixed `:rand` seed so failures are reproducible without a StreamData dependency.
  """
  # async: false — uses globally-named ETS + DETS tables.
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry.{Reconciler, Store, Tables}

  setup do
    Enum.each(Tables.tables(), fn table ->
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:set, :named_table, :public, read_concurrency: true])
      else
        :ets.delete_all_objects(table)
      end
    end)

    store_dir = Path.join(System.tmp_dir!(), "rr_prop_store_#{System.unique_integer([:positive])}")
    {:ok, _} = Store.init(snapshot_dir: store_dir, force_rebuild: true)

    root = Path.join(System.tmp_dir!(), "rr_prop_root_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(root, "agents"))

    on_exit(fn ->
      Store.close()
      File.rm_rf(store_dir)
      File.rm_rf(root)
    end)

    {:ok, root: root, roots: [{root, :aiad}]}
  end

  test "random op sequences converge; snapshot matches filesystem; final reconcile is a no-op",
       %{root: root, roots: roots} do
    :rand.seed(:exsss, {7, 13, 29})
    agents_dir = Path.join(root, "agents")
    base_time = System.os_time(:second)

    Enum.reduce(1..80, %{names: [], tick: 0}, fn _i, acc ->
      acc = apply_random_op(acc, agents_dir, base_time)
      {:ok, _stats} = Reconciler.reconcile(roots: roots)
      acc
    end)

    # Convergence: persisted entries exactly mirror the files on disk.
    {:ok, snapshot} = Store.load_snapshot()
    store_paths = MapSet.new(snapshot, & &1.path)
    fs_paths = agents_dir |> Path.join("*.md") |> Path.wildcard() |> MapSet.new()
    assert store_paths == fs_paths

    # Idempotence: with no further changes, nothing is read, parsed, added, or deleted.
    {:ok, final} = Reconciler.reconcile(roots: roots)
    assert final.files_read == 0
    assert final.files_new == 0
    assert final.files_changed == 0
    assert final.files_deleted == 0
  end

  defp apply_random_op(acc, agents_dir, base_time) do
    case Enum.random([:create, :create, :update, :delete]) do
      :create ->
        name = "a#{System.unique_integer([:positive])}.md"
        File.write!(Path.join(agents_dir, name), "# #{name} v0")
        %{acc | names: [name | acc.names]}

      :update when acc.names != [] ->
        name = Enum.random(acc.names)
        tick = acc.tick + 1
        path = Path.join(agents_dir, name)
        File.write!(path, "# #{name} v#{tick} #{String.duplicate("x", tick)}")
        File.touch!(path, base_time + tick)
        %{acc | tick: tick}

      :delete when acc.names != [] ->
        name = Enum.random(acc.names)
        File.rm(Path.join(agents_dir, name))
        %{acc | names: List.delete(acc.names, name)}

      _noop ->
        acc
    end
  end
end
