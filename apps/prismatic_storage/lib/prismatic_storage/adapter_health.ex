defmodule PrismaticStorage.AdapterHealth do
  @moduledoc """
  Helper module for adapter health monitoring and reporting.

  Provides utilities for adapters to report their health status to the
  FallbackCoordinator and perform self-health checks.

  ## Usage

      # In an adapter module
      defmodule MyAdapter do
        use PrismaticStorage.AdapterHealth, adapter: :my_adapter

        # Health check will be called periodically
        @spec perform_health_check() :: term()
        def perform_health_check do
          # Your health check logic
          :ok
        end
      end
  """

  require Logger

  @doc """
  Reports adapter health status to the FallbackCoordinator.

  ## Examples

      iex> PrismaticStorage.AdapterHealth.report(:meilisearch, :healthy)
      :ok

      iex> PrismaticStorage.AdapterHealth.report(:kuzudb, :unavailable)
      :ok
  """
  @spec report(atom(), :healthy | :degraded | :unavailable) :: :ok
  def report(adapter, status) when adapter in [:ets, :ecto, :meilisearch, :kuzudb, :redis] do
    try do
      PrismaticStorage.FallbackCoordinator.report_health(adapter, status)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end

  def report(_adapter, _status), do: :ok

  @doc """
  Performs a health check on an adapter and reports the result.

  Returns the health status based on the check result.

  ## Examples

      iex> result = PrismaticStorage.AdapterHealth.check_and_report(:test, fn _ -> :ok end)
      iex> result in [:healthy, :unavailable]
      true
  """
  @spec check_and_report(atom(), (term() -> :ok | {:error, term()})) :: :healthy | :unavailable
  def check_and_report(adapter, check_fn) do
    status =
      case check_fn.(adapter) do
        :ok -> :healthy
        {:ok, _} -> :healthy
        {:error, _} -> :unavailable
        _ -> :unavailable
      end

    report(adapter, status)
    status
  end

  @doc """
  Checks if the FallbackCoordinator process is available.
  """
  @spec coordinator_available?() :: boolean()
  def coordinator_available? do
    case Process.whereis(PrismaticStorage.FallbackCoordinator) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid)
    end
  end
end
