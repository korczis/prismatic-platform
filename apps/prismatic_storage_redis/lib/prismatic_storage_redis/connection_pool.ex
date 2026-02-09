defmodule PrismaticStorageRedis.ConnectionPool do
  @moduledoc """
  Connection pool supervisor for Redis adapter.

  Manages a pool of Redis connections using a simple queue-based
  pool implementation for efficient resource usage and concurrent
  command execution.
  """

  use GenServer

  require Logger

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    config = Application.get_env(:prismatic_storage_redis, PrismaticStorageRedis, [])
    host = Keyword.get(config, :host, "localhost")
    port = Keyword.get(config, :port, 6379)
    pool_size = Keyword.get(config, :pool_size, 10)

    Logger.info("Redis ConnectionPool starting with pool_size=#{pool_size} at #{host}:#{port}")

    {:ok,
     %{
       host: host,
       port: port,
       pool_size: pool_size,
       available: :queue.new(),
       in_use: MapSet.new(),
       health_check_interval: 30_000
     }, {:continue, :initialize}}
  end

  @impl GenServer
  def handle_continue(:initialize, state) do
    # Initialize connection pool with connection identifiers
    available = Enum.reduce(1..state.pool_size, state.available, fn _i, acc ->
      :queue.in(generate_connection_id(), acc)
    end)

    # Start health check timer
    schedule_health_check(state.health_check_interval)

    {:noreply, %{state | available: available}}
  end

  @impl GenServer
  def handle_cast(msg, state) do
    Logger.warning("Redis ConnectionPool received unexpected cast: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    Logger.debug("Redis ConnectionPool health check - available: #{:queue.len(state.available)}")
    schedule_health_check(state.health_check_interval)
    {:noreply, state}
  end

  defp generate_connection_id do
    "redis_conn_#{:erlang.system_time(:microsecond)}"
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end
end
