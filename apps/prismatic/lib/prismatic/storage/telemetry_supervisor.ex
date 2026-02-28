defmodule Prismatic.Storage.TelemetrySupervisor do
  @moduledoc """
  Supervisor for storage telemetry processes.

  Manages the telemetry infrastructure for Prismatic Storage subsystem:
  - `Prismatic.Storage.Telemetry.OperationCollector` - Collects operation metrics
  - `Prismatic.Storage.Telemetry.HeartbeatEmitter` - Emits periodic heartbeat events

  ## Supervision Strategy

  Uses `:one_for_one` strategy - each child process is monitored independently.
  If a child crashes, only that child is restarted.

  ## Telemetry Events

  This supervisor enables the heartbeat telemetry system which broadcasts:
  - `"telemetry:heartbeat"` via Phoenix.PubSub every 5 seconds
  - System health metadata including timestamp, active processes, and metrics

  ## Examples

      # Started automatically by Prismatic.Storage.Supervisor
      {:ok, pid} = Prismatic.Storage.TelemetrySupervisor.start_link([])

      # Check supervisor health
      children = Supervisor.which_children(Prismatic.Storage.TelemetrySupervisor)
  """

  use Supervisor
  require Logger

  @doc """
  Starts the telemetry supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.Storage.TelemetrySupervisor.start_link([])
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Storage TelemetrySupervisor")

    children = [
      # 1. OperationCollector - Collects and aggregates storage operation metrics
      #    Registered as :prismatic_telemetry_collector for easy access
      {Prismatic.Storage.Telemetry.OperationCollector, name: :prismatic_telemetry_collector},

      # 2. HeartbeatEmitter - Emits periodic heartbeat events via PubSub
      #    Broadcasts every 5 seconds with system health metadata
      {Prismatic.Storage.Telemetry.HeartbeatEmitter, []}
    ]

    # Use :one_for_one strategy - independent failure isolation
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the health status of telemetry processes.

  ## Examples

      health = Prismatic.Storage.TelemetrySupervisor.health_status()
      # => %{
      #   operation_collector: :healthy,
      #   heartbeat_emitter: :healthy,
      #   overall_status: :healthy
      # }
  """
  @spec health_status() :: map()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    health_map =
      children
      |> Enum.reduce(%{}, fn {id, pid, _type, _modules}, acc ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :healthy
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :unhealthy
          end

        child_name =
          case id do
            Prismatic.Storage.Telemetry.OperationCollector -> :operation_collector
            Prismatic.Storage.Telemetry.HeartbeatEmitter -> :heartbeat_emitter
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    overall_status =
      if running_count == length(children) do
        :healthy
      else
        :degraded
      end

    Map.put(health_map, :overall_status, overall_status)
  end
end
