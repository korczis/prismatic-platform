defmodule PrismaticHawkeye.Enrichment.Monitor do
  @moduledoc """
  Monitoring utilities for enrichment services.

  Provides health checks and observability for the enrichment supervision tree.
  """

  require Logger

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
  """
  @spec monitor(interval: non_neg_integer()) :: :ok
  def monitor(opts \\ [interval: 5000]) do
    interval = Keyword.get(opts, :interval, 5000)

    spawn(fn ->
      monitor_loop(interval)
    end)

    :ok
  end

  # Private functions

  defp print_service_info(info) when is_map(info) do
    Enum.each(info, fn {key, value} ->
      IO.puts("  #{key}: #{inspect(value)}")
    end)
  end

  defp monitor_loop(interval) do
    health = check_all()

    Enum.each(health, fn {service, status} ->
      case status do
        :ok ->
          Logger.debug("[Monitor] #{service} is healthy")
        {:error, reason} ->
          Logger.warning("[Monitor] #{service} is unhealthy", reason: reason)
      end
    end)

    Process.sleep(interval)
    monitor_loop(interval)
  end
end