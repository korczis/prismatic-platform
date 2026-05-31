defmodule PrismaticClaude.ResourceRegistry.Store.DetsTest do
  # async: false — the DETS backend uses fixed, globally-named tables, so two
  # tests cannot drive it concurrently.
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry.Fingerprint
  alias PrismaticClaude.ResourceRegistry.Store.Dets

  setup do
    dir = Path.join(System.tmp_dir!(), "rr_dets_test_#{System.unique_integer([:positive])}")
    assert {:ok, status} = Dets.init(snapshot_dir: dir)
    assert status in [:initialized, :rebuilt]

    on_exit(fn ->
      Dets.close()
      File.rm_rf(dir)
    end)

    %{dir: dir}
  end

  defp entry(path), do: %{path: path, id: Path.basename(path, ".md"), type: :agent, name: path}

  defp fingerprint(path) do
    %Fingerprint{
      path: path,
      source: :aiad,
      resource_type: :agent,
      size: 10,
      mtime: 123,
      extension: ".md",
      parser_version: 1,
      schema_version: 1
    }
  end

  describe "entries" do
    test "put_entry then get_entry round-trips by path" do
      e = entry(".aiad/agents/foo.md")
      assert :ok = Dets.put_entry(e)
      assert {:ok, ^e} = Dets.get_entry(".aiad/agents/foo.md")
    end

    test "get_entry returns :not_found for an unknown path" do
      assert {:error, :not_found} = Dets.get_entry(".aiad/agents/missing.md")
    end

    test "put_entry rejects an entry without a binary path" do
      assert {:error, :missing_path} = Dets.put_entry(%{id: "x", type: :agent})
    end

    test "load_snapshot returns all stored entries" do
      assert :ok = Dets.put_entry(entry(".aiad/agents/a.md"))
      assert :ok = Dets.put_entry(entry(".aiad/commands/b.md"))
      assert {:ok, entries} = Dets.load_snapshot()
      paths = Enum.map(entries, & &1.path)
      assert ".aiad/agents/a.md" in paths
      assert ".aiad/commands/b.md" in paths
    end
  end

  describe "fingerprints" do
    test "put_fingerprint then get_fingerprint round-trips by path" do
      fp = fingerprint(".aiad/agents/foo.md")
      assert :ok = Dets.put_fingerprint(fp)
      assert {:ok, ^fp} = Dets.get_fingerprint(".aiad/agents/foo.md")
    end

    test "load_fingerprints returns a path-keyed map" do
      fp = fingerprint(".aiad/agents/foo.md")
      assert :ok = Dets.put_fingerprint(fp)
      assert {:ok, %{".aiad/agents/foo.md" => ^fp}} = Dets.load_fingerprints()
    end

    test "list_paths reflects stored fingerprints" do
      assert :ok = Dets.put_fingerprint(fingerprint(".aiad/agents/foo.md"))
      assert {:ok, paths} = Dets.list_paths()
      assert ".aiad/agents/foo.md" in paths
    end
  end

  describe "delete_path/1 and clear!/0" do
    test "delete_path removes both the entry and its fingerprint" do
      path = ".aiad/agents/foo.md"
      assert :ok = Dets.put_entry(entry(path))
      assert :ok = Dets.put_fingerprint(fingerprint(path))

      assert :ok = Dets.delete_path(path)

      assert {:error, :not_found} = Dets.get_entry(path)
      assert {:error, :not_found} = Dets.get_fingerprint(path)
    end

    test "clear! empties both tables" do
      assert :ok = Dets.put_entry(entry(".aiad/agents/foo.md"))
      assert :ok = Dets.put_fingerprint(fingerprint(".aiad/agents/foo.md"))

      assert :ok = Dets.clear!()

      assert %{entries: 0, fingerprints: 0} = Dets.stats()
    end
  end

  describe "stats/0 and sync/0" do
    test "stats counts entries and fingerprints" do
      assert :ok = Dets.put_entry(entry(".aiad/agents/foo.md"))
      assert :ok = Dets.put_fingerprint(fingerprint(".aiad/agents/foo.md"))
      assert %{entries: 1, fingerprints: 1} = Dets.stats()
    end

    test "sync returns :ok" do
      assert :ok = Dets.sync()
    end
  end
end
