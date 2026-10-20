defmodule PrismaticWeb.McpApiController do
  @moduledoc """
  REST API Controller for MCP Infrastructure Status.

  Provides JSON API endpoints for monitoring and controlling MCP infrastructure
  from external systems, CI/CD pipelines, and monitoring tools.

  ## Endpoints

  ### Status Endpoints
  - `GET /api/mcp/infrastructure/status` - Complete infrastructure status
  - `GET /api/mcp/infrastructure/health` - Health check endpoint
  - `GET /api/mcp/infrastructure/ready` - Readiness check for automation
  - `GET /api/mcp/infrastructure/servers` - List all servers with status

  ### Control Endpoints
  - `POST /api/mcp/infrastructure/start` - Start orchestrator and all servers
  - `POST /api/mcp/infrastructure/stop` - Stop all servers gracefully
  - `POST /api/mcp/infrastructure/recover` - Attempt recovery of failed servers

  ### Server-Specific Endpoints
  - `GET /api/mcp/infrastructure/servers/:name` - Individual server status
  - `POST /api/mcp/infrastructure/servers/:name/restart` - Restart specific server
  - `GET /api/mcp/infrastructure/servers/:name/health` - Server health check

  ## Response Formats

  All endpoints return JSON with consistent structure:

  ```json
  {
    "status": "success|error",
    "data": { ... },
    "message": "Optional message",
    "timestamp": "ISO8601 timestamp"
  }
  ```

  ## Authentication

  Optionally protected by MCP_API_TOKEN environment variable.
  Include token in Authorization header: `Bearer <token>`

  ## Usage Examples

      # Check infrastructure readiness
      curl -H "Authorization: Bearer $MCP_API_TOKEN" \\
        http://localhost:4000/api/mcp/infrastructure/ready

      # Get comprehensive status
      curl -H "Authorization: Bearer $MCP_API_TOKEN" \\
        http://localhost:4000/api/mcp/infrastructure/status

      # Start infrastructure
      curl -X POST -H "Authorization: Bearer $MCP_API_TOKEN" \\
        http://localhost:4000/api/mcp/infrastructure/start

      # Restart specific server
      curl -X POST -H "Authorization: Bearer $MCP_API_TOKEN" \\
        http://localhost:4000/api/mcp/infrastructure/servers/context7/restart

  ## Integration

  Designed for integration with:
  - CI/CD pipelines (readiness checks)
  - Monitoring systems (Prometheus, Grafana)
  - Load balancers (health endpoints)
  - Automation scripts (control actions)
  """

  use PrismaticWeb, :controller

  alias Prismatic.MCP.AutoBootOrchestrator
  alias Prismatic.MCP.HealthAggregator
  alias Prismatic.MCP.ServerManager

  require Logger

  # =============================================================================
  # Plugs
  # =============================================================================

  # Optional API token authentication
  plug :authenticate_api_token
       when action in [
              :start_infrastructure,
              :stop_infrastructure,
              :recover_infrastructure,
              :restart_server
            ]

  # =============================================================================
  # Status Endpoints
  # =============================================================================

  @doc """
  Returns comprehensive infrastructure status.

  Includes orchestrator status, all servers, health overview, and system metrics.
  """
  @spec infrastructure_status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def infrastructure_status(conn, _params) do
    orchestrator_status = get_orchestrator_status()
    servers = get_servers_status()
    health = get_health_status()

    data = %{
      orchestrator: orchestrator_status,
      servers: servers,
      health: health,
      summary: build_status_summary(orchestrator_status, servers, health)
    }

    render_success(conn, data)
    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails across the orchestrator/servers/
    # health aggregation spanning multiple GenServer-backed MCP subsystems.
  rescue
    error ->
      Logger.error("Failed to get infrastructure status: #{inspect(error)}")
      render_error(conn, "Failed to retrieve infrastructure status", 500)
  end

  @doc """
  Health check endpoint for load balancers and monitoring.

  Returns 200 OK if infrastructure is healthy, 503 if degraded/critical.
  """
  @spec infrastructure_health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def infrastructure_health(conn, _params) do
    case HealthAggregator.get_health_overview() do
      {:ok, %{overall: %{level: level}} = health} ->
        status_code =
          case level do
            level when level in [:healthy, :warning] -> 200
            _ -> 503
          end

        data = %{
          level: level,
          score: get_in(health, [:overall, :score]) || 0,
          essential_healthy: all_essential_servers_healthy?(health),
          last_check: get_in(health, [:last_check])
        }

        conn
        |> put_status(status_code)
        |> render_success(data)

      {:error, reason} ->
        render_error(conn, "Health check failed: #{inspect(reason)}", 503)
    end

    # ZERO:RESCUE_OK - Load-balancer health-check endpoint; must always respond
    # (200/503) regardless of any shape drift in HealthAggregator's GenServer state.
  rescue
    error ->
      Logger.error("Health check error: #{inspect(error)}")
      render_error(conn, "Health check unavailable", 503)
  end

  @doc """
  Readiness check for automation and CI/CD.

  Returns 200 if ready, 503 if not ready. Minimal response for fast checks.
  """
  @spec infrastructure_ready(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def infrastructure_ready(conn, _params) do
    ready = AutoBootOrchestrator.ready?()

    status_code = if ready, do: 200, else: 503

    data = %{
      ready: ready,
      checked_at: DateTime.utc_now()
    }

    conn
    |> put_status(status_code)
    |> render_success(data)

    # ZERO:RESCUE_OK - CI/CD readiness-check endpoint; must always respond
    # (200/503) for automation regardless of orchestrator internal failures.
  rescue
    error ->
      Logger.error("Readiness check error: #{inspect(error)}")
      render_error(conn, "Readiness check unavailable", 503)
  end

  @doc """
  Lists all configured servers with their current status.
  """
  @spec list_servers(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_servers(conn, _params) do
    servers = ServerManager.list_servers()

    servers_map =
      Map.new(servers, fn server ->
        {server.name, Map.take(server, [:name, :type, :status, :uptime_seconds])}
      end)

    summary = %{
      total: length(servers),
      running: Enum.count(servers, &(&1.status == :running)),
      failed: Enum.count(servers, &(&1.status in [:failed, :stopped]))
    }

    data = %{
      servers: servers_map,
      summary: summary
    }

    render_success(conn, data)
    # ZERO:RESCUE_OK - Controller action boundary; must return a graceful JSON
    # error response regardless of what fails in ServerManager's ETS-backed
    # server registry aggregation.
  rescue
    error ->
      Logger.error("Failed to list servers: #{inspect(error)}")
      render_error(conn, "Failed to retrieve server list", 500)
  end

  @doc """
  Returns status of a specific server.
  """
  @spec server_status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def server_status(conn, %{"name" => server_name}) do
    case ServerManager.get_server_status(server_name) do
      {:ok, server_status} ->
        render_success(conn, server_status)

      {:error, :server_not_found} ->
        render_error(conn, "Server '#{server_name}' not found", 404)

      {:error, reason} ->
        Logger.error("Failed to get server status for #{server_name}: #{inspect(reason)}")
        render_error(conn, "Failed to retrieve server status", 500)
    end
  end

  @doc """
  Health check for a specific server.
  """
  @spec server_health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def server_health(conn, %{"name" => server_name}) do
    case HealthAggregator.check_server_health(server_name) do
      {:ok, health_data} ->
        status_code = if Map.get(health_data, :status) == :running, do: 200, else: 503

        conn
        |> put_status(status_code)
        |> render_success(health_data)

      {:error, %{status: :unhealthy} = error_data} ->
        conn
        |> put_status(503)
        |> render_success(error_data)

      {:error, reason} ->
        Logger.error("Server health check failed for #{server_name}: #{inspect(reason)}")
        render_error(conn, "Health check failed", 500)
    end
  end

  # =============================================================================
  # Control Endpoints
  # =============================================================================

  @doc """
  Starts the orchestrator and initiates infrastructure startup.
  """
  @spec start_infrastructure(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def start_infrastructure(conn, _params) do
    case AutoBootOrchestrator.start_all_servers() do
      :ok ->
        data = %{
          message: "Infrastructure startup initiated",
          started_at: DateTime.utc_now()
        }

        render_success(conn, data, "Infrastructure startup initiated")

      {:error, {:already_starting, phase}} ->
        data = %{
          message: "Infrastructure startup already in progress",
          current_phase: phase
        }

        render_success(conn, data, "Startup already in progress")

      # Why 409: a dormant node (#2089 opt-in, or MCP disabled) refuses by configuration,
      # which is no server fault; the message names the remedy.
      {:error, reason} when reason in [:not_enabled, :mcp_disabled, :stdio_mode] ->
        render_error(conn, AutoBootOrchestrator.refusal_message(reason), 409)

      {:error, reason} ->
        render_error(conn, "Failed to start infrastructure: #{inspect(reason)}", 500)
    end

    # ZERO:RESCUE_OK - Control-plane action boundary with side effects across
    # the orchestrator; must return a graceful JSON error response regardless
    # of what fails during startup.
  rescue
    error ->
      Logger.error("Failed to start infrastructure: #{inspect(error)}")
      render_error(conn, "Infrastructure startup failed", 500)
  end

  @doc """
  Stops all servers gracefully.
  """
  @spec stop_infrastructure(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stop_infrastructure(conn, _params) do
    case AutoBootOrchestrator.stop_all_servers() do
      :ok ->
        data = %{
          message: "Infrastructure shutdown initiated",
          stopped_at: DateTime.utc_now()
        }

        render_success(conn, data, "Infrastructure shutdown initiated")

      {:error, reason} ->
        render_error(conn, "Failed to stop infrastructure: #{inspect(reason)}", 500)
    end

    # ZERO:RESCUE_OK - Control-plane action boundary with side effects across
    # the orchestrator; must return a graceful JSON error response regardless
    # of what fails during shutdown.
  rescue
    error ->
      Logger.error("Failed to stop infrastructure: #{inspect(error)}")
      render_error(conn, "Infrastructure shutdown failed", 500)
  end

  @doc """
  Attempts recovery of failed servers.
  """
  @spec recover_infrastructure(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def recover_infrastructure(conn, _params) do
    case AutoBootOrchestrator.recover_failed_servers() do
      :ok ->
        # Get updated status after recovery attempt
        # Give recovery a moment
        receive do
        after
          2000 -> :ok
        end

        case HealthAggregator.get_health_overview() do
          {:ok, health} ->
            recommendations = Map.get(health, :recommendations, [])

            data = %{
              message: "Recovery process completed",
              completed_at: DateTime.utc_now(),
              health_level: get_in(health, [:overall, :level]),
              recommendations: recommendations
            }

            render_success(conn, data, "Recovery process completed")

          {:error, _} ->
            data = %{
              message: "Recovery initiated but health status unclear",
              completed_at: DateTime.utc_now()
            }

            render_success(conn, data, "Recovery process initiated")
        end

      {:error, reason} ->
        render_error(conn, "Recovery failed: #{inspect(reason)}", 500)
    end

    # ZERO:RESCUE_OK - Control-plane action boundary with side effects and a
    # blocking `receive/after` wait; must return a graceful JSON error response
    # regardless of what fails during recovery.
  rescue
    error ->
      Logger.error("Failed to recover infrastructure: #{inspect(error)}")
      render_error(conn, "Recovery process failed", 500)
  end

  @doc """
  Restarts a specific server.
  """
  @spec restart_server(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def restart_server(conn, %{"name" => server_name}) do
    case ServerManager.restart_server(server_name) do
      :ok ->
        # Wait a moment and check new status
        receive do
        after
          2000 -> :ok
        end

        case ServerManager.get_server_status(server_name) do
          {:ok, status} ->
            data = %{
              message: "Server restart completed",
              server_name: server_name,
              status: status,
              restarted_at: DateTime.utc_now()
            }

            render_success(conn, data, "Server restarted successfully")

          {:error, _} ->
            data = %{
              message: "Server restart initiated",
              server_name: server_name,
              restarted_at: DateTime.utc_now()
            }

            render_success(conn, data, "Server restart initiated")
        end

      {:error, :server_not_found} ->
        render_error(conn, "Server '#{server_name}' not found", 404)

      {:error, reason} ->
        Logger.error("Failed to restart server #{server_name}: #{inspect(reason)}")
        render_error(conn, "Server restart failed", 500)
    end
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp authenticate_api_token(conn, _opts) do
    token = System.get_env("MCP_API_TOKEN")

    if token do
      case get_req_header(conn, "authorization") do
        ["Bearer " <> provided_token] when byte_size(provided_token) > 0 ->
          if Plug.Crypto.secure_compare(provided_token, token) do
            conn
          else
            conn
            |> put_status(401)
            |> render_error("Unauthorized", 401)
            |> halt()
          end

        _ ->
          conn
          |> put_status(401)
          |> render_error("Unauthorized", 401)
          |> halt()
      end
    else
      # No token configured, allow access
      conn
    end
  end

  defp get_orchestrator_status do
    case AutoBootOrchestrator.get_status() do
      %{} = status -> status
      {:error, reason} -> %{phase: :unavailable, error: reason}
    end

    # ZERO:RESCUE_OK - Defensive boundary for a GenServer-backed status call;
    # no concrete raise path currently identified in the call graph, kept to
    # guard this admin/monitoring API against future upstream contract changes.
  rescue
    error -> %{phase: :unavailable, error: inspect(error)}
  end

  defp get_servers_status do
    case ServerManager.list_servers() do
      servers when is_list(servers) ->
        Map.new(servers, fn server ->
          {server.name, Map.take(server, [:name, :type, :status, :uptime_seconds])}
        end)

      _ ->
        %{}
    end

    # ZERO:RESCUE_OK - Defensive boundary for a GenServer-backed status call;
    # no concrete raise path currently identified in the call graph, kept to
    # guard this admin/monitoring API against future upstream contract changes.
  rescue
    _ -> %{}
  end

  defp get_health_status do
    case HealthAggregator.get_health_overview() do
      {:ok, health} -> health
      {:error, reason} -> %{overall: %{level: :unavailable}, error: reason}
    end

    # ZERO:RESCUE_OK - Defensive boundary for a GenServer-backed status call;
    # no concrete raise path currently identified in the call graph, kept to
    # guard this admin/monitoring API against future upstream contract changes.
  rescue
    error -> %{overall: %{level: :unavailable}, error: inspect(error)}
  end

  defp build_status_summary(orchestrator, servers, health) do
    %{
      orchestrator_phase: Map.get(orchestrator, :phase, :unknown),
      servers_total: map_size(servers),
      servers_running: count_servers_by_status(servers, :running),
      servers_failed: count_servers_by_status(servers, [:failed, :stopped]),
      health_level: get_in(health, [:overall, :level]) || :unknown,
      health_score: get_in(health, [:overall, :score]) || 0,
      ready: Map.get(orchestrator, :phase) == :ready && get_in(health, [:overall, :level]) in [:healthy, :warning]
    }
  end

  defp count_servers_by_status(servers, status) when is_atom(status) do
    Enum.count(servers, fn {_, server} -> Map.get(server, :status) == status end)
  end

  defp count_servers_by_status(servers, statuses) when is_list(statuses) do
    Enum.count(servers, fn {_, server} -> Map.get(server, :status) in statuses end)
  end

  defp all_essential_servers_healthy?(%{servers: %{essential: %{healthy: healthy, total: total}}}) do
    healthy > 0 && healthy == total
  end

  defp all_essential_servers_healthy?(_), do: false

  # Response helpers
  defp render_success(conn, data, message \\ nil) do
    response = %{
      status: "success",
      data: data,
      timestamp: DateTime.utc_now()
    }

    response =
      if message do
        Map.put(response, :message, message)
      else
        response
      end

    json(conn, response)
  end

  defp render_error(conn, message, status_code) do
    response = %{
      status: "error",
      message: message,
      timestamp: DateTime.utc_now()
    }

    conn
    |> put_status(status_code)
    |> json(response)
  end
end
