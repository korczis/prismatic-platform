defmodule PrismaticApi.TestFacade do
  @moduledoc """
  Mock facade module with known signatures for testing the discovery engine.

  This module simulates a typical Prismatic facade with:
  - Simple GET operations (0-2 params)
  - POST operations (3+ params or complex types)
  - Functions with pid params (should be filtered out)
  - Various return types for serialization testing
  """

  @doc """
  Gets an item by its ID.

  ## Examples

      iex> PrismaticApi.TestFacade.get_item("123")
      {:ok, %{id: "123", data: "test"}}

  """
  @spec get_item(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_item(id) do
    {:ok, %{id: id, data: "test", created_at: DateTime.utc_now()}}
  end

  @doc """
  Creates a new item with the given name and attributes.
  """
  @spec create_item(String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def create_item(name, attrs) do
    {:ok, Map.merge(%{name: name, id: "generated-id"}, attrs)}
  end

  @doc """
  Lists all available items.
  """
  @spec list_items() :: list(map())
  def list_items do
    [
      %{id: "1", name: "Item 1"},
      %{id: "2", name: "Item 2"},
      %{id: "3", name: "Item 3"}
    ]
  end

  @doc """
  Updates an item with new data.
  """
  @spec update_item(String.t(), String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def update_item(id, name, attrs) do
    {:ok, Map.merge(%{id: id, name: name, updated_at: DateTime.utc_now()}, attrs)}
  end

  @doc """
  Deletes an item by ID.
  """
  @spec delete_item(String.t()) :: :ok | {:error, atom()}
  def delete_item(id) do
    if id == "not-found", do: {:error, :not_found}, else: :ok
  end

  @doc """
  Counts items with optional filter.
  """
  @spec count_items(keyword()) :: non_neg_integer()
  def count_items(_opts \\ []) do
    42
  end

  @doc """
  Gets item stats as a complex map.
  """
  @spec get_stats() :: map()
  def get_stats do
    %{
      total: 100,
      active: 75,
      inactive: 25,
      last_updated: DateTime.utc_now()
    }
  end

  @doc """
  Processes items and returns a tuple.
  """
  @spec process_items(list(String.t())) :: {:ok, non_neg_integer()}
  def process_items(ids) do
    {:ok, length(ids)}
  end

  @doc """
  Returns various data types for serialization testing.
  """
  @spec get_mixed_data() :: map()
  def get_mixed_data do
    %{
      string: "hello",
      integer: 42,
      float: 3.14,
      boolean: true,
      atom: :status,
      list: [1, 2, 3],
      map: %{nested: "value"},
      date: Date.utc_today(),
      time: Time.utc_now(),
      datetime: DateTime.utc_now(),
      naive_datetime: NaiveDateTime.utc_now()
    }
  end

  @doc """
  Simulates an error scenario.
  """
  @spec failing_operation(String.t()) :: {:ok, map()} | {:error, String.t()}
  def failing_operation(reason) do
    {:error, reason}
  end

  @doc """
  Raises an exception for error handling testing.
  """
  @spec raising_operation() :: no_return()
  def raising_operation do
    raise RuntimeError, message: "Intentional test error"
  end

  # This function should be FILTERED OUT - it has a pid parameter
  @doc """
  Sends a message to a process. Should be filtered out due to pid param.
  """
  @spec send_to(pid(), term()) :: :ok
  def send_to(pid, msg) do
    send(pid, msg)
    :ok
  end

  # This function should be FILTERED OUT - underscore prefix
  @doc false
  @spec _internal_helper(term()) :: term()
  def _internal_helper(value), do: value

  # This function should be FILTERED OUT - high arity (>10)
  @spec many_params(
          term(),
          term(),
          term(),
          term(),
          term(),
          term(),
          term(),
          term(),
          term(),
          term(),
          term()
        ) :: :ok
  def many_params(_a, _b, _c, _d, _e, _f, _g, _h, _i, _j, _k), do: :ok
end
