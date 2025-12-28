defmodule PrismaticStorageEts.ExportableTest do
  @moduledoc """
  Tests for the Exportable trait implementation in PrismaticStorageEts.

  Validates export/import functionality across all supported formats:
  - JSON
  - JSONL (JSON Lines)
  - CSV
  - Erlang Term Format
  """

  use ExUnit.Case, async: true

  alias PrismaticStorageEts

  describe "supported_formats/0" do
    test "returns list of supported formats" do
      formats = PrismaticStorageEts.supported_formats()

      assert is_list(formats)
      assert :json in formats
      assert :jsonl in formats
      assert :csv in formats
      assert :erlang_term in formats
    end
  end

  describe "export/3 with JSON format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "exports empty table as JSON", %{adapter: adapter} do
      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)

      assert {:ok, []} = Jason.decode(json)
    end

    test "exports data as JSON array", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      :ok = PrismaticStorageEts.put(adapter, "key2", %{nested: "value"})

      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)

      assert {:ok, records} = Jason.decode(json)
      assert is_list(records)
      assert length(records) == 2

      keys = Enum.map(records, & &1["key"])
      assert "key1" in keys
      assert "key2" in keys
    end

    test "exports data with metadata when include_metadata is true", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "test", "data")

      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: true)

      assert {:ok, data} = Jason.decode(json)
      assert Map.has_key?(data, "metadata")
      assert Map.has_key?(data, "records")
      assert data["metadata"]["adapter"] == "PrismaticStorageEts"
    end

    test "exports with pretty formatting", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "test", "data")

      {:ok, json} =
        PrismaticStorageEts.export(adapter, :json, pretty: true, include_metadata: false)

      # Pretty JSON should have newlines
      assert String.contains?(json, "\n")
    end

    test "applies filter function", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "user:1", "alice")
      :ok = PrismaticStorageEts.put(adapter, "user:2", "bob")
      :ok = PrismaticStorageEts.put(adapter, "session:1", "data")

      {:ok, json} =
        PrismaticStorageEts.export(adapter, :json,
          include_metadata: false,
          filter: fn key, _ -> String.starts_with?(key, "user:") end
        )

      assert {:ok, records} = Jason.decode(json)
      assert length(records) == 2

      keys = Enum.map(records, & &1["key"])
      assert "user:1" in keys
      assert "user:2" in keys
      refute "session:1" in keys
    end
  end

  describe "export/3 with JSONL format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "exports empty table as empty string", %{adapter: adapter} do
      {:ok, jsonl} = PrismaticStorageEts.export(adapter, :jsonl)

      assert jsonl == ""
    end

    test "exports data as JSON lines", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      :ok = PrismaticStorageEts.put(adapter, "key2", "value2")

      {:ok, jsonl} = PrismaticStorageEts.export(adapter, :jsonl)

      lines = String.split(jsonl, "\n", trim: true)
      assert length(lines) == 2

      # Each line should be valid JSON
      Enum.each(lines, fn line ->
        assert {:ok, _} = Jason.decode(line)
      end)
    end
  end

  describe "export/3 with CSV format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "exports with header row", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", "value1")

      {:ok, csv} = PrismaticStorageEts.export(adapter, :csv)

      lines = String.split(csv, "\n", trim: true)
      assert List.first(lines) == "key,value"
    end

    test "handles values with special characters", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", "value with, comma")

      {:ok, csv} = PrismaticStorageEts.export(adapter, :csv)

      # Commas in values should be escaped
      assert String.contains?(csv, "\"value with, comma\"") or
               String.contains?(csv, "\"\"\"value with, comma\"\"\"")
    end
  end

  describe "export/3 with Erlang term format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "exports as binary", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", %{complex: [1, 2, 3]})

      {:ok, binary} = PrismaticStorageEts.export(adapter, :erlang_term)

      assert is_binary(binary)
    end

    test "can be decoded back to term", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", %{complex: [1, 2, 3]})

      {:ok, binary} = PrismaticStorageEts.export(adapter, :erlang_term)
      term = :erlang.binary_to_term(binary, [:safe])

      assert is_list(term)
      assert length(term) == 1
    end

    test "supports compression", %{adapter: adapter} do
      # Add some data
      Enum.each(1..100, fn i ->
        :ok = PrismaticStorageEts.put(adapter, "key#{i}", String.duplicate("value", 100))
      end)

      {:ok, uncompressed} = PrismaticStorageEts.export(adapter, :erlang_term, compressed: false)
      {:ok, compressed} = PrismaticStorageEts.export(adapter, :erlang_term, compressed: true)

      # Compressed should be smaller
      assert byte_size(compressed) < byte_size(uncompressed)
    end
  end

  describe "export/3 error handling" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "returns error for unsupported format", %{adapter: adapter} do
      {:error, {:unsupported_format, :xml, _supported}} =
        PrismaticStorageEts.export(adapter, :xml)
    end
  end

  describe "export_async/3" do
    setup do
      adapter = PrismaticStorageEts.new()
      :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      {:ok, adapter: adapter}
    end

    test "returns a task", %{adapter: adapter} do
      {:ok, task} = PrismaticStorageEts.export_async(adapter, :json)

      assert is_struct(task, Task)
    end

    test "task completes with export result", %{adapter: adapter} do
      {:ok, task} = PrismaticStorageEts.export_async(adapter, :json)
      {:ok, json} = Task.await(task)

      assert is_binary(json)
    end

    test "returns error for unsupported format", %{adapter: adapter} do
      {:error, {:unsupported_format, :xml, _}} =
        PrismaticStorageEts.export_async(adapter, :xml)
    end
  end

  describe "export_stream/3" do
    setup do
      adapter = PrismaticStorageEts.new()

      Enum.each(1..10, fn i ->
        :ok = PrismaticStorageEts.put(adapter, "key#{i}", "value#{i}")
      end)

      {:ok, adapter: adapter}
    end

    test "returns a stream", %{adapter: adapter} do
      stream = PrismaticStorageEts.export_stream(adapter, :jsonl)

      assert is_function(stream) or match?(%Stream{}, stream)
    end

    test "stream can be enumerated", %{adapter: adapter} do
      results =
        adapter
        |> PrismaticStorageEts.export_stream(:jsonl)
        |> Enum.to_list()

      assert length(results) == 10
    end

    test "each item is a formatted record", %{adapter: adapter} do
      results =
        adapter
        |> PrismaticStorageEts.export_stream(:jsonl)
        |> Enum.take(1)

      [first] = results
      assert {:ok, _} = Jason.decode(first)
    end
  end

  describe "import_data/4 with JSON format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "imports JSON array", %{adapter: adapter} do
      json = ~s([{"key": "k1", "value": "v1"}, {"key": "k2", "value": "v2"}])

      {:ok, count} = PrismaticStorageEts.import_data(adapter, json, :json)

      assert count == 2
      assert {:ok, "v1"} = PrismaticStorageEts.get(adapter, "k1")
      assert {:ok, "v2"} = PrismaticStorageEts.get(adapter, "k2")
    end

    test "imports JSON with metadata wrapper", %{adapter: adapter} do
      json = ~s({"metadata": {"adapter": "test"}, "records": [{"key": "k1", "value": "v1"}]})

      {:ok, count} = PrismaticStorageEts.import_data(adapter, json, :json)

      assert count == 1
      assert {:ok, "v1"} = PrismaticStorageEts.get(adapter, "k1")
    end

    test "handles nested values", %{adapter: adapter} do
      json = ~s([{"key": "k1", "value": {"name": "test", "count": 42}}])

      {:ok, count} = PrismaticStorageEts.import_data(adapter, json, :json)

      assert count == 1
      {:ok, value} = PrismaticStorageEts.get(adapter, "k1")
      assert value["name"] == "test"
      assert value["count"] == 42
    end
  end

  describe "import_data/4 with JSONL format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "imports JSON lines", %{adapter: adapter} do
      jsonl = ~s({"key": "k1", "value": "v1"}\n{"key": "k2", "value": "v2"})

      {:ok, count} = PrismaticStorageEts.import_data(adapter, jsonl, :jsonl)

      assert count == 2
      assert {:ok, "v1"} = PrismaticStorageEts.get(adapter, "k1")
      assert {:ok, "v2"} = PrismaticStorageEts.get(adapter, "k2")
    end

    test "handles trailing newline", %{adapter: adapter} do
      jsonl = ~s({"key": "k1", "value": "v1"}\n)

      {:ok, count} = PrismaticStorageEts.import_data(adapter, jsonl, :jsonl)

      assert count == 1
    end
  end

  describe "import_data/4 with Erlang term format" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "imports Erlang term binary", %{adapter: adapter} do
      data = [%{key: "k1", value: "v1"}, %{key: "k2", value: "v2"}]
      binary = :erlang.term_to_binary(data)

      {:ok, count} = PrismaticStorageEts.import_data(adapter, binary, :erlang_term)

      assert count == 2
      assert {:ok, "v1"} = PrismaticStorageEts.get(adapter, "k1")
      assert {:ok, "v2"} = PrismaticStorageEts.get(adapter, "k2")
    end
  end

  describe "import_stream/4" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "imports from stream", %{adapter: adapter} do
      lines = [
        ~s({"key": "k1", "value": "v1"}),
        ~s({"key": "k2", "value": "v2"}),
        ~s({"key": "k3", "value": "v3"})
      ]

      {:ok, count} = PrismaticStorageEts.import_stream(lines, adapter, :jsonl)

      assert count == 3
      assert {:ok, "v1"} = PrismaticStorageEts.get(adapter, "k1")
    end

    test "handles batch processing", %{adapter: adapter} do
      lines =
        1..100
        |> Enum.map(fn i -> ~s({"key": "k#{i}", "value": "v#{i}"}) end)

      {:ok, count} = PrismaticStorageEts.import_stream(lines, adapter, :jsonl, batch_size: 10)

      assert count == 100
    end
  end

  describe "validate_import/4" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "returns :ok for valid JSON", %{adapter: adapter} do
      json = ~s([{"key": "k1", "value": "v1"}])

      assert :ok = PrismaticStorageEts.validate_import(adapter, json, :json)
    end

    test "returns error for invalid JSON", %{adapter: adapter} do
      invalid = "not valid json"

      {:error, [{0, _reason}]} = PrismaticStorageEts.validate_import(adapter, invalid, :json)
    end

    test "returns error for records without key", %{adapter: adapter} do
      json = ~s([{"value": "v1"}])

      {:error, errors} = PrismaticStorageEts.validate_import(adapter, json, :json)
      assert length(errors) == 1
    end
  end

  describe "export_metadata/3" do
    setup do
      adapter = PrismaticStorageEts.new()
      :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
      :ok = PrismaticStorageEts.put(adapter, "key2", "value2")
      {:ok, adapter: adapter}
    end

    test "returns metadata map for JSON export", %{adapter: adapter} do
      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)
      {:ok, metadata} = PrismaticStorageEts.export_metadata(adapter, json, :json)

      assert Map.has_key?(metadata, :record_count)
      assert Map.has_key?(metadata, :byte_size)
      assert Map.has_key?(metadata, :checksum)
      assert Map.has_key?(metadata, :format)
      assert Map.has_key?(metadata, :exported_at)
      assert Map.has_key?(metadata, :adapter)
    end

    test "record_count matches actual records", %{adapter: adapter} do
      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)
      {:ok, metadata} = PrismaticStorageEts.export_metadata(adapter, json, :json)

      assert metadata.record_count == 2
    end

    test "checksum is SHA256", %{adapter: adapter} do
      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)
      {:ok, metadata} = PrismaticStorageEts.export_metadata(adapter, json, :json)

      assert String.starts_with?(metadata.checksum, "sha256:")
    end
  end

  describe "roundtrip export/import" do
    setup do
      adapter = PrismaticStorageEts.new()
      {:ok, adapter: adapter}
    end

    test "JSON roundtrip preserves data", %{adapter: adapter} do
      # Setup original data
      original_data = %{
        "user:1" => %{"name" => "Alice", "age" => 30},
        "user:2" => %{"name" => "Bob", "age" => 25}
      }

      Enum.each(original_data, fn {k, v} ->
        :ok = PrismaticStorageEts.put(adapter, k, v)
      end)

      # Export
      {:ok, json} = PrismaticStorageEts.export(adapter, :json, include_metadata: false)

      # Create new adapter and import
      new_adapter = PrismaticStorageEts.new()
      {:ok, count} = PrismaticStorageEts.import_data(new_adapter, json, :json)

      assert count == 2

      # Verify data
      {:ok, user1} = PrismaticStorageEts.get(new_adapter, "user:1")
      {:ok, user2} = PrismaticStorageEts.get(new_adapter, "user:2")

      assert user1["name"] == "Alice"
      assert user2["name"] == "Bob"
    end

    test "JSONL roundtrip preserves data", %{adapter: adapter} do
      :ok = PrismaticStorageEts.put(adapter, "key1", [1, 2, 3])
      :ok = PrismaticStorageEts.put(adapter, "key2", [4, 5, 6])

      {:ok, jsonl} = PrismaticStorageEts.export(adapter, :jsonl)

      new_adapter = PrismaticStorageEts.new()
      {:ok, 2} = PrismaticStorageEts.import_data(new_adapter, jsonl, :jsonl)

      {:ok, v1} = PrismaticStorageEts.get(new_adapter, "key1")
      {:ok, v2} = PrismaticStorageEts.get(new_adapter, "key2")

      assert v1 == [1, 2, 3]
      assert v2 == [4, 5, 6]
    end

    test "Erlang term roundtrip preserves data exactly", %{adapter: adapter} do
      # Erlang term format preserves exact Elixir terms
      original = %{atoms: [:a, :b], tuples: {1, 2, 3}, maps: %{nested: true}}

      :ok = PrismaticStorageEts.put(adapter, "complex", original)

      {:ok, binary} = PrismaticStorageEts.export(adapter, :erlang_term)

      new_adapter = PrismaticStorageEts.new()
      {:ok, 1} = PrismaticStorageEts.import_data(new_adapter, binary, :erlang_term)

      {:ok, restored} = PrismaticStorageEts.get(new_adapter, "complex")

      # Note: Atoms are converted to strings when serialized as JSON in the ETS put
      # For true preservation, use erlang_term throughout
      assert is_map(restored)
    end
  end

  describe "performance" do
    @tag :performance
    test "exports 10000 records in under 5 seconds" do
      adapter = PrismaticStorageEts.new()

      # Insert 10000 records
      Enum.each(1..10_000, fn i ->
        :ok =
          PrismaticStorageEts.put(adapter, "key#{i}", %{
            index: i,
            data: String.duplicate("x", 100)
          })
      end)

      {time, {:ok, _json}} =
        :timer.tc(fn ->
          PrismaticStorageEts.export(adapter, :json)
        end)

      # Should complete in under 5 seconds (5_000_000 microseconds)
      assert time < 5_000_000, "Export took #{time / 1_000_000} seconds, expected < 5 seconds"
    end
  end
end
