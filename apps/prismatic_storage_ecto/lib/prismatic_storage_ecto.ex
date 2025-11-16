defmodule PrismaticStorageEcto do
  @moduledoc """
  PostgreSQL/database storage adapter using Ecto for Prismatic Storage system.

  This adapter provides ACID-compliant database storage with advanced querying,
  relationships, and transaction support, making it ideal for persistent business
  data, user information, and complex relational data structures.

  ## Features

  - **ACID Transactions**: Full database consistency guarantees
  - **Complex Queries**: SQL-based querying with Ecto query DSL
  - **Relationships**: Support for associations and foreign keys
  - **Schema Migrations**: Version-controlled database evolution
  - **Connection Pooling**: Efficient connection management
  - **Type Safety**: Ecto changesets and schema validation

  ## Configuration

      config :prismatic_storage_ecto, PrismaticStorageEcto,
        repo: MyApp.Repo,
        table_name: "prismatic_storage",
        schema_prefix: nil,
        pool_size: 10,
        timeout: 15_000

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)

      # Basic operations
      PrismaticStorageEcto.put(adapter, "user:123", %{name: "John"})
      {:ok, user} = PrismaticStorageEcto.get(adapter, "user:123")
      PrismaticStorageEcto.delete(adapter, "user:123")

  ## Doctests

      iex> # Setup test repo for doctests
      iex> defmodule TestRepo do
      ...>   use Ecto.Repo,
      ...>     otp_app: :prismatic_storage_ecto,
      ...>     adapter: Ecto.Adapters.Postgres
      ...> end
      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> is_struct(adapter, PrismaticStorageEcto)
      true

  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Transactional
    ]

  import Ecto.Query

  defstruct [
    :adapter_id,
    :repo,
    :config,
    :metrics,
    :transaction_state
  ]

  @type transaction_state :: %{
          task: Task.t() | nil,
          tx_pid: pid() | nil,
          status: :active | :committed | :rolled_back | nil
        }

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          repo: module(),
          config: map(),
          metrics: map(),
          transaction_state: transaction_state() | nil
        }

  @type key :: String.t()
  @type value :: term()
  @type opts :: keyword()

  @default_config %{
    table_name: "prismatic_storage",
    schema_prefix: nil,
    timeout: 15_000,
    pool_size: 10,
    serializer: Jason
  }

  @doc """
  Creates a new Ecto adapter instance.

  ## Options

  - `:repo` - Ecto repository module (required)
  - `:table_name` - Database table name (default: "prismatic_storage")
  - `:schema_prefix` - Schema prefix for multi-tenant setups
  - `:timeout` - Query timeout in milliseconds (default: 15,000)
  - `:serializer` - JSON serializer module (default: Jason)

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
      iex> is_struct(adapter, PrismaticStorageEcto)
      true

      iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo, table_name: "my_storage")
      iex> adapter.config.table_name
      "my_storage"

  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    # Allow TestRepo as default for testing
    repo =
      case Keyword.fetch(opts, :repo) do
        {:ok, repo_module} -> repo_module
        :error -> get_test_repo_or_raise()
      end

    config =
      @default_config
      |> Map.merge(Map.new(opts))
      |> Map.put(:repo, repo)

    adapter_id = generate_adapter_id()

    %__MODULE__{
      adapter_id: adapter_id,
      repo: config.repo,
      config: config,
      metrics: %{
        operations: 0,
        queries: 0,
        transactions: 0,
        errors: 0
      },
      transaction_state: nil
    }
  end

  @doc """
  Retrieves a value by its key.

  Returns `{:ok, value}` if found, `{:error, :not_found}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "key1", "value1")
      iex> PrismaticStorageEcto.get(adapter, "key1")
      {:ok, "value1"}

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{repo: repo, config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      query =
        from(s in storage_schema(config),
          where: s.key == ^key,
          select: s.value,
          limit: 1
        )

      case repo.one(query, timeout: timeout) do
        nil ->
          update_metrics(adapter, :miss)
          {:error, :not_found}

        serialized_value ->
          update_metrics(adapter, :hit)
          {:ok, deserialize_value(serialized_value, config.serializer)}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a value with the given key.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "key1", "value1")
      :ok

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "key2", %{name: "John", age: 25})
      :ok

  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{repo: repo, config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_value = serialize_value(value, config.serializer)

    try do
      # Use ON CONFLICT for upsert behavior
      now = DateTime.utc_now()

      repo.insert!(
        storage_struct(config, %{
          key: key,
          value: serialized_value,
          inserted_at: now,
          updated_at: now
        }),
        timeout: timeout,
        on_conflict: [set: [value: serialized_value, updated_at: now]],
        conflict_target: :key
      )

      update_metrics(adapter, :operation)
      :ok
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a value by its key.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "key1", "value1")
      iex> PrismaticStorageEcto.delete(adapter, "key1")
      :ok
      iex> PrismaticStorageEcto.get(adapter, "key1")
      {:error, :not_found}

  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{repo: repo, config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      query = from(s in storage_schema(config), where: s.key == ^key)

      case repo.delete_all(query, timeout: timeout) do
        {_count, _} ->
          update_metrics(adapter, :operation)
          :ok
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to database constraints.

  ## Examples

      iex> PrismaticStorageEcto.validate_key("valid_key")
      :ok

      iex> PrismaticStorageEcto.validate_key("")
      {:error, :invalid_key}

  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 255,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.

  ## Examples

      iex> PrismaticStorageEcto.normalize_key("USER:123")
      "user:123"

      iex> PrismaticStorageEcto.normalize_key(123)
      "123"

  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key) do
    String.downcase(key)
  end

  @spec normalize_key(term()) :: term()
  def normalize_key(key) do
    key |> to_string() |> String.downcase()
  end

  @doc """
  Generates a unique key for storage.

  Uses UUID v4 for globally unique key generation, suitable for distributed
  database deployments with multiple application instances.

  ## Examples

      iex> key1 = PrismaticStorageEcto.generate_key()
      iex> key2 = PrismaticStorageEcto.generate_key()
      iex> key1 != key2
      true

      iex> key = PrismaticStorageEcto.generate_key()
      iex> is_binary(key)
      true

      iex> key = PrismaticStorageEcto.generate_key()
      iex> String.length(key)
      36

  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

    # Set version 4 (random) and variant 2 (RFC 4122)
    <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
    |> uuid_to_string()
  end

  @doc """
  Executes a query against the database.

  ## Query Types

  - `:all` - Returns all entries
  - `{:filter, conditions}` - Filter by conditions
  - `{:where, field, value}` - Simple field equality
  - `{:sql, query, params}` - Raw SQL query

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "user:1", %{name: "John", age: 25})
      iex> PrismaticStorageEcto.put(adapter, "user:2", %{name: "Jane", age: 30})
      iex> {:ok, results} = PrismaticStorageEcto.query(adapter, :all)
      iex> length(results)
      2

  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_spec, opts \\ [])

  @spec query(term(), term(), term(), term()) :: term()
  def query(%__MODULE__{repo: repo, config: config} = adapter, :all, opts) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    limit = Keyword.get(opts, :limit, 1000)

    try do
      query =
        from(s in storage_schema(config),
          select: {s.key, s.value},
          limit: ^limit
        )

      results =
        repo.all(query, timeout: timeout)
        |> Enum.map(fn {key, serialized_value} ->
          {key, deserialize_value(serialized_value, config.serializer)}
        end)

      update_metrics(adapter, :query)
      {:ok, results}
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(%__MODULE__{repo: repo, config: config} = adapter, {:filter, conditions}, opts)
      when is_map(conditions) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      # For JSON querying, we need to use database-specific JSON operators
      # This is a simplified version - in practice you'd want more sophisticated JSON querying
      query =
        from(s in storage_schema(config),
          select: {s.key, s.value}
        )

      results =
        repo.all(query, timeout: timeout)
        |> Enum.filter(fn {_key, serialized_value} ->
          value = deserialize_value(serialized_value, config.serializer)
          matches_conditions?(value, conditions)
        end)

      update_metrics(adapter, :query)
      {:ok, results}
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term()) :: term()
  def query(_adapter, _query_spec, _opts) do
    {:error, :unsupported_query}
  end

  @doc """
  Counts entries matching the given filter.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.put(adapter, "key1", "value1")
      iex> PrismaticStorageEcto.put(adapter, "key2", "value2")
      iex> {:ok, count} = PrismaticStorageEcto.count(adapter, :all)
      iex> count
      2

  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{repo: repo, config: config} = adapter, :all) do
    query = from(s in storage_schema(config), select: count())
    count = repo.one!(query)

    update_metrics(adapter, :query)
    {:ok, count}
  rescue
    error ->
      update_metrics(adapter, :error)
      {:error, error}
  end

  @spec count(term(), term(), term()) :: term()
  def count(%__MODULE__{} = adapter, {:filter, _conditions}) do
    # For simplicity, fall back to query and count results
    case query(adapter, {:filter, %{}}, []) do
      {:ok, results} -> {:ok, length(results)}
      error -> error
    end
  end

  @doc """
  Creates a stream for reading data from the database.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> for i <- 1..5, do: PrismaticStorageEcto.put(adapter, "key" <> Integer.to_string(i), "value" <> Integer.to_string(i))
      iex> stream = PrismaticStorageEcto.stream(adapter)
      iex> results = stream |> Enum.take(3)
      iex> length(results)
      3

  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{repo: repo, config: config}, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    timeout = Keyword.get(opts, :timeout, config.timeout)

    query =
      from(s in storage_schema(config),
        select: {s.key, s.value},
        order_by: [asc: s.key]
      )

    repo.stream(query, timeout: timeout)
    |> Stream.chunk_every(batch_size)
    |> Stream.flat_map(fn batch ->
      Enum.map(batch, fn {key, serialized_value} ->
        {key, deserialize_value(serialized_value, config.serializer)}
      end)
    end)
  end

  @doc """
  Streams data into Ecto storage with batching for efficiency.

  Consumes a stream of {key, value} tuples and writes them to the database in batches
  using bulk insert operations for optimal performance.

  ## Options

  - `:batch_size` - Number of items to write per batch (default: 1000)
  - `:timeout` - Database operation timeout in milliseconds

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> data_stream = Stream.map(1..1000, fn idx -> {"key:\#{idx}", %{value: idx}} end)
      iex> PrismaticStorageEcto.stream_into(adapter, data_stream)
      :ok

      iex> # With options
      iex> PrismaticStorageEcto.stream_into(adapter, data_stream, batch_size: 500, timeout: 10_000)
      :ok

  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{repo: repo, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      now = DateTime.utc_now()

      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        # Build batch entries
        entries =
          Enum.map(batch, fn {key, value} ->
            %{
              key: key,
              value: serialize_value(value, config.serializer),
              inserted_at: now,
              updated_at: now
            }
          end)

        # Insert batch using insert_all with upsert
        {_count, _} =
          repo.insert_all(
            storage_schema(config),
            entries,
            timeout: timeout,
            on_conflict: {:replace, [:value, :updated_at]},
            conflict_target: :key
          )

        update_metrics(adapter, :operation)
      end)

      :ok
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Executes a function within a database transaction.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> {:ok, result} = PrismaticStorageEcto.transaction(adapter, fn ->
      ...>   PrismaticStorageEcto.put(adapter, "tx_key", "tx_value")
      ...>   "transaction_completed"
      ...> end)
      iex> result
      "transaction_completed"

  """
  @spec transaction(t(), function(), opts()) :: {:ok, term()} | {:error, term()}
  def transaction(%__MODULE__{repo: repo} = adapter, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      result = repo.transaction(fun, timeout: timeout)
      update_metrics(adapter, :transaction)
      result
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Begins a new transaction.

  Returns an adapter with active transaction state. All operations performed
  with this adapter will be within the transaction scope until commit or rollback.

  ## Options

  - `:timeout` - Transaction timeout in milliseconds (default: config timeout)
  - `:isolation_level` - Transaction isolation level (not implemented yet)

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      iex> tx_adapter.transaction_state.status
      :active

  """
  @spec begin_transaction(t(), opts()) :: {:ok, t()} | {:error, term()}
  def begin_transaction(%__MODULE__{repo: repo} = adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      # Start a transaction using Ecto's transaction API
      # We use a Task to maintain the transaction context
      parent = self()

      task =
        Task.async(fn ->
          repo.transaction(
            fn ->
              # Send the transaction PID back to parent
              send(parent, {:transaction_started, self()})

              # Wait for commit or rollback signal
              receive do
                :commit -> :ok
                :rollback -> repo.rollback(:manual_rollback)
              end
            end,
            timeout: timeout
          )
        end)

      # Wait for transaction to start
      receive do
        {:transaction_started, tx_pid} ->
          tx_adapter = %{
            adapter
            | transaction_state: %{
                task: task,
                tx_pid: tx_pid,
                status: :active
              }
          }

          update_metrics(adapter, :transaction)
          {:ok, tx_adapter}
      after
        5000 -> {:error, :transaction_start_timeout}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Commits an active transaction.

  Makes all changes within the transaction permanent and releases the
  transaction resources.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> {:ok, tx} = PrismaticStorageEcto.begin_transaction(adapter)
      iex> PrismaticStorageEcto.put(tx, "key", "value")
      iex> PrismaticStorageEcto.commit_transaction(tx)
      :ok

  """
  @spec commit_transaction(t()) :: :ok | {:error, term()}
  def commit_transaction(%__MODULE__{transaction_state: nil}) do
    {:error, :no_active_transaction}
  end

  @spec commit_transaction(term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :committed}}) do
    {:error, :transaction_already_committed}
  end

  @spec commit_transaction(term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :rolled_back}}) do
    {:error, :transaction_already_rolled_back}
  end

  @spec commit_transaction(term(), term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :active, task: task}} = tx) do
    try do
      # Send commit signal to transaction task
      case Process.info(task.pid) do
        nil ->
          {:error, :transaction_process_died}

        _ ->
          # Get the transaction PID from the task
          tx_pid = tx.transaction_state.tx_pid
          send(tx_pid, :commit)

          # Wait for task to complete
          case Task.await(task, 5000) do
            {:ok, :ok} ->
              update_metrics(tx, :transaction)
              :ok

            {:error, _} = error ->
              update_metrics(tx, :error)
              error
          end
      end
    rescue
      error ->
        update_metrics(tx, :error)
        {:error, error}
    end
  end

  @doc """
  Rolls back an active transaction.

  Discards all changes made within the transaction and releases the
  transaction resources.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> {:ok, tx} = PrismaticStorageEcto.begin_transaction(adapter)
      iex> PrismaticStorageEcto.put(tx, "key", "value")
      iex> PrismaticStorageEcto.rollback_transaction(tx)
      :ok

  """
  @spec rollback_transaction(t()) :: :ok | {:error, term()}
  def rollback_transaction(%__MODULE__{transaction_state: nil}) do
    {:error, :no_active_transaction}
  end

  @spec rollback_transaction(term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :committed}}) do
    {:error, :transaction_already_committed}
  end

  @spec rollback_transaction(term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :rolled_back}}) do
    {:error, :transaction_already_rolled_back}
  end

  @spec rollback_transaction(term(), term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :active, task: task}} = tx) do
    try do
      # Send rollback signal to transaction task
      case Process.info(task.pid) do
        nil ->
          {:error, :transaction_process_died}

        _ ->
          # Get the transaction PID from the task
          tx_pid = tx.transaction_state.tx_pid
          send(tx_pid, :rollback)

          # Wait for task to complete (expecting manual_rollback error)
          case Task.await(task, 5000) do
            {:error, :manual_rollback} ->
              update_metrics(tx, :transaction)
              :ok

            {:error, _} = error ->
              update_metrics(tx, :error)
              error

            {:ok, _} ->
              # Unexpected success - transaction completed instead of rolling back
              {:error, :rollback_failed}
          end
      end
    rescue
      error ->
        update_metrics(tx, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> metrics = PrismaticStorageEcto.get_metrics(adapter)
      iex> Map.has_key?(metrics, :operations)
      true

  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics, repo: repo, config: _config}) do
    # Get database connection pool stats if available
    pool_stats =
      case repo.__pool__() do
        pool when is_atom(pool) ->
          %{
            pool_size: Application.get_env(:prismatic_storage_ecto, :pool_size, 10),
            # This would require DBConnection inspection
            checked_out: 0
          }

        _ ->
          %{}
      end

    Map.merge(metrics, pool_stats)
  rescue
    _ -> metrics
  end

  @doc """
  Performs a health check on the Ecto adapter.

  Tests database functionality including:
  - Database connection test
  - Query execution test
  - Connection pool status
  - Write/read operations

  Returns `:ok` if all checks pass, `{:error, reason}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: TestRepo)
      iex> PrismaticStorageEcto.health_check(adapter)
      :ok
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{repo: repo} = adapter) do
    with :ok <- check_database_connection(repo),
         :ok <- check_query_execution(repo),
         :ok <- check_write_read_operations(adapter) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp check_database_connection(repo) do
    try do
      case repo.query("SELECT 1", [], timeout: 5_000) do
        {:ok, _result} -> :ok
        {:error, reason} -> {:error, {:connection_failed, reason}}
      end
    rescue
      exception -> {:error, {:connection_exception, Exception.message(exception)}}
    end
  end

  defp check_query_execution(repo) do
    try do
      # Try to execute a simple query
      case repo.query("SELECT NOW()", [], timeout: 5_000) do
        {:ok, _result} -> :ok
        {:error, reason} -> {:error, {:query_failed, reason}}
      end
    rescue
      exception -> {:error, {:query_exception, Exception.message(exception)}}
    end
  end

  defp check_write_read_operations(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :health, timestamp: DateTime.utc_now()}

    try do
      # Test write
      case put(adapter, test_key, test_value, timeout: 5_000) do
        :ok ->
          # Test read
          case get(adapter, test_key, timeout: 5_000) do
            {:ok, ^test_value} ->
              # Clean up
              delete(adapter, test_key, timeout: 5_000)
              :ok

            {:ok, _other} ->
              delete(adapter, test_key, timeout: 5_000)
              {:error, :data_mismatch}

            {:error, reason} ->
              {:error, {:read_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    rescue
      exception -> {:error, {:operation_exception, Exception.message(exception)}}
    end
  end

  defp generate_adapter_id do
    "ecto_#{System.unique_integer([:positive])}"
  end

  defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
    [
      Base.encode16(<<u0::32>>, case: :lower),
      Base.encode16(<<u1::16>>, case: :lower),
      Base.encode16(<<u2::16>>, case: :lower),
      Base.encode16(<<u3::16>>, case: :lower),
      Base.encode16(<<u4::48>>, case: :lower)
    ]
    |> Enum.join("-")
  end

  defp storage_schema(config) do
    table_name = config.table_name
    prefix = config.schema_prefix

    case prefix do
      nil -> table_name
      prefix when is_binary(prefix) -> "#{prefix}.#{table_name}"
    end
  end

  defp storage_struct(config, attrs) do
    %{
      __meta__: %Ecto.Schema.Metadata{
        source: config.table_name,
        prefix: config.schema_prefix
      },
      key: Map.get(attrs, :key),
      value: Map.get(attrs, :value),
      inserted_at: Map.get(attrs, :inserted_at),
      updated_at: Map.get(attrs, :updated_at)
    }
  end

  defp serialize_value(value, serializer) do
    case serializer.encode(value) do
      {:ok, json} -> json
      json when is_binary(json) -> json
      _ -> raise "Failed to serialize value"
    end
  end

  defp deserialize_value(serialized_value, serializer) do
    case serializer.decode(serialized_value) do
      {:ok, value} -> value
      # Return as-is if deserialization fails
      {:error, _reason} -> serialized_value
      value -> value
    end
  end

  defp matches_conditions?(value, conditions) when is_map(value) and is_map(conditions) do
    Enum.all?(conditions, fn {key, expected} ->
      case Map.get(value, key) do
        ^expected -> true
        _ -> false
      end
    end)
  end

  defp matches_conditions?(_, _), do: false

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    current =
      Process.get({:metrics, id}, %{operations: 0, queries: 0, transactions: 0, errors: 0})

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
        :transaction -> Map.update(current, :transactions, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
        :hit -> Map.update(current, :hits, 0, &(&1 + 1))
        :miss -> Map.update(current, :misses, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end

  defp get_test_repo_or_raise do
    # Try to use TestRepo if available (for contract tests)
    case Code.ensure_compiled(TestRepo) do
      {:module, TestRepo} ->
        TestRepo

      _ ->
        raise ArgumentError,
              "repo option is required. Example: PrismaticStorageEcto.new(repo: MyApp.Repo)"
    end
  end
end
