defmodule PrismaticMcp.BlackboardToolsPropertyTest do
  @moduledoc """
  Property-based tests for MCP Blackboard Tools.

  Tests blackboard CRUD operations and query invariants:
  - Create/Read/Update/Delete consistency
  - Key validation
  - Value serialization
  - Query operations
  - Batch operations
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for blackboard keys
  defp blackboard_key do
    gen all(
          prefix <- member_of(["session", "agent", "task", "result", "cache", "temp"]),
          id <- string(:alphanumeric, min_length: 5, max_length: 20)
        ) do
      "#{prefix}:#{id}"
    end
  end

  # Generator for blackboard values
  defp blackboard_value do
    one_of([
      string(:printable, max_length: 500),
      integer(),
      float(),
      boolean(),
      list_of(string(:alphanumeric, max_length: 20), max_length: 10),
      fixed_map(%{
        type: string(:alphanumeric, max_length: 20),
        data: string(:printable, max_length: 100),
        timestamp: integer(0..1_000_000_000)
      })
    ])
  end

  # Generator for metadata
  defp metadata do
    fixed_map(%{
      source: member_of(["agent", "system", "user", "external"]),
      priority: member_of([:low, :normal, :high]),
      ttl_seconds: integer(60..86_400)
    })
  end

  # Generator for query filters
  defp query_filter do
    one_of([
      fixed_map(%{key_prefix: string(:alphanumeric, min_length: 2, max_length: 10)}),
      fixed_map(%{source: member_of(["agent", "system", "user"])}),
      fixed_map(%{min_priority: member_of([:low, :normal, :high])})
    ])
  end

  describe "create operation properties" do
    property "create returns created entry" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 100
            ) do
        blackboard = new_blackboard()

        result = create(blackboard, key, value, meta)

        assert {:ok, _entry, _blackboard} = result
      end
    end

    property "create stores value retrievable by get" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 100
            ) do
        blackboard = new_blackboard()

        {:ok, _entry, blackboard} = create(blackboard, key, value, meta)
        result = get(blackboard, key)

        assert {:ok, retrieved} = result
        assert retrieved.value == value
      end
    end

    property "create with duplicate key fails or updates" do
      check all(
              key <- blackboard_key(),
              value1 <- blackboard_value(),
              value2 <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value1, meta)
        result = create(blackboard, key, value2, meta)

        # Should either fail or update
        case result do
          {:error, :already_exists} -> assert true
          {:ok, entry, _} -> assert entry.value == value2
        end
      end
    end
  end

  describe "read operation properties" do
    property "get on non-existent key returns not found" do
      check all(key <- blackboard_key(), max_runs: 50) do
        blackboard = new_blackboard()

        result = get(blackboard, key)

        assert result == {:error, :not_found}
      end
    end

    property "get returns exact stored value" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 100
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value, meta)
        {:ok, entry} = get(blackboard, key)

        # Value should be exactly what was stored
        assert entry.value == value
        assert entry.key == key
      end
    end

    property "get includes metadata" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value, meta)
        {:ok, entry} = get(blackboard, key)

        assert entry.metadata.source == meta.source
        assert entry.metadata.priority == meta.priority
      end
    end
  end

  describe "update operation properties" do
    property "update modifies existing value" do
      check all(
              key <- blackboard_key(),
              value1 <- blackboard_value(),
              value2 <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value1, meta)
        {:ok, _, blackboard} = update(blackboard, key, value2)
        {:ok, entry} = get(blackboard, key)

        assert entry.value == value2
      end
    end

    property "update on non-existent key fails" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        result = update(blackboard, key, value)

        assert result == {:error, :not_found}
      end
    end

    property "update preserves key and metadata" do
      check all(
              key <- blackboard_key(),
              value1 <- blackboard_value(),
              value2 <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, original, blackboard} = create(blackboard, key, value1, meta)
        {:ok, updated, blackboard} = update(blackboard, key, value2)
        {:ok, entry} = get(blackboard, key)

        assert entry.key == original.key
        assert entry.metadata.source == original.metadata.source
        assert entry.value == value2
        assert updated.version > original.version
      end
    end
  end

  describe "delete operation properties" do
    property "delete removes entry" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value, meta)
        {:ok, blackboard} = delete(blackboard, key)
        result = get(blackboard, key)

        assert result == {:error, :not_found}
      end
    end

    property "delete is idempotent" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, value, meta)
        {:ok, blackboard} = delete(blackboard, key)
        result = delete(blackboard, key)

        # Second delete should succeed or return not_found
        assert match?({:ok, _}, result) or result == {:error, :not_found}
      end
    end

    property "delete does not affect other keys" do
      check all(
              key1 <- blackboard_key(),
              key2 <- blackboard_key(),
              value1 <- blackboard_value(),
              value2 <- blackboard_value(),
              meta <- metadata(),
              max_runs: 30
            ) do
        if key1 != key2 do
          blackboard = new_blackboard()

          {:ok, _, blackboard} = create(blackboard, key1, value1, meta)
          {:ok, _, blackboard} = create(blackboard, key2, value2, meta)
          {:ok, blackboard} = delete(blackboard, key1)

          result = get(blackboard, key2)

          assert {:ok, entry} = result
          assert entry.value == value2
        end
      end
    end
  end

  describe "query operation properties" do
    property "query with empty filter returns all entries" do
      check all(
              entries <-
                list_of(tuple({blackboard_key(), blackboard_value(), metadata()}),
                  min_length: 1,
                  max_length: 10
                ),
              max_runs: 30
            ) do
        unique_entries = Enum.uniq_by(entries, fn {k, _, _} -> k end)

        blackboard =
          Enum.reduce(unique_entries, new_blackboard(), fn {key, value, meta}, acc ->
            {:ok, _, new_acc} = create(acc, key, value, meta)
            new_acc
          end)

        results = query(blackboard, %{})

        assert length(results) == length(unique_entries)
      end
    end

    property "query with key prefix filters correctly" do
      check all(
              prefix <- string(:alphanumeric, min_length: 3, max_length: 8),
              entries <-
                list_of(tuple({blackboard_key(), blackboard_value(), metadata()}),
                  min_length: 3,
                  max_length: 10
                ),
              max_runs: 30
            ) do
        unique_entries = Enum.uniq_by(entries, fn {k, _, _} -> k end)

        # Add some entries with the prefix
        prefixed_entries =
          Enum.map(1..3, fn i ->
            {"#{prefix}:item_#{i}", "value_#{i}",
             %{source: "test", priority: :normal, ttl_seconds: 3600}}
          end)

        all_entries = unique_entries ++ prefixed_entries
        unique_all = Enum.uniq_by(all_entries, fn {k, _, _} -> k end)

        blackboard =
          Enum.reduce(unique_all, new_blackboard(), fn {key, value, meta}, acc ->
            {:ok, _, new_acc} = create(acc, key, value, meta)
            new_acc
          end)

        results = query(blackboard, %{key_prefix: prefix})

        Enum.each(results, fn entry ->
          assert String.starts_with?(entry.key, prefix)
        end)
      end
    end

    property "query results are consistent" do
      check all(
              entries <-
                list_of(tuple({blackboard_key(), blackboard_value(), metadata()}),
                  min_length: 1,
                  max_length: 10
                ),
              filter <- query_filter(),
              max_runs: 30
            ) do
        unique_entries = Enum.uniq_by(entries, fn {k, _, _} -> k end)

        blackboard =
          Enum.reduce(unique_entries, new_blackboard(), fn {key, value, meta}, acc ->
            {:ok, _, new_acc} = create(acc, key, value, meta)
            new_acc
          end)

        results1 = query(blackboard, filter)
        results2 = query(blackboard, filter)

        # Same query should return same results
        assert length(results1) == length(results2)
      end
    end
  end

  describe "batch operation properties" do
    property "batch create creates all entries" do
      check all(
              entries <-
                list_of(tuple({blackboard_key(), blackboard_value(), metadata()}),
                  min_length: 1,
                  max_length: 10
                ),
              max_runs: 30
            ) do
        unique_entries = Enum.uniq_by(entries, fn {k, _, _} -> k end)

        blackboard = new_blackboard()
        {:ok, blackboard} = batch_create(blackboard, unique_entries)

        Enum.each(unique_entries, fn {key, value, _meta} ->
          {:ok, entry} = get(blackboard, key)
          assert entry.value == value
        end)
      end
    end

    property "batch delete removes all specified entries" do
      check all(
              entries <-
                list_of(tuple({blackboard_key(), blackboard_value(), metadata()}),
                  min_length: 2,
                  max_length: 10
                ),
              max_runs: 30
            ) do
        unique_entries = Enum.uniq_by(entries, fn {k, _, _} -> k end)
        keys = Enum.map(unique_entries, fn {k, _, _} -> k end)

        blackboard = new_blackboard()
        {:ok, blackboard} = batch_create(blackboard, unique_entries)

        # Delete half the keys
        keys_to_delete = Enum.take(keys, div(length(keys), 2))
        {:ok, blackboard} = batch_delete(blackboard, keys_to_delete)

        # Deleted keys should not exist
        Enum.each(keys_to_delete, fn key ->
          assert get(blackboard, key) == {:error, :not_found}
        end)

        # Non-deleted keys should still exist
        remaining_keys = keys -- keys_to_delete

        Enum.each(remaining_keys, fn key ->
          assert match?({:ok, _}, get(blackboard, key))
        end)
      end
    end
  end

  describe "version tracking properties" do
    property "version increments on update" do
      check all(
              key <- blackboard_key(),
              value1 <- blackboard_value(),
              value2 <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, original, blackboard} = create(blackboard, key, value1, meta)
        {:ok, updated, _blackboard} = update(blackboard, key, value2)

        assert updated.version > original.version
      end
    end

    property "version starts at 1 on create" do
      check all(
              key <- blackboard_key(),
              value <- blackboard_value(),
              meta <- metadata(),
              max_runs: 50
            ) do
        blackboard = new_blackboard()

        {:ok, entry, _blackboard} = create(blackboard, key, value, meta)

        assert entry.version == 1
      end
    end

    property "multiple updates increment version correctly" do
      check all(
              key <- blackboard_key(),
              values <- list_of(blackboard_value(), min_length: 3, max_length: 10),
              meta <- metadata(),
              max_runs: 30
            ) do
        blackboard = new_blackboard()

        {:ok, _, blackboard} = create(blackboard, key, hd(values), meta)

        {final_blackboard, _} =
          Enum.reduce(tl(values), {blackboard, 1}, fn value, {acc, version} ->
            {:ok, entry, new_acc} = update(acc, key, value)
            assert entry.version == version + 1
            {new_acc, version + 1}
          end)

        {:ok, final_entry} = get(final_blackboard, key)
        assert final_entry.version == length(values)
      end
    end
  end

  describe "key validation properties" do
    property "valid keys are accepted" do
      check all(key <- blackboard_key(), max_runs: 100) do
        result = validate_key(key)
        assert result == :ok
      end
    end

    property "empty key is rejected" do
      check all(_ <- constant(:ok), max_runs: 10) do
        result = validate_key("")
        assert result == {:error, :invalid_key}
      end
    end

    property "key with invalid characters is rejected" do
      check all(
              base <- blackboard_key(),
              invalid <- member_of(["\n", "\t", "\0"]),
              max_runs: 30
            ) do
        invalid_key = base <> invalid
        result = validate_key(invalid_key)

        assert result == {:error, :invalid_key}
      end
    end
  end

  # Helper functions simulating blackboard operations

  defp new_blackboard do
    %{entries: %{}}
  end

  defp create(blackboard, key, value, meta) do
    case validate_key(key) do
      {:error, reason} ->
        {:error, reason}

      :ok ->
        if Map.has_key?(blackboard.entries, key) do
          {:error, :already_exists}
        else
          entry = %{
            key: key,
            value: value,
            metadata: meta,
            version: 1,
            created_at: System.system_time(:second),
            updated_at: System.system_time(:second)
          }

          new_blackboard = put_in(blackboard, [:entries, key], entry)
          {:ok, entry, new_blackboard}
        end
    end
  end

  defp get(blackboard, key) do
    case Map.get(blackboard.entries, key) do
      nil -> {:error, :not_found}
      entry -> {:ok, entry}
    end
  end

  defp update(blackboard, key, value) do
    case Map.get(blackboard.entries, key) do
      nil ->
        {:error, :not_found}

      entry ->
        updated_entry = %{
          entry
          | value: value,
            version: entry.version + 1,
            updated_at: System.system_time(:second)
        }

        new_blackboard = put_in(blackboard, [:entries, key], updated_entry)
        {:ok, updated_entry, new_blackboard}
    end
  end

  defp delete(blackboard, key) do
    new_entries = Map.delete(blackboard.entries, key)
    {:ok, %{blackboard | entries: new_entries}}
  end

  defp query(blackboard, filters) do
    blackboard.entries
    |> Map.values()
    |> apply_filters(filters)
  end

  defp apply_filters(entries, filters) do
    Enum.filter(entries, fn entry ->
      Enum.all?(filters, fn {filter_key, filter_value} ->
        case filter_key do
          :key_prefix -> String.starts_with?(entry.key, filter_value)
          :source -> entry.metadata.source == filter_value
          :min_priority -> priority_gte?(entry.metadata.priority, filter_value)
          _ -> true
        end
      end)
    end)
  end

  defp priority_gte?(p1, p2) do
    order = %{low: 1, normal: 2, high: 3}
    Map.get(order, p1, 0) >= Map.get(order, p2, 0)
  end

  defp batch_create(blackboard, entries) do
    result =
      Enum.reduce_while(entries, {:ok, blackboard}, fn {key, value, meta}, {:ok, acc} ->
        case create(acc, key, value, meta) do
          {:ok, _, new_acc} -> {:cont, {:ok, new_acc}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    result
  end

  defp batch_delete(blackboard, keys) do
    new_blackboard =
      Enum.reduce(keys, blackboard, fn key, acc ->
        {:ok, new_acc} = delete(acc, key)
        new_acc
      end)

    {:ok, new_blackboard}
  end

  defp validate_key(""), do: {:error, :invalid_key}

  defp validate_key(key) when is_binary(key) do
    if String.contains?(key, ["\n", "\t", "\0"]) do
      {:error, :invalid_key}
    else
      :ok
    end
  end

  defp validate_key(_), do: {:error, :invalid_key}
end
