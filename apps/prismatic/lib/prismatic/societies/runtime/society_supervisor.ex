defmodule Prismatic.Societies.Runtime.SocietySupervisor do
  @moduledoc """
  DynamicSupervisor for managing society coordinator processes.

  This supervisor manages the lifecycle of society coordinator processes,
  ensuring they are properly started, monitored, and restarted if they crash.

  ## Configuration

  All hard-coded values have been extracted to configuration files.
  See `config/hardcoded_extraction/timeouts.exs` for supervisor configurations.

  ## Documentation

  Extended documentation: `priv/docs/distributed/society_supervisor.md`

  ## Usage

      # Start a coordinator
      {:ok, pid} = SocietySupervisor.start_coordinator({Coordinator, society: society})

      # Stop a coordinator
      :ok = SocietySupervisor.stop_coordinator(pid)

      # List all running coordinators
      children = SocietySupervisor.list_coordinators()

  @vsn "2.0.0"
  """

  use DynamicSupervisor
  require Logger

  @doc """
  Starts the society supervisor.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a society coordinator process.

  ## Parameters

  - `child_spec` - Child specification for the coordinator process

  ## Returns

  - `{:ok, pid}` - Coordinator started successfully
  - `{:error, reason}` - Failed to start coordinator

  """
  @spec start_coordinator(DynamicSupervisor.child_spec()) :: {:ok, pid()} | {:error, term()}
  def start_coordinator(child_spec) do
    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} = result ->
        Logger.info("Society coordinator started: #{inspect(pid)}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :supervisor, :coordinator_started],
          %{count: 1},
          %{pid: pid}
        )

        result

      {:error, reason} = error ->
        Logger.error("Failed to start society coordinator: #{inspect(reason)}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :supervisor, :coordinator_start_failed],
          %{count: 1},
          %{reason: reason}
        )

        error
    end
  end

  @doc """
  Stops a society coordinator process.

  ## Parameters

  - `pid` - Process ID of the coordinator to stop

  ## Returns

  - `:ok` - Coordinator stopped successfully
  - `{:error, :not_found}` - Coordinator not found

  """
  @spec stop_coordinator(pid()) :: :ok | {:error, :not_found}
  def stop_coordinator(pid) when is_pid(pid) do
    case DynamicSupervisor.terminate_child(__MODULE__, pid) do
      :ok ->
        Logger.info("Society coordinator stopped: #{inspect(pid)}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :supervisor, :coordinator_stopped],
          %{count: 1},
          %{pid: pid}
        )

        :ok

      {:error, :not_found} = error ->
        Logger.warning("Attempted to stop non-existent coordinator: #{inspect(pid)}")
        error
    end
  end

  @doc """
  Lists all running coordinator processes.

  ## Returns

  List of child information maps containing:
  - `:id` - Child ID
  - `:pid` - Process ID
  - `:type` - Child type (:worker or :supervisor)

  """
  @spec list_coordinators() :: [map()]
  def list_coordinators do
    DynamicSupervisor.which_children(__MODULE__)
    |> Enum.map(fn {id, pid, type, _modules} ->
      %{id: id, pid: pid, type: type}
    end)
  end

  @doc """
  Gets the count of running coordinators.
  """
  @spec count_coordinators() :: non_neg_integer()
  def count_coordinators do
    DynamicSupervisor.count_children(__MODULE__).active
  end

  @doc """
  Stops all running coordinators.

  Useful for graceful shutdown or emergency stop scenarios.
  """
  @spec stop_all_coordinators() :: :ok
  def stop_all_coordinators do
    children = list_coordinators()

    Enum.each(children, fn %{pid: pid} ->
      stop_coordinator(pid)
    end)

    Logger.info("Stopped #{length(children)} society coordinators")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :supervisor, :all_coordinators_stopped],
      %{count: length(children)},
      %{}
    )

    :ok
  end

  @doc """
  Gets supervisor statistics.

  ## Returns

  Map with supervisor metrics:
  - `:active` - Number of active coordinators
  - `:specs` - Number of child specs
  - `:supervisors` - Number of supervisor children
  - `:workers` - Number of worker children

  """
  @spec get_stats() :: map()
  def get_stats do
    DynamicSupervisor.count_children(__MODULE__)
  end

  ## DynamicSupervisor Callbacks

  @impl DynamicSupervisor
  def init(opts) do
    strategy = Keyword.get(opts, :strategy, :one_for_one)
    max_restarts = Keyword.get(opts, :max_restarts, 3)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    Logger.info("Society supervisor started with strategy: #{strategy}")

    DynamicSupervisor.init(
      strategy: strategy,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )
  end
end
