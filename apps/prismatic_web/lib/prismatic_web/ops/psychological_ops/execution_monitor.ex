defmodule PrismaticWeb.Ops.PsychologicalOps.ExecutionMonitor do
  @moduledoc """
  Execution monitoring for Psychological Operations.

  Tracks operation execution, progress, and resource usage.
  Provides real-time monitoring and alerts for long-running operations.
  """

  use GenServer

  require Logger

  @type operation_state :: %{
          operation_id: atom(),
          user_id: String.t(),
          status: :running | :completed | :failed | :cancelled,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          progress: float(),
          resource_usage: map()
        }

  # Client API

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start monitoring an operation execution.
  """
  @spec start_operation(atom(), String.t(), map()) :: {:ok, reference()}
  def start_operation(operation_id, user_id, parameters) do
    GenServer.call(__MODULE__, {:start_operation, operation_id, user_id, parameters})
  end

  @doc """
  Update operation progress.
  """
  @spec update_progress(reference(), float()) :: :ok
  def update_progress(operation_ref, progress) when progress >= 0.0 and progress <= 1.0 do
    GenServer.cast(__MODULE__, {:update_progress, operation_ref, progress})
  end

  @doc """
  Mark operation as completed.
  """
  @spec complete_operation(reference(), map()) :: :ok
  def complete_operation(operation_ref, result) do
    GenServer.cast(__MODULE__, {:complete_operation, operation_ref, result})
  end

  @doc """
  Mark operation as failed.
  """
  @spec fail_operation(reference(), String.t()) :: :ok
  def fail_operation(operation_ref, reason) do
    GenServer.cast(__MODULE__, {:fail_operation, operation_ref, reason})
  end

  @doc """
  Get current operation state.
  """
  @spec get_operation_state(reference()) :: {:ok, operation_state()} | {:error, :not_found}
  def get_operation_state(operation_ref) do
    GenServer.call(__MODULE__, {:get_state, operation_ref})
  end

  @doc """
  List all active operations.
  """
  @spec list_active_operations() :: [operation_state()]
  def list_active_operations do
    GenServer.call(__MODULE__, :list_active)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    {:ok, %{operations: %{}, next_id: 1}}
  end

  @impl true
  def handle_call({:start_operation, operation_id, user_id, _parameters}, _from, state) do
    operation_ref = make_ref()

    operation_state = %{
      operation_id: operation_id,
      user_id: user_id,
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      completed_at: nil,
      progress: 0.0,
      resource_usage: %{memory: 0, cpu: 0}
    }

    new_state = put_in(state, [:operations, operation_ref], operation_state)

    Logger.info("[PSYOPS MONITOR] Started operation #{operation_id} for user #{user_id}")

    {:reply, {:ok, operation_ref}, new_state}
  end

  @impl true
  def handle_call({:get_state, operation_ref}, _from, state) do
    case Map.get(state.operations, operation_ref) do
      nil -> {:reply, {:error, :not_found}, state}
      operation_state -> {:reply, {:ok, operation_state}, state}
    end
  end

  @impl true
  def handle_call(:list_active, _from, state) do
    active_ops =
      state.operations
      |> Map.values()
      |> Enum.filter(&(&1.status == :running))

    {:reply, active_ops, state}
  end

  @impl true
  def handle_cast({:update_progress, operation_ref, progress}, state) do
    new_state =
      update_in(state, [:operations, operation_ref], fn
        nil -> nil
        op -> %{op | progress: progress}
      end)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:complete_operation, operation_ref, _result}, state) do
    new_state =
      update_in(state, [:operations, operation_ref], fn
        nil ->
          nil

        op ->
          %{op | status: :completed, completed_at: DateTime.truncate(DateTime.utc_now(), :second), progress: 1.0}
      end)

    Logger.info("[PSYOPS MONITOR] Operation completed: #{inspect(operation_ref)}")

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:fail_operation, operation_ref, reason}, state) do
    new_state =
      update_in(state, [:operations, operation_ref], fn
        nil ->
          nil

        op ->
          %{op | status: :failed, completed_at: DateTime.truncate(DateTime.utc_now(), :second)}
      end)

    Logger.warning("[PSYOPS MONITOR] Operation failed: #{reason}")

    {:noreply, new_state}
  end
end
