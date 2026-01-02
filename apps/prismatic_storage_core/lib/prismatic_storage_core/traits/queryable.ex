defmodule PrismaticStorageCore.Traits.Queryable do
  @moduledoc """
  Query interface trait for complex data retrieval.

  This trait enables querying stored data with various filters and conditions.
  It provides a flexible query interface that can be adapted to different
  storage backends while maintaining a consistent API.

  ## Query Types

  - `:all` - Retrieve all items
  - `{:filter, conditions}` - Filter by conditions
  - `{:limit, count}` - Limit number of results
  - `{:order, field, direction}` - Order results
  - `{:where, conditions}` - SQL-like where conditions

  ## Examples

      defmodule MyAdapter do
        @behaviour PrismaticStorageCore.Traits.Queryable

        def query(adapter, query_spec) do
          case query_spec do
            :all -> get_all_items(adapter)
            {:filter, conditions} -> filter_items(adapter, conditions)
            {:limit, count} -> limit_items(adapter, count)
          end
        end

        def count(adapter, filter \\\\ :all) do
          # Return count of items matching filter
          {:ok, 42}
        end
      end

  ## Doctests

      defmodule TestQueryableAdapter do
        @behaviour PrismaticStorageCore.Traits.Queryable
        defstruct [:data]
      ...>
        def new do
          %__MODULE__{data: %{
            "user:1" => %{name: "John", age: 25, status: "active"},
            "user:2" => %{name: "Jane", age: 30, status: "inactive"},
            "user:3" => %{name: "Bob", age: 35, status: "active"}
          }}
        end
      ...>
        def query(%__MODULE__{data: data}, :all) do
          results = Enum.map(data, fn {k, v} -> {k, v} end)
          {:ok, results}
        end
      ...>
        def query(%__MODULE__{data: data}, {:filter, %{status: status}}) do
          results =
            data
            |> Enum.filter(fn {_, v} -> v.status == status end)
            |> Enum.map(fn {k, v} -> {k, v} end)
          {:ok, results}
        end
      ...>
        def query(_adapter, _query), do: {:error, :unsupported_query}
      ...>
        def count(%__MODULE__{data: data}, :all) do
          {:ok, map_size(data)}
        end
      ...>
        def count(%__MODULE__{data: data}, {:status, status}) do
          count = data |> Enum.count(fn {_, v} -> v.status == status end)
          {:ok, count}
        end
      ...>
        def count(_adapter, _filter), do: {:ok, 0}
      end
      adapter = TestQueryableAdapter.new()
      {:ok, results} = TestQueryableAdapter.query(adapter, :all)
      length(results)
      3
      {:ok, active_users} = TestQueryableAdapter.query(adapter, {:filter, %{status: "active"}})
      length(active_users)
      2
      {:ok, total_count} = TestQueryableAdapter.count(adapter, :all)
      total_count
      3
      {:ok, active_count} = TestQueryableAdapter.count(adapter, {:status, "active"})
      active_count
      2

  """

  @type query_spec :: term()
  @type filter :: term()
  @type result :: term()
  @type adapter :: term()
  @type error :: term()

  @doc """
  Executes a query against the storage.

  Returns `{:ok, results}` where results is a list of query results,
  or `{:error, reason}` on failure.

  ## Query Specifications

  - `:all` - Returns all stored items
  - `{:filter, conditions}` - Filters items by conditions
  - `{:limit, count}` - Limits the number of results
  - `{:order, field, :asc | :desc}` - Orders results by field
  - `{:where, conditions}` - SQL-like where conditions

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.query(adapter, :all)
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}

      MyAdapter.query(adapter, {:filter, %{status: "active"}})
      {:ok, [{"user:1", %{status: "active", name: "John"}}]}

      MyAdapter.query(adapter, {:limit, 10})
      {:ok, [...]}  # Up to 10 results

  """
  @callback query(adapter(), query_spec()) :: {:ok, [result()]} | {:error, error()}

  @doc """
  Counts items matching the given filter.

  Returns `{:ok, count}` where count is a non-negative integer,
  or `{:error, reason}` on failure.

  ## Filter Types

  - `:all` - Count all items
  - `{field, value}` - Count items where field equals value
  - `{:where, conditions}` - Count items matching conditions

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.count(adapter, :all)
      {:ok, 1000}

      MyAdapter.count(adapter, {:status, "active"})
      {:ok, 250}

      MyAdapter.count(adapter, {:where, %{age: {:gt, 18}}})
      {:ok, 800}

  """
  @callback count(adapter(), filter()) :: {:ok, non_neg_integer()} | {:error, error()}

  @doc """
  Returns the associated types for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Queryable.associated_types(MyAdapter)
      %{query_spec: :term, filter: :term, result: :term}

  """
  @spec associated_types(module()) :: map()
  @doc """
  Executes associated types.

    iex> PrismaticStorageCore.Traits.Queryable.associated_types(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Queryable.associated_types(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Queryable.associated_types(arg_3)
    result
  """
  def associated_types(_adapter_module) do
    %{
      query_spec: :term,
      filter: :term,
      result: :term
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Queryable.associated_constants(MyAdapter)
      %{max_query_size: 10000, supports_pagination: true, supports_sorting: true}

  """
  @spec associated_constants(module()) :: map()
  @doc """
  Executes associated constants.

    iex> PrismaticStorageCore.Traits.Queryable.associated_constants(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Queryable.associated_constants(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Queryable.associated_constants(arg_3)
    result
  """
  def associated_constants(_adapter_module) do
    %{
      max_query_size: 10_000,
      supports_pagination: true,
      supports_sorting: true
    }
  end
end
