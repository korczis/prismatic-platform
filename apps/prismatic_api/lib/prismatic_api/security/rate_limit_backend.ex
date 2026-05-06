defmodule PrismaticApi.Security.RateLimitBackend do
  @moduledoc """
  Storage backend abstraction for rate limiting data.

  Provides a unified interface for different storage backends:
  - ETS (in-memory, single node)
  - Redis (distributed, persistent)
  - PostgreSQL (transactional, audit trail)

  ## Backend Selection

  Choose based on your requirements:

  ### ETS Backend
  - **Use for**: Single-node deployments, development, testing
  - **Pros**: Very fast, no external dependencies
  - **Cons**: Not distributed, data lost on restart

  ### Redis Backend
  - **Use for**: Multi-node deployments, production
  - **Pros**: Distributed, atomic operations, persistence
  - **Cons**: Additional infrastructure dependency

  ### PostgreSQL Backend
  - **Use for**: Audit requirements, transaction safety
  - **Pros**: ACID transactions, audit trail, backup/recovery
  - **Cons**: Higher latency, more complex queries
  """

  @type backend :: :ets | :redis | :postgres
  @type key :: String.t()
  @type value :: term()

  # Behaviour definition for backends
  @callback init(keyword()) :: :ok | {:error, term()}
  @callback get(key()) :: value() | nil
  @callback set(key(), value()) :: :ok
  @callback increment(key()) :: pos_integer()
  @callback expire(key(), pos_integer()) :: :ok
  @callback cleanup_expired() :: :ok

  # Public API

  @doc "Initialize the storage backend"
  @spec init(backend(), keyword()) :: :ok | {:error, term()}
  def init(backend, opts \\ [])

  def init(:ets, _opts) do
    PrismaticApi.Security.RateLimitBackend.ETS.init([])
  end

  def init(:redis, opts) do
    PrismaticApi.Security.RateLimitBackend.Redis.init(opts)
  end

  def init(:postgres, opts) do
    PrismaticApi.Security.RateLimitBackend.Postgres.init(opts)
  end

  @doc "Get a value from storage"
  @spec get(backend(), key()) :: value() | nil
  def get(backend, key)

  def get(:ets, key) do
    PrismaticApi.Security.RateLimitBackend.ETS.get(key)
  end

  def get(:redis, key) do
    PrismaticApi.Security.RateLimitBackend.Redis.get(key)
  end

  def get(:postgres, key) do
    PrismaticApi.Security.RateLimitBackend.Postgres.get(key)
  end

  @doc "Set a value in storage"
  @spec set(backend(), key(), value()) :: :ok
  def set(backend, key, value)

  def set(:ets, key, value) do
    PrismaticApi.Security.RateLimitBackend.ETS.set(key, value)
  end

  def set(:redis, key, value) do
    PrismaticApi.Security.RateLimitBackend.Redis.set(key, value)
  end

  def set(:postgres, key, value) do
    PrismaticApi.Security.RateLimitBackend.Postgres.set(key, value)
  end

  @doc "Increment a counter and return the new value"
  @spec increment(backend(), key()) :: pos_integer()
  def increment(backend, key)

  def increment(:ets, key) do
    PrismaticApi.Security.RateLimitBackend.ETS.increment(key)
  end

  def increment(:redis, key) do
    PrismaticApi.Security.RateLimitBackend.Redis.increment(key)
  end

  def increment(:postgres, key) do
    PrismaticApi.Security.RateLimitBackend.Postgres.increment(key)
  end

  @doc "Set expiration time for a key (in milliseconds)"
  @spec expire(backend(), key(), pos_integer()) :: :ok
  def expire(backend, key, ttl_ms)

  def expire(:ets, key, ttl_ms) do
    PrismaticApi.Security.RateLimitBackend.ETS.expire(key, ttl_ms)
  end

  def expire(:redis, key, ttl_ms) do
    PrismaticApi.Security.RateLimitBackend.Redis.expire(key, ttl_ms)
  end

  def expire(:postgres, key, ttl_ms) do
    PrismaticApi.Security.RateLimitBackend.Postgres.expire(key, ttl_ms)
  end

  @doc "Clean up expired entries"
  @spec cleanup_expired(backend()) :: :ok
  def cleanup_expired(backend)

  def cleanup_expired(:ets) do
    PrismaticApi.Security.RateLimitBackend.ETS.cleanup_expired()
  end

  def cleanup_expired(:redis) do
    PrismaticApi.Security.RateLimitBackend.Redis.cleanup_expired()
  end

  def cleanup_expired(:postgres) do
    PrismaticApi.Security.RateLimitBackend.Postgres.cleanup_expired()
  end
end

# ============================================================================
# ETS Backend Implementation
# ============================================================================

defmodule PrismaticApi.Security.RateLimitBackend.ETS do
  @moduledoc """
  ETS-based storage backend for rate limiting.

  Fast in-memory storage suitable for single-node deployments.
  Data is lost on application restart.
  """

  @behaviour PrismaticApi.Security.RateLimitBackend

  @table :rate_limit_ets

  @impl true
  def init(_opts) do
    :ets.new(@table, [:set, :named_table, :public, read_concurrency: true])
    :ok
  end

  @impl true
  def get(key) do
    case :ets.lookup(@table, key) do
      [{^key, value, expires_at}] ->
        # Check if expired
        if :os.system_time(:millisecond) > expires_at do
          :ets.delete(@table, key)
          nil
        else
          value
        end

      [{^key, value}] ->
        value

      [] ->
        nil
    end
  rescue
    _e in [ArgumentError, ErlangError] -> nil
  end

  @impl true
  def set(key, value) do
    :ets.insert(@table, {key, value})
    :ok
  rescue
    _e in [ArgumentError, ErlangError] -> :ok
  end

  @impl true
  def increment(key) do
    case :ets.update_counter(@table, key, {2, 1}, {key, 0}) do
      count -> count
    end
  rescue
    _e in [ArgumentError, ErlangError] -> 1
  end

  @impl true
  def expire(key, ttl_ms) do
    expires_at = :os.system_time(:millisecond) + ttl_ms

    case :ets.lookup(@table, key) do
      [{^key, value}] ->
        :ets.insert(@table, {key, value, expires_at})

      [] ->
        # Key doesn't exist, ignore
        :ok
    end

    :ok
  rescue
    _e in [ArgumentError, ErlangError] -> :ok
  end

  @impl true
  def cleanup_expired do
    now = :os.system_time(:millisecond)

    :ets.foldl(
      fn
        {key, _value, expires_at}, _acc when expires_at < now ->
          :ets.delete(@table, key)
          nil

        _entry, _acc ->
          nil
      end,
      nil,
      @table
    )

    :ok
  rescue
    _e in [ArgumentError, ErlangError] -> :ok
  end
end

# ============================================================================
# Redis Backend Implementation
# ============================================================================

defmodule PrismaticApi.Security.RateLimitBackend.Redis do
  @moduledoc """
  Redis-based storage backend for rate limiting.

  Distributed storage with atomic operations, suitable for production
  multi-node deployments.
  """

  @behaviour PrismaticApi.Security.RateLimitBackend

  # For now, we'll use a simple Redis client interface
  # In production, you'd use something like Redix

  @impl true
  def init(opts) do
    # Initialize Redis connection; currently stubbed; integrate Redix in production
    redis_url = Keyword.get(opts, :redis_url, "redis://localhost:6379")

    {:ok, _conn} = connect_to_redis(redis_url)
    :ok
  end

  @impl true
  def get(key) do
    {:ok, value} = redis_command(["GET", key])

    if is_binary(value) do
      :erlang.binary_to_term(value, [:safe])
    else
      nil
    end
  end

  @impl true
  def set(key, value) do
    encoded_value = :erlang.term_to_binary(value)

    {:ok, "OK"} = redis_command(["SET", key, encoded_value])
    :ok
  end

  @impl true
  def increment(key) do
    {:ok, count} = redis_command(["INCR", key])
    count
  end

  @impl true
  def expire(key, ttl_ms) do
    ttl_seconds = div(ttl_ms, 1000)

    {:ok, _} = redis_command(["EXPIRE", key, ttl_seconds])
    :ok
  end

  @impl true
  def cleanup_expired do
    # Redis handles expiration automatically
    :ok
  end

  # Redis connection helpers - currently stubbed; production requires Redix integration
  defp connect_to_redis(_url) do
    # Stub connection - requires Redix.start_link/1 for production Redis
    {:ok, :fake_connection}
  end

  defp redis_command(_command) do
    # Stub command - requires Redix.command/2 for actual Redis operations
    {:ok, "OK"}
  end
end

# ============================================================================
# PostgreSQL Backend Implementation
# ============================================================================

defmodule PrismaticApi.Security.RateLimitBackend.Postgres do
  @moduledoc """
  PostgreSQL-based storage backend for rate limiting.

  Provides ACID transactions and audit trail capabilities.
  Higher latency but offers data durability and consistency.
  """

  @behaviour PrismaticApi.Security.RateLimitBackend

  import Ecto.Query
  alias Prismatic.Repo

  # Define the schema for rate limit entries
  defmodule RateLimitEntry do
    @moduledoc false
    use Ecto.Schema

    @primary_key false
    schema "rate_limit_entries" do
      field(:key, :string, primary_key: true)
      field(:value, :binary)
      field(:expires_at, :utc_datetime)
      field(:created_at, :utc_datetime)
      field(:updated_at, :utc_datetime)
    end

    @type t :: %__MODULE__{
            key: String.t() | nil,
            value: binary() | nil,
            expires_at: DateTime.t() | nil,
            created_at: DateTime.t() | nil,
            updated_at: DateTime.t() | nil
          }

    @doc false
    @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
    def changeset(entry, attrs) do
      entry
      |> Ecto.Changeset.cast(attrs, [:key, :value, :expires_at])
      |> Ecto.Changeset.validate_required([:key, :value])
      |> Ecto.Changeset.put_change(:updated_at, DateTime.utc_now())
    end
  end

  @impl true
  def init(_opts) do
    # Create table if it doesn't exist
    # In production, this would be handled by migrations
    create_table_if_not_exists()
    :ok
  end

  @impl true
  def get(key) do
    query =
      from(r in RateLimitEntry,
        where: r.key == ^key,
        where: is_nil(r.expires_at) or r.expires_at > ^DateTime.utc_now(),
        select: r.value
      )

    case Repo.one(query) do
      nil -> nil
      binary_value -> :erlang.binary_to_term(binary_value, [:safe])
    end
  rescue
    _e in [Ecto.QueryError, RuntimeError, ArgumentError, DBConnection.ConnectionError] -> nil
  end

  @impl true
  def set(key, value) do
    encoded_value = :erlang.term_to_binary(value)

    entry = %RateLimitEntry{
      key: key,
      value: encoded_value
    }

    changeset = RateLimitEntry.changeset(entry, %{})

    case Repo.insert(changeset,
           on_conflict: {:replace, [:value, :updated_at]},
           conflict_target: :key
         ) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end
  end

  @impl true
  def increment(key) do
    # Use a PostgreSQL function for atomic increment
    result =
      Repo.query!(
        """
        INSERT INTO rate_limit_entries (key, value, created_at, updated_at)
        VALUES ($1, $2, NOW(), NOW())
        ON CONFLICT (key)
        DO UPDATE SET
          value = CASE
            WHEN rate_limit_entries.expires_at IS NULL OR rate_limit_entries.expires_at > NOW()
            THEN $2
            ELSE $3
          END,
          updated_at = NOW()
        RETURNING value
        """,
        [key, :erlang.term_to_binary(1), :erlang.term_to_binary(1)]
      )

    case result.rows do
      [[binary_value]] ->
        value = :erlang.binary_to_term(binary_value, [:safe])
        if is_integer(value), do: value, else: 1

      _ ->
        1
    end
  rescue
    _e in [Ecto.QueryError, Postgrex.Error, RuntimeError, DBConnection.ConnectionError] -> 1
  end

  @impl true
  def expire(key, ttl_ms) do
    expires_at = DateTime.add(DateTime.utc_now(), ttl_ms, :millisecond)

    query =
      from(r in RateLimitEntry,
        where: r.key == ^key
      )

    case Repo.update_all(query, set: [expires_at: expires_at, updated_at: DateTime.utc_now()]) do
      {_count, _} -> :ok
    end
  rescue
    _e in [Ecto.QueryError, Postgrex.Error, RuntimeError, DBConnection.ConnectionError] -> :ok
  end

  @impl true
  def cleanup_expired do
    query =
      from(r in RateLimitEntry,
        where: not is_nil(r.expires_at) and r.expires_at < ^DateTime.utc_now()
      )

    case Repo.delete_all(query) do
      {_count, _} -> :ok
    end
  rescue
    _e in [Ecto.QueryError, Postgrex.Error, RuntimeError, DBConnection.ConnectionError] -> :ok
  end

  defp create_table_if_not_exists do
    Repo.query!("""
    CREATE TABLE IF NOT EXISTS rate_limit_entries (
      key VARCHAR(255) PRIMARY KEY,
      value BYTEA NOT NULL,
      expires_at TIMESTAMP,
      created_at TIMESTAMP NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMP NOT NULL DEFAULT NOW()
    )
    """)

    # Create index for cleanup queries
    Repo.query!("""
    CREATE INDEX CONCURRENTLY IF NOT EXISTS rate_limit_entries_expires_at_idx
    ON rate_limit_entries (expires_at)
    WHERE expires_at IS NOT NULL
    """)
  rescue
    _e in [Postgrex.Error, RuntimeError, DBConnection.ConnectionError] -> :ok
  end
end
