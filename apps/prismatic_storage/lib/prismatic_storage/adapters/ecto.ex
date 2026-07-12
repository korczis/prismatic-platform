defmodule PrismaticStorage.Adapters.Ecto do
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

      config :prismatic_storage, PrismaticStorage.Adapters.Ecto,
        repo: MyApp.Repo,
        table_name: "prismatic_storage",
        schema_prefix: nil,
        pool_size: 10,
        timeout: 15_000

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorage.Adapters.Ecto.new(repo: MyApp.Repo)

      # Basic operations
      PrismaticStorage.Adapters.Ecto.put(adapter, "user:123", %{name: "John"})
      {:ok, user} = PrismaticStorage.Adapters.Ecto.get(adapter, "user:123")
      PrismaticStorage.Adapters.Ecto.delete(adapter, "user:123")

  ## Doctests

      # Setup test repo for doctests
      defmodule TestRepo do
        use Ecto.Repo,
          otp_app: :prismatic_storage,
          adapter: Ecto.Adapters.Postgres
      end
      adapter = PrismaticStorage.Adapters.Ecto.new(repo: TestRepo)
      is_struct(adapter, PrismaticStorage.Adapters.Ecto)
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

      adapter = PrismaticStorage.Adapters.Ecto.new(repo: MyApp.Repo)
      is_struct(adapter, PrismaticStorage.Adapters.Ecto)
      true

      adapter = PrismaticStorage.Adapters.Ecto.new(repo: MyApp.Repo, table_name: "my_storage")
      adapter.config.table_name
      "my_storage"
  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    repo = Keyword.fetch!(opts, :repo)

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
      error in [
        Ecto.QueryError,
        Ecto.Query.CastError,
        DBConnection.ConnectionError,
        Postgrex.Error
      ] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a value with the given key.
  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{repo: repo, config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_value = serialize_value(value, config.serializer)

    try do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      table = storage_schema(config)

      # Use raw SQL INSERT with ON CONFLICT for upsert behavior
      query = """
      INSERT INTO #{table} (key, value, inserted_at, updated_at)
      VALUES ($1, $2, $3, $4)
      ON CONFLICT (key)
      DO UPDATE SET value = $2, updated_at = $4
      """

      case repo.query(query, [key, serialized_value, now, now], timeout: timeout) do
        {:ok, _} ->
          update_metrics(adapter, :operation)
          :ok

        {:error, error} ->
          update_metrics(adapter, :error)
          {:error, error}
      end
    rescue
      error in [Postgrex.Error, DBConnection.ConnectionError, DBConnection.EncodeError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a value by its key.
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
      error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to database constraints.
  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 255,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.
  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key) when is_atom(key), do: key |> inspect() |> String.downcase()
  def normalize_key(key), do: key |> to_string() |> String.downcase()

  @doc """
  Generates a unique key for storage using UUID v4.
  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

    <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
    |> uuid_to_string()
  end

  @doc """
  Executes a query against the database (trait compliance - arity 2).
  """
  @spec query(t(), term()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{} = adapter, query_spec) do
    query(adapter, query_spec, [])
  end

  @doc """
  Executes a query against the database with options.
  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{repo: repo, config: config} = adapter, :all, opts) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    limit = Keyword.get(opts, :limit, 1000)

    try do
      query =
        from(s in storage_schema(config),
          select: {s.key, s.value},
          limit: ^limit
        )

      raw_results = repo.all(query, timeout: timeout)

      results =
        Enum.map(raw_results, fn {key, serialized_value} ->
          {key, deserialize_value(serialized_value, config.serializer)}
        end)

      update_metrics(adapter, :query)
      {:ok, results}
    rescue
      error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(_adapter, _query_spec, _opts), do: {:error, :unsupported_query}

  @doc """
  Counts entries matching the given filter.
  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{repo: repo, config: config} = adapter, :all) do
    query = from(s in storage_schema(config), select: count())
    count = repo.one!(query)

    update_metrics(adapter, :query)
    {:ok, count}
  rescue
    error in [
      Ecto.NoResultsError,
      Ecto.MultipleResultsError,
      Ecto.QueryError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      update_metrics(adapter, :error)
      {:error, error}
  end

  @doc """
  Creates a stream for reading data from the database.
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
  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{repo: repo, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        entries =
          Enum.map(batch, fn {key, value} ->
            %{
              key: key,
              value: serialize_value(value, config.serializer),
              inserted_at: now,
              updated_at: now
            }
          end)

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
      error in [Postgrex.Error, DBConnection.ConnectionError, DBConnection.EncodeError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Executes a function within a database transaction.
  """
  @spec transaction(t(), function(), opts()) :: {:ok, term()} | {:error, term()}
  def transaction(%__MODULE__{repo: repo} = adapter, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      result = repo.transaction(fun, timeout: timeout)
      update_metrics(adapter, :transaction)
      result
      # ZERO:BARE_RESCUE_OK - fun is an arbitrary caller-supplied function passed
      # straight into Repo.transaction/2; its exception surface cannot be
      # enumerated in advance, so this is a deliberate catch-all boundary.
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.
  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics}), do: metrics

  @doc """
  Performs a health check on the Ecto adapter.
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
    case repo.query("SELECT 1", [], timeout: 5_000) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, {:connection_failed, reason}}
    end
  rescue
    exception in [Postgrex.Error, DBConnection.ConnectionError] ->
      {:error, {:connection_exception, Exception.message(exception)}}
  end

  defp check_query_execution(repo) do
    case repo.query("SELECT NOW()", [], timeout: 5_000) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, {:query_failed, reason}}
    end
  rescue
    exception in [Postgrex.Error, DBConnection.ConnectionError] ->
      {:error, {:query_exception, Exception.message(exception)}}
  end

  defp check_write_read_operations(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    # Use only string/integer values to avoid atom serialization issues
    test_value = %{check: "health", value: 42}

    try do
      case put(adapter, test_key, test_value, timeout: 5_000) do
        :ok ->
          case get(adapter, test_key, timeout: 5_000) do
            {:ok, retrieved_value} ->
              delete(adapter, test_key, timeout: 5_000)

              # Check if the retrieved value matches what we stored
              # Map keys will be atoms due to Jason.decode with keys: :atoms!
              if retrieved_value == test_value do
                :ok
              else
                {:error, :data_mismatch}
              end

            {:error, reason} ->
              {:error, {:read_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end

      # Top-level health-check safety net; put/get/delete already convert
      # known Ecto/DB exceptions to {:error, _} tuples, so anything still
      # escaping here is by definition unanticipated and the health check
      # must report it rather than crash the caller.
      # ZERO:BARE_RESCUE_OK - see rationale above
    rescue
      exception -> {:error, {:operation_exception, Exception.message(exception)}}
    end
  end

  defp generate_adapter_id, do: "ecto_#{System.unique_integer([:positive])}"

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

  defp serialize_value(value, serializer) do
    case serializer.encode(value) do
      {:ok, json} -> json
      json when is_binary(json) -> json
      _error -> raise "Failed to serialize value"
    end
  end

  defp deserialize_value(serialized_value, serializer) do
    case serializer.decode(serialized_value, keys: :atoms!) do
      {:ok, value} -> value
      {:error, _reason} -> serialized_value
      value -> value
    end
  end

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
end
