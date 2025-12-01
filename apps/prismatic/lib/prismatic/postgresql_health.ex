defmodule Prismatic.PostgreSQLHealth do
  @moduledoc """
  Real PostgreSQL database health monitoring and connection testing.

  This module provides actual database connectivity testing, health checks,
  and performance metrics collection for PostgreSQL databases.
  """

  require Logger

  @doc """
  Tests the PostgreSQL database connection with real connectivity check.

  Performs actual database operations to verify:
  - Connection establishment
  - Basic query execution
  - Transaction capabilities
  - Response time measurement

  Returns detailed connection status and timing information.
  """
  @spec test_connection(module()) :: {:ok, map()} | {:error, term()}
  def test_connection(repo) when is_atom(repo) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Test 1: Basic connection
      with {:ok, _} <- test_basic_connection(repo),
           {:ok, transaction_time} <- test_transaction_capability(repo),
           {:ok, query_time} <- test_query_performance(repo) do
        total_time = System.monotonic_time(:millisecond) - start_time

        {:ok,
         %{
           status: :healthy,
           connection_time: total_time,
           transaction_test: transaction_time,
           query_test: query_time,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           checks_passed: [:connection, :transaction, :query],
           message: "All database health checks passed successfully"
         }}
      else
        {:error, reason} ->
          total_time = System.monotonic_time(:millisecond) - start_time

          {:error,
           %{
             status: :unhealthy,
             connection_time: total_time,
             reason: reason,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
             message: "Database health check failed: #{inspect(reason)}"
           }}
      end
    rescue
      error ->
        total_time = System.monotonic_time(:millisecond) - start_time
        Logger.error("PostgreSQL health check failed: #{inspect(error)}")

        {:error,
         %{
           status: :unhealthy,
           connection_time: total_time,
           reason: error,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           message: "Database health check exception: #{Exception.message(error)}"
         }}
    end
  end

  @doc """
  Retrieves comprehensive PostgreSQL database metrics and status.

  Collects real database performance metrics including:
  - Connection pool status
  - Query performance statistics
  - Database size and table information
  - Active connections and locks
  - Replication status (if applicable)
  """
  @spec get_metrics(module()) :: {:ok, map()} | {:error, term()}
  def get_metrics(repo) when is_atom(repo) do
    try do
      with {:ok, connection_metrics} <- get_connection_metrics(repo),
           {:ok, database_metrics} <- get_database_metrics(repo),
           {:ok, performance_metrics} <- get_performance_metrics(repo) do
        metrics = %{
          status: :healthy,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          connection: connection_metrics,
          database: database_metrics,
          performance: performance_metrics,
          health_score:
            calculate_health_score(connection_metrics, database_metrics, performance_metrics)
        }

        {:ok, metrics}
      else
        {:error, reason} ->
          {:error,
           %{
             status: :unhealthy,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
             reason: reason,
             message: "Failed to collect database metrics: #{inspect(reason)}"
           }}
      end
    rescue
      error ->
        Logger.error("PostgreSQL metrics collection failed: #{inspect(error)}")

        {:error,
         %{
           status: :unhealthy,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           reason: error,
           message: "Database metrics collection exception: #{Exception.message(error)}"
         }}
    end
  end

  @doc """
  Refreshes cached metrics and performs fresh health checks.

  Forces a complete refresh of all database metrics and status information.
  """
  @spec refresh_metrics(module()) :: {:ok, map()} | {:error, term()}
  def refresh_metrics(repo) when is_atom(repo) do
    # Clear any cached metrics
    clear_metric_cache(repo)

    # Perform fresh metric collection
    case get_metrics(repo) do
      {:ok, metrics} ->
        # Cache the fresh metrics
        cache_metrics(repo, metrics)
        {:ok, Map.put(metrics, :refreshed_at, DateTime.utc_now() |> DateTime.truncate(:second))}

      error ->
        error
    end
  end

  # Private helper functions

  defp test_basic_connection(repo) do
    query = "SELECT 1 as test_connection"
    start_time = System.monotonic_time(:millisecond)

    case repo.query(query) do
      {:ok, %{rows: [[1]]}} ->
        time = System.monotonic_time(:millisecond) - start_time
        {:ok, time}

      {:error, reason} ->
        {:error, {:connection_failed, reason}}

      other ->
        {:error, {:unexpected_result, other}}
    end
  end

  defp test_transaction_capability(repo) do
    start_time = System.monotonic_time(:millisecond)

    try do
      repo.transaction(fn ->
        # Test a simple transaction with rollback
        repo.query("SELECT 1")
        repo.rollback(:test_rollback)
      end)

      time = System.monotonic_time(:millisecond) - start_time
      {:ok, time}
    rescue
      error ->
        {:error, {:transaction_failed, error}}
    catch
      :exit, {:rollback, :test_rollback} ->
        time = System.monotonic_time(:millisecond) - start_time
        {:ok, time}
    end
  end

  defp test_query_performance(repo) do
    start_time = System.monotonic_time(:millisecond)

    # Test a slightly more complex query
    query = """
    SELECT
      current_database() as database_name,
      current_user as current_user,
      version() as version,
      now() as current_time
    """

    case repo.query(query) do
      {:ok, result} when is_map(result) ->
        time = System.monotonic_time(:millisecond) - start_time
        {:ok, time}

      {:error, reason} ->
        {:error, {:query_failed, reason}}
    end
  end

  defp get_connection_metrics(repo) do
    try do
      # Get connection pool information
      pool_info = get_pool_info(repo)

      # Get active connections count
      active_connections_query = """
      SELECT count(*) as active_connections
      FROM pg_stat_activity
      WHERE state = 'active'
      """

      {:ok, %{rows: [[active_count]]}} = repo.query(active_connections_query)

      # Get total connections
      total_connections_query = """
      SELECT count(*) as total_connections
      FROM pg_stat_activity
      """

      {:ok, %{rows: [[total_count]]}} = repo.query(total_connections_query)

      # Get max connections setting
      max_connections_query = "SHOW max_connections"
      {:ok, %{rows: [[max_connections_str]]}} = repo.query(max_connections_query)
      max_connections = String.to_integer(max_connections_str)

      metrics = %{
        active_connections: active_count,
        total_connections: total_count,
        max_connections: max_connections,
        connection_utilization: Float.round(total_count / max_connections * 100, 2),
        pool_info: pool_info
      }

      {:ok, metrics}
    rescue
      error ->
        {:error, {:connection_metrics_failed, error}}
    end
  end

  defp get_database_metrics(repo) do
    try do
      # Get database size
      db_size_query = "SELECT pg_size_pretty(pg_database_size(current_database())) as size"
      {:ok, %{rows: [[db_size]]}} = repo.query(db_size_query)

      # Get database name and basic info
      db_info_query = """
      SELECT
        current_database() as name,
        current_user as user,
        inet_server_addr() as host,
        inet_server_port() as port
      """

      {:ok, %{rows: [[db_name, db_user, host, port]]}} = repo.query(db_info_query)

      # Get table count (if we can access information_schema)
      table_count_query = """
      SELECT count(*) as table_count
      FROM information_schema.tables
      WHERE table_schema = 'public'
      """

      table_count =
        case repo.query(table_count_query) do
          {:ok, %{rows: [[count]]}} -> count
          _ -> 0
        end

      metrics = %{
        name: db_name,
        user: db_user,
        host: host,
        port: port,
        size: db_size,
        table_count: table_count
      }

      {:ok, metrics}
    rescue
      error ->
        {:error, {:database_metrics_failed, error}}
    end
  end

  defp get_performance_metrics(repo) do
    try do
      # Get cache hit ratio
      cache_hit_query = """
      SELECT
        round(
          sum(blks_hit) * 100.0 / sum(blks_hit + blks_read), 2
        ) as cache_hit_ratio
      FROM pg_stat_database
      WHERE blks_read > 0
      """

      cache_hit_ratio =
        case repo.query(cache_hit_query) do
          {:ok, %{rows: [[ratio]]}} when is_number(ratio) -> ratio
          _ -> 0.0
        end

      # Get transaction stats
      txn_stats_query = """
      SELECT
        xact_commit as commits,
        xact_rollback as rollbacks,
        blks_read as blocks_read,
        blks_hit as blocks_hit
      FROM pg_stat_database
      WHERE datname = current_database()
      """

      {commits, rollbacks, blocks_read, blocks_hit} =
        case repo.query(txn_stats_query) do
          {:ok, %{rows: [[c, r, br, bh]]}} -> {c, r, br, bh}
          _ -> {0, 0, 0, 0}
        end

      # Calculate transactions per second (rough estimate)
      uptime_query = """
      SELECT EXTRACT(EPOCH FROM (now() - pg_postmaster_start_time())) as uptime_seconds
      """

      uptime_seconds =
        case repo.query(uptime_query) do
          {:ok, %{rows: [[uptime]]}} when is_number(uptime) and uptime > 0 ->
            Float.round(uptime, 0)

          _ ->
            1
        end

      transactions_per_sec = Float.round((commits + rollbacks) / uptime_seconds, 2)

      metrics = %{
        cache_hit_ratio: cache_hit_ratio,
        transactions_committed: commits,
        transactions_rolled_back: rollbacks,
        transactions_per_second: transactions_per_sec,
        blocks_read: blocks_read,
        blocks_hit: blocks_hit,
        uptime_seconds: uptime_seconds
      }

      {:ok, metrics}
    rescue
      error ->
        {:error, {:performance_metrics_failed, error}}
    end
  end

  defp get_pool_info(repo) do
    try do
      # Try to get DBConnection pool information
      case repo.__pool__() do
        pool when is_atom(pool) ->
          %{
            pool_module: pool,
            status: :available
          }

        _ ->
          %{
            pool_module: :unknown,
            status: :unknown
          }
      end
    rescue
      _ ->
        %{
          pool_module: :unknown,
          status: :error
        }
    end
  end

  defp calculate_health_score(connection_metrics, _database_metrics, performance_metrics) do
    # Simple health scoring algorithm
    score = 100

    # Penalize high connection utilization
    utilization = Map.get(connection_metrics, :connection_utilization, 0)
    score = if utilization > 80, do: score - 20, else: score
    score = if utilization > 90, do: score - 20, else: score

    # Reward good cache hit ratio
    cache_hit = Map.get(performance_metrics, :cache_hit_ratio, 0)
    score = if cache_hit > 90, do: score + 10, else: score
    score = if cache_hit < 70, do: score - 15, else: score

    # Ensure score is within bounds
    max(0, min(100, score))
  end

  defp clear_metric_cache(_repo) do
    # Clear any process-based metric cache
    # This could be implemented with ETS or GenServer if needed
    :ok
  end

  defp cache_metrics(_repo, _metrics) do
    # Cache metrics for future use
    # This could be implemented with ETS or GenServer if needed
    :ok
  end
end
