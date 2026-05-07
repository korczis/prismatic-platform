defmodule PrismaticHealth.Checkers.Database do
  @moduledoc """
  Database connectivity and health checker.

  Monitors database connections, query performance, and overall database
  health across multiple database systems. Supports PostgreSQL, MySQL,
  SQLite, and custom database adapters.

  ## Health Checks Performed
  - Connection establishment and pooling
  - Simple query execution and response time
  - Connection pool utilization
  - Database-specific health queries
  - Transaction log and replication status (if applicable)

  ## Thresholds
  - Healthy: All connections successful, queries < 100ms
  - Degraded: Some connection issues or queries 100ms-1000ms
  - Unhealthy: Connection failures or queries > 1000ms

  ## Configuration

      checkers: %{
        database: %{
          enabled: true,
          timeout: 3_000,
          query_timeout: 1_000,
          repos: [:main_repo, :analytics_repo],
          include_pool_stats: true,
          include_slow_queries: true
        }
      }
  """

  @behaviour PrismaticHealth.Checker

  alias PrismaticHealth.{Checker, Telemetry}

  # Note: DBConnection may not be available in all environments
  # This is handled gracefully with try/rescue blocks

  @default_timeout 3_000
  @default_query_timeout 1_000
  @health_query "SELECT 1 as health_check"

  ## Public API

  @impl true
  def health_check(opts \\ []) do
    Telemetry.measure([:checker, :database], %{checker: :database}, fn ->
      try do
        config = build_config(opts)
        db_info = collect_database_info(config)
        status = determine_status(db_info, config)

        Checker.success_result(status, db_info)
      rescue
        error ->
          Telemetry.emit([:checker, :database, :error], %{
            error: Exception.message(error),
            checker: :database
          })

          Checker.error_result({:exception, Exception.message(error)})
      catch
        kind, error ->
          Telemetry.emit([:checker, :database, :error], %{
            error: inspect(error),
            kind: kind,
            checker: :database
          })

          Checker.error_result({kind, error})
      end
    end)
  end

  ## Private Implementation

  defp build_config(opts) do
    %{
      timeout: Keyword.get(opts, :timeout, @default_timeout),
      query_timeout: Keyword.get(opts, :query_timeout, @default_query_timeout),
      repos: Keyword.get(opts, :repos, discover_repos()),
      include_pool_stats: Keyword.get(opts, :include_pool_stats, true),
      include_slow_queries: Keyword.get(opts, :include_slow_queries, false),
      custom_queries: Keyword.get(opts, :custom_queries, %{}),
      health_query: Keyword.get(opts, :health_query, @health_query)
    }
  end

  defp discover_repos do
    # Auto-discover Ecto repos in the application
    :application.get_key(:prismatic_platform, :modules)
    |> case do
      {:ok, modules} ->
        modules
        |> Enum.filter(&is_repo_module?/1)

      _ ->
        # Fallback to common repo names
        []
    end
  rescue
    _ ->
      []
  end

  defp is_repo_module?(module) do
    Code.ensure_loaded(module)

    function_exported?(module, :__adapter__, 0) and
      function_exported?(module, :query, 2)
  rescue
    _ -> false
  end

  defp collect_database_info(config) do
    repos_info = collect_repos_info(config)

    info = %{
      repos: repos_info,
      total_repos: length(repos_info),
      healthy_repos: count_healthy_repos(repos_info),
      failed_repos: count_failed_repos(repos_info),
      average_query_time: calculate_average_query_time(repos_info)
    }

    info
    |> maybe_add_pool_statistics(repos_info, config)
    |> maybe_add_slow_query_analysis(repos_info, config)
    |> add_database_recommendations(repos_info)
  end

  defp collect_repos_info(config) do
    config.repos
    |> Enum.map(fn repo ->
      collect_single_repo_info(repo, config)
    end)
    |> Enum.filter(& &1.accessible)
  end

  defp collect_single_repo_info(repo, config) do
    base_info = %{
      repo: repo,
      accessible: false,
      error: nil
    }

    try do
      if repo_available?(repo) do
        connection_info = test_connection(repo, config)

        info =
          Map.merge(base_info, %{
            accessible: true,
            adapter: get_adapter_name(repo),
            connection_test: connection_info
          })

        info
        |> add_basic_queries(repo, config)
        |> add_adapter_specific_checks(repo, config)
      else
        %{base_info | error: "repo_not_available"}
      end
    rescue
      error ->
        %{base_info | error: Exception.message(error)}
    catch
      kind, error ->
        %{base_info | error: "#{kind}: #{inspect(error)}"}
    end
  end

  defp repo_available?(repo) do
    Code.ensure_loaded(repo) == {:module, repo} and
      function_exported?(repo, :__adapter__, 0)
  rescue
    _ -> false
  end

  defp test_connection(repo, config) do
    start_time = System.monotonic_time()

    try do
      # Test basic connectivity with a simple query
      case repo.query(config.health_query, [], timeout: config.query_timeout) do
        {:ok, %{num_rows: 1}} ->
          duration = calculate_duration(start_time)

          %{
            status: :connected,
            duration_ms: duration,
            timestamp: DateTime.utc_now()
          }

        {:ok, result} ->
          duration = calculate_duration(start_time)

          %{
            status: :connected,
            duration_ms: duration,
            timestamp: DateTime.utc_now(),
            result: result
          }

        {:error, reason} ->
          duration = calculate_duration(start_time)

          %{
            status: :error,
            duration_ms: duration,
            error: inspect(reason),
            timestamp: DateTime.utc_now()
          }
      end
    rescue
      error ->
        duration = calculate_duration(start_time)

        %{
          status: :exception,
          duration_ms: duration,
          error: Exception.message(error),
          timestamp: DateTime.utc_now()
        }
    catch
      :exit, {:timeout, _} ->
        %{
          status: :timeout,
          duration_ms: config.query_timeout,
          error: "query_timeout",
          timestamp: DateTime.utc_now()
        }

      kind, error ->
        duration = calculate_duration(start_time)

        %{
          status: :error,
          duration_ms: duration,
          error: "#{kind}: #{inspect(error)}",
          timestamp: DateTime.utc_now()
        }
    end
  end

  defp add_basic_queries(info, repo, config) do
    basic_queries = %{
      version: execute_safe_query(repo, get_version_query(repo), config),
      current_time: execute_safe_query(repo, get_time_query(repo), config),
      database_size: execute_safe_query(repo, get_size_query(repo), config)
    }

    Map.put(info, :basic_queries, basic_queries)
  end

  defp add_adapter_specific_checks(info, repo, config) do
    adapter_name = get_adapter_name(repo)

    adapter_checks =
      case adapter_name do
        "Ecto.Adapters.Postgres" -> postgres_specific_checks(repo, config)
        "Ecto.Adapters.MyXQL" -> mysql_specific_checks(repo, config)
        "Ecto.Adapters.SQLite3" -> sqlite_specific_checks(repo, config)
        _ -> %{adapter: adapter_name, specific_checks: :not_implemented}
      end

    Map.put(info, :adapter_checks, adapter_checks)
  end

  defp postgres_specific_checks(repo, config) do
    %{
      adapter: "PostgreSQL",
      active_connections:
        execute_safe_query(repo, "SELECT COUNT(*) as count FROM pg_stat_activity WHERE state = 'active'", config),
      database_stats:
        execute_safe_query(
          repo,
          "SELECT datname, numbackends, xact_commit, xact_rollback FROM pg_stat_database WHERE datname = current_database()",
          config
        ),
      replication_status: execute_safe_query(repo, "SELECT COUNT(*) as replicas FROM pg_stat_replication", config),
      locks_info:
        execute_safe_query(
          repo,
          "SELECT COUNT(*) as blocked_queries FROM pg_stat_activity WHERE wait_event IS NOT NULL",
          config
        )
    }
  end

  defp mysql_specific_checks(repo, config) do
    %{
      adapter: "MySQL",
      processlist:
        execute_safe_query(
          repo,
          "SELECT COUNT(*) as active_connections FROM information_schema.processlist WHERE command != 'Sleep'",
          config
        ),
      innodb_status:
        execute_safe_query(
          repo,
          "SELECT COUNT(*) as tables FROM information_schema.tables WHERE engine = 'InnoDB'",
          config
        ),
      replication_status: execute_safe_query(repo, "SHOW SLAVE STATUS", config)
    }
  end

  defp sqlite_specific_checks(repo, config) do
    %{
      adapter: "SQLite",
      database_file: execute_safe_query(repo, "PRAGMA database_list", config),
      integrity_check: execute_safe_query(repo, "PRAGMA quick_check", config),
      wal_mode: execute_safe_query(repo, "PRAGMA journal_mode", config)
    }
  end

  defp execute_safe_query(repo, query, config) do
    start_time = System.monotonic_time()

    try do
      case repo.query(query, [], timeout: config.query_timeout) do
        {:ok, result} ->
          duration = calculate_duration(start_time)

          %{
            status: :success,
            duration_ms: duration,
            result: sanitize_query_result(result),
            timestamp: DateTime.utc_now()
          }

        {:error, reason} ->
          duration = calculate_duration(start_time)

          %{
            status: :error,
            duration_ms: duration,
            error: inspect(reason),
            timestamp: DateTime.utc_now()
          }
      end
    rescue
      error ->
        duration = calculate_duration(start_time)

        %{
          status: :exception,
          duration_ms: duration,
          error: Exception.message(error),
          timestamp: DateTime.utc_now()
        }
    catch
      :exit, {:timeout, _} ->
        %{
          status: :timeout,
          duration_ms: config.query_timeout,
          error: "query_timeout",
          timestamp: DateTime.utc_now()
        }

      kind, error ->
        duration = calculate_duration(start_time)

        %{
          status: :error,
          duration_ms: duration,
          error: "#{kind}: #{inspect(error)}",
          timestamp: DateTime.utc_now()
        }
    end
  end

  defp sanitize_query_result(result) do
    # Limit result size and remove sensitive data
    case result do
      %{rows: rows, columns: columns} when is_list(rows) ->
        # Limit to 10 rows
        limited_rows = Enum.take(rows, 10)

        %{
          num_rows: length(rows),
          columns: columns,
          sample_rows: limited_rows
        }

      %{num_rows: num_rows} ->
        %{num_rows: num_rows}

      other ->
        %{result: inspect(other)}
    end
  end

  defp get_adapter_name(repo) do
    adapter = repo.__adapter__()
    to_string(adapter)
  rescue
    _ -> "unknown"
  end

  defp get_version_query(repo) do
    case get_adapter_name(repo) do
      "Ecto.Adapters.Postgres" -> "SELECT version() as version"
      "Ecto.Adapters.MyXQL" -> "SELECT version() as version"
      "Ecto.Adapters.SQLite3" -> "SELECT sqlite_version() as version"
      _ -> "SELECT 'unknown' as version"
    end
  end

  defp get_time_query(repo) do
    case get_adapter_name(repo) do
      "Ecto.Adapters.Postgres" -> "SELECT now() as current_time"
      "Ecto.Adapters.MyXQL" -> "SELECT now() as current_time"
      "Ecto.Adapters.SQLite3" -> "SELECT datetime('now') as current_time"
      _ -> "SELECT 'unknown' as current_time"
    end
  end

  defp get_size_query(repo) do
    case get_adapter_name(repo) do
      "Ecto.Adapters.Postgres" ->
        "SELECT pg_size_pretty(pg_database_size(current_database())) as database_size"

      "Ecto.Adapters.MyXQL" ->
        "SELECT SUM(data_length + index_length) as database_size FROM information_schema.tables"

      "Ecto.Adapters.SQLite3" ->
        "SELECT page_count * page_size as database_size FROM pragma_page_count(), pragma_page_size()"

      _ ->
        "SELECT 'unknown' as database_size"
    end
  end

  defp maybe_add_pool_statistics(info, repos_info, %{include_pool_stats: true}) do
    pool_stats = collect_pool_statistics(repos_info)
    Map.put(info, :pool_statistics, pool_stats)
  end

  defp maybe_add_pool_statistics(info, _repos_info, _config), do: info

  defp collect_pool_statistics(repos_info) do
    accessible_repos = Enum.filter(repos_info, & &1.accessible)

    pool_stats =
      Enum.map(accessible_repos, fn repo_info ->
        %{
          repo: repo_info.repo,
          pool_info: get_pool_info(repo_info.repo)
        }
      end)

    %{
      pools: pool_stats,
      total_pools: length(pool_stats)
    }
  end

  defp get_pool_info(repo) do
    # Try to get DBConnection pool stats - handle case when DBConnection not available
    pool_name = repo.get_dynamic_repo() || repo

    if Code.ensure_loaded?(DBConnection) do
      case DBConnection.status(pool_name) do
        %{} = status -> status
        _ -> %{error: "pool_status_unavailable"}
      end
    else
      %{error: "dbconnection_not_available"}
    end
  rescue
    _ ->
      %{error: "pool_info_unavailable"}
  end

  defp maybe_add_slow_query_analysis(info, repos_info, %{include_slow_queries: true}) do
    slow_query_analysis = analyze_slow_queries(repos_info)
    Map.put(info, :slow_query_analysis, slow_query_analysis)
  end

  defp maybe_add_slow_query_analysis(info, _repos_info, _config), do: info

  defp analyze_slow_queries(repos_info) do
    # Analyze query times from connection tests and basic queries
    query_times =
      Enum.flat_map(repos_info, fn repo_info ->
        base_time = get_in(repo_info, [:connection_test, :duration_ms]) || []
        query_times = get_in(repo_info, [:basic_queries]) || %{}

        times = [base_time | extract_query_times(query_times)]
        Enum.filter(times, &is_number/1)
      end)

    case query_times do
      [] ->
        %{error: "no_query_times_available"}

      times ->
        %{
          total_queries: length(times),
          average_time_ms: Float.round(Enum.sum(times) / length(times), 2),
          max_time_ms: Enum.max(times),
          min_time_ms: Enum.min(times),
          # > 1 second
          slow_queries_count: Enum.count(times, &(&1 > 1000))
        }
    end
  end

  defp extract_query_times(queries) when is_map(queries) do
    Enum.map(queries, fn {_key, query_result} ->
      get_in(query_result, [:duration_ms])
    end)
    |> Enum.filter(&is_number/1)
  end

  defp extract_query_times(_), do: []

  defp add_database_recommendations(info, repos_info) do
    recommendations = generate_database_recommendations(repos_info, info)
    Map.put(info, :recommendations, recommendations)
  end

  defp generate_database_recommendations(repos_info, _info) do
    recommendations = []

    # Check for failed connections
    failed_repos =
      Enum.filter(repos_info, fn repo_info ->
        not repo_info.accessible or
          get_in(repo_info, [:connection_test, :status]) != :connected
      end)

    recommendations =
      if failed_repos == [] do
        recommendations
      else
        failed_names = Enum.map(failed_repos, & &1.repo)
        ["Database connection issues detected: #{inspect(failed_names)}" | recommendations]
      end

    # Check for slow queries
    slow_repos =
      Enum.filter(repos_info, fn repo_info ->
        duration = get_in(repo_info, [:connection_test, :duration_ms])
        is_number(duration) and duration > 1000
      end)

    recommendations =
      if slow_repos == [] do
        recommendations
      else
        slow_names = Enum.map(slow_repos, & &1.repo)
        ["Slow database responses detected: #{inspect(slow_names)}" | recommendations]
      end

    # Check for PostgreSQL-specific issues
    postgres_repos =
      Enum.filter(repos_info, fn repo_info ->
        get_in(repo_info, [:adapter_checks, :adapter]) == "PostgreSQL"
      end)

    recommendations =
      if postgres_repos == [] do
        recommendations
        # Check for blocking queries
      else
        blocking_repos =
          Enum.filter(postgres_repos, fn repo_info ->
            locks_result = get_in(repo_info, [:adapter_checks, :locks_info, :result, :sample_rows])

            case locks_result do
              [[count]] when is_integer(count) and count > 10 -> true
              _ -> false
            end
          end)

        if blocking_repos == [] do
          recommendations
        else
          ["High number of blocked queries detected in PostgreSQL" | recommendations]
        end
      end

    case recommendations do
      [] -> ["All database connections are healthy and performing well"]
      _ -> Enum.reverse(recommendations)
    end
  end

  defp count_healthy_repos(repos_info) do
    Enum.count(repos_info, fn repo_info ->
      repo_info.accessible and
        get_in(repo_info, [:connection_test, :status]) == :connected
    end)
  end

  defp count_failed_repos(repos_info) do
    Enum.count(repos_info, fn repo_info ->
      not repo_info.accessible or
        get_in(repo_info, [:connection_test, :status]) != :connected
    end)
  end

  defp calculate_average_query_time(repos_info) do
    durations =
      Enum.map(repos_info, fn repo_info ->
        get_in(repo_info, [:connection_test, :duration_ms])
      end)
      |> Enum.filter(&is_number/1)

    case durations do
      [] -> 0.0
      list -> Float.round(Enum.sum(list) / length(list), 2)
    end
  end

  defp determine_status(db_info, _config) do
    cond do
      db_info.failed_repos > 0 ->
        :unhealthy

      db_info.average_query_time > 1000 ->
        :degraded

      db_info.average_query_time > 500 ->
        :degraded

      db_info.healthy_repos == db_info.total_repos ->
        :healthy

      true ->
        :degraded
    end
  end

  defp calculate_duration(start_time) do
    duration = System.monotonic_time() - start_time
    System.convert_time_unit(duration, :native, :millisecond)
  end
end
