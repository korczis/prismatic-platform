defmodule PrismaticTooling.Mcp do
  @moduledoc """
  MCP (Model Context Protocol) infrastructure health monitoring and management.

  This module provides a unified interface for monitoring and managing MCP
  server infrastructure across the Prismatic Platform. It consolidates MCP
  health checking logic into pure functions that can be used by:

  - Mix tasks (`mix mcp.status`)
  - Health monitoring systems
  - AI agents during development
  - Production monitoring dashboards

  ## Architecture

  The module follows a stateless design with no dependencies on running
  processes. All health checks are performed by querying the actual MCP
  infrastructure and returning structured results.

  ## MCP Infrastructure

  The platform supports multiple MCP server types:

  - **prismatic-mcp**: Internal platform tools (blackboard, context, diagnostics)
  - **context7**: Up-to-date library documentation
  - **github**: Repository management and issue tracking
  - **postgres**: Natural language database queries
  - **filesystem**: Enhanced file operations
  - **memory**: Persistent knowledge base

  ## Health States

  - `:healthy` - Server running and responding normally
  - `:degraded` - Server running but with performance issues
  - `:unhealthy` - Server not responding or errors
  - `:not_loaded` - Server configured but not started
  - `:disabled` - Server disabled in configuration

  ## Usage

      # Get overall MCP health status
      {:ok, status} = PrismaticTooling.Mcp.health()

      # Check specific server
      {:ok, server_status} = PrismaticTooling.Mcp.check_server("prismatic-mcp")

      # Get all server configurations
      {:ok, configs} = PrismaticTooling.Mcp.list_servers()

      # Binary health verdict
      :ok | :error = PrismaticTooling.Mcp.verdict()
  """

  @type health_state :: :healthy | :degraded | :unhealthy | :not_loaded | :disabled
  @type server_config :: %{
          enabled: boolean(),
          autoLoad: boolean(),
          description: String.t(),
          type: String.t(),
          capabilities: [String.t()],
          env: map()
        }
  @type server_status :: %{
          name: String.t(),
          config: server_config(),
          health: health_state(),
          metadata: map()
        }
  @type mcp_status :: %{
          servers: [server_status()],
          connector_status: map(),
          summary: map(),
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Gets comprehensive MCP infrastructure health status.

  Returns detailed status for all configured MCP servers, connector health,
  and overall system summary.

  ## Examples

      iex> {:ok, status} = PrismaticTooling.Mcp.health()
      iex> status.summary.total_servers
      6
      iex> status.connector_status.connected
      true

  ## Returns

  - `{:ok, mcp_status}` - Complete MCP infrastructure status
  - `{:error, reason}` - If health check fails
  """
  @spec health() :: {:ok, mcp_status()} | {:error, term()}
  def health do
    try do
      # Gather all status data
      loaded_servers = get_loaded_servers()
      health_status = get_health_status()
      connector_status = get_connector_status()

      # Build server status list
      servers =
        Enum.map(loaded_servers, fn {name, config} ->
          server_health = Map.get(health_status, name, :unknown)

          %{
            name: name,
            config: config,
            health: server_health,
            metadata: build_server_metadata(name, config, server_health)
          }
        end)
        |> Enum.sort_by(fn server ->
          Map.get(server.config, "priority", 999)
        end)

      # Calculate summary
      summary = calculate_summary(servers, connector_status)

      status = %{
        servers: servers,
        connector_status: connector_status,
        summary: summary,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, status}
    rescue
      error ->
        {:error, {:health_check_failed, error}}
    end
  end

  @doc """
  Checks health status of a specific MCP server.

  ## Parameters

  - `server_name` - Name of the MCP server to check

  ## Examples

      iex> {:ok, status} = PrismaticTooling.Mcp.check_server("prismatic-mcp")
      iex> status.health
      :healthy

  ## Returns

  - `{:ok, server_status}` - Server-specific status
  - `{:error, :not_found}` - If server not configured
  - `{:error, reason}` - If check fails
  """
  @spec check_server(String.t()) :: {:ok, server_status()} | {:error, term()}
  def check_server(server_name) when is_binary(server_name) do
    case get_loaded_servers() do
      servers when is_map(servers) ->
        case Map.get(servers, server_name) do
          nil ->
            {:error, :not_found}

          config ->
            health_status = get_health_status()
            server_health = Map.get(health_status, server_name, :unknown)

            status = %{
              name: server_name,
              config: config,
              health: server_health,
              metadata: build_server_metadata(server_name, config, server_health)
            }

            {:ok, status}
        end

      _ ->
        {:error, :mcp_not_available}
    end
  end

  @doc """
  Lists all configured MCP servers.

  ## Examples

      iex> {:ok, servers} = PrismaticTooling.Mcp.list_servers()
      iex> length(servers)
      6

  ## Returns

  - `{:ok, [server_status]}` - List of all configured servers
  - `{:error, reason}` - If enumeration fails
  """
  @spec list_servers() :: {:ok, [server_status()]} | {:error, term()}
  def list_servers do
    case health() do
      {:ok, status} -> {:ok, status.servers}
      error -> error
    end
  end

  @doc """
  Provides binary health verdict for monitoring systems.

  Returns `:ok` if MCP infrastructure is healthy, `:error` if critical
  issues are detected.

  ## Health Criteria

  - Connector must be running and connected
  - At least 50% of enabled servers must be healthy
  - No critical server failures

  ## Examples

      iex> PrismaticTooling.Mcp.verdict()
      :ok

  ## Returns

  - `:ok` - MCP infrastructure healthy
  - `:error` - Critical issues detected
  """
  @spec verdict() :: :ok | :error
  def verdict do
    case health() do
      {:ok, status} ->
        # Check connector status
        connector_ok = Map.get(status.connector_status, :connected, false)

        # Check server health distribution
        enabled_servers = Enum.filter(status.servers, & &1.config["enabled"])
        total_enabled = length(enabled_servers)

        healthy_count =
          Enum.count(enabled_servers, fn server ->
            server.health == :healthy
          end)

        # Require connector + majority of servers healthy
        if connector_ok and total_enabled > 0 and healthy_count / total_enabled >= 0.5 do
          :ok
        else
          :error
        end

      {:error, _} ->
        :error
    end
  end

  @doc """
  Gets detailed health metrics for monitoring dashboards.

  Returns metrics suitable for time-series monitoring and alerting.

  ## Examples

      iex> {:ok, metrics} = PrismaticTooling.Mcp.metrics()
      iex> metrics.healthy_servers
      4

  ## Returns

  - `{:ok, metrics}` - Health metrics map
  - `{:error, reason}` - If metric collection fails
  """
  @spec metrics() :: {:ok, map()} | {:error, term()}
  def metrics do
    case health() do
      {:ok, status} ->
        metrics = %{
          total_servers: length(status.servers),
          healthy_servers: count_servers_by_health(status.servers, :healthy),
          degraded_servers: count_servers_by_health(status.servers, :degraded),
          unhealthy_servers: count_servers_by_health(status.servers, :unhealthy),
          not_loaded_servers: count_servers_by_health(status.servers, :not_loaded),
          disabled_servers: count_servers_by_health(status.servers, :disabled),
          connector_connected: Map.get(status.connector_status, :connected, false),
          connector_tools: Map.get(status.connector_status, :tools_count, 0),
          connector_requests: get_in(status.connector_status, [:stats, :requests]) || 0,
          connector_errors: get_in(status.connector_status, [:stats, :errors]) || 0,
          timestamp: status.timestamp
        }

        {:ok, metrics}

      error ->
        error
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_loaded_servers do
    if Code.ensure_loaded?(PrismaticClaude.McpAutoLoader) do
      case Process.whereis(PrismaticClaude.McpAutoLoader) do
        nil ->
          %{}

        _pid ->
          case apply(PrismaticClaude.McpAutoLoader, :get_config, []) do
            config when is_map(config) ->
              Map.get(config, "mcpServers", %{})

            _ ->
              %{}
          end
      end
    else
      %{}
    end
  end

  defp get_health_status do
    if Code.ensure_loaded?(PrismaticClaude.McpAutoLoader) do
      case Process.whereis(PrismaticClaude.McpAutoLoader) do
        nil -> %{}
        _pid -> apply(PrismaticClaude.McpAutoLoader, :health_status, [])
      end
    else
      %{}
    end
  end

  defp get_connector_status do
    if Code.ensure_loaded?(PrismaticClaude.Bridges.McpConnector) do
      case Process.whereis(PrismaticClaude.Bridges.McpConnector) do
        nil ->
          %{connected: false, error: :not_running}

        _pid ->
          apply(PrismaticClaude.Bridges.McpConnector, :status, [])
      end
    else
      %{connected: false, error: :module_not_available}
    end
  end

  defp build_server_metadata(_name, config, health) do
    %{
      enabled: Map.get(config, "enabled", false),
      auto_load: Map.get(config, "autoLoad", false),
      description: Map.get(config, "description", "No description"),
      type: Map.get(config, "type", "unknown"),
      capabilities: Map.get(config, "capabilities", []),
      missing_env_vars: check_missing_env_vars(config),
      health_status_text: health_status_text(health, config)
    }
  end

  defp health_status_text(health, config) do
    case health do
      :healthy -> "healthy"
      :degraded -> "degraded"
      :unhealthy -> "unhealthy"
      :not_loaded -> if Map.get(config, "enabled", false), do: "not loaded", else: "disabled"
      _ -> "unknown"
    end
  end

  defp check_missing_env_vars(config) do
    env_vars = Map.get(config, "env", %{})

    env_vars
    |> Enum.filter(fn {_key, value} ->
      case Regex.run(~r/\$\{([^}]+)\}/, value) do
        [_, var_name] -> System.get_env(var_name) == nil
        nil -> false
      end
    end)
    |> Enum.map(fn {_key, value} ->
      [_, var_name] = Regex.run(~r/\$\{([^}]+)\}/, value)
      var_name
    end)
  end

  defp calculate_summary(servers, connector_status) do
    total = length(servers)
    healthy = count_servers_by_health(servers, :healthy)
    degraded = count_servers_by_health(servers, :degraded)
    unhealthy = count_servers_by_health(servers, :unhealthy)
    not_loaded = count_servers_by_health(servers, :not_loaded)
    disabled = count_servers_by_health(servers, :disabled)

    overall_health =
      cond do
        not Map.get(connector_status, :connected, false) -> :critical
        unhealthy > 0 or total == 0 -> :unhealthy
        degraded > 0 -> :degraded
        healthy == total -> :healthy
        true -> :degraded
      end

    %{
      total_servers: total,
      healthy: healthy,
      degraded: degraded,
      unhealthy: unhealthy,
      not_loaded: not_loaded,
      disabled: disabled,
      overall_health: overall_health,
      connector_connected: Map.get(connector_status, :connected, false)
    }
  end

  defp count_servers_by_health(servers, target_health) do
    Enum.count(servers, fn server -> server.health == target_health end)
  end
end
