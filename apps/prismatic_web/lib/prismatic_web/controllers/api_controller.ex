defmodule PrismaticWeb.ApiController do
  @moduledoc """
  REST API controller for Prismatic Storage system monitoring and management.

  This controller provides HTTP endpoints for accessing system health information,
  adapter status, metrics, and other operational data. Designed for use by
  monitoring systems, dashboards, and administrative tools.

  ## Endpoints

  - `GET /api/health` - Overall system health status
  - `GET /api/adapters` - List all registered adapters
  - `GET /api/adapters/:id/health` - Specific adapter health check
  - `GET /api/metrics` - System performance metrics

  ## Response Formats

  All endpoints return JSON responses with consistent error handling and
  appropriate HTTP status codes.

  ## Examples

      # Get system health
      curl http://localhost:4000/api/health

      # Get adapter list
      curl http://localhost:4000/api/adapters

      # Get specific adapter health
      curl http://localhost:4000/api/adapters/cache/health

  """

  use PrismaticWeb, :controller

  @doc """
  Returns overall system health status.

  Provides a comprehensive view of system health including adapter status,
  performance metrics, and operational statistics.

  ## Response

  Returns a JSON object containing:
  - Overall system status
  - List of adapters with their individual health status
  - Key performance metrics
  - Timestamp of health check

  ## Examples

      GET /api/health

      Response:
      {
        "status": "healthy",
        "timestamp": "2024-01-01T12:00:00Z",
        "adapters": [...],
        "metrics": {...}
      }

  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    # Mock system health check
    health_status = %{
      status: "healthy",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      adapters: [
        %{name: "ets_cache", status: "healthy", response_time: "0.2ms"},
        %{name: "postgres_db", status: "healthy", response_time: "15ms"},
        %{name: "meilisearch", status: "healthy", response_time: "45ms"},
        %{name: "redis_cache", status: "degraded", response_time: "timeout"}
      ],
      metrics: %{
        total_operations: 1_234_567,
        operations_per_second: 2374,
        average_latency: "12ms",
        error_rate: 0.001
      }
    }

    json(conn, health_status)
  end

  @doc """
  Returns a list of all registered storage adapters.

  Provides detailed information about each adapter including configuration,
  status, performance metrics, and operational statistics.

  ## Response

  Returns a JSON array of adapter objects, each containing:
  - Unique identifier and display name
  - Adapter type and status
  - Performance metrics (operations, memory usage, etc.)
  - Configuration details
  - Health status indicators

  ## Examples

      GET /api/adapters

      Response:
      [
        {
          "id": "ets_cache",
          "name": "ETS Cache",
          "type": "in_memory",
          "status": "healthy",
          "operations": 150000,
          "memory_usage": "45MB",
          "configuration": {...}
        },
        ...
      ]

  """
  @spec adapters(term(), term()) :: term()
  def adapters(conn, _params) do
    # Mock adapter list
    adapters = [
      %{
        id: "ets_cache",
        name: "ETS Cache",
        type: "in_memory",
        status: "healthy",
        operations: 150_000,
        memory_usage: "45MB",
        configuration: %{
          table_name: :prismatic_cache,
          max_size: 1_000_000,
          default_ttl: 3600
        }
      },
      %{
        id: "postgres_db",
        name: "PostgreSQL",
        type: "database",
        status: "healthy",
        operations: 89_000,
        memory_usage: "128MB",
        configuration: %{
          host: "localhost",
          port: 5432,
          database: "prismatic_storage",
          pool_size: 10
        }
      },
      %{
        id: "meilisearch",
        name: "Meilisearch",
        type: "search",
        status: "healthy",
        operations: 23_400,
        memory_usage: "67MB",
        configuration: %{
          host: "localhost",
          port: 7700,
          index: "prismatic_search"
        }
      }
    ]

    json(conn, %{adapters: adapters})
  end

  @doc """
  Returns health status for a specific adapter.

  Provides detailed health information for an individual storage adapter,
  including response times, error rates, and adapter-specific metrics.

  ## Parameters

  - `id` - The unique identifier of the adapter to check

  ## Response

  Returns a JSON object containing:
  - Adapter identification and status
  - Response time measurements
  - Adapter-specific performance metrics
  - Health check timestamp
  - Error information (if any)

  ## Examples

      GET /api/adapters/ets_cache/health

      Response:
      {
        "adapter_id": "ets_cache",
        "status": "healthy",
        "response_time": 0.2,
        "last_check": "2024-01-01T12:00:00Z",
        "metrics": {...}
      }

  Returns 404 if adapter is not found.

  """
  @spec adapter_health(term(), term()) :: term()
  def adapter_health(conn, %{"id" => adapter_id}) do
    # Mock adapter health check
    case adapter_id do
      "ets_cache" ->
        health = %{
          adapter_id: adapter_id,
          status: "healthy",
          response_time: 0.2,
          last_check: DateTime.truncate(DateTime.utc_now(), :second),
          metrics: %{
            operations_count: 150_000,
            hit_rate: 0.87,
            memory_usage: 47_185_920,
            size: 15_234
          }
        }

        json(conn, health)

      "postgres_db" ->
        health = %{
          adapter_id: adapter_id,
          status: "healthy",
          response_time: 15.3,
          last_check: DateTime.truncate(DateTime.utc_now(), :second),
          metrics: %{
            operations_count: 89_000,
            connection_pool_size: 10,
            active_connections: 3,
            database_size: "256MB"
          }
        }

        json(conn, health)

      "meilisearch" ->
        health = %{
          adapter_id: adapter_id,
          status: "healthy",
          response_time: 45.1,
          last_check: DateTime.truncate(DateTime.utc_now(), :second),
          metrics: %{
            operations_count: 23_400,
            indexed_documents: 45_678,
            index_size: "89MB",
            search_response_time: 12.5
          }
        }

        json(conn, health)

      "redis_cache" ->
        health = %{
          adapter_id: adapter_id,
          status: "error",
          response_time: nil,
          last_check: DateTime.truncate(DateTime.utc_now(), :second),
          error: "Connection timeout",
          metrics: nil
        }

        json(conn, health)

      _ ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Adapter not found"})
    end
  end

  @doc """
  Returns comprehensive system performance metrics.

  Provides detailed performance metrics for the entire Prismatic Storage system,
  including system-wide statistics, per-adapter metrics, and storage utilization data.

  ## Response

  Returns a JSON object containing:
  - System-wide performance metrics (operations, latency, error rates)
  - Per-adapter performance breakdown
  - Storage utilization statistics
  - Timestamp of metrics collection

  ## Examples

      GET /api/metrics

      Response:
      {
        "timestamp": "2024-01-01T12:00:00Z",
        "system": {
          "total_operations": 1234567,
          "operations_per_second": 2374,
          "average_latency": 12.4,
          "error_rate": 0.001,
          "uptime_seconds": 234567
        },
        "adapters": {...},
        "storage": {...}
      }

  """
  @spec metrics(term(), term()) :: term()
  def metrics(conn, _params) do
    # Mock system metrics
    metrics = %{
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      system: %{
        total_operations: 1_234_567,
        operations_per_second: 2374,
        average_latency: 12.4,
        error_rate: 0.001,
        uptime_seconds: 234_567
      },
      adapters: %{
        ets_cache: %{
          operations: 150_000,
          latency: 0.2,
          memory_usage: 47_185_920,
          hit_rate: 0.87
        },
        postgres_db: %{
          operations: 89_000,
          latency: 15.3,
          connection_pool_usage: 0.3,
          query_time: 8.9
        },
        meilisearch: %{
          operations: 23_400,
          latency: 45.1,
          index_size: 93_323_264,
          search_time: 12.5
        }
      },
      storage: %{
        total_records: 2_345_678,
        total_size: "1.2GB",
        growth_rate: "45MB/day"
      }
    }

    json(conn, metrics)
  end

  @doc """
  Redirects API v1 health requests to the dedicated API application.

  The main API health endpoint is served by the prismatic_api application
  on port 4004. This method provides a redirect for navigation consistency.
  """
  @spec api_v1_health_redirect(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def api_v1_health_redirect(conn, _params) do
    api_port = Application.get_env(:prismatic_api, PrismaticApiWeb.Endpoint, [])[:http][:port] || 4004
    api_host = System.get_env("API_HOST", "localhost")

    # Use environment-appropriate scheme to prevent mixed content issues in production
    api_scheme =
      System.get_env("API_SCHEME") ||
        case conn.scheme do
          :https -> "https"
          _ -> "http"
        end

    api_url = "#{api_scheme}://#{api_host}:#{api_port}/api/v1/health"

    conn
    |> put_status(:temporary_redirect)
    |> redirect(external: api_url)
  end
end
