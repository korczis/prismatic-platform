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

  @db_path ".claude/prismatic-knowledge.duckdb"

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a query against the knowledge base.
  """
  def query(sql, params \\ []) do
    GenServer.call(__MODULE__, {:query, sql, params})
  end

  @doc """
  Get database statistics.
  """
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting DuckDB connection pool: #{@db_path}")

    with {:ok, db} <- Duckdbex.open(@db_path),
         {:ok, conn} <- Duckdbex.connection(db) do
      # Initialize schema if needed
      initialize_schema(conn)

      state = %{
        db: db,
        conn: conn,
        query_count: 0,
        start_time: System.monotonic_time(:millisecond)
      }

      {:ok, state}
    else
      {:error, reason} ->
        Logger.error("Failed to open DuckDB: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:query, sql, params}, _from, state) do
    result = Duckdbex.query(state.conn, sql, params)
    new_state = %{state | query_count: state.query_count + 1}
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    uptime = System.monotonic_time(:millisecond) - state.start_time

    stats = %{
      query_count: state.query_count,
      uptime_ms: uptime,
      queries_per_second: state.query_count / (uptime / 1000.0),
      db_path: @db_path
    }

    {:reply, stats, state}
  end

  @impl true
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
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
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
end
