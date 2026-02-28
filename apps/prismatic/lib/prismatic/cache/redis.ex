defmodule Prismatic.Cache.Redis do
  @moduledoc """
  Redis connection pool manager using Redix.

  Provides connection pooling, health monitoring, and basic command execution
  for Redis caching operations.

  ## Features

  - Connection pooling with configurable pool size
  - Automatic reconnection on failure
  - Health monitoring with PING checks
  - Graceful degradation when Redis unavailable
  - Telemetry events for all operations

  ## Configuration

      config :prismatic, Prismatic.Cache.Redis,
        url: System.get_env("REDIS_URL") || "redis://localhost:6379/0",
        pool_size: 10,
        timeout: 5_000,
        name: :redis

  ## Usage

      # Basic commands
      {:ok, "PONG"} = Prismatic.Cache.Redis.command(["PING"])

      # SET/GET operations
      :ok = Prismatic.Cache.Redis.command(["SET", "key", "value"])
      {:ok, "value"} = Prismatic.Cache.Redis.command(["GET", "key"])

      # Health check
      :ok = Prismatic.Cache.Redis.health_check()

  ## Graceful Degradation

  When Redis is unavailable, commands return `{:error, :redis_unavailable}`
  instead of crashing. Calling code should implement fallback logic:

      case Prismatic.Cache.Redis.command(["GET", key]) do
        {:ok, value} -> value
        {:error, :redis_unavailable} -> fetch_from_database(key)
      end
  """

  use Supervisor
  require Logger

  @type command :: [String.t() | integer()]
  @type redis_response :: {:ok, term()} | {:error, term()}

  @default_pool_size 10
  @default_timeout 5_000

  ## Client API

  @doc """
  Starts the Redis connection pool supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a Redis command using a connection from the pool.

  ## Parameters

  - `command` - Redis command as list, e.g., `["GET", "key"]`
  - `opts` - Options (timeout, etc.)

  ## Returns

  - `{:ok, result}` - Command succeeded
  - `{:error, reason}` - Command failed or Redis unavailable

  ## Examples

      iex> Prismatic.Cache.Redis.command(["PING"])
      {:ok, "PONG"}

      iex> Prismatic.Cache.Redis.command(["SET", "user:123", "data"])
      {:ok, "OK"}

      iex> Prismatic.Cache.Redis.command(["GET", "user:123"])
      {:ok, "data"}
  """
  @spec command(command(), keyword()) :: redis_response()
  def command(command, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    pool_name = get_pool_name()

    metadata = %{
      command: List.first(command),
      pool: pool_name
    }

    start_time = System.monotonic_time()

    result =
      case get_connection(pool_name) do
        {:ok, conn} ->
          try do
            Redix.command(conn, command, timeout: timeout)
          catch
            :exit, {:timeout, _} ->
              {:error, :timeout}

            :exit, reason ->
              Logger.warning("Redis command failed: #{inspect(reason)}")
              {:error, :connection_failed}
          end

        {:error, reason} ->
          {:error, reason}
      end

    duration = System.monotonic_time() - start_time

    emit_telemetry(result, metadata, duration)

    result
  end

  @doc """
  Executes a Redis pipeline (multiple commands in one round-trip).

  ## Parameters

  - `commands` - List of commands, e.g., `[["GET", "k1"], ["GET", "k2"]]`
  - `opts` - Options (timeout, etc.)

  ## Returns

  - `{:ok, results}` - List of command results
  - `{:error, reason}` - Pipeline failed

  ## Example

      iex> Prismatic.Cache.Redis.pipeline([
      ...>   ["SET", "k1", "v1"],
      ...>   ["SET", "k2", "v2"],
      ...>   ["GET", "k1"]
      ...> ])
      {:ok, ["OK", "OK", "v1"]}
  """
  @spec pipeline([command()], keyword()) :: redis_response()
  def pipeline(commands, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    pool_name = get_pool_name()

    case get_connection(pool_name) do
      {:ok, conn} ->
        try do
          Redix.pipeline(conn, commands, timeout: timeout)
        catch
          :exit, reason ->
            Logger.warning("Redis pipeline failed: #{inspect(reason)}")
            {:error, :connection_failed}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks Redis health with PING command.

  ## Returns

  - `:ok` - Redis is healthy
  - `{:error, reason}` - Redis is unhealthy or unavailable

  ## Example

      iex> Prismatic.Cache.Redis.health_check()
      :ok
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    case command(["PING"]) do
      {:ok, "PONG"} -> :ok
      {:error, reason} -> {:error, {:unhealthy, reason}}
    end
  end

  ## Supervisor Callbacks

  @impl true
  def init(opts) do
    config = get_config(opts)

    # Validate configuration
    unless Keyword.get(config, :url) do
      raise ArgumentError, "Redis URL is required. Set REDIS_URL environment variable."
    end

    pool_size = Keyword.get(config, :pool_size)

    Logger.info("Starting Redis connection pool (#{pool_size} connections)")

    # Create pool of Redix connections
    url = Keyword.get(config, :url)

    children =
      for i <- 1..pool_size do
        connection_opts = [
          host: Keyword.get(config, :host) || extract_host(url),
          port: Keyword.get(config, :port) || extract_port(url),
          database: Keyword.get(config, :database) || extract_database(url),
          password: Keyword.get(config, :password) || extract_password(url),
          timeout: Keyword.get(config, :timeout),
          name: :"redis_#{i}"
        ]

        Supervisor.child_spec(
          {Redix, connection_opts},
          id: {Redix, i}
        )
      end

    Supervisor.init(children, strategy: :one_for_one)
  end

  ## Private Functions

  defp get_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    Keyword.merge(
      [
        url: System.get_env("REDIS_URL") || "redis://localhost:6379/0",
        pool_size: @default_pool_size,
        timeout: @default_timeout
      ],
      Keyword.merge(app_config, opts)
    )
  end

  defp get_pool_name do
    :redis
  end

  defp get_connection(_pool_name) do
    config = get_config([])
    pool_size = Keyword.get(config, :pool_size)

    # Simple round-robin selection
    worker_id = :erlang.phash2(self(), pool_size) + 1
    conn_name = :"redis_#{worker_id}"

    case Process.whereis(conn_name) do
      nil ->
        {:error, :redis_unavailable}

      pid when is_pid(pid) ->
        {:ok, conn_name}
    end
  end

  defp extract_host(url) do
    uri = URI.parse(url)
    uri.host || "localhost"
  end

  defp extract_port(url) do
    uri = URI.parse(url)
    uri.port || 6379
  end

  defp extract_database(url) do
    uri = URI.parse(url)

    case uri.path do
      "/" <> db -> String.to_integer(db)
      _ -> 0
    end
  end

  defp extract_password(url) do
    uri = URI.parse(url)

    case uri.userinfo do
      ":" <> password -> password
      _ -> nil
    end
  end

  defp emit_telemetry(result, metadata, duration) do
    measurements = %{duration: duration}

    event_name =
      case result do
        {:ok, _} -> [:prismatic, :cache, :redis, :command, :success]
        {:error, _} -> [:prismatic, :cache, :redis, :command, :error]
      end

    :telemetry.execute(event_name, measurements, metadata)
  end
end
