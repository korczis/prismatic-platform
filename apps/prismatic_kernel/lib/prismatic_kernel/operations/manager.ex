defmodule PrismaticKernel.Operations.Manager do
  @moduledoc """
  Operations Manager for the Prismatic Self-Healing Kernel.

  This GenServer manages kernel operations, maintaining state and coordinating
  the execution of diagnostic, fix, and rollback operations. It serves as the
  central orchestrator for all kernel activities.

  ## Responsibilities

  - Start and manage kernel operations
  - Track operation state and progress
  - Coordinate with other kernel components
  - Persist operation results to database
  - Emit telemetry events for monitoring

  ## Operation Lifecycle

  1. **Start**: Operation is created and persisted
  2. **Running**: Operation is being executed
  3. **Completed**: Operation finished successfully
  4. **Failed**: Operation encountered an error
  5. **Cancelled**: Operation was cancelled by user

  """

  use GenServer
  require Logger

  alias PrismaticKernel.Schemas.KernelOperation

  defstruct [
    :active_operations,
    :operation_history
  ]

  @type t :: %__MODULE__{
          active_operations: map(),
          operation_history: [KernelOperation.t()]
        }

  ## Public API

  @doc """
  Starts the Operations Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new kernel operation.
  """
  @spec start_operation(map()) :: {:ok, String.t()} | {:error, term()}
  def start_operation(attrs) do
    GenServer.call(__MODULE__, {:start_operation, attrs}, 30_000)
  end

  @doc """
  Gets the status of an operation.
  """
  @spec get_operation_status(String.t()) :: {:ok, KernelOperation.t()} | {:error, :not_found}
  def get_operation_status(operation_id) do
    GenServer.call(__MODULE__, {:get_operation_status, operation_id}, 30_000)
  end

  @doc """
  Lists all active operations.
  """
  @spec list_active_operations() :: [KernelOperation.t()]
  def list_active_operations do
    GenServer.call(__MODULE__, :list_active_operations, 30_000)
  end

  @doc """
  Lists recent operation history.
  """
  @spec list_operation_history(pos_integer()) :: [KernelOperation.t()]
  def list_operation_history(limit \\ 20) do
    GenServer.call(__MODULE__, {:list_operation_history, limit}, 30_000)
  end

  @doc """
  Cancels an active operation.
  """
  @spec cancel_operation(String.t()) :: :ok | {:error, term()}
  def cancel_operation(operation_id) do
    GenServer.call(__MODULE__, {:cancel_operation, operation_id}, 30_000)
  end

  @doc """
  Approves an operation (for ASSIST mode).
  """
  @spec approve_operation(String.t(), String.t()) :: :ok | {:error, term()}
  def approve_operation(operation_id, approved_by) do
    GenServer.call(__MODULE__, {:approve_operation, operation_id, approved_by}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticKernel Operations Manager")

    state = %__MODULE__{
      active_operations: %{},
      operation_history: []
    }

    # Load any active operations from database on startup
    {:ok, operations} = load_active_operations()
    active_ops = Map.new(operations, &{&1.operation_id, &1})
    state = %{state | active_operations: active_ops}
    Logger.info("Loaded #{length(operations)} active operations from database")
    {:ok, state}
  end

  @impl true
  def handle_call({:start_operation, attrs}, _from, state) do
    {:ok, operation} = create_operation(attrs)
    # Add to active operations
    new_active = Map.put(state.active_operations, operation.operation_id, operation)
    new_state = %{state | active_operations: new_active}

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_kernel, :operation, :start],
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)},
      %{
        operation_id: operation.operation_id,
        operation_type: operation.operation_type,
        mode: operation.mode
      }
    )

    # Broadcast operation started
    broadcast_operation_update(operation, :started)

    Logger.info("Started kernel operation: #{operation.operation_id} (#{operation.operation_type})")
    {:reply, {:ok, operation.operation_id}, new_state}
  end

  @impl true
  def handle_call({:get_operation_status, operation_id}, _from, state) do
    case Map.get(state.active_operations, operation_id) do
      nil ->
        # Check operation history or database
        case find_operation_in_history(operation_id, state.operation_history) do
          nil -> {:reply, {:error, :not_found}, state}
          operation -> {:reply, {:ok, operation}, state}
        end

      operation ->
        {:reply, {:ok, operation}, state}
    end
  end

  @impl true
  def handle_call(:list_active_operations, _from, state) do
    operations = Map.values(state.active_operations)
    {:reply, operations, state}
  end

  @impl true
  def handle_call({:list_operation_history, limit}, _from, state) do
    history = Enum.take(state.operation_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_call({:cancel_operation, operation_id}, _from, state) do
    case Map.get(state.active_operations, operation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      operation ->
        # Update operation status to cancelled
        updated_operation = %{operation | status: "cancelled", completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}

        # Remove from active operations and add to history
        new_active = Map.delete(state.active_operations, operation_id)
        new_history = [updated_operation | state.operation_history]
        new_state = %{state | active_operations: new_active, operation_history: new_history}

        # Persist the cancellation
        persist_operation_update(updated_operation)

        # Broadcast operation cancelled
        broadcast_operation_update(updated_operation, :cancelled)

        Logger.info("Cancelled kernel operation: #{operation_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:approve_operation, operation_id, approved_by}, _from, state) do
    case Map.get(state.active_operations, operation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      operation ->
        # Update operation status to approved
        updated_operation = %{operation | status: "approved", approved_by: approved_by, approved_at: DateTime.utc_now() |> DateTime.truncate(:second)}

        # Update active operations
        new_active = Map.put(state.active_operations, operation_id, updated_operation)
        new_state = %{state | active_operations: new_active}

        # Persist the approval
        persist_operation_update(updated_operation)

        # Broadcast operation approved
        broadcast_operation_update(updated_operation, :approved)

        Logger.info("Approved kernel operation: #{operation_id} by #{approved_by}")
        {:reply, :ok, new_state}
    end
  end

  ## Private Functions

  defp create_operation(attrs) do
    operation_id = generate_operation_id()

    operation_attrs =
      attrs
      |> Map.put(:operation_id, operation_id)
      |> Map.put(:started_at, DateTime.utc_now() |> DateTime.truncate(:second))
      |> Map.put_new(:status, "pending")
      |> Map.put_new(:mode, PrismaticKernel.mode())

    # Create operation struct (in a real implementation, this would use Ecto)
    operation = struct(KernelOperation, operation_attrs)

    # In a real implementation, persist to database here
    # For now, we'll just return the operation
    {:ok, operation}
  end

  defp generate_operation_id do
    timestamp =
      DateTime.utc_now() |> DateTime.truncate(:second)
      |> DateTime.to_unix(:millisecond)
      |> to_string()

    random =
      :crypto.strong_rand_bytes(4)
      |> Base.encode16(case: :lower)

    "op_" <> timestamp <> "_" <> random
  end

  defp load_active_operations do
    # In a real implementation, this would query the database
    # For now, return empty list
    {:ok, []}
  end

  defp find_operation_in_history(operation_id, operations) do
    Enum.find(operations, &(&1.operation_id == operation_id))
  end

  defp persist_operation_update(_operation) do
    # In a real implementation, this would update the database
    :ok
  end

  defp broadcast_operation_update(operation, event) do
    Phoenix.PubSub.broadcast(
      PrismaticKernel.PubSub,
      "kernel:operations",
      {:operation_update, operation, event}
    )
  end
end
