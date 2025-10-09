defmodule PrismaticWeb.Kernel.OverviewProvider do
  @moduledoc """
  Provides real telemetry data for kernel overview dashboard.

  Replaces mock data with actual system metrics from:
  - BEAM VM telemetry (uptime, memory, CPU)
  - ETS table statistics
  - Phoenix endpoint metrics
  - Application supervisor trees

  ## Usage

      # Get all overview metrics
      {:ok, metrics} = OverviewProvider.get_overview_metrics()

      # Get specific metric categories
      {:ok, vm_metrics} = OverviewProvider.get_vm_metrics()
      {:ok, ets_metrics} = OverviewProvider.get_ets_metrics()

  ## Data Sources

  - `:telemetry` events from Phoenix and BEAM
  - `:erlang.statistics/1` for VM stats
  - `:ets.info/1` for memory usage
  - Process registry information
  """

  require Logger

  @type metrics :: %{
          vm: map(),
          ets: map(),
          phoenix: map(),
          processes: map(),
          timestamp: DateTime.t()
        }

  @doc """
  Gets comprehensive overview metrics for the kernel dashboard.

  ## Examples

      iex> PrismaticWeb.Kernel.OverviewProvider.get_overview_metrics()
      {:ok, %{
        vm: %{uptime_seconds: 3600, memory_mb: 45.2},
        ets: %{table_count: 12, memory_mb: 8.5},
        phoenix: %{endpoint_status: :ok, request_count: 1542},
        processes: %{count: 342, message_queue_len: 0},
        timestamp: ~U[2025-10-09 15:30:00Z]
      }}
  """
  @spec get_overview_metrics() :: {:ok, metrics()} | {:error, term()}
  def get_overview_metrics do
    try do
      metrics = %{
        vm: get_vm_metrics(),
        ets: get_ets_metrics(),
        phoenix: get_phoenix_metrics(),
        processes: get_process_metrics(),
        timestamp: DateTime.utc_now()
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("Failed to collect overview metrics: #{inspect(error)}")
        {:error, {:collection_failed, error}}
    end
  end

  @doc """
  Gets BEAM VM metrics including uptime, memory, and CPU information.

  ## Examples

      iex> PrismaticWeb.Kernel.OverviewProvider.get_vm_metrics()
      %{
        uptime_seconds: 3600,
        memory_mb: 45.2,
        cpu_cores: 8,
        schedulers: 8,
        garbage_collections: 1542
      }
  """
  @spec get_vm_metrics() :: map()
  def get_vm_metrics do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    memory_bytes = :erlang.memory(:total)
    {gcs, _words_reclaimed, _} = :erlang.statistics(:garbage_collection)

    %{
      uptime_seconds: div(uptime_ms, 1000),
      memory_mb: Float.round(memory_bytes / 1_048_576, 1),
      memory_atoms_mb: Float.round(:erlang.memory(:atom) / 1_048_576, 1),
      memory_processes_mb: Float.round(:erlang.memory(:processes) / 1_048_576, 1),
      memory_system_mb: Float.round(:erlang.memory(:system) / 1_048_576, 1),
      cpu_cores: :erlang.system_info(:logical_processors_available) || 0,
      schedulers: :erlang.system_info(:schedulers),
      garbage_collections: gcs,
      otp_release: :erlang.system_info(:otp_release) |> to_string(),
      erts_version: :erlang.system_info(:version) |> to_string()
    }
  end

  @doc """
  Gets ETS table statistics including count and memory usage.

  ## Examples

      iex> PrismaticWeb.Kernel.OverviewProvider.get_ets_metrics()
      %{
        table_count: 12,
        memory_mb: 8.5,
        largest_table: :some_table,
        tables: [...]
      }
  """
  @spec get_ets_metrics() :: map()
  def get_ets_metrics do
    tables = :ets.all()
    table_count = length(tables)

    table_details =
      tables
      |> Enum.map(&get_ets_table_info/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.memory_bytes, :desc)

    total_memory = Enum.sum(Enum.map(table_details, & &1.memory_bytes))

    largest_table =
      case table_details do
        [largest | _] -> largest.name
        [] -> nil
      end

    %{
      table_count: table_count,
      memory_mb: Float.round(total_memory / 1_048_576, 1),
      largest_table: largest_table,
      tables: Enum.take(table_details, 10)  # Top 10 tables by memory
    }
  end

  @doc """
  Gets Phoenix endpoint and application metrics.

  ## Examples

      iex> PrismaticWeb.Kernel.OverviewProvider.get_phoenix_metrics()
      %{
        endpoint_status: :ok,
        application_status: :started,
        pubsub_status: :ok
      }
  """
  @spec get_phoenix_metrics() :: map()
  def get_phoenix_metrics do
    endpoint_status = check_endpoint_status()
    app_status = check_application_status()
    pubsub_status = check_pubsub_status()

    %{
      endpoint_status: endpoint_status,
      application_status: app_status,
      pubsub_status: pubsub_status,
      applications: get_loaded_applications()
    }
  end

  @doc """
  Gets process statistics including counts and message queues.

  ## Examples

      iex> PrismaticWeb.Kernel.OverviewProvider.get_process_metrics()
      %{
        count: 342,
        limit: 262144,
        message_queue_len: 0,
        run_queue: 0
      }
  """
  @spec get_process_metrics() :: map()
  def get_process_metrics do
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)
    run_queue = :erlang.statistics(:run_queue)

    # Get message queue lengths
    total_message_queue_len =
      Process.list()
      |> Enum.map(&Process.info(&1, :message_queue_len))
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&elem(&1, 1))
      |> Enum.sum()

    %{
      count: process_count,
      limit: process_limit,
      utilization_percent: Float.round(process_count / process_limit * 100, 1),
      message_queue_len: total_message_queue_len,
      run_queue: run_queue
    }
  end

  # Private functions

  defp get_ets_table_info(table) do
    try do
      info = :ets.info(table)

      if info do
        %{
          name: table,
          size: info[:size] || 0,
          memory_bytes: (info[:memory] || 0) * :erlang.system_info(:wordsize),
          type: info[:type] || :unknown,
          owner: info[:owner] || :unknown
        }
      else
        nil
      end
    rescue
      _ -> nil
    end
  end

  defp check_endpoint_status do
    try do
      if Process.whereis(PrismaticWeb.Endpoint) do
        :ok
      else
        :stopped
      end
    rescue
      _ -> :error
    end
  end

  defp check_application_status do
    case Application.get_application(__MODULE__) do
      nil -> :not_loaded
      app ->
        case Application.get_key(app, :started_at) do
          {:ok, _} -> :started
          _ -> :loaded
        end
    end
  end

  defp check_pubsub_status do
    try do
      if Process.whereis(PrismaticWeb.PubSub) do
        :ok
      else
        :stopped
      end
    rescue
      _ -> :error
    end
  end

  defp get_loaded_applications do
    Application.loaded_applications()
    |> Enum.filter(fn {app, _, _} ->
      app_name = to_string(app)
      String.starts_with?(app_name, "prismatic")
    end)
    |> Enum.map(fn {app, description, version} ->
      %{
        name: app,
        description: to_string(description),
        version: to_string(version),
        status: get_app_status(app)
      }
    end)
  end

  defp get_app_status(app) do
    case Application.get_key(app, :started_at) do
      {:ok, _} -> :started
      _ -> :loaded
    end
  end
end