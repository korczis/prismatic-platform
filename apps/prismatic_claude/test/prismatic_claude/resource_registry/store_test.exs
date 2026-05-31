defmodule PrismaticClaude.ResourceRegistry.StoreTest do
  # async: false — exercises the globally-named DETS tables via the Store behaviour.
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry.{Fingerprint, Store}

  setup do
    dir = Path.join(System.tmp_dir!(), "rr_store_#{System.unique_integer([:positive])}")
    {:ok, _} = Store.init(snapshot_dir: dir, force_rebuild: true)

    on_exit(fn ->
      Store.close()
      File.rm_rf(dir)
    end)

    {:ok, dir: dir}
  end

  test "default adapter is the DETS backend" do
    assert Store.adapter() == PrismaticClaude.ResourceRegistry.Store.Dets
  end

  test "put_entry/get_entry roundtrip (keyed by path)" do
    entry = %{id: "x", type: :agent, path: "/a/x.md", name: "X"}
    assert :ok = Store.put_entry(entry)
    assert {:ok, ^entry} = Store.get_entry("/a/x.md")
  end

  test "put_entry rejects an entry without a path" do
    assert {:error, :missing_path} = Store.put_entry(%{id: "x", type: :agent})
  end

  test "load_snapshot returns every persisted entry" do
    :ok = Store.put_entry(%{id: "a", type: :agent, path: "/p/a.md"})
    :ok = Store.put_entry(%{id: "b", type: :command, path: "/p/b.md"})

    {:ok, entries} = Store.load_snapshot()
    assert length(entries) == 2
  end

  test "fingerprint roundtrip + load_fingerprints map" do
    {:ok, fp} = Fingerprint.create("mix.exs", :aiad, :metadata, parser_v: 1, schema_v: 1)

    assert :ok = Store.put_fingerprint(fp)
    assert {:ok, ^fp} = Store.get_fingerprint(fp.path)

    {:ok, map} = Store.load_fingerprints()
    assert Map.fetch!(map, fp.path) == fp
  end

  test "delete_path removes both entry and fingerprint" do
    {:ok, fp} = Fingerprint.create("mix.exs", :aiad, :metadata, parser_v: 1, schema_v: 1)
    :ok = Store.put_entry(%{id: "m", type: :metadata, path: fp.path})
    :ok = Store.put_fingerprint(fp)

    assert :ok = Store.delete_path(fp.path)
    assert {:error, :not_found} = Store.get_entry(fp.path)
    assert {:error, :not_found} = Store.get_fingerprint(fp.path)
  end

  test "clear! empties both tables" do
    :ok = Store.put_entry(%{id: "a", type: :agent, path: "/p/a.md"})
    assert :ok = Store.clear!()
    assert {:ok, []} = Store.load_snapshot()
  end

  test "stats reports object counts" do
    :ok = Store.put_entry(%{id: "a", type: :agent, path: "/p/a.md"})
    stats = Store.stats()
    assert stats.entries >= 1
    assert is_integer(stats.fingerprints)
  end
end
