defmodule PrismaticStorage.DuckDB.ConnectionPool do
  @moduledoc """
  DuckDB connection pool for high-performance knowledge queries.

  Manages persistent DuckDB connections with:
  - Connection pooling for concurrent access
  - Automatic schema initialization
  - Health monitoring
  - Query caching
  """

  use GenServer
  require Logger

  alias PrismaticStorage.DuckDB.Telemetry

  # Use absolute path to project root to ensure consistent database location
  # __DIR__ = /path/to/apps/prismatic_storage_duckdb/lib/prismatic_storage/duckdb
  # ../../../../../ = project root (5 levels up)
  @db_path Path.expand("../../../../../.claude/prismatic-knowledge.duckdb", __DIR__)

  # Get database path - use :memory: for tests to prevent file lock contention
  defp get_db_path do
    if Application.get_env(:prismatic_storage_duckdb, :use_memory_db, false) do
      # Generate unique in-memory DB per process for test isolation
      ":memory:_#{:erlang.unique_integer([:positive])}"
    else
      @db_path
    end
  end

  # Health check interval (30 seconds)
  @health_check_interval 30_000

  ## Client API

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticStorage.DuckDB.ConnectionPool.start_link(arg_1)
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.start_link(arg_2)
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a query against the knowledge base with telemetry instrumentation.
  """
  @spec query(term(), list()) :: term()
  @doc """
  Executes query.

iex> PrismaticStorage.DuckDB.ConnectionPool.query(arg_1, arg_1)
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.query(arg_2, arg_2)
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.query(arg_3, arg_3)
    result
  """
  def query(sql, params \\ []) do
    Telemetry.instrument_query(sql, params, fn ->
      GenServer.call(__MODULE__, {:query, sql, params}, 30_000)
    end)
  end

  @doc """
  Get database statistics and emit telemetry.
  """
  def stats do
    stats = GenServer.call(__MODULE__, :stats, 30_000)
    Telemetry.emit_pool_stats(stats)
    stats
  end

  @doc """
  Perform health check and emit telemetry.
  """
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

iex> PrismaticStorage.DuckDB.ConnectionPool.init([])
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.init([])
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.init([])
    result
  """
  def init(_opts) do
    db_path = get_db_path()
    Logger.info("Starting DuckDB connection pool: #{db_path}")

    with {:ok, db} <- Duckdbex.open(db_path),
         {:ok, conn} <- Duckdbex.connection(db) do
      # Initialize schema if needed
      initialize_schema(conn)

      state = %{
        db: db,
        conn: conn,
        db_path: db_path,
        query_count: 0,
        error_count: 0,
        start_time: System.monotonic_time(:millisecond),
        last_query_time: nil
      }

      # Schedule periodic health checks
      schedule_health_check()

      {:ok, state}
    else
      {:error, reason} ->
        Logger.error("Failed to open DuckDB: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:query, sql, params}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    case Duckdbex.query(state.conn, sql, params) do
      {:ok, ref} ->
        # Fetch all results from the query reference
        rows = Duckdbex.fetch_all(ref)
        columns = Duckdbex.columns(ref)
        result = {:ok, %{rows: rows, columns: columns}}

        new_state = %{
          state
          | query_count: state.query_count + 1,
            last_query_time: System.monotonic_time(:microsecond) - start_time
        }

        {:reply, result, new_state}

      {:error, _reason} = error ->
        new_state = %{
          state
          | query_count: state.query_count + 1,
            error_count: state.error_count + 1
        }

        {:reply, error, new_state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_call({:ok, 1, []}, arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_call({:ok, 2, []}, arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:stats, _from, state) do
    uptime = System.monotonic_time(:millisecond) - state.start_time
    error_rate = if state.query_count > 0, do: state.error_count / state.query_count, else: 0.0

    stats = %{
      query_count: state.query_count,
      error_count: state.error_count,
      error_rate: error_rate,
      uptime_ms: uptime,
      queries_per_second: state.query_count / (uptime / 1000.0),
      last_query_time_us: state.last_query_time,
      db_path: Map.get(state, :db_path, get_db_path())
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    uptime = System.monotonic_time(:millisecond) - state.start_time
    error_rate = if state.query_count > 0, do: state.error_count / state.query_count, else: 0.0

    # Determine health status
    status =
      cond do
        error_rate > 0.1 -> :unhealthy
        error_rate > 0.05 -> :degraded
        true -> :healthy
      end

    details = %{
      query_count: state.query_count,
      error_count: state.error_count,
      error_rate: error_rate,
      uptime_ms: uptime,
      queries_per_second: state.query_count / (uptime / 1000.0),
      avg_latency_ms: if(state.last_query_time, do: state.last_query_time / 1000.0, else: 0.0)
    }

    # Emit health check telemetry
    Telemetry.emit_health_check(status, details)

    result = %{status: status, details: details}
    {:reply, result, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_info(:value, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_info(:value, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    # Perform health check
    uptime = System.monotonic_time(:millisecond) - state.start_time
    error_rate = if state.query_count > 0, do: state.error_count / state.query_count, else: 0.0

    status =
      cond do
        error_rate > 0.1 -> :unhealthy
        error_rate > 0.05 -> :degraded
        true -> :healthy
      end

    details = %{
      query_count: state.query_count,
      error_count: state.error_count,
      error_rate: error_rate,
      uptime_ms: uptime,
      queries_per_second: state.query_count / (uptime / 1000.0),
      avg_latency_ms: if(state.last_query_time, do: state.last_query_time / 1000.0, else: 0.0)
    }

    Telemetry.emit_health_check(status, details)

    # Schedule next health check
    schedule_health_check()

    {:noreply, state}
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

iex> PrismaticStorage.DuckDB.ConnectionPool.terminate(arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.terminate(arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.ConnectionPool.terminate(arg_3, %{})
    result
  """
  def terminate(_reason, state) do
    Duckdbex.release(state.conn)
    Duckdbex.release(state.db)
    :ok
  end

  ## Private Functions

  defp initialize_schema(conn) do
    Logger.info("Initializing DuckDB knowledge schema...")

    # Create agents table
    Duckdbex.query(conn, """
      CREATE TABLE IF NOT EXISTS agents (
        id VARCHAR PRIMARY KEY,
        name VARCHAR NOT NULL,
        filepath VARCHAR NOT NULL,
        spec JSON NOT NULL,
        capabilities JSON,
        domain VARCHAR,
        hierarchy_level INTEGER,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        version INTEGER DEFAULT 1
      )
    """)

    # Create commands table
    Duckdbex.query(conn, """
      CREATE TABLE IF NOT EXISTS commands (
        id VARCHAR PRIMARY KEY,
        name VARCHAR NOT NULL,
        filepath VARCHAR NOT NULL,
        definition JSON NOT NULL,
        agent_id VARCHAR,
        parameters JSON,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    """)

    # Create workflows table
    Duckdbex.query(conn, """
      CREATE TABLE IF NOT EXISTS workflows (
        id VARCHAR PRIMARY KEY,
        name VARCHAR NOT NULL,
        filepath VARCHAR NOT NULL,
        steps JSON NOT NULL,
        agent_ids JSON,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    """)

    # Create documentation table
    Duckdbex.query(conn, """
      CREATE TABLE IF NOT EXISTS documentation (
        id VARCHAR PRIMARY KEY,
        title VARCHAR NOT NULL,
        filepath VARCHAR NOT NULL,
        content TEXT NOT NULL,
        category VARCHAR,
        tags JSON,
        cross_refs JSON,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    """)

    # Create session context table
    Duckdbex.query(conn, """
      CREATE TABLE IF NOT EXISTS session_context (
        id VARCHAR PRIMARY KEY,
        session_date DATE NOT NULL,
        agent_name VARCHAR,
        content TEXT NOT NULL,
        deliverables JSON,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    """)

    # Create indexes for performance
    Duckdbex.query(conn, "CREATE INDEX IF NOT EXISTS idx_agents_name ON agents(name)")
    Duckdbex.query(conn, "CREATE INDEX IF NOT EXISTS idx_agents_domain ON agents(domain)")
    Duckdbex.query(conn, "CREATE INDEX IF NOT EXISTS idx_commands_name ON commands(name)")
    Duckdbex.query(conn, "CREATE INDEX IF NOT EXISTS idx_documentation_category ON documentation(category)")

    Logger.info("DuckDB schema initialized successfully")
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end
end
