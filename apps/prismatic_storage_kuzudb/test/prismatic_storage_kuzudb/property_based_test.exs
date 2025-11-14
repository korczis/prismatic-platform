defmodule PrismaticStorageKuzudb.PropertyBasedTest do
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticStorageKuzudb

  @moduletag :property_based
  @moduletag :slow

  # Property generators
  defp graph_key_generator do
    let parts <- non_empty(list(choose(97, 122))) do
      "node:" <> List.to_string(parts)
    end
  end

  defp node_generator do
    let {name, age, active} <- {utf8(), pos_integer(), bool()} do
      %{
        type: "node",
        labels: ["User"],
        properties: %{
          name: name,
          age: rem(age, 100),
          active: active
        }
      }
    end
  end

  defp relationship_generator(from_key, to_key) do
    let {since, strength} <- {utf8(), choose(0, 100)} do
      %{
        type: "relationship",
        rel_type: "KNOWS",
        from: from_key,
        to: to_key,
        properties: %{
          since: since,
          strength: strength / 100.0
        }
      }
    end
  end

  describe "key generation properties" do
    property "generated keys are always unique in large sets", [:verbose] do
      forall _count <- choose(100, 1000) do
        keys =
          for _ <- 1..1000 do
            PrismaticStorageKuzudb.generate_key()
          end

        unique_keys = Enum.uniq(keys)
        length(keys) == length(unique_keys)
      end
    end

    property "generated keys always match UUID v4 format", [:verbose] do
      forall _trial <- choose(1, 100) do
        key = PrismaticStorageKuzudb.generate_key()
        uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/

        Regex.match?(uuid_regex, key)
      end
    end

    property "generated keys always have length 36", [:verbose] do
      forall _trial <- choose(1, 100) do
        key = PrismaticStorageKuzudb.generate_key()
        String.length(key) == 36
      end
    end

    property "generated keys have version 4 marker at position 14", [:verbose] do
      forall _trial <- choose(1, 100) do
        key = PrismaticStorageKuzudb.generate_key()
        String.at(key, 14) == "4"
      end
    end

    property "generated keys have variant marker at position 19", [:verbose] do
      forall _trial <- choose(1, 100) do
        key = PrismaticStorageKuzudb.generate_key()
        String.at(key, 19) in ["8", "9", "a", "b"]
      end
    end
  end

  describe "key normalization properties" do
    property "normalization is idempotent", [:verbose] do
      forall input <- utf8() do
        normalized1 = PrismaticStorageKuzudb.normalize_key(input)
        normalized2 = PrismaticStorageKuzudb.normalize_key(normalized1)

        normalized1 == normalized2
      end
    end

    property "normalized keys are always lowercase", [:verbose] do
      forall input <- utf8() do
        normalized = PrismaticStorageKuzudb.normalize_key(input)

        String.downcase(normalized) == normalized
      end
    end

    property "normalization preserves length for ASCII", [:verbose] do
      forall input <- non_empty(list(choose(65, 90))) do
        # A-Z uppercase
        string_input = List.to_string(input)
        normalized = PrismaticStorageKuzudb.normalize_key(string_input)

        String.length(normalized) == String.length(string_input)
      end
    end

    property "different inputs can normalize to same key", [:verbose] do
      forall base <- utf8() do
        upper = String.upcase(base)
        lower = String.downcase(base)

        PrismaticStorageKuzudb.normalize_key(upper) ==
          PrismaticStorageKuzudb.normalize_key(lower)
      end
    end
  end

  describe "key validation properties" do
    property "valid keys always validate", [:verbose] do
      forall key <- such_that(k <- utf8(), when: byte_size(k) > 0 and byte_size(k) <= 1024) do
        PrismaticStorageKuzudb.validate_key(key) == :ok
      end
    end

    property "empty keys always fail validation", [:verbose] do
      PrismaticStorageKuzudb.validate_key("") == {:error, :invalid_key}
    end

    property "keys longer than 1024 bytes always fail", [:verbose] do
      forall extra <- pos_integer() do
        long_key = String.duplicate("x", 1024 + rem(extra, 100) + 1)

        PrismaticStorageKuzudb.validate_key(long_key) == {:error, :invalid_key}
      end
    end

    property "non-binary values always fail validation", [:verbose] do
      forall value <- oneof([integer(), :test_atom, bool()]) do
        PrismaticStorageKuzudb.validate_key(value) == {:error, :invalid_key}
      end
    end

    property "validation is consistent", [:verbose] do
      forall key <- utf8() do
        result1 = PrismaticStorageKuzudb.validate_key(key)
        result2 = PrismaticStorageKuzudb.validate_key(key)

        result1 == result2
      end
    end
  end

  describe "adapter initialization properties" do
    property "new adapters always have unique IDs", [:verbose] do
      forall _count <- choose(10, 100) do
        adapters = for _ <- 1..100, do: PrismaticStorageKuzudb.new()
        adapter_ids = Enum.map(adapters, & &1.adapter_id)

        length(adapter_ids) == length(Enum.uniq(adapter_ids))
      end
    end

    property "config merging preserves custom values", [:verbose] do
      forall {host, path, timeout} <- {utf8(), utf8(), pos_integer()} do
        adapter =
          PrismaticStorageKuzudb.new(
            host: host,
            database_path: path,
            timeout: timeout
          )

        adapter.config.host == host and
          adapter.config.database_path == path and
          adapter.config.timeout == timeout
      end
    end

    property "adapter metrics always initialize to zero", [:verbose] do
      forall _count <- choose(1, 10) do
        adapter = PrismaticStorageKuzudb.new()

        adapter.metrics.operations == 0 and
          adapter.metrics.queries == 0 and
          adapter.metrics.transactions == 0 and
          adapter.metrics.nodes_created == 0 and
          adapter.metrics.relationships_created == 0 and
          adapter.metrics.errors == 0
      end
    end

    property "transaction state always starts as nil", [:verbose] do
      forall _trial <- choose(1, 100) do
        adapter = PrismaticStorageKuzudb.new()
        adapter.transaction_state == nil
      end
    end
  end

  describe "graph structure properties" do
    @tag :skip
    property "node creation and retrieval round-trip", [:verbose] do
      forall {key, node} <- {graph_key_generator(), node_generator()} do
        adapter = PrismaticStorageKuzudb.new()

        :ok = PrismaticStorageKuzudb.put(adapter, key, node)
        {:ok, retrieved} = PrismaticStorageKuzudb.get(adapter, key)

        # Properties should match
        retrieved.properties.name == node.properties.name and
          retrieved.properties.age == node.properties.age and
          retrieved.properties.active == node.properties.active
      end
    end

    @tag :skip
    property "deleted nodes are not retrievable", [:verbose] do
      forall {key, node} <- {graph_key_generator(), node_generator()} do
        adapter = PrismaticStorageKuzudb.new()

        PrismaticStorageKuzudb.put(adapter, key, node)
        PrismaticStorageKuzudb.delete(adapter, key)

        {:error, :not_found} = PrismaticStorageKuzudb.get(adapter, key)
      end
    end

    @tag :skip
    property "multiple nodes can coexist", [:verbose] do
      forall count <- choose(10, 50) do
        adapter = PrismaticStorageKuzudb.new()

        keys =
          for i <- 1..count do
            key = "user:#{i}"
            node = %{type: "node", labels: ["User"], properties: %{id: i}}
            PrismaticStorageKuzudb.put(adapter, key, node)
            key
          end

        # All nodes should be retrievable
        Enum.all?(keys, fn key ->
          match?({:ok, _}, PrismaticStorageKuzudb.get(adapter, key))
        end)
      end
    end

    @tag :skip
    property "relationships require existing nodes", [:verbose] do
      forall {from_key, to_key} <- {graph_key_generator(), graph_key_generator()} do
        adapter = PrismaticStorageKuzudb.new()

        # Create nodes
        from_node = %{type: "node", labels: ["User"], properties: %{name: "From"}}
        to_node = %{type: "node", labels: ["User"], properties: %{name: "To"}}

        PrismaticStorageKuzudb.put(adapter, from_key, from_node)
        PrismaticStorageKuzudb.put(adapter, to_key, to_node)

        # Create relationship
        relationship = relationship_generator(from_key, to_key)

        match?(:ok, PrismaticStorageKuzudb.put(adapter, "rel:1", relationship))
      end
    end
  end

  describe "transaction properties" do
    @tag :skip
    property "successful transactions preserve data", [:verbose] do
      forall {key, node} <- {graph_key_generator(), node_generator()} do
        adapter = PrismaticStorageKuzudb.new()

        {:ok, _result} =
          PrismaticStorageKuzudb.transaction(adapter, fn ->
            PrismaticStorageKuzudb.put(adapter, key, node)
            :success
          end)

        # Data should be committed
        match?({:ok, _}, PrismaticStorageKuzudb.get(adapter, key))
      end
    end

    @tag :skip
    property "failed transactions rollback data", [:verbose] do
      forall {key, node} <- {graph_key_generator(), node_generator()} do
        adapter = PrismaticStorageKuzudb.new()

        {:error, _} =
          PrismaticStorageKuzudb.transaction(adapter, fn ->
            PrismaticStorageKuzudb.put(adapter, key, node)
            raise "Transaction failed"
          end)

        # Data should be rolled back
        match?({:error, :not_found}, PrismaticStorageKuzudb.get(adapter, key))
      end
    end

    @tag :skip
    property "nested operations in transaction are atomic", [:verbose] do
      forall count <- choose(5, 20) do
        adapter = PrismaticStorageKuzudb.new()

        keys = for i <- 1..count, do: "node:#{i}"

        {:ok, _} =
          PrismaticStorageKuzudb.transaction(adapter, fn ->
            Enum.each(keys, fn key ->
              node = %{type: "node", labels: ["Test"], properties: %{id: key}}
              PrismaticStorageKuzudb.put(adapter, key, node)
            end)

            :success
          end)

        # All nodes should exist
        Enum.all?(keys, fn key ->
          match?({:ok, _}, PrismaticStorageKuzudb.get(adapter, key))
        end)
      end
    end
  end

  describe "concurrent operations properties" do
    @tag :skip
    property "concurrent key generation produces unique keys", [:verbose] do
      forall count <- choose(50, 200) do
        tasks =
          for _ <- 1..count do
            Task.async(fn -> PrismaticStorageKuzudb.generate_key() end)
          end

        keys = Enum.map(tasks, &Task.await/1)

        length(keys) == length(Enum.uniq(keys))
      end
    end

    @tag :skip
    property "concurrent adapter creation produces unique IDs", [:verbose] do
      forall count <- choose(20, 50) do
        tasks =
          for _ <- 1..count do
            Task.async(fn -> PrismaticStorageKuzudb.new() end)
          end

        adapters = Enum.map(tasks, &Task.await/1)
        adapter_ids = Enum.map(adapters, & &1.adapter_id)

        length(adapter_ids) == length(Enum.uniq(adapter_ids))
      end
    end
  end

  describe "edge case properties" do
    property "handles unicode in keys correctly", [:verbose] do
      forall unicode_str <- utf8() do
        key = "node:#{unicode_str}"

        if byte_size(key) > 0 and byte_size(key) <= 1024 do
          PrismaticStorageKuzudb.validate_key(key) == :ok
        else
          true
        end
      end
    end

    @tag :skip
    property "handles empty node properties", [:verbose] do
      forall key <- graph_key_generator() do
        adapter = PrismaticStorageKuzudb.new()
        node = %{type: "node", labels: ["Empty"], properties: %{}}

        match?(:ok, PrismaticStorageKuzudb.put(adapter, key, node))
      end
    end

    @tag :skip
    property "handles deeply nested properties", [:verbose] do
      forall depth <- choose(1, 5) do
        adapter = PrismaticStorageKuzudb.new()

        nested = build_nested_map(depth)
        node = %{type: "node", labels: ["Nested"], properties: nested}

        match?(:ok, PrismaticStorageKuzudb.put(adapter, "nested:1", node))
      end
    end

    @tag :skip
    property "handles large property values", [:verbose] do
      forall size <- choose(100, 1000) do
        adapter = PrismaticStorageKuzudb.new()

        large_string = String.duplicate("x", size)
        node = %{type: "node", labels: ["Large"], properties: %{data: large_string}}

        match?(:ok, PrismaticStorageKuzudb.put(adapter, "large:1", node))
      end
    end
  end

  # Helper functions
  defp build_nested_map(0), do: %{value: "leaf"}

  defp build_nested_map(depth) do
    %{nested: build_nested_map(depth - 1)}
  end
end
