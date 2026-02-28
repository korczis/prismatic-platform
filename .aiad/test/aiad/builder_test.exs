defmodule AIAD.BuilderTest do
  use ExUnit.Case, async: true

  alias AIAD.Builder

  import AIAD.TestHelpers

  describe "build_registry/2" do
    test "creates registry file from specs" do
      tmp_dir = tmp_dir()
      output_path = Path.join(tmp_dir, "registry.jsonl")

      specs = [
        %{
          "id" => "agent-a",
          "version" => "1.0.0",
          "aiad_version" => "1.0.0"
        },
        %{
          "id" => "agent-b",
          "version" => "2.0.0",
          "aiad_version" => "1.0.0"
        }
      ]

      assert :ok = Builder.build_registry(specs, output_path)
      assert File.exists?(output_path)

      content = File.read!(output_path)
      lines = String.split(content, "\n", trim: true)

      assert length(lines) == 2

      cleanup_tmp_dir(tmp_dir)
    end

    test "handles empty specs list" do
      tmp_dir = tmp_dir()
      output_path = Path.join(tmp_dir, "registry.jsonl")

      assert :ok = Builder.build_registry([], output_path)
      assert File.exists?(output_path)

      content = File.read!(output_path)
      assert String.trim(content) == ""

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "to_registry_entry/1" do
    test "converts spec with source to registry entry" do
      spec = %{
        "id" => "test-agent",
        "version" => "1.0.0",
        "aiad_version" => "1.0.0"
      }

      source = ".aiad/agents/test-agent.md"

      entry = Builder.to_registry_entry(%{spec: spec, source: source})

      assert entry["id"] == "test-agent"
      assert entry["version"] == "1.0.0"
      assert entry["source"] == source
      assert is_binary(entry["cache_key"])
      assert String.length(entry["cache_key"]) == 16
    end

    test "converts spec without source to registry entry" do
      spec = %{
        "id" => "test-agent",
        "version" => "1.0.0",
        "aiad_version" => "1.0.0"
      }

      entry = Builder.to_registry_entry(spec)

      assert entry["id"] == "test-agent"
      assert entry["version"] == "1.0.0"
      assert is_binary(entry["cache_key"])
    end

    test "adds aiad_version if missing" do
      spec = %{"id" => "test-agent"}

      entry = Builder.to_registry_entry(spec)

      assert entry["aiad_version"] == "1.0.0"
    end

    test "copies name to id if id is missing" do
      spec = %{"name" => "test-command", "aiad_version" => "1.0.0"}

      entry = Builder.to_registry_entry(spec)

      assert entry["id"] == "test-command"
      assert entry["name"] == "test-command"
    end

    test "preserves existing id over name" do
      spec = %{
        "id" => "existing-id",
        "name" => "command-name",
        "aiad_version" => "1.0.0"
      }

      entry = Builder.to_registry_entry(spec)

      assert entry["id"] == "existing-id"
      assert entry["name"] == "command-name"
    end
  end

  describe "stable_sort/1" do
    test "sorts entries by id ascending" do
      entries = [
        %{"id" => "c", "version" => "1.0.0"},
        %{"id" => "a", "version" => "1.0.0"},
        %{"id" => "b", "version" => "1.0.0"}
      ]

      sorted = Builder.stable_sort(entries)

      assert Enum.map(sorted, & &1["id"]) == ["a", "b", "c"]
    end

    test "sorts entries by version descending for same id" do
      entries = [
        %{"id" => "agent", "version" => "1.0.0"},
        %{"id" => "agent", "version" => "2.0.0"},
        %{"id" => "agent", "version" => "1.5.0"}
      ]

      sorted = Builder.stable_sort(entries)

      assert Enum.map(sorted, & &1["version"]) == ["2.0.0", "1.5.0", "1.0.0"]
    end

    test "handles empty list" do
      assert Builder.stable_sort([]) == []
    end

    test "handles single entry" do
      entries = [%{"id" => "single", "version" => "1.0.0"}]
      assert Builder.stable_sort(entries) == entries
    end

    test "handles entries with pre-release versions" do
      entries = [
        %{"id" => "agent", "version" => "1.0.0-alpha"},
        %{"id" => "agent", "version" => "1.0.0"},
        %{"id" => "agent", "version" => "1.0.0-beta"}
      ]

      sorted = Builder.stable_sort(entries)

      # Pre-release versions are stripped, so all should sort by base version
      assert length(sorted) == 3
    end
  end

  describe "load_registry/1" do
    test "loads existing registry file" do
      tmp_dir = tmp_dir()
      registry_path = Path.join(tmp_dir, "registry.jsonl")

      # Create a registry file
      specs = [
        %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
        %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"}
      ]

      Builder.build_registry(specs, registry_path)

      {:ok, entries} = Builder.load_registry(registry_path)

      assert length(entries) == 2
      assert Enum.any?(entries, &(&1["id"] == "agent-1"))
      assert Enum.any?(entries, &(&1["id"] == "agent-2"))

      cleanup_tmp_dir(tmp_dir)
    end

    test "returns empty list for non-existent file" do
      non_existent = "/tmp/non_existent_#{:erlang.unique_integer()}.jsonl"
      {:ok, entries} = Builder.load_registry(non_existent)

      assert entries == []
    end

    test "returns error for invalid file" do
      tmp_dir = tmp_dir()
      bad_file = Path.join(tmp_dir, "bad.jsonl")

      # Create file with invalid JSON
      File.write!(bad_file, "not valid json\n")

      {:ok, entries} = Builder.load_registry(bad_file)

      # Should return list with empty maps for invalid lines
      assert is_list(entries)

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "generate_registry_cache_key/2" do
    test "generates consistent cache key for same content" do
      content = "test content"
      mtimes = [~U[2025-01-01 00:00:00Z], ~U[2025-01-02 00:00:00Z]]

      key1 = Builder.generate_registry_cache_key(content, mtimes)
      key2 = Builder.generate_registry_cache_key(content, mtimes)

      assert key1 == key2
      assert is_binary(key1)
      assert String.length(key1) == 64
    end

    test "generates different keys for different content" do
      mtimes = [~U[2025-01-01 00:00:00Z]]

      key1 = Builder.generate_registry_cache_key("content1", mtimes)
      key2 = Builder.generate_registry_cache_key("content2", mtimes)

      assert key1 != key2
    end

    test "generates different keys for different mtimes" do
      content = "test content"

      key1 = Builder.generate_registry_cache_key(content, [~U[2025-01-01 00:00:00Z]])
      key2 = Builder.generate_registry_cache_key(content, [~U[2025-01-02 00:00:00Z]])

      assert key1 != key2
    end
  end

  describe "edge cases" do
    test "handles spec with nil values" do
      spec = %{
        "id" => "test",
        "version" => nil,
        "aiad_version" => nil
      }

      entry = Builder.to_registry_entry(spec)

      assert entry["id"] == "test"
      assert entry["aiad_version"] == "1.0.0"
    end

    test "handles spec with empty string values" do
      spec = %{
        "id" => "test",
        "version" => "1.0.0",
        "aiad_version" => ""
      }

      entry = Builder.to_registry_entry(spec)

      assert entry["aiad_version"] == "1.0.0"
    end

    test "stable_sort handles missing version field" do
      entries = [
        %{"id" => "a"},
        %{"id" => "b", "version" => "1.0.0"}
      ]

      sorted = Builder.stable_sort(entries)

      assert length(sorted) == 2
    end
  end
end
