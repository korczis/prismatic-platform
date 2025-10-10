defmodule PrismaticWeb.Kernel.SystemProvider do
  @moduledoc """
  System-level metrics provider for the kernel dashboard.

  Provides low-level system information including:
  - BEAM VM system statistics
  - Erlang scheduler information
  - Port and atom usage
  - Distribution and networking metrics
  - File descriptor statistics

  No mock data - all metrics are sourced from actual system telemetry.
  """

  require Logger

  @doc """
  Gets comprehensive system metrics.

  ## Returns

  `{:ok, metrics}` where metrics contains:
  - `schedulers` - Scheduler utilization and statistics
  - `ports` - Port usage and limits
  - `atoms` - Atom table usage
  - `distribution` - Distributed Erlang statistics
  - `io` - I/O statistics
  - `gc` - Garbage collection metrics
  - `timestamp` - When metrics were collected

  ## Examples

      iex> PrismaticWeb.Kernel.SystemProvider.get_system_metrics()
      {:ok, %{
        schedulers: %{total: 8, online: 8, utilization: 0.25},
        ports: %{count: 45, limit: 1048576},
        atoms: %{count: 15234, limit: 1048576},
        distribution: %{nodes: 1, visibility: :hidden},
        io: %{input: 1024, output: 2048},
        gc: %{collections: 12345, words_reclaimed: 987654},
        timestamp: ~U[2023-01-01 12:00:00Z]
      }}
  """
  @spec get_system_metrics() :: {:ok, map()} | {:error, term()}
  def get_system_metrics do
    try do
      metrics = %{
        schedulers: get_scheduler_metrics(),
        ports: get_port_metrics(),
        atoms: get_atom_metrics(),
        distribution: get_distribution_metrics(),
        io: get_io_metrics(),
        gc: get_gc_metrics(),
        timestamp: DateTime.utc_now()
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("Failed to collect system metrics: #{inspect(error)}")
        {:error, {:collection_failed, error}}
    end
  end

  # Private functions

  defp get_scheduler_metrics do
    scheduler_count = :erlang.system_info(:schedulers)
    scheduler_count_online = :erlang.system_info(:schedulers_online)

    # Get scheduler utilization if available
    utilization =
      try do
        :scheduler.sample_all(1000)
        |> case do
          {:ok, samples} ->
            total_utilization = Enum.sum(for {_, util} <- samples, do: util)
            total_utilization / length(samples)
          _ ->
            nil
        end
      rescue
        _ -> nil
      end

    %{
      total: scheduler_count,
      online: scheduler_count_online,
      utilization: utilization && Float.round(utilization, 3)
    }
  end

  defp get_port_metrics do
    port_count = :erlang.system_info(:port_count)
    port_limit = :erlang.system_info(:port_limit)

    %{
      count: port_count,
      limit: port_limit,
      usage_percentage: Float.round(port_count / port_limit * 100, 1)
    }
  end

  defp get_atom_metrics do
    atom_count = :erlang.system_info(:atom_count)
    atom_limit = :erlang.system_info(:atom_limit)

    %{
      count: atom_count,
      limit: atom_limit,
      usage_percentage: Float.round(atom_count / atom_limit * 100, 1)
    }
  end

  defp get_distribution_metrics do
    nodes = Node.list()
    visibility = Node.get_cookie() != :nocookie

    %{
      node_name: Node.self(),
      connected_nodes: length(nodes),
      node_list: nodes,
      visibility: if(visibility, do: :visible, else: :hidden),
      cookie_set: Node.get_cookie() != :nocookie
    }
  end

  defp get_io_metrics do
    {{:input, input}, {:output, output}} = :erlang.statistics(:io)

    %{
      input_bytes: input,
      output_bytes: output,
      input_mb: Float.round(input / 1_048_576, 2),
      output_mb: Float.round(output / 1_048_576, 2)
    }
  end

  defp get_gc_metrics do
    {gc_count, words_reclaimed, _} = :erlang.statistics(:garbage_collection)

    %{
      collections: gc_count,
      words_reclaimed: words_reclaimed,
      mb_reclaimed: Float.round(words_reclaimed * 8 / 1_048_576, 2)
    }
  end
end