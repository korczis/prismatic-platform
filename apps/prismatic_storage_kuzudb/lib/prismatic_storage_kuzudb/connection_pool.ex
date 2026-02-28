defmodule PrismaticStorageKuzudb.ConnectionPool do
  @moduledoc """
  Connection pool supervisor for KuzuDB adapter.

  Manages a pool of KuzuDB connections for efficient resource usage and
  concurrent query execution.
  """

  use GenServer

  require Logger

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    config = Application.get_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb, [])
    db_path = Keyword.get(config, :db_path, "priv/kuzudb")
    pool_size = Keyword.get(config, :pool_size, 10)

    Logger.info("KuzuDB ConnectionPool starting with pool_size=#{pool_size} at #{db_path}")

    {:ok,
     %{
       db_path: db_path,
       pool_size: pool_size,
       available: :queue.new(),
       in_use: MapSet.new(),
       health_check_interval: 30_000
     }, {:continue, :initialize}}
  end

  @impl GenServer
  def handle_continue(:initialize, state) do
    # Initialize connection pool
    available = Enum.reduce(1..state.pool_size, state.available, fn _i, acc ->
      :queue.in(generate_connection_id(), acc)
    end)

    # Start health check timer
    schedule_health_check(state.health_check_interval)

    {:noreply, %{state | available: available}}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    Logger.debug("KuzuDB ConnectionPool health check - available: #{:queue.len(state.available)}")
    schedule_health_check(state.health_check_interval)
    {:noreply, state}
  end

  defp generate_connection_id do
    "kuzu_conn_#{:erlang.system_time(:microsecond)}"
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end
end
