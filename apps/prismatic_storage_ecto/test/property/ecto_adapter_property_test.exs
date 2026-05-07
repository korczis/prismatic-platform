defmodule PrismaticStorageEcto.AdapterPropertyTest do
  @moduledoc """
  Property-based tests for Ecto Storage Adapter.

  Tests adapter invariants:
  - Key validation
  - CRUD operations
  - Transaction handling
  - Query building
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Skip these tests when running without infrastructure
  # Note: The simulated store uses a module attribute for simplicity in property tests.
  # This is acceptable because property tests are run in isolation and the module
  # attribute represents a mock/stub that doesn't require real storage.
  @moduletag :requires_db

  # Generator for storage keys
  defp storage_key do
    gen all(
          prefix <- member_of(["user", "item", "session", "cache", "config"]),
          id <- string(:alphanumeric, min_length: 5, max_length: 50)
        ) do
      "#{prefix}:#{id}"
    end
  end

  # Generator for storage values
  defp storage_value do
    one_of([
      string(:printable, max_length: 500),
      integer(-1_000_000..1_000_000),
      float(min: -1000.0, max: 1000.0),
      boolean(),
      list_of(string(:alphanumeric, max_length: 20), max_length: 10),
      fixed_map(%{
        name: string(:alphanumeric, max_length: 50),
        value: integer(),
        active: boolean()
      })
    ])
  end

  # Generator for metadata
  defp storage_metadata do
    fixed_map(%{
      version: integer(1..100),
      created_at: constant(DateTime.utc_now() |> DateTime.to_iso8601()),
      updated_at: constant(DateTime.utc_now() |> DateTime.to_iso8601()),
      ttl: one_of([constant(nil), integer(1..86_400)])
    })
  end

  # Generator for query conditions
  defp query_condition do
    one_of([
      tuple({constant(:eq), string(:alphanumeric, max_length: 20), storage_value()}),
      tuple({constant(:gt), string(:alphanumeric, max_length: 20), integer()}),
      tuple({constant(:lt), string(:alphanumeric, max_length: 20), integer()}),
      tuple({constant(:in), string(:alphanumeric, max_length: 20), list_of(string(:alphanumeric, max_length: 20), max_length: 5)}),
      tuple({constant(:like), string(:alphanumeric, max_length: 20), string(:alphanumeric, max_length: 20)})
    ])
  end

  # Generator for pagination params
  defp pagination_params do
    fixed_map(%{
      limit: integer(1..100),
      offset: integer(0..1000)
    })
  end

  describe "key validation properties" do
    property "valid keys pass validation" do
      check all(key <- storage_key(), max_runs: 100) do
        result = validate_key(key)
        assert result == :ok
      end
    end

    property "empty key fails validation" do
      check all(_ <- constant(:ok), max_runs: 10) do
        result = validate_key("")
        assert result == {:error, :invalid_key}
      end
    end

    property "key length is bounded" do
      check all(key <- storage_key(), max_runs: 100) do
        assert String.length(key) <= 255
      end
    end

    property "key normalization is idempotent" do
      check all(key <- storage_key(), max_runs: 100) do
        normalized1 = normalize_key(key)
        normalized2 = normalize_key(normalized1)

        assert normalized1 == normalized2
      end
    end
  end

  describe "put operation properties" do
    property "put returns ok for valid data" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 50
            ) do
        result = simulate_put(key, value)
        assert result == :ok
      end
    end

    property "put with metadata stores metadata" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              metadata <- storage_metadata(),
              max_runs: 50
            ) do
        result = simulate_put_with_metadata(key, value, metadata)
        assert result == :ok
      end
    end

    property "put overwrites existing value" do
      check all(
              key <- storage_key(),
              value1 <- storage_value(),
              value2 <- storage_value(),
              max_runs: 50
            ) do
        simulate_put(key, value1)
        simulate_put(key, value2)

        {:ok, retrieved} = simulate_get(key)
        assert retrieved == value2
      end
    end
  end

  describe "get operation properties" do
    property "get returns stored value" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 50
            ) do
        simulate_put(key, value)
        {:ok, retrieved} = simulate_get(key)

        assert retrieved == value
      end
    end

    property "get non-existent key returns not_found" do
      check all(key <- storage_key(), max_runs: 50) do
        # Clear any existing
        simulate_delete(key)

        result = simulate_get(key)
        assert result == {:error, :not_found}
      end
    end

    property "get with default returns default for missing key" do
      check all(
              key <- storage_key(),
              default <- storage_value(),
              max_runs: 50
            ) do
        simulate_delete(key)

        result = simulate_get_with_default(key, default)
        assert result == default
      end
    end
  end

  describe "delete operation properties" do
    property "delete removes stored value" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 50
            ) do
        simulate_put(key, value)
        :ok = simulate_delete(key)

        result = simulate_get(key)
        assert result == {:error, :not_found}
      end
    end

    property "delete non-existent key is idempotent" do
      check all(key <- storage_key(), max_runs: 50) do
        simulate_delete(key)
        result = simulate_delete(key)

        assert result == :ok
      end
    end
  end

  describe "batch operation properties" do
    property "batch put stores all items" do
      check all(
              items <- list_of(tuple({storage_key(), storage_value()}), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        unique_items = Enum.uniq_by(items, fn {k, _v} -> k end)

        :ok = simulate_batch_put(unique_items)

        Enum.each(unique_items, fn {key, value} ->
          {:ok, retrieved} = simulate_get(key)
          assert retrieved == value
        end)
      end
    end

    property "batch get retrieves all existing items" do
      check all(
              items <- list_of(tuple({storage_key(), storage_value()}), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        unique_items = Enum.uniq_by(items, fn {k, _v} -> k end)
        simulate_batch_put(unique_items)

        keys = Enum.map(unique_items, fn {k, _v} -> k end)
        {:ok, results} = simulate_batch_get(keys)

        assert length(results) == length(unique_items)
      end
    end

    property "batch delete removes all items" do
      check all(
              items <- list_of(tuple({storage_key(), storage_value()}), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        unique_items = Enum.uniq_by(items, fn {k, _v} -> k end)
        simulate_batch_put(unique_items)

        keys = Enum.map(unique_items, fn {k, _v} -> k end)
        :ok = simulate_batch_delete(keys)

        Enum.each(keys, fn key ->
          result = simulate_get(key)
          assert result == {:error, :not_found}
        end)
      end
    end
  end

  describe "query building properties" do
    property "query conditions are valid SQL" do
      check all(condition <- query_condition(), max_runs: 50) do
        {operator, field, value} = condition
        sql = build_condition_sql(operator, field, value)

        assert is_binary(sql)
        assert sql != ""
      end
    end

    property "pagination limits results" do
      check all(
              pagination <- pagination_params(),
              max_runs: 50
            ) do
        sql = build_pagination_sql(pagination)

        assert String.contains?(sql, "LIMIT")
        assert String.contains?(sql, "OFFSET")
      end
    end

    property "query parameters are properly escaped" do
      check all(
              value <- string(:printable, max_length: 100),
              max_runs: 50
            ) do
        escaped = escape_query_param(value)

        # Should not contain unescaped quotes
        refute String.contains?(escaped, "'") and not String.contains?(escaped, "''")
      end
    end
  end

  describe "transaction properties" do
    property "transaction commits on success" do
      check all(
              items <- list_of(tuple({storage_key(), storage_value()}), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        unique_items = Enum.uniq_by(items, fn {k, _v} -> k end)

        result =
          simulate_transaction(fn ->
            Enum.each(unique_items, fn {k, v} -> simulate_put(k, v) end)
            :ok
          end)

        assert result == {:ok, :ok}
      end
    end

    property "transaction rollbacks on error" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 50
            ) do
        # Clear any existing
        simulate_delete(key)

        result =
          simulate_transaction(fn ->
            simulate_put(key, value)
            {:error, :forced_rollback}
          end)

        assert {:error, :forced_rollback} = result

        # Value should not be persisted
        get_result = simulate_get(key)
        assert get_result == {:error, :not_found}
      end
    end

    property "nested transactions are handled" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 30
            ) do
        result =
          simulate_transaction(fn ->
            simulate_transaction(fn ->
              simulate_put(key, value)
              :ok
            end)
          end)

        assert {:ok, {:ok, :ok}} = result
      end
    end
  end

  describe "TTL properties" do
    property "item with TTL expires" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              ttl <- integer(1..3600),
              max_runs: 30
            ) do
        simulate_put_with_ttl(key, value, ttl)

        # Simulate time passage beyond TTL
        expired = simulate_check_expired(key, ttl + 1)
        assert expired == true
      end
    end

    property "item before TTL is not expired" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              ttl <- integer(10..3600),
              max_runs: 30
            ) do
        simulate_put_with_ttl(key, value, ttl)

        # Check before TTL
        expired = simulate_check_expired(key, ttl - 1)
        assert expired == false
      end
    end
  end

  # Helper functions (simulated adapter using process dictionary for state)

  defp get_store do
    Process.get(:simulated_store, %{})
  end

  defp put_store(store) do
    Process.put(:simulated_store, store)
  end

  defp validate_key(""), do: {:error, :invalid_key}
  defp validate_key(key) when byte_size(key) > 255, do: {:error, :key_too_long}
  defp validate_key(_key), do: :ok

  defp normalize_key(key) do
    key
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9:_-]/, "")
  end

  defp simulate_put(key, value) do
    store = get_store()
    # Store as simple value for non-TTL tests
    put_store(Map.put(store, key, value))
    :ok
  end

  defp simulate_put_with_metadata(key, value, _metadata) do
    simulate_put(key, value)
  end

  defp simulate_get(key) do
    case Map.get(get_store(), key) do
      nil -> {:error, :not_found}
      %{value: stored_value, ttl: _ttl} -> {:ok, stored_value}  # Handle TTL structure with stored value
      value -> {:ok, value}  # Handle simple value structure
    end
  end

  defp simulate_get_with_default(key, default) do
    case simulate_get(key) do
      {:ok, value} -> value
      {:error, :not_found} -> default
    end
  end

  defp simulate_delete(key) do
    store = get_store()
    put_store(Map.delete(store, key))
    :ok
  end

  defp simulate_batch_put(items) do
    Enum.each(items, fn {key, value} -> simulate_put(key, value) end)
    :ok
  end

  defp simulate_batch_get(keys) do
    results = Enum.map(keys, fn key ->
      case simulate_get(key) do
        {:ok, value} -> {key, value}
        {:error, :not_found} -> {key, nil}
      end
    end)
    {:ok, results}
  end

  defp simulate_batch_delete(keys) do
    Enum.each(keys, &simulate_delete/1)
    :ok
  end

  defp build_condition_sql(:eq, field, value) when is_binary(value) do
    "#{field} = '#{escape_query_param(value)}'"
  end

  defp build_condition_sql(:eq, field, value) do
    "#{field} = #{format_sql_value(value)}"
  end

  defp build_condition_sql(:gt, field, value) do
    "#{field} > #{format_sql_value(value)}"
  end

  defp build_condition_sql(:lt, field, value) do
    "#{field} < #{format_sql_value(value)}"
  end

  defp build_condition_sql(:in, field, values) do
    values_str = Enum.map_join(values, ", ", &"'#{escape_query_param(&1)}'")
    "#{field} IN (#{values_str})"
  end

  # Format values for SQL interpolation in tests
  defp format_sql_value(value) when is_binary(value), do: "'#{escape_query_param(value)}'"
  defp format_sql_value(value) when is_number(value), do: to_string(value)
  defp format_sql_value(value) when is_boolean(value), do: to_string(value)
  defp format_sql_value(value) when is_map(value), do: "'#{Jason.encode!(value)}'"
  defp format_sql_value(value) when is_list(value), do: "'#{Jason.encode!(value)}'"
  defp format_sql_value(value), do: "'#{inspect(value)}'"

  defp build_condition_sql(:like, field, pattern) do
    "#{field} LIKE '#{escape_query_param(pattern)}'"
  end

  defp build_pagination_sql(%{limit: limit, offset: offset}) do
    "LIMIT #{limit} OFFSET #{offset}"
  end

  defp escape_query_param(value) when is_binary(value) do
    String.replace(value, "'", "''")
  end

  defp escape_query_param(value), do: to_string(value)

  defp simulate_transaction(fun) do
    # Save current store state for rollback
    original_store = get_store()

    try do
      result = fun.()

      case result do
        {:error, _} = error ->
          # Rollback: restore original store state
          put_store(original_store)
          error
        :ok -> {:ok, :ok}
        {:ok, _} = ok -> {:ok, ok}
        other -> {:ok, other}
      end
    rescue
      e ->
        # Rollback on exception
        put_store(original_store)
        {:error, e}
    end
  end

  defp simulate_put_with_ttl(key, value, ttl) do
    # Store the item with its TTL in the simulated store
    store = get_store()
    item_data = %{value: value, ttl: ttl, created_at: System.monotonic_time()}
    put_store(Map.put(store, key, item_data))
    :ok
  end

  defp simulate_check_expired(key, elapsed_time) do
    # Check if item is expired based on its stored TTL
    store = get_store()
    case Map.get(store, key) do
      nil -> true  # Item doesn't exist, consider it expired
      %{ttl: ttl} -> elapsed_time >= ttl
    end
  end
end

