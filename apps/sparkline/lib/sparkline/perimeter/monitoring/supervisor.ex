defmodule Sparkline.Perimeter.Monitoring.Supervisor do
  @moduledoc """
  Supervisor for the continuous monitoring subsystem.
  Manages all monitoring processes and ensures system resilience.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Main continuous monitor GenServer
      {Sparkline.Perimeter.Monitoring.ContinuousMonitor, []},

      # Registry for tracking monitor processes
      {Registry, keys: :unique, name: Sparkline.Perimeter.Monitoring.Registry},

      # Task supervisor for async operations
      {Task.Supervisor, name: Sparkline.Perimeter.Monitoring.TaskSupervisor},

      # Dynamic supervisor for per-perimeter monitors if needed
      {DynamicSupervisor,
       name: Sparkline.Perimeter.Monitoring.DynamicSupervisor, strategy: :one_for_one}
    ]

    # Restart strategy: if a child crashes, only restart that child
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Starts a dedicated monitor process for a specific perimeter.
  """
  def start_perimeter_monitor(perimeter_id, config \\ %{}) do
    spec = %{
      id: {:monitor, perimeter_id},
      start:
        {Sparkline.Perimeter.Monitoring.ContinuousMonitor, :start_link,
         [
           [
             name: via_tuple(perimeter_id),
             config: Map.put(config, :perimeter_id, perimeter_id)
           ]
         ]},
      restart: :permanent
    }

    DynamicSupervisor.start_child(Sparkline.Perimeter.Monitoring.DynamicSupervisor, spec)
  end

  @doc """
  Stops a dedicated monitor process for a specific perimeter.
  """
  def stop_perimeter_monitor(perimeter_id) do
    case Registry.lookup(Sparkline.Perimeter.Monitoring.Registry, perimeter_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(Sparkline.Perimeter.Monitoring.DynamicSupervisor, pid)

      [] ->
        {:error, :not_found}
    end
  end

  defp via_tuple(perimeter_id) do
    {:via, Registry, {Sparkline.Perimeter.Monitoring.Registry, perimeter_id}}
  end
end
