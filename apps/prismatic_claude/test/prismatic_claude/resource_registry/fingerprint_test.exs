defmodule PrismaticClaude.ResourceRegistry.FingerprintTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.ResourceRegistry.Fingerprint

  setup do
    path = Path.join(System.tmp_dir!(), "fp_test_#{System.unique_integer([:positive])}.md")
    File.write!(path, "# Test\ncontent")
    on_exit(fn -> File.rm(path) end)
    {:ok, path: path}
  end

  describe "create/4" do
    test "creates a fingerprint without a content hash by default", %{path: path} do
      {:ok, fp} = Fingerprint.create(path, :aiad, :agent, parser_v: 1, schema_v: 1)

      assert fp.path == path
      assert fp.source == :aiad
      assert fp.resource_type == :agent
      assert fp.size > 0
      assert fp.parser_version == 1
      assert fp.schema_version == 1
      assert is_nil(fp.content_hash)
    end

    test "computes a hex content hash when compute_hash: true", %{path: path} do
      {:ok, fp} = Fingerprint.create(path, :aiad, :agent, parser_v: 1, schema_v: 1, compute_hash: true)

      assert is_binary(fp.content_hash)
      assert String.length(fp.content_hash) == 64
      assert String.downcase(fp.content_hash) == fp.content_hash
    end

    test "returns an error for a nonexistent file" do
      assert {:error, :enoent} = Fingerprint.create("/nonexistent/file.md", :aiad, :agent)
    end
  end

  describe "changed?/2" do
    setup %{path: path} do
      {:ok, fp} = Fingerprint.create(path, :aiad, :agent, parser_v: 1, schema_v: 1)
      {:ok, fp: fp}
    end

    test "identical fingerprints are :unchanged", %{fp: fp} do
      assert Fingerprint.changed?(fp, fp) == :unchanged
    end

    test "size change is :changed", %{fp: fp} do
      assert Fingerprint.changed?(fp, %{fp | size: fp.size + 1}) == :changed
    end

    test "mtime change is :changed", %{fp: fp} do
      assert Fingerprint.changed?(fp, %{fp | mtime: fp.mtime + 1}) == :changed
    end

    test "parser_version bump is :changed", %{fp: fp} do
      assert Fingerprint.changed?(fp, %{fp | parser_version: fp.parser_version + 1}) == :changed
    end

    test "schema_version bump is :changed", %{fp: fp} do
      assert Fingerprint.changed?(fp, %{fp | schema_version: fp.schema_version + 1}) == :changed
    end

    test "inode-only change is intentionally :unchanged (fresh checkout/container rebuild)", %{fp: fp} do
      # inode/ctime are diagnostic only and deliberately excluded from the change gate:
      # a git clone or container rebuild changes them for every identical file.
      assert Fingerprint.changed?(fp, %{fp | inode: (fp.inode || 0) + 1}) == :unchanged
    end

    test "differing content hashes (cheap gate equal) is :content_changed", %{fp: fp} do
      a = %{fp | content_hash: "aaa"}
      b = %{fp | content_hash: "bbb"}
      assert Fingerprint.changed?(a, b) == :content_changed
    end
  end

  describe "hash_content/1 and hash_file/1" do
    test "hash_content/1 returns lowercase hex of in-memory content" do
      hash = Fingerprint.hash_content("abc")
      assert String.length(hash) == 64
      assert String.downcase(hash) == hash
    end

    test "hash_file/1 hashes a file", %{path: path} do
      assert {:ok, hash} = Fingerprint.hash_file(path)
      assert String.length(hash) == 64
    end

    test "hash_file/1 returns error for a nonexistent file" do
      assert {:error, :enoent} = Fingerprint.hash_file("/nonexistent/file.md")
    end
  end

  describe "to_map/1 and from_map/1" do
    test "roundtrip preserves identity", %{path: path} do
      {:ok, fp} = Fingerprint.create(path, :aiad, :agent, parser_v: 1, schema_v: 1)

      restored = fp |> Fingerprint.to_map() |> Fingerprint.from_map()

      assert restored == fp
    end

    test "from_map/1 accepts string keys without dynamic atom creation" do
      restored = Fingerprint.from_map(%{"path" => "/x.md", "source" => :aiad, "size" => 3})

      assert restored.path == "/x.md"
      assert restored.source == :aiad
      assert restored.size == 3
    end
  end
end
