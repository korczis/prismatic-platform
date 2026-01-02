defmodule PrismaticHawkeye.Enrichment.Monitor do
  @moduledoc """
  Monitoring utilities for enrichment services.

  Provides health checks and observability for the enrichment supervision tree.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the monitor process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticHawkeye.Enrichment.Monitor.start_link(arg_1)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.start_link(arg_2)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks the health of all enrichment services.
  """
  @spec check_all() :: %{atom() => :ok | {:error, term()}}
  def check_all do
    %{
      ipinfo_server: check_ipinfo_server()
    }
  end

  @doc """
  Checks if IPInfo server is running and healthy.
  """
  @spec check_ipinfo_server() :: :ok | {:error, term()}
  def check_ipinfo_server do
    case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
      [{pid, _}] ->
        if Process.alive?(pid) do
          # Try to perform a health check
          PrismaticHawkeye.Enrichment.IPInfoServer.health_check()
        else
          {:error, :process_dead}
        end
      [] ->
        {:error, :not_registered}
    end
  end

  @doc """
  Gets detailed status of all enrichment services.
  """
  @spec get_status() :: map()
  def get_status do
    %{
      ipinfo_server: get_ipinfo_status()
    }
  end

  @doc """
  Gets detailed status of IPInfo server.
  """
  @spec get_ipinfo_status() :: map()
  def get_ipinfo_status do
    case Registry.lookup(PrismaticHawkeye.Registry, :ipinfo_server) do
      [{pid, _}] ->
        if Process.alive?(pid) do
          stats = PrismaticHawkeye.Enrichment.IPInfoServer.get_stats()
          Map.put(stats, :pid, pid)
        else
          %{status: :dead, pid: pid}
        end
      [] ->
        %{status: :not_registered}
    end
  end

  @doc """
  Prints a formatted status report to the console.
  """
  @spec print_status() :: :ok
  def print_status do
    status = get_status()

    IO.puts("\n=== Enrichment Services Status ===\n")

    Enum.each(status, fn {service, info} ->
      IO.puts("#{service}:")
      print_service_info(info)
      IO.puts("")
    end)

    :ok
  end

  @doc """
  Monitors enrichment services and logs any issues.

  For backward compatibility, this now ensures the monitor GenServer is running.
  """
  @spec monitor(interval: non_neg_integer()) :: :ok
  @doc """
  Executes monitor.

    iex> PrismaticHawkeye.Enrichment.Monitor.monitor(arg_1)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.monitor(arg_2)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.monitor(arg_3)
    result
  """
  def monitor(opts \\ [interval: 5000]) do
    case Process.whereis(__MODULE__) do
      nil ->
        # Start the monitor if not already running
        {:ok, _pid} = start_link(opts)
        :ok
      _pid ->
        # Already running
        :ok
    end
  end

  # GenServer callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticHawkeye.Enrichment.Monitor.init([])
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.init([])
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.init([])
    result
  """
  def init(opts) do
    interval = Keyword.get(opts, :interval, 5000)

    # Schedule the first tick
    Process.send_after(self(), :tick, interval)

    {:ok, %{interval: interval}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info.

    iex> PrismaticHawkeye.Enrichment.Monitor.handle_info(:value, match_1)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.handle_info(:value, match_2)
    result

    iex> PrismaticHawkeye.Enrichment.Monitor.handle_info(:value, match_3)
    result
  """
  def handle_info(:tick, %{interval: interval} = state) do
    # Perform the monitoring work
    perform_health_check()

    # Schedule the next tick
    Process.send_after(self(), :tick, interval)

    {:noreply, state}
  end

  # Private functions

  defp print_service_info(info) when is_map(info) do
    Enum.each(info, fn {key, value} ->
      IO.puts("  #{key}: #{inspect(value)}")
    end)
  end

  defp perform_health_check do
    health = check_all()

    Enum.each(health, fn {service, status} ->
      case status do
        :ok ->
          Logger.debug("[Monitor] #{service} is healthy")
        {:error, reason} ->
          Logger.warning("[Monitor] #{service} is unhealthy", reason: reason)
      end
    end)
  end
end