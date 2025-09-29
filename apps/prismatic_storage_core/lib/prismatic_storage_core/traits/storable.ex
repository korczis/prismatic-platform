defmodule PrismaticStorageCore.Traits.Storable do
  @moduledoc """
  Basic storage operations trait.

  This trait defines the fundamental operations that any storage system must support:
  get, put, and delete operations.

  ## Associated Types

  - `Key` - The type used for identifying stored items
  - `Value` - The type of data being stored

  ## Associated Constants

  - `MAX_KEY_SIZE` - Maximum key length in bytes (default: 255)
  - `MAX_VALUE_SIZE` - Maximum value size in bytes (default: 16MB)

  ## Examples

      defmodule MyStorageAdapter do
        @behaviour PrismaticStorageCore.Traits.Storable

        def get(adapter, key) do
          # Implementation
          {:ok, value}
        end

        def put(adapter, key, value) do
          # Implementation
          :ok
        end

        def delete(adapter, key) do
          # Implementation
          :ok
        end
      end

  ## Doctests

      iex> defmodule TestStorableAdapter do
      ...>   @behaviour PrismaticStorageCore.Traits.Storable
      ...>   defstruct [:data]
      ...>
      ...>   def new, do: %__MODULE__{data: %{}}
      ...>
      ...>   def get(%__MODULE__{data: data}, key) do
      ...>     case Map.get(data, key) do
      ...>       nil -> {:error, :not_found}
      ...>       value -> {:ok, value}
      ...>     end
      ...>   end
      ...>
      ...>   def put(%__MODULE__{data: data} = adapter, key, value) do
      ...>     %{adapter | data: Map.put(data, key, value)}
      ...>     :ok
      ...>   end
      ...>
      ...>   def delete(%__MODULE__{data: data} = adapter, key) do
      ...>     %{adapter | data: Map.delete(data, key)}
      ...>     :ok
      ...>   end
      ...> end
      iex> adapter = TestStorableAdapter.new()
      iex> TestStorableAdapter.put(adapter, "test_key", "test_value")
      :ok
      iex> TestStorableAdapter.get(adapter, "test_key")
      {:ok, "test_value"}
      iex> TestStorableAdapter.get(adapter, "nonexistent")
      {:error, :not_found}

  """

  @type key :: term()
  @type value :: term()
  @type adapter :: term()
  @type error :: term()

  @doc """
  Retrieves a value by its key.

  Returns `{:ok, value}` if the key exists, `{:error, :not_found}` if it doesn't,
  or `{:error, reason}` for other errors.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.get(adapter, "user:123")
      {:ok, %{name: "John", age: 30}}

      iex> MyAdapter.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @callback get(adapter(), key()) :: {:ok, value()} | {:error, error()}

  @doc """
  Stores a value with the given key.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.put(adapter, "user:123", %{name: "John", age: 30})
      :ok

  """
  @callback put(adapter(), key(), value()) :: :ok | {:error, error()}

  @doc """
  Deletes a value by its key.

  Returns `:ok` regardless of whether the key existed or not.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.delete(adapter, "user:123")
      :ok

  """
  @callback delete(adapter(), key()) :: :ok | {:error, error()}

  @doc """
  Batch get operation for multiple keys.

  Default implementation calls get/2 for each key.
  Adapters can override for optimized batch operations.

  Returns `{:ok, results}` where results is a list of `{key, value}` tuples
  for found keys, or `{:error, reason}` on failure.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.get_batch(adapter, ["key1", "key2", "key3"])
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}  # key3 not found

  """
  @callback get_batch(adapter(), [key()]) :: {:ok, [{key(), value()}]} | {:error, error()}

  @doc """
  Batch put operation for multiple key-value pairs.

  Default implementation calls put/3 for each pair.
  Adapters can override for optimized batch operations.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.put_batch(adapter, [{"key1", "value1"}, {"key2", "value2"}])
      :ok

  """
  @callback put_batch(adapter(), [{key(), value()}]) :: :ok | {:error, error()}

  @doc """
  Batch delete operation for multiple keys.

  Default implementation calls delete/2 for each key.
  Adapters can override for optimized batch operations.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> MyAdapter.delete_batch(adapter, ["key1", "key2", "key3"])
      :ok

  """
  @callback delete_batch(adapter(), [key()]) :: :ok | {:error, error()}

  @optional_callbacks get_batch: 2, put_batch: 2, delete_batch: 2

  @doc """
  Returns the associated types for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Storable.associated_types(MyAdapter)
      %{key: :term, value: :term}

  """
  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      key: :term,
      value: :term
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Storable.associated_constants(MyAdapter)
      %{max_key_size: 255, max_value_size: 16777216}

  """
  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_key_size: 255,
      # 16MB
      max_value_size: 16 * 1024 * 1024
    }
  end
end
