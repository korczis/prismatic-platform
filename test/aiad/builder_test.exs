defmodule AIAD.BuilderTest do
  @moduledoc """
  Comprehensive test suite for AIAD.Builder module.

  ARCHER SUPREME Evolution - Test Coverage Initiative
  Tests: 20 unit tests for registry building functionality
  """
  use ExUnit.Case, async: true

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "builder.ex"))
    :ok
  end

  setup do
    # Create a temp directory for test files
    temp_dir = Path.join(System.tmp_dir!(), "aiad_builder_test_#{:rand.uniform(10000)}")
    File.mkdir_p!(temp_dir)

    on_exit(fn ->
      File.rm_rf!(temp_dir)
    end)

    {:ok, temp_dir: temp_dir}
  end

  describe "to_registry_entry/1" do
    test "adds source and cache_key to spec" do
      spec = %{
        spec: %{"id" => "test-agent", "version" => "1.0.0"},
        source: "/path/to/agent.md"
      }

      entry = AIAD.Builder.to_registry_entry(spec)

      assert entry["source"] == "/path/to/agent.md"
      assert is_binary(entry["cache_key"])
      assert String.length(entry["cache_key"]) == 16
    end

    test "ensures aiad_version is present" do
      spec = %{
        spec: %{"id" => "test"},
        source: "/test.md"
      }

      entry = AIAD.Builder.to_registry_entry(spec)

      assert entry["aiad_version"] == "1.0.0"
    end

    test "preserves existing aiad_version" do
      spec = %{
        spec: %{"id" => "test", "aiad_version" => "2.0.0"},
        source: "/test.md"
      }

      entry = AIAD.Builder.to_registry_entry(spec)

      assert entry["aiad_version"] == "2.0.0"
    end

    test "copies name to id for commands" do
      spec = %{
        spec: %{"name" => "orchestrate", "version" => "1.0.0"},
        source: "/cmd.md"
      }

      entry = AIAD.Builder.to_registry_entry(spec)

      assert entry["id"] == "orchestrate"
      assert entry["name"] == "orchestrate"
    end

    test "generates deterministic cache keys" do
      spec = %{
        spec: %{"id" => "test", "version" => "1.0.0"},
        source: "/test.md"
      }

      entry1 = AIAD.Builder.to_registry_entry(spec)
      entry2 = AIAD.Builder.to_registry_entry(spec)

      assert entry1["cache_key"] == entry2["cache_key"]
    end

    test "generates different cache keys for different specs" do
      spec1 = %{
        spec: %{"id" => "agent-1", "version" => "1.0.0"},
        source: "/agent1.md"
      }

      spec2 = %{
        spec: %{"id" => "agent-2", "version" => "1.0.0"},
        source: "/agent2.md"
      }

      entry1 = AIAD.Builder.to_registry_entry(spec1)
      entry2 = AIAD.Builder.to_registry_entry(spec2)

      assert entry1["cache_key"] != entry2["cache_key"]
    end

    test "handles map without source wrapper" do
      spec = %{"id" => "direct-spec", "version" => "1.0.0"}

      entry = AIAD.Builder.to_registry_entry(spec)

      assert entry["id"] == "direct-spec"
      assert is_binary(entry["cache_key"])
    end
  end

  describe "stable_sort/1" do
    test "sorts entries by id ascending" do
      entries = [
        %{"id" => "charlie", "version" => "1.0.0"},
        %{"id" => "alpha", "version" => "1.0.0"},
        %{"id" => "bravo", "version" => "1.0.0"}
      ]

      sorted = AIAD.Builder.stable_sort(entries)

      ids = Enum.map(sorted, & &1["id"])
      assert ids == ["alpha", "bravo", "charlie"]
    end

    test "sorts entries by version descending within same id" do
      entries = [
        %{"id" => "agent", "version" => "1.0.0"},
        %{"id" => "agent", "version" => "3.0.0"},
        %{"id" => "agent", "version" => "2.0.0"}
      ]

      sorted = AIAD.Builder.stable_sort(entries)

      versions = Enum.map(sorted, & &1["version"])
      assert versions == ["3.0.0", "2.0.0", "1.0.0"]
    end

    test "handles mixed ids and versions" do
      entries = [
        %{"id" => "b", "version" => "1.0.0"},
        %{"id" => "a", "version" => "2.0.0"},
        %{"id" => "a", "version" => "1.0.0"},
        %{"id" => "b", "version" => "2.0.0"}
      ]

      sorted = AIAD.Builder.stable_sort(entries)

      expected = [
        %{"id" => "a", "version" => "2.0.0"},
        %{"id" => "a", "version" => "1.0.0"},
        %{"id" => "b", "version" => "2.0.0"},
        %{"id" => "b", "version" => "1.0.0"}
      ]

      assert sorted == expected
    end

    test "handles missing id with empty string default" do
      entries = [
        %{"version" => "1.0.0"},
        %{"id" => "agent", "version" => "1.0.0"}
      ]

      sorted = AIAD.Builder.stable_sort(entries)

      # Entry without id should sort first (empty string)
      assert hd(sorted)["id"] == nil or not Map.has_key?(hd(sorted), "id")
    end

    test "handles missing version with default" do
      entries = [
        %{"id" => "agent"},
        %{"id" => "agent", "version" => "1.0.0"}
      ]

      # Should not crash
      sorted = AIAD.Builder.stable_sort(entries)
      assert length(sorted) == 2
    end

    test "handles pre-release versions" do
      entries = [
        %{"id" => "agent", "version" => "1.0.0-beta"},
        %{"id" => "agent", "version" => "1.0.0"},
        %{"id" => "agent", "version" => "1.0.0-alpha"}
      ]

      # Should not crash
      sorted = AIAD.Builder.stable_sort(entries)
      assert length(sorted) == 3
    end

    test "handles empty list" do
      assert AIAD.Builder.stable_sort([]) == []
    end

    test "handles single entry" do
      entries = [%{"id" => "only", "version" => "1.0.0"}]

      sorted = AIAD.Builder.stable_sort(entries)

      assert sorted == entries
    end
  end

  describe "build_registry/2" do
    test "writes registry to JSONL file", %{temp_dir: temp_dir} do
      specs = [
        %{spec: %{"id" => "agent-1", "version" => "1.0.0"}, source: "/a.md"},
        %{spec: %{"id" => "agent-2", "version" => "1.0.0"}, source: "/b.md"}
      ]

      output_path = Path.join(temp_dir, "registry.jsonl")
      AIAD.Builder.build_registry(specs, output_path)

      assert File.exists?(output_path)

      content = File.read!(output_path)
      lines = String.split(content, "\n", trim: true)
      assert length(lines) == 2
    end

    test "entries are sorted in registry", %{temp_dir: temp_dir} do
      specs = [
        %{spec: %{"id" => "zulu", "version" => "1.0.0"}, source: "/z.md"},
        %{spec: %{"id" => "alpha", "version" => "1.0.0"}, source: "/a.md"}
      ]

      output_path = Path.join(temp_dir, "registry.jsonl")
      AIAD.Builder.build_registry(specs, output_path)

      {:ok, loaded} = AIAD.Builder.load_registry(output_path)
      ids = Enum.map(loaded, & &1["id"])

      assert ids == ["alpha", "zulu"]
    end

    test "each line is valid JSON", %{temp_dir: temp_dir} do
      specs = [
        %{spec: %{"id" => "test", "version" => "1.0.0"}, source: "/t.md"}
      ]

      output_path = Path.join(temp_dir, "registry.jsonl")
      AIAD.Builder.build_registry(specs, output_path)

      content = File.read!(output_path)
      lines = String.split(content, "\n", trim: true)

      for line <- lines do
        {:ok, _decoded} = AIAD.JSON.decode(line)
      end
    end
  end

  describe "load_registry/1" do
    test "loads existing registry file", %{temp_dir: temp_dir} do
      registry_path = Path.join(temp_dir, "test.jsonl")
      content = ~s({"id":"agent-1","version":"1.0.0"}\n{"id":"agent-2","version":"2.0.0"}\n)
      File.write!(registry_path, content)

      {:ok, entries} = AIAD.Builder.load_registry(registry_path)

      assert length(entries) == 2
      assert Enum.any?(entries, & &1["id"] == "agent-1")
    end

    test "returns empty list for non-existent file", %{temp_dir: temp_dir} do
      {:ok, entries} = AIAD.Builder.load_registry(Path.join(temp_dir, "missing.jsonl"))

      assert entries == []
    end

    test "handles empty file", %{temp_dir: temp_dir} do
      registry_path = Path.join(temp_dir, "empty.jsonl")
      File.write!(registry_path, "")

      {:ok, entries} = AIAD.Builder.load_registry(registry_path)

      assert entries == []
    end

    test "handles malformed JSON lines gracefully", %{temp_dir: temp_dir} do
      registry_path = Path.join(temp_dir, "malformed.jsonl")
      content = ~s({"id":"valid"}\nnot json\n{"id":"also-valid"}\n)
      File.write!(registry_path, content)

      {:ok, entries} = AIAD.Builder.load_registry(registry_path)

      # Should have 3 entries (malformed returns empty map)
      assert length(entries) == 3
    end
  end

  describe "generate_registry_cache_key/2" do
    test "generates deterministic cache key" do
      content = ~s({"id":"test"})
      mtimes = [{"/path/file.md", {{2024, 1, 1}, {12, 0, 0}}}]

      key1 = AIAD.Builder.generate_registry_cache_key(content, mtimes)
      key2 = AIAD.Builder.generate_registry_cache_key(content, mtimes)

      assert key1 == key2
    end

    test "different content produces different keys" do
      mtimes = []

      key1 = AIAD.Builder.generate_registry_cache_key("content1", mtimes)
      key2 = AIAD.Builder.generate_registry_cache_key("content2", mtimes)

      assert key1 != key2
    end

    test "different mtimes produce different keys" do
      content = "same"

      key1 = AIAD.Builder.generate_registry_cache_key(content, [{"/f", {{2024, 1, 1}, {0, 0, 0}}}])
      key2 = AIAD.Builder.generate_registry_cache_key(content, [{"/f", {{2024, 1, 2}, {0, 0, 0}}}])

      assert key1 != key2
    end
  end
end
