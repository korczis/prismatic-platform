defmodule PrismaticStorage.Test.RealBackends do
  @moduledoc """
  Real backend test infrastructure for storage adapter integration testing.

  This module manages Docker containers for real storage backends:
  - PostgreSQL for Ecto adapter testing
  - Redis for Redis adapter testing
  - Meilisearch for Meilisearch adapter testing
  - KuzuDB for KuzuDB adapter testing

  Uses Testcontainers for reliable Docker container lifecycle management.
  """

  alias Testcontainers.Container
  alias Testcontainers.PostgresContainer
  alias Testcontainers.RedisContainer
  alias Testcontainers.GenericContainer

  require Logger

  @doc """
  Sets up a PostgreSQL container for Ecto adapter testing.

  Returns connection parameters for creating PrismaticStorageEcto adapter.
  """
  @spec setup_postgres() :: {:ok, keyword()} | {:error, term()}
  def setup_postgres do
    Logger.info("[RealBackends] Starting PostgreSQL container...")

    container_config = %{
      image: "postgres:16-alpine",
      environment: %{
        "POSTGRES_DB" => "prismatic_test",
        "POSTGRES_USER" => "prismatic",
        "POSTGRES_PASSWORD" => "prismatic_test_pass"
      },
      wait_strategy: [:log, :port]
    }

    case PostgresContainer.new()
         |> PostgresContainer.with_image(container_config.image)
         |> PostgresContainer.with_environment(container_config.environment)
         |> Container.start() do
      {:ok, container} ->
        connection_params = [
          hostname: Container.get_host(container),
          port: Container.get_mapped_port(container, 5432),
          database: "prismatic_test",
          username: "prismatic",
          password: "prismatic_test_pass",
          pool: Ecto.Adapters.SQL.Sandbox,
          pool_size: 1
        ]

        Logger.info("[RealBackends] PostgreSQL ready at #{connection_params[:hostname]}:#{connection_params[:port]}")
        {:ok, connection_params}

      {:error, reason} ->
        Logger.error("[RealBackends] Failed to start PostgreSQL: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Sets up a Redis container for Redis adapter testing.

  Returns connection parameters for creating PrismaticStorageRedis adapter.
  """
  @spec setup_redis() :: {:ok, keyword()} | {:error, term()}
  def setup_redis do
    Logger.info("[RealBackends] Starting Redis container...")

    config = [
      image: "redis:7-alpine",
      environment: %{},
      wait_strategy: [:port]
    ]

    case RedisContainer.new(config) |> Container.start() do
      {:ok, container} ->
        connection_params = [
          host: Container.get_host(container),
          port: Container.get_mapped_port(container, 6379),
          database: 0
        ]

        # Verify Redis connection
        case Redix.start_link(connection_params) do
          {:ok, conn} ->
            # Flush all data to start clean
            Redix.command!(conn, ["FLUSHALL"])
            Redix.stop(conn)

            Logger.info("[RealBackends] Redis ready at #{connection_params[:host]}:#{connection_params[:port]}")
            {:ok, connection_params}

          {:error, reason} ->
            Logger.error("[RealBackends] Failed to connect to Redis: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("[RealBackends] Failed to start Redis: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Sets up a Meilisearch container for Meilisearch adapter testing.

  Returns connection parameters for creating PrismaticStorageMeilisearch adapter.
  """
  @spec setup_meilisearch() :: {:ok, keyword()} | {:error, term()}
  def setup_meilisearch do
    Logger.info("[RealBackends] Starting Meilisearch container...")

    case GenericContainer.new("getmeili/meilisearch:v1.5")
         |> GenericContainer.with_environment(%{
           "MEILI_ENV" => "development",
           "MEILI_NO_ANALYTICS" => "true"
         })
         |> GenericContainer.with_exposed_port(7700)
         |> GenericContainer.with_wait_strategy(:port)
         |> Container.start() do
      {:ok, container} ->
        host = Container.get_host(container)
        port = Container.get_mapped_port(container, 7700)
        base_url = "http://#{host}:#{port}"

        # Verify Meilisearch is ready
        case health_check_meilisearch(base_url) do
          :ok ->
            connection_params = [
              base_url: base_url,
              api_key: nil,
              index_name: "prismatic_test"
            ]

            Logger.info("[RealBackends] Meilisearch ready at #{base_url}")
            {:ok, connection_params}

          {:error, reason} ->
            Logger.error("[RealBackends] Meilisearch health check failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("[RealBackends] Failed to start Meilisearch: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Sets up a temporary DuckDB file for DuckDB adapter testing.

  Returns file path for creating PrismaticStorageDuckdb adapter.
  """
  @spec setup_duckdb() :: {:ok, String.t()} | {:error, term()}
  def setup_duckdb do
    Logger.info("[RealBackends] Creating temporary DuckDB file...")

    case Briefly.create(extname: ".duckdb") do
      {:ok, temp_path} ->
        Logger.info("[RealBackends] DuckDB ready at #{temp_path}")
        {:ok, temp_path}

      {:error, reason} ->
        Logger.error("[RealBackends] Failed to create DuckDB file: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Sets up a temporary ETS table for ETS adapter testing.

  Returns table reference for creating PrismaticStorageEts adapter.
  """
  @spec setup_ets() :: {:ok, keyword()}
  def setup_ets do
    Logger.info("[RealBackends] Creating ETS table...")

    table_name = :"test_#{System.unique_integer([:positive])}"

    connection_params = [
      table_name: table_name,
      options: [:named_table, :public, {:read_concurrency, true}]
    ]

    Logger.info("[RealBackends] ETS ready with table #{table_name}")
    {:ok, connection_params}
  end

  @doc """
  Tears down all test backend containers and cleans up resources.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    Logger.info("[RealBackends] Cleaning up all test backends...")

    # Testcontainers automatically cleans up containers when the test process exits
    # Additional cleanup can be added here if needed

    :ok
  end

  # Private helper functions

  defp health_check_meilisearch(base_url, retries \\ 10) do
    case HTTPoison.get("#{base_url}/health") do
      {:ok, %{status_code: 200}} -> :ok
      {:ok, %{status_code: status}} when retries > 0 ->
        Logger.debug("[RealBackends] Meilisearch not ready (#{status}), retrying...")
        receive do
{:cancel_operation} -> {:error, :operation_cancelled}
after
1000 -> :ok
end
        health_check_meilisearch(base_url, retries - 1)
      {:error, reason} when retries > 0 ->
        Logger.debug("[RealBackends] Meilisearch connection failed, retrying...")
        receive do
{:cancel_operation} -> {:error, :operation_cancelled}
after
1000 -> :ok
end
        health_check_meilisearch(base_url, retries - 1)
      _ ->
        {:error, :health_check_failed}
    end
  end
end
