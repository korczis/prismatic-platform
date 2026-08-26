defmodule Prismatic.Dev.Cache.LayoutTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.Layout

  @key String.duplicate("ab", 32)

  test "root follows PRISMATIC_CACHE_ROOT and every path lives beneath it", %{tmp_dir: tmp} do
    root = Layout.root()
    assert String.starts_with?(root, tmp)

    for path <- [
          Layout.schema_file(),
          Layout.artifacts_dir(),
          Layout.kind_dir("beam-build-seed"),
          Layout.artifact_dir("beam-build-seed", @key),
          Layout.payload_dir("beam-build-seed", @key),
          Layout.manifest_path("beam-build-seed", @key),
          Layout.access_path("beam-build-seed", @key),
          Layout.tmp_dir(),
          Layout.locks_dir(),
          Layout.lock_dir("beam-build-seed", @key),
          Layout.results_dir(),
          Layout.new_tmp_path()
        ] do
      assert String.starts_with?(path, root), path
      refute path =~ "..", path
    end
  end

  test "ensure/0 creates the layout and records the schema version" do
    assert :ok = Layout.ensure()
    assert File.dir?(Layout.artifacts_dir())
    assert File.dir?(Layout.tmp_dir())
    assert File.dir?(Layout.locks_dir())
    assert File.dir?(Layout.results_dir())
    assert File.read!(Layout.schema_file()) |> String.trim() == to_string(Layout.schema_version())
    assert :ok = Layout.check_schema()
  end

  test "check_schema/0 refuses a foreign schema version instead of reusing it" do
    assert :ok = Layout.ensure()
    File.write!(Layout.schema_file(), "999\n")
    assert {:error, :schema_mismatch} = Layout.check_schema()
  end

  test "kind and key validation reject anything usable for traversal" do
    assert Layout.valid_kind?("beam-build-seed")
    refute Layout.valid_kind?("../etc")
    refute Layout.valid_kind?("a/b")
    refute Layout.valid_kind?("")
    refute Layout.valid_kind?(nil)

    assert Layout.valid_key?(@key)
    refute Layout.valid_key?(String.upcase(@key))
    refute Layout.valid_key?(String.duplicate("a", 63))
    refute Layout.valid_key?("../" <> String.duplicate("a", 61))
    refute Layout.valid_key?(nil)

    assert :ok = Layout.validate_ref("beam-build-seed", @key)
    assert {:error, _} = Layout.validate_ref("bad kind", @key)
    assert {:error, _} = Layout.validate_ref("beam-build-seed", "short")
  end

  test "new_tmp_path/1 yields distinct paths under tmp/" do
    a = Layout.new_tmp_path("publish")
    b = Layout.new_tmp_path("publish")
    assert a != b
    assert Path.dirname(a) == Layout.tmp_dir()
  end
end
