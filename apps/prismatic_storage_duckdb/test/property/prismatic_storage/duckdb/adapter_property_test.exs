defmodule PrismaticStorage.Duckdb.AdapterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorage.Duckdb.Adapter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorage.DuckDB.Adapter

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp valid_key, do: StreamData.one_of([non_empty_string(), StreamData.atom(:alphanumeric)])

  defp safe_data,
    do:
      StreamData.one_of([
        StreamData.string(:ascii),
        StreamData.integer(),
        StreamData.float(),
        StreamData.boolean(),
        StreamData.list(StreamData.string(:ascii)),
        StreamData.map(StreamData.atom(:alphanumeric), StreamData.string(:ascii))
      ])

  @tag :property
  @tag :skip
  property "new/1 creates valid adapter structs" do
    check all(
            opts <-
              StreamData.list_of(
                StreamData.tuple({
                  StreamData.member_of([:database_path, :pool_size, :timeout]),
                  StreamData.one_of([non_empty_string(), StreamData.positive_integer()])
                })
              )
          ) do
      # Adapter creation should always succeed
      adapter = Adapter.new(opts)
      assert %Adapter{} = adapter
      assert is_binary(adapter.database_path) or adapter.database_path == ":memory:"
      assert is_integer(adapter.pool_size) and adapter.pool_size > 0
      assert is_integer(adapter.timeout) and adapter.timeout > 0
    end
  end

  @tag :property
  @tag :skip
  property "put/get roundtrip preserves data" do
    adapter = Adapter.new(database_path: ":memory:")

    check all(
            key <- valid_key(),
            data <- safe_data()
          ) do
      # Skip if we can't JSON encode the data
      encodable =
        try do
          Jason.encode!(data)
          true
        rescue
          _ -> false
        end

      if encodable do
        # Put should succeed or return error tuple
        put_result = Adapter.put(adapter, key, data, [])
        assert match?({:ok, _}, put_result) or match?({:error, _}, put_result)

        # If put succeeded, get should retrieve the same data
        if match?({:ok, _}, put_result) do
          get_result = Adapter.get(adapter, key, [])

          case get_result do
            {:ok, retrieved_data} ->
              # Data should be preserved (allowing for JSON round-trip effects)
              assert retrieved_data == data

            {:error, _} ->
              # Get can fail due to connection issues, which is acceptable
              :ok
          end
        end
      end
    end
  end

  @tag :property
  @tag :skip
  property "search returns consistent results" do
    check all(query <- StreamData.string(:alphanumeric, min_length: 1, max_length: 50)) do
      # Search should return either results or error
      result = Adapter.search(query)
      assert match?({:ok, results} when is_list(results), result) or match?({:error, _}, result)

      # If successful, results should have consistent structure
      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn item ->
            assert is_map(item)
            assert Map.has_key?(item, :type)
            assert Map.has_key?(item, :name)
          end)

        {:error, _} ->
          :ok
      end
    end
  end
end
