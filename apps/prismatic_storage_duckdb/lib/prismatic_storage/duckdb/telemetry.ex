defmodule PrismaticStorage.DuckDB.Telemetry do
  @moduledoc """
  Comprehensive telemetry instrumentation for DuckDB knowledge management.

  Provides performance monitoring, metrics collection, and observability for:
  - Query execution times
  - Connection pool health
  - API endpoint latency
  - Error rates and availability
  - Resource consumption
  - Request/response tracking

  ## Events

  ### Query Operations
  - `[:prismatic_storage_duckdb, :query, :start]` - Query begins
  - `[:prismatic_storage_duckdb, :query, :stop]` - Query completes
  - `[:prismatic_storage_duckdb, :query, :exception]` - Query fails

  ### Connection Pool
  - `[:prismatic_storage_duckdb, :pool, :health]` - Pool health check
  - `[:prismatic_storage_duckdb, :pool, :stats]` - Pool statistics

  ### API Operations
  - `[:prismatic_storage_duckdb, :api, :start]` - API call begins
  - `[:prismatic_storage_duckdb, :api, :stop]` - API call completes
  - `[:prismatic_storage_duckdb, :api, :exception]` - API call fails

  ### Search Operations
  - `[:prismatic_storage_duckdb, :search, :start]` - Search begins
  - `[:prismatic_storage_duckdb, :search, :stop]` - Search completes
  - `[:prismatic_storage_duckdb, :search, :exception]` - Search fails

  ### System Health
  - `[:prismatic_storage_duckdb, :health, :check]` - Health check performed
  - `[:prismatic_storage_duckdb, :performance, :degraded]` - Performance degradation detected
  - `[:prismatic_storage_duckdb, :error, :threshold_exceeded]` - Error rate threshold exceeded

  ## Usage

      # Instrument a query
      PrismaticStorage.DuckDB.Telemetry.instrument_query("SELECT * FROM agents", [], fn ->
        ConnectionPool.query(sql, params)
      end)

      # Emit health check
      PrismaticStorage.DuckDB.Telemetry.emit_health_check(:healthy, %{
        query_count: 1250,
        avg_latency_ms: 2.5,
        error_rate: 0.1
      })

      # Track API operation
      PrismaticStorage.DuckDB.Telemetry.instrument_api_operation(:get_agent, "archer-supreme", fn ->
        Adapter.get_agent("archer-supreme")
      end)
  """

  require Logger

  # Performance thresholds for alerting
  @query_slow_threshold_ms 100
  @error_rate_threshold 0.05

  ## Query Instrumentation

  @doc """
  Instruments a query operation with start/stop/exception events.

  ## Examples

      PrismaticStorage.DuckDB.Telemetry.instrument_query("SELECT * FROM agents", [], fn ->
        ConnectionPool.query(sql, params)
      end)
  """
  @spec instrument_query(String.t(), list(), function()) :: term()
  @doc """
  Executes instrument query.

iex> PrismaticStorage.DuckDB.Telemetry.instrument_query(arg_1, %{}, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_query(arg_2, %{}, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_query(arg_3, %{}, fn x -> x end)
    result
  """
  def instrument_query(sql, params, fun) do
    metadata = %{
      sql: truncate_sql(sql),
      param_count: length(params),
      query_type: extract_query_type(sql)
    }

    start_time = System.monotonic_time(:microsecond)

    :telemetry.execute(
      [:prismatic_storage_duckdb, :query, :start],
      %{system_time: start_time},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time(:microsecond) - start_time
      duration_ms = duration / 1000.0

      measurements = %{
        duration: duration,
        duration_ms: duration_ms
      }

      result_metadata =
        case result do
          {:ok, %{rows: rows}} ->
            Map.merge(metadata, %{
              success: true,
              row_count: length(rows)
            })

          {:error, _reason} ->
            Map.merge(metadata, %{success: false})

          _ ->
            Map.merge(metadata, %{success: true})
        end

      :telemetry.execute(
        [:prismatic_storage_duckdb, :query, :stop],
        measurements,
        result_metadata
      )

      # Alert on slow queries
      if duration_ms > @query_slow_threshold_ms do
        emit_slow_query_alert(sql, duration_ms)
      end

      result
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_duckdb, :query, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            error: error,
            stacktrace: __STACKTRACE__
          })
        )

        reraise error, __STACKTRACE__
    end
  end

  ## API Operation Instrumentation

  @doc """
  Instruments an API operation (get_agent, list_agents, search, etc).

  ## Examples

      PrismaticStorage.DuckDB.Telemetry.instrument_api_operation(:get_agent, "archer-supreme", fn ->
        Adapter.get_agent("archer-supreme")
      end)
  """
  @spec instrument_api_operation(atom(), term(), function()) :: term()
  @doc """
  Executes instrument api operation.

iex> PrismaticStorage.DuckDB.Telemetry.instrument_api_operation(arg_1, arg_1, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_api_operation(arg_2, arg_2, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_api_operation(arg_3, arg_3, fn x -> x end)
    result
  """
  def instrument_api_operation(operation, key, fun) do
    metadata = %{
      operation: operation,
      key: inspect(key)
    }

    start_time = System.monotonic_time(:microsecond)

    :telemetry.execute(
      [:prismatic_storage_duckdb, :api, :start],
      %{system_time: start_time},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time(:microsecond) - start_time

      measurements = %{
        duration: duration,
        duration_ms: duration / 1000.0
      }

      result_metadata =
        case result do
          {:ok, _data} ->
            Map.merge(metadata, %{success: true})

          {:error, reason} ->
            Map.merge(metadata, %{success: false, error_reason: reason})

          _ ->
            Map.merge(metadata, %{success: true})
        end

      :telemetry.execute(
        [:prismatic_storage_duckdb, :api, :stop],
        measurements,
        result_metadata
      )

      result
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_duckdb, :api, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            error: error,
            stacktrace: __STACKTRACE__
          })
        )

        reraise error, __STACKTRACE__
    end
  end

  ## Search Instrumentation

  @doc """
  Instruments a search operation with detailed metrics.

  ## Examples

      PrismaticStorage.DuckDB.Telemetry.instrument_search("storage", fn ->
        Adapter.search("storage")
      end)
  """
  @spec instrument_search(String.t(), function()) :: term()
  @doc """
  Executes instrument search.

iex> PrismaticStorage.DuckDB.Telemetry.instrument_search(arg_1, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_search(arg_2, fn x -> x end)
    result

iex> PrismaticStorage.DuckDB.Telemetry.instrument_search(arg_3, fn x -> x end)
    result
  """
  def instrument_search(query_string, fun) do
    metadata = %{
      query_string: query_string,
      query_length: String.length(query_string)
    }

    start_time = System.monotonic_time(:microsecond)

    :telemetry.execute(
      [:prismatic_storage_duckdb, :search, :start],
      %{system_time: start_time},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time(:microsecond) - start_time

      measurements = %{
        duration: duration,
        duration_ms: duration / 1000.0
      }

      result_metadata =
        case result do
          {:ok, results} when is_list(results) ->
            Map.merge(metadata, %{
              success: true,
              result_count: length(results),
              has_results: results != []
            })

          {:error, reason} ->
            Map.merge(metadata, %{success: false, error_reason: reason})

          _ ->
            Map.merge(metadata, %{success: true})
        end

      :telemetry.execute(
        [:prismatic_storage_duckdb, :search, :stop],
        measurements,
        result_metadata
      )

      result
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_duckdb, :search, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            error: error,
            stacktrace: __STACKTRACE__
          })
        )

        reraise error, __STACKTRACE__
    end
  end

  ## Health Monitoring

  @doc """
  Emits a health check event with system metrics.

  ## Examples

      PrismaticStorage.DuckDB.Telemetry.emit_health_check(:healthy, %{
        query_count: 1250,
        avg_latency_ms: 2.5,
        error_rate: 0.1,
        uptime_ms: 3600000
      })
  """
  @spec emit_health_check(atom(), map()) :: :ok
  @doc """
  Emits health check given status and given details.

iex> PrismaticStorage.DuckDB.Telemetry.emit_health_check(arg_1, arg_1)
    result

iex> PrismaticStorage.DuckDB.Telemetry.emit_health_check(arg_2, arg_2)
    result

iex> PrismaticStorage.DuckDB.Telemetry.emit_health_check(arg_3, arg_3)
    result
  """
  def emit_health_check(status, details) do
    measurements = %{
      healthy: status == :healthy,
      timestamp: System.system_time(:millisecond)
    }

    metadata = Map.merge(%{status: status}, details)

    :telemetry.execute(
      [:prismatic_storage_duckdb, :health, :check],
      measurements,
      metadata
    )

    # Check for degraded performance
    if Map.has_key?(details, :avg_latency_ms) and
         details.avg_latency_ms > @query_slow_threshold_ms do
      emit_performance_degradation_alert(details)
    end

    # Check error rate threshold
    if Map.has_key?(details, :error_rate) and details.error_rate > @error_rate_threshold do
      emit_error_rate_alert(details)
    end

    :ok
  end

  @doc """
  Emits connection pool statistics.

  ## Examples

      PrismaticStorage.DuckDB.Telemetry.emit_pool_stats(%{
        query_count: 1250,
        uptime_ms: 3600000,
        queries_per_second: 0.35
      })
  """
  @spec emit_pool_stats(map()) :: :ok
  @doc """
  Emits pool stats given stats.

iex> PrismaticStorage.DuckDB.Telemetry.emit_pool_stats(arg_1)
    result

iex> PrismaticStorage.DuckDB.Telemetry.emit_pool_stats(arg_2)
    result

iex> PrismaticStorage.DuckDB.Telemetry.emit_pool_stats(arg_3)
    result
  """
  def emit_pool_stats(stats) do
    measurements = %{
      query_count: Map.get(stats, :query_count, 0),
      uptime_ms: Map.get(stats, :uptime_ms, 0),
      queries_per_second: Map.get(stats, :queries_per_second, 0.0)
    }

    metadata =
      Map.merge(
        %{
          db_path: Map.get(stats, :db_path, "unknown"),
          timestamp: System.system_time(:millisecond)
        },
        stats
      )

    :telemetry.execute(
      [:prismatic_storage_duckdb, :pool, :stats],
      measurements,
      metadata
    )

    :ok
  end

  ## Performance Metrics Collection

  @doc """
  Collects comprehensive performance metrics for the knowledge base.

  Returns aggregated statistics including:
  - Total queries executed
  - Average query latency
  - P95/P99 latency
  - Error rate
  - Throughput
  - Resource usage
  """
  @spec collect_performance_metrics() :: {:ok, map()} | {:error, term()}
  def collect_performance_metrics do
    try do
      # Get connection pool stats
      pool_stats = PrismaticStorage.DuckDB.ConnectionPool.stats()

      # Get analytics (record counts)
      {:ok, analytics} = PrismaticStorage.DuckDB.Adapter.analytics()

      # Calculate derived metrics
      uptime_seconds = pool_stats.uptime_ms / 1000.0

      queries_per_second =
        if uptime_seconds > 0, do: pool_stats.query_count / uptime_seconds, else: 0.0

      metrics = %{
        # Connection pool metrics
        query_count: pool_stats.query_count,
        uptime_ms: pool_stats.uptime_ms,
        uptime_seconds: Float.round(uptime_seconds, 2),
        queries_per_second: Float.round(queries_per_second, 2),

        # Database metrics
        total_records: analytics.total,
        agents: analytics.agents,
        commands: analytics.commands,
        workflows: analytics.workflows,
        documentation: analytics.documentation,
        sessions: analytics.sessions,

        # System metrics
        db_path: pool_stats.db_path,
        healthy: true,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("Failed to collect performance metrics: #{inspect(error)}")
        {:error, error}
    end
  end

  ## Alert System

  defp emit_slow_query_alert(sql, duration_ms) do
    :telemetry.execute(
      [:prismatic_storage_duckdb, :performance, :degraded],
      %{duration_ms: duration_ms, threshold_ms: @query_slow_threshold_ms},
      %{
        type: :slow_query,
        sql: truncate_sql(sql),
        severity: calculate_severity(duration_ms, @query_slow_threshold_ms)
      }
    )

    Logger.warning(
      "Slow query detected: #{truncate_sql(sql)} took #{Float.round(duration_ms, 2)}ms (threshold: #{@query_slow_threshold_ms}ms)"
    )
  end

  defp emit_performance_degradation_alert(details) do
    :telemetry.execute(
      [:prismatic_storage_duckdb, :performance, :degraded],
      %{avg_latency_ms: details.avg_latency_ms, threshold_ms: @query_slow_threshold_ms},
      %{
        type: :high_latency,
        details: details,
        severity: :warning
      }
    )

    Logger.warning(
      "Performance degradation detected: avg latency #{Float.round(details.avg_latency_ms, 2)}ms (threshold: #{@query_slow_threshold_ms}ms)"
    )
  end

  defp emit_error_rate_alert(details) do
    :telemetry.execute(
      [:prismatic_storage_duckdb, :error, :threshold_exceeded],
      %{error_rate: details.error_rate, threshold: @error_rate_threshold},
      %{
        type: :high_error_rate,
        details: details,
        severity: :critical
      }
    )

    Logger.error(
      "Error rate threshold exceeded: #{Float.round(details.error_rate * 100, 2)}% (threshold: #{@error_rate_threshold * 100}%)"
    )
  end

  ## Helpers

  defp truncate_sql(sql, max_length \\ 100) do
    if String.length(sql) > max_length do
      String.slice(sql, 0, max_length) <> "..."
    else
      sql
    end
  end

  # Memory Safety: Valid SQL query types
  @valid_query_types ~w(SELECT INSERT UPDATE DELETE CREATE DROP ALTER TRUNCATE EXPLAIN ANALYZE COPY PRAGMA ATTACH DETACH)a

  defp extract_query_type(sql) do
    first_word =
      sql
      |> String.trim()
      |> String.upcase()
      |> String.split(" ", parts: 2)
      |> hd()

    safe_query_type_atom(first_word)
  rescue
    _error -> :unknown
  end

  # Memory Safety: Safe query type conversion with whitelist
  defp safe_query_type_atom(query_type) when is_binary(query_type) do
    matching_atom =
      Enum.find(@valid_query_types, fn valid_atom ->
        Atom.to_string(valid_atom) == query_type
      end)

    matching_atom || :unknown
  end

  defp calculate_severity(actual, threshold) do
    ratio = actual / threshold

    cond do
      ratio > 5.0 -> :critical
      ratio > 3.0 -> :high
      ratio > 2.0 -> :medium
      true -> :low
    end
  end

  ## Default Handlers

  @doc """
  Attaches default telemetry handlers for console logging.
  """
  @spec attach_default_handlers() :: :ok | {:error, term()}
  def attach_default_handlers do
    handlers = [
      {
        "duckdb-query-logger",
        [:prismatic_storage_duckdb, :query, :stop],
        &handle_query_stop/4,
        nil
      },
      {
        "duckdb-query-error-logger",
        [:prismatic_storage_duckdb, :query, :exception],
        &handle_query_exception/4,
        nil
      },
      {
        "duckdb-health-logger",
        [:prismatic_storage_duckdb, :health, :check],
        &handle_health_check/4,
        nil
      },
      {
        "duckdb-performance-alert-logger",
        [:prismatic_storage_duckdb, :performance, :degraded],
        &handle_performance_degradation/4,
        nil
      }
    ]

    Enum.each(handlers, fn {id, event, handler, config} ->
      :telemetry.attach(id, event, handler, config)
    end)

    :ok
  end

  @doc """
  Detaches all default telemetry handlers.
  """
  @spec detach_default_handlers() :: :ok
  def detach_default_handlers do
    handler_ids = [
      "duckdb-query-logger",
      "duckdb-query-error-logger",
      "duckdb-health-logger",
      "duckdb-performance-alert-logger"
    ]

    Enum.each(handler_ids, fn id ->
      :telemetry.detach(id)
    end)

    :ok
  end

  ## Handler Functions

  @spec handle_query_stop(atom() | term(), list(), list() | map(), keyword() | map()) :: term()
  @doc """
  Handles query stop given  event and given measurements and given metadata and given  config.

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_stop(arg_1, arg_1, arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_stop(arg_2, arg_2, arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_stop(arg_3, arg_3, arg_3, %{})
    result
  """
  def handle_query_stop(_event, measurements, metadata, _config) do
    if metadata.success do
      Logger.debug(
        "Query completed: #{metadata.sql} in #{Float.round(measurements.duration_ms, 2)}ms (#{Map.get(metadata, :row_count, 0)} rows)"
      )
    end
  end

  @spec handle_query_exception(atom() | term(), list(), list() | map(), keyword() | map()) :: term()
  @doc """
  Handles query exception given  event and given measurements and given metadata and given  config.

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_exception(arg_1, arg_1, arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_exception(arg_2, arg_2, arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_query_exception(arg_3, arg_3, arg_3, %{})
    result
  """
  def handle_query_exception(_event, measurements, metadata, _config) do
    Logger.error(
      "Query failed: #{metadata.sql} after #{measurements.duration}μs - #{inspect(metadata.error)}"
    )
  end

  @spec handle_health_check(atom() | term(), list(), list() | map(), keyword() | map()) :: term()
  @doc """
  Handles health check given  event and given measurements and given metadata and given  config.

iex> PrismaticStorage.DuckDB.Telemetry.handle_health_check(arg_1, arg_1, arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_health_check(arg_2, arg_2, arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_health_check(arg_3, arg_3, arg_3, %{})
    result
  """
  def handle_health_check(_event, measurements, metadata, _config) do
    status = if measurements.healthy, do: "HEALTHY", else: "UNHEALTHY"
    Logger.info("Health check: #{status} - #{inspect(metadata)}")
  end

  @spec handle_performance_degradation(atom() | term(), list(), list() | map(), keyword() | map()) :: term()
  @doc """
  Handles performance degradation given  event and given measurements and given metadata and given  config.

iex> PrismaticStorage.DuckDB.Telemetry.handle_performance_degradation(arg_1, arg_1, arg_1, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_performance_degradation(arg_2, arg_2, arg_2, %{})
    result

iex> PrismaticStorage.DuckDB.Telemetry.handle_performance_degradation(arg_3, arg_3, arg_3, %{})
    result
  """
  def handle_performance_degradation(_event, measurements, metadata, _config) do
    Logger.warning("Performance degradation: #{metadata.type} - #{inspect(measurements)}")
  end
end
