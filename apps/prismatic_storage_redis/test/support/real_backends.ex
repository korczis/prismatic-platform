defmodule PrismaticStorage.Test.RealBackends do
  @moduledoc """
  Real backend test infrastructure for Redis storage adapter integration testing.

  This module provides setup and teardown functionality for real Redis backends
  used in integration tests. It can use either:
  - A local Redis instance (if available)
  - Docker container via Testcontainers (if Docker is available)
  - Simulated in-memory backend (fallback)

  ## Usage

      # In test setup
      {:ok, connection_params} = RealBackends.setup_redis()

      # Create adapter with real connection
      {:ok, conn} = Redix.start_link(connection_params)

      # In test teardown
      RealBackends.cleanup_all()
  """

  require Logger

  @doc """
  Sets up a Redis connection for adapter testing.

  Attempts to connect in this order:
  1. Local Redis on localhost:6379
  2. Docker container (if Testcontainers available)
  3. Returns error if neither available

  Returns connection parameters for creating a Redix connection.

  ## Examples

      {:ok, connection_params} = RealBackends.setup_redis()
      {:ok, conn} = Redix.start_link(connection_params)

  """
  @spec setup_redis() :: {:ok, keyword()} | {:error, term()}
  def setup_redis do
    Logger.info("[RealBackends] Setting up Redis connection...")

    # Try local Redis first
    local_params = [host: "localhost", port: 6379, database: 15]

    case try_local_redis(local_params) do
      {:ok, conn} ->
        # Clean the test database
        Redix.command!(conn, ["FLUSHDB"])
        Redix.stop(conn)
        Logger.info("[RealBackends] Using local Redis at localhost:6379 (database 15)")
        {:ok, local_params}

      {:error, _reason} ->
        # Try Docker container if Testcontainers is available
        try_docker_redis()
    end
  end

  @doc """
  Sets up a mock Redis backend for unit testing without real Redis.

  Returns mock connection parameters that indicate simulation mode.
  """
  @spec setup_redis_mock() :: {:ok, keyword()}
  def setup_redis_mock do
    Logger.info("[RealBackends] Using mock Redis backend")
    {:ok, [mode: :simulation, host: "mock", port: 0]}
  end

  @doc """
  Cleans up all test backend resources.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    Logger.info("[RealBackends] Cleaning up test backends...")
    :ok
  end

  @doc """
  Checks if a real Redis backend is available.
  """
  @spec redis_available?() :: boolean()
  def redis_available? do
    case try_local_redis([host: "localhost", port: 6379]) do
      {:ok, conn} ->
        Redix.stop(conn)
        true

      {:error, _} ->
        false
    end
  end

  # Private functions

  defp try_local_redis(params) do
    case Redix.start_link(params) do
      {:ok, conn} ->
        case Redix.command(conn, ["PING"]) do
          {:ok, "PONG"} -> {:ok, conn}
          error ->
            Redix.stop(conn)
            {:error, error}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp try_docker_redis do
    # Check if Testcontainers is available at runtime
    # Using apply/3 to avoid compile-time module resolution
    if Code.ensure_loaded?(Testcontainers.RedisContainer) and
       Code.ensure_loaded?(Testcontainers.Container) do
      Logger.info("[RealBackends] Attempting Docker Redis via Testcontainers...")

      try do
        # Use apply to avoid compile-time warning about undefined modules
        container_result =
          Testcontainers.RedisContainer
          |> apply(:new, [])
          |> then(fn container -> apply(Testcontainers.Container, :start, [container]) end)

        case container_result do
          {:ok, container} ->
            connection_params = [
              host: apply(Testcontainers.Container, :host, [container]),
              port: apply(Testcontainers.Container, :mapped_port, [container, 6379]),
              database: 0
            ]

            # Verify connection
            case Redix.start_link(connection_params) do
              {:ok, conn} ->
                Redix.command!(conn, ["FLUSHALL"])
                Redix.stop(conn)
                Logger.info("[RealBackends] Docker Redis ready at #{Keyword.get(connection_params, :host)}:#{Keyword.get(connection_params, :port)}")
                {:ok, connection_params}

              {:error, reason} ->
                Logger.error("[RealBackends] Failed to connect to Docker Redis: #{inspect(reason)}")
                {:error, reason}
            end

          {:error, reason} ->
            Logger.error("[RealBackends] Failed to start Docker Redis: #{inspect(reason)}")
            {:error, reason}
        end
      rescue
        e ->
          Logger.warning("[RealBackends] Docker Redis unavailable: #{inspect(e)}")
          {:error, :docker_unavailable}
      end
    else
      Logger.warning("[RealBackends] Testcontainers not available")
      {:error, :testcontainers_not_available}
    end
  end
end
