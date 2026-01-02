defmodule PrismaticStorageCore.Traits.Storable do
  @moduledoc """
  Core storage operations trait for the Prismatic Storage system.

  This trait defines the fundamental operations that any storage adapter must support:
  storing, retrieving, and deleting data. It provides a unified interface that works
  across different storage backends (ETS, PostgreSQL, Redis, S3, etc.).

  ## Core Principles

  - **Adapter Agnostic**: Works with any storage backend
  - **Type Flexible**: Supports any key and value types
  - **Options Driven**: Extensible through keyword options
  - **Batch Operations**: Efficient bulk operations support
  - **Error Handling**: Consistent error semantics

  ## Associated Types

  - `adapter` - The adapter implementation module or struct
  - `key` - The type used for identifying stored items (typically string, atom, or integer)
  - `value` - The type of data being stored (any Elixir term)
  - `options` - Keyword list of operation-specific options

  ## Associated Constants

  - `MAX_KEY_SIZE` - Maximum key length in bytes (default: 255)
  - `MAX_VALUE_SIZE` - Maximum value size in bytes (default: 16MB)
  - `DEFAULT_BATCH_SIZE` - Default batch operation size (default: 1000)

  ## Usage Examples

      defmodule MyStorageAdapter do
        use PrismaticStorageCore.Adapter,
          traits: [PrismaticStorageCore.Traits.Storable]

        @impl true
        def get(adapter, key, opts \\\\ []) do
          # Implementation
          {:ok, value}
        end

        @impl true
        def put(adapter, key, value, opts \\\\ []) do
          # Implementation
          :ok
        end

        @impl true
        def delete(adapter, key, opts \\\\ []) do
          # Implementation
          :ok
        end
      end

  ## Integration Examples

      # Create adapter instance
      adapter = MyStorageAdapter.new()

      # Basic operations
      MyStorageAdapter.put(adapter, "user:123", %{name: "John", age: 30})
      {:ok, user} = MyStorageAdapter.get(adapter, "user:123")
      MyStorageAdapter.delete(adapter, "user:123")

      # Batch operations
      items = [{"key1", "value1"}, {"key2", "value2"}]
      MyStorageAdapter.put_batch(adapter, items)
      {:ok, results} = MyStorageAdapter.get_batch(adapter, ["key1", "key2"])

      # Check existence
      exists? = MyStorageAdapter.exists?(adapter, "user:123")

      # List all keys
      {:ok, keys} = MyStorageAdapter.list_keys(adapter)

      # Clear all data
      MyStorageAdapter.clear(adapter)

  """

  @type adapter :: term()
  @type key :: binary() | atom() | integer()
  @type value :: term()
  @type options :: keyword()
  @type error :: term()
  @type result :: {:ok, value()} | {:error, error()}
  @type batch_result :: {:ok, [{key(), value()}]} | {:error, error()}

  @doc """
  Retrieves a value by its key from storage.

  Returns `{:ok, value}` if the key exists and the value was successfully retrieved.
  Returns `{:error, :not_found}` if the key doesn't exist.
  Returns `{:error, reason}` for other errors (network failures, timeouts, etc.).

  ## Options

  - `:timeout` - Operation timeout in milliseconds
  - `:consistency` - Read consistency level (`:eventual` | `:strong`)
  - `:decode` - Whether to decode the value (default: `true`)

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.get(adapter, "user:123")
      {:ok, %{name: "John", age: 30}}

      MyAdapter.get(adapter, "nonexistent")
      {:error, :not_found}

      MyAdapter.get(adapter, "user:123", timeout: 5000)
      {:ok, %{name: "John"}}

  ## Error Cases

      # Network timeout
      {:error, :timeout}

      # Permission denied
      {:error, :access_denied}

      # Corrupt data
      {:error, :decode_error}

  """
  @callback get(adapter(), key(), options()) :: result()

  @doc """
  Stores a value with the given key in storage.

  Returns `:ok` on successful storage or `{:error, reason}` on failure.
  If the key already exists, the value is updated (upsert semantics).

  ## Options

  - `:ttl` - Time to live in milliseconds (if supported by adapter)
  - `:timeout` - Operation timeout in milliseconds
  - `:encode` - Whether to encode the value (default: `true`)
  - `:nx` - Only set if key doesn't exist (Redis-style)
  - `:xx` - Only set if key exists (Redis-style)

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.put(adapter, "user:123", %{name: "John", age: 30})
      :ok

      token = "abc123..."
      MyAdapter.put(adapter, "session:abc", token, ttl: 3600_000)
      :ok

      MyAdapter.put(adapter, "counter", 0, nx: true)
      :ok  # Only succeeds if key doesn't exist

  ## Error Cases

      # Storage full
      {:error, :storage_full}

      # Value too large
      {:error, :value_too_large}

      # Conditional put failed
      {:error, :condition_not_met}

  """
  @callback put(adapter(), key(), value(), options()) :: :ok | {:error, error()}

  @doc """
  Deletes a value by its key from storage.

  Returns `:ok` on successful deletion, regardless of whether the key existed.
  Returns `{:error, reason}` only for exceptional failures.

  ## Options

  - `:timeout` - Operation timeout in milliseconds
  - `:sync` - Whether to wait for deletion to be persisted (default: `false`)

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.delete(adapter, "user:123")
      :ok

      MyAdapter.delete(adapter, "nonexistent")
      :ok  # Still returns :ok

      MyAdapter.delete(adapter, "user:123", sync: true)
      :ok  # Waits for persistence

  ## Error Cases

      # Network failure
      {:error, :network_error}

      # Permission denied
      {:error, :access_denied}

  """
  @callback delete(adapter(), key(), options()) :: :ok | {:error, error()}

  @doc """
  Retrieves multiple values by their keys in a single batch operation.

  Returns `{:ok, results}` where results is a list of `{key, value}` tuples
  for successfully retrieved keys. Keys that don't exist are omitted from results.
  Returns `{:error, reason}` if the entire batch operation fails.

  Batch operations are atomic where supported by the adapter (e.g., Redis MGET).
  For adapters without native batch support, this may execute multiple individual gets.

  ## Options

  - `:timeout` - Operation timeout in milliseconds
  - `:consistency` - Read consistency level
  - `:parallel` - Whether to fetch keys in parallel (default: `true`)

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.put(adapter, "key1", "value1")
      MyAdapter.put(adapter, "key2", "value2")
      MyAdapter.get_batch(adapter, ["key1", "key2", "key3"])
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}  # key3 not found, omitted

      MyAdapter.get_batch(adapter, ["key1", "key2"], timeout: 10_000)
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}

  ## Error Cases

      # Entire operation timeout
      {:error, :timeout}

      # Partial failure handling depends on adapter implementation
      {:error, :partial_failure}

  """
  @callback get_batch(adapter(), [key()], options()) :: batch_result()

  @doc """
  Stores multiple key-value pairs in a single batch operation.

  Returns `:ok` on successful storage of all items or `{:error, reason}` on failure.
  Where supported, batch operations are atomic (all succeed or all fail).

  ## Options

  - `:ttl` - Time to live for all items in milliseconds
  - `:timeout` - Operation timeout in milliseconds
  - `:atomic` - Whether operation should be atomic (default: `true` if supported)

  ## Examples

      adapter = MyAdapter.new()
      items = [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}]
      MyAdapter.put_batch(adapter, items)
      :ok

      MyAdapter.put_batch(adapter, items, ttl: 3600_000)
      :ok  # All items expire in 1 hour

  ## Error Cases

      # Atomicity violation
      {:error, :atomicity_violation}

      # Batch too large
      {:error, :batch_too_large}

  """
  @callback put_batch(adapter(), [{key(), value()}], options()) :: :ok | {:error, error()}

  @doc """
  Deletes multiple keys in a single batch operation.

  Returns `:ok` on successful deletion of all specified keys (whether they existed or not).
  Returns `{:error, reason}` only for exceptional failures.

  ## Options

  - `:timeout` - Operation timeout in milliseconds
  - `:sync` - Whether to wait for deletions to be persisted
  - `:atomic` - Whether operation should be atomic (default: `true` if supported)

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.delete_batch(adapter, ["key1", "key2", "key3"])
      :ok

      MyAdapter.delete_batch(adapter, ["key1", "key2"], sync: true)
      :ok  # Waits for persistence

  ## Error Cases

      # Network failure
      {:error, :network_error}

      # Batch too large
      {:error, :batch_too_large}

  """
  @callback delete_batch(adapter(), [key()], options()) :: :ok | {:error, error()}

  @doc """
  Checks if a key exists in storage.

  Returns `true` if the key exists, `false` otherwise.
  This operation should be more efficient than retrieving the full value.

  ## Options

  - `:timeout` - Operation timeout in milliseconds

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.put(adapter, "user:123", %{name: "John"})
      MyAdapter.exists?(adapter, "user:123")
      true

      MyAdapter.exists?(adapter, "nonexistent")
      false

      MyAdapter.exists?(adapter, "user:123", timeout: 1000)
      true

  """
  @callback exists?(adapter(), key(), options()) :: boolean()

  @doc """
  Lists all keys in storage, optionally filtered by pattern.

  Returns `{:ok, keys}` where keys is a list of all keys, or `{:error, reason}` on failure.
  Large key sets should be retrieved using streams when possible.

  ## Options

  - `:pattern` - Key pattern filter (e.g., `"user:*"`)
  - `:limit` - Maximum number of keys to return
  - `:timeout` - Operation timeout in milliseconds

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.put(adapter, "user:1", "Alice")
      MyAdapter.put(adapter, "user:2", "Bob")
      MyAdapter.put(adapter, "session:x", "data")
      MyAdapter.list_keys(adapter)
      {:ok, ["user:1", "user:2", "session:x"]}

      MyAdapter.list_keys(adapter, pattern: "user:*")
      {:ok, ["user:1", "user:2"]}

      MyAdapter.list_keys(adapter, limit: 10)
      {:ok, [...]}  # At most 10 keys

  ## Performance Warning

  Listing all keys can be expensive for large datasets. Consider using:
  - The `:limit` option to restrict results
  - Pattern filtering to reduce the search space
  - Streaming operations for large datasets

  """
  @callback list_keys(adapter(), options()) :: {:ok, [key()]} | {:error, error()}

  @doc """
  Clears all data from storage.

  Returns `:ok` on successful clearance or `{:error, reason}` on failure.
  This is a destructive operation that removes all stored data.

  ## Options

  - `:timeout` - Operation timeout in milliseconds
  - `:confirm` - Confirmation flag to prevent accidental deletion

  ## Examples

      adapter = MyAdapter.new()
      MyAdapter.clear(adapter)
      :ok

      MyAdapter.clear(adapter, confirm: true)
      :ok

  ## Safety Warning

  This operation is destructive and irreversible. Use with caution, especially
  in production environments. Consider implementing additional safeguards like:
  - Requiring explicit confirmation
  - Restricting to specific environments
  - Creating backups before clearing

  """
  @callback clear(adapter(), options()) :: :ok | {:error, error()}

  # Mark batch operations and utility functions as optional
  # Adapters can provide optimized implementations or use defaults
  @optional_callbacks get_batch: 3,
                      put_batch: 3,
                      delete_batch: 3,
                      exists?: 3,
                      list_keys: 2,
                      clear: 2

  @doc """
  Returns the associated types for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Storable.associated_types(MyAdapter)
      %{adapter: :term, key: :term, value: :term, options: :keyword}

  """
  @spec associated_types(module()) :: map()
  @doc """
  Executes associated types.

    iex> PrismaticStorageCore.Traits.Storable.associated_types(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Storable.associated_types(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Storable.associated_types(arg_3)
    result
  """
  def associated_types(_adapter_module) do
    %{
      adapter: :term,
      key: :term,
      value: :term,
      options: :keyword
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      PrismaticStorageCore.Traits.Storable.associated_constants(MyAdapter)
      %{max_key_size: 255, max_value_size: 16777216, default_batch_size: 1000}

  """
  @spec associated_constants(module()) :: map()
  @doc """
  Executes associated constants.

    iex> PrismaticStorageCore.Traits.Storable.associated_constants(arg_1)
    result

    iex> PrismaticStorageCore.Traits.Storable.associated_constants(arg_2)
    result

    iex> PrismaticStorageCore.Traits.Storable.associated_constants(arg_3)
    result
  """
  def associated_constants(_adapter_module) do
    %{
      max_key_size: 255,
      # 16MB
      max_value_size: 16 * 1024 * 1024,
      default_batch_size: 1000
    }
  end
end
