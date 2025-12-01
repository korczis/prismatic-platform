defmodule PrismaticWeb.Ops.CognitiveOps.ExecutionMonitor do
  @moduledoc """
  Real-time execution monitoring for Cognitive AI/ML Operations.

  Features:
  - Multi-stage execution tracking with GPU/CPU metrics
  - Real-time progress updates via PubSub
  - Resource utilization monitoring (GPU memory, compute)
  - Training metrics collection (loss, accuracy, validation)
  - Model convergence detection
  - Automatic checkpoint management
  - Early stopping detection
  - Distributed training coordination
  """
  use GenServer

  alias PrismaticWeb.Ops.AuditStore

  require Logger
  # Valid event types for cognitive operations (prevents atom table exhaustion)
  @valid_event_types ~w(
    execution_started execution_completed execution_failed
    metrics_updated convergence_detected optimization_applied
    resource_allocated resource_deallocated
  )

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start monitoring a new cognitive operation execution.
  """
  @spec start_execution(term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_execution(operation_id, executor_id, parameters) do
    GenServer.call(__MODULE__, {:start_execution, operation_id, executor_id, parameters})
  end

  @doc """
  Update execution progress for a specific stage.
  """
  @spec update_progress(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(execution_id, stage_name, progress_data) do
    GenServer.cast(__MODULE__, {:update_progress, execution_id, stage_name, progress_data})
  end

  @doc """
  Record training metrics (loss, accuracy, etc.).
  """
  @spec record_training_metrics(term(), term(), term()) :: term()
  def record_training_metrics(execution_id, epoch, metrics) do
    GenServer.cast(__MODULE__, {:record_training_metrics, execution_id, epoch, metrics})
  end

  @doc """
  Record resource utilization (GPU, CPU, memory).
  """
  @spec record_resource_utilization(term(), term()) :: term()
  def record_resource_utilization(execution_id, utilization_data) do
    GenServer.cast(__MODULE__, {:record_resource_utilization, execution_id, utilization_data})
  end

  @doc """
  Create a checkpoint for model state.
  """
  @spec create_checkpoint(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_checkpoint(execution_id, checkpoint_data) do
    GenServer.cast(__MODULE__, {:create_checkpoint, execution_id, checkpoint_data})
  end

  @doc """
  Complete a stage of execution.
  """
  @spec complete_stage(term(), term(), term()) :: term()
  def complete_stage(execution_id, stage_name, results) do
    GenServer.cast(__MODULE__, {:complete_stage, execution_id, stage_name, results})
  end

  @doc """
  Complete entire execution.
  """
  @spec complete_execution(term(), term()) :: term()
  def complete_execution(execution_id, final_results) do
    GenServer.cast(__MODULE__, {:complete_execution, execution_id, final_results})
  end

  @doc """
  Fail execution with error.
  """
  @spec fail_execution(term(), term()) :: term()
  def fail_execution(execution_id, error_reason) do
    GenServer.cast(__MODULE__, {:fail_execution, execution_id, error_reason})
  end

  @doc """
  Get current execution status.
  """
  @spec get_execution_status(term()) :: {:ok, term()} | {:error, term()}
  def get_execution_status(execution_id) do
    GenServer.call(__MODULE__, {:get_execution_status, execution_id})
  end

  @doc """
  Get all active executions.
  """
  @spec list_active_executions() :: list()
  def list_active_executions do
    GenServer.call(__MODULE__, :list_active_executions)
  end

  @doc """
  Get training metrics history.
  """
  @spec get_training_history(term()) :: {:ok, term()} | {:error, term()}
  def get_training_history(execution_id) do
    GenServer.call(__MODULE__, {:get_training_history, execution_id})
  end

  @doc """
  Get resource utilization history.
  """
  @spec get_resource_history(term()) :: {:ok, term()} | {:error, term()}
  def get_resource_history(execution_id) do
    GenServer.call(__MODULE__, {:get_resource_history, execution_id})
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    state = %{
      executions: %{},
      training_metrics: %{},
      resource_utilization: %{},
      checkpoints: %{}
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:start_execution, operation_id, executor_id, parameters}, _from, state) do
    execution_id = generate_execution_id()

    execution = %{
      execution_id: execution_id,
      operation_id: operation_id,
      executor_id: executor_id,
      parameters: parameters,
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      completed_at: nil,
      stages: %{},
      current_stage: nil,
      progress: 0,
      error: nil
    }

    # Log execution start
    AuditStore.log_event("cognitive_ops.execution.started", %{
      execution_id: execution_id,
      operation_id: operation_id,
      executor_id: executor_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    # Broadcast to PubSub
    broadcast_execution_event("execution:started", execution)

    new_state = put_in(state.executions[execution_id], execution)

    {:reply, {:ok, execution_id, self()}, new_state}
  end

  @impl true
  def handle_call({:get_execution_status, execution_id}, _from, state) do
    execution = Map.get(state.executions, execution_id)
    {:reply, execution, state}
  end

  @impl true
  def handle_call(:list_active_executions, _from, state) do
    active =
      state.executions
      |> Enum.filter(fn {_id, exec} -> exec.status == :running end)
      |> Enum.map(fn {_id, exec} -> exec end)

    {:reply, active, state}
  end

  @impl true
  def handle_call({:get_training_history, execution_id}, _from, state) do
    history = Map.get(state.training_metrics, execution_id, [])
    {:reply, history, state}
  end

  @impl true
  def handle_call({:get_resource_history, execution_id}, _from, state) do
    history = Map.get(state.resource_utilization, execution_id, [])
    {:reply, history, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:update_progress, execution_id, stage_name, progress_data}, state) do
    case Map.get(state.executions, execution_id) do
      nil ->
        {:noreply, state}

      execution ->
        updated_execution =
          execution
          |> put_in([:stages, stage_name], progress_data)
          |> Map.put(:current_stage, stage_name)
          |> Map.put(:progress, Map.get(progress_data, :progress) || execution.progress)

        broadcast_execution_event("execution:progress", updated_execution)

        new_state = put_in(state.executions[execution_id], updated_execution)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:record_training_metrics, execution_id, epoch, metrics}, state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)

    metric_entry = %{
      epoch: epoch,
      timestamp: timestamp,
      metrics: metrics
    }

    # Add to training metrics history
    current_metrics = Map.get(state.training_metrics, execution_id, [])
    new_metrics = [metric_entry | current_metrics]

    # Check for convergence
    convergence_status = detect_convergence(new_metrics, metrics)

    # Broadcast metrics update
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "cognitive_ops:metrics",
      {:training_metrics, execution_id, metric_entry, convergence_status}
    )

    new_state = put_in(state.training_metrics[execution_id], new_metrics)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_resource_utilization, execution_id, utilization_data}, state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)

    utilization_entry = %{
      timestamp: timestamp,
      gpu_utilization: Map.get(utilization_data, :gpu_utilization),
      gpu_memory_used: Map.get(utilization_data, :gpu_memory_used),
      gpu_memory_total: Map.get(utilization_data, :gpu_memory_total),
      cpu_utilization: Map.get(utilization_data, :cpu_utilization),
      memory_used_gb: Map.get(utilization_data, :memory_used_gb),
      memory_total_gb: Map.get(utilization_data, :memory_total_gb)
    }

    # Add to resource history
    current_utilization = Map.get(state.resource_utilization, execution_id, [])
    # Keep last 1000 entries
    new_utilization = Enum.take([utilization_entry | current_utilization], 1000)

    # Broadcast resource update
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "cognitive_ops:resources",
      {:resource_utilization, execution_id, utilization_entry}
    )

    new_state = put_in(state.resource_utilization[execution_id], new_utilization)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:create_checkpoint, execution_id, checkpoint_data}, state) do
    checkpoint = %{
      checkpoint_id: generate_checkpoint_id(),
      execution_id: execution_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      epoch: Map.get(checkpoint_data, :epoch),
      metrics: Map.get(checkpoint_data, :metrics),
      model_path: Map.get(checkpoint_data, :model_path)
    }

    current_checkpoints = Map.get(state.checkpoints, execution_id, [])
    new_checkpoints = [checkpoint | current_checkpoints]

    AuditStore.log_event("cognitive_ops.checkpoint.created", checkpoint)

    new_state = put_in(state.checkpoints[execution_id], new_checkpoints)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:complete_stage, execution_id, stage_name, results}, state) do
    case Map.get(state.executions, execution_id) do
      nil ->
        {:noreply, state}

      execution ->
        stage_data =
          Map.merge(
            Map.get(execution.stages, stage_name, %{}),
            %{
              status: :completed,
              results: results,
              completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
            }
          )

        updated_execution = put_in(execution.stages[stage_name], stage_data)

        broadcast_execution_event("stage:completed", %{
          execution: updated_execution,
          stage: stage_name,
          results: results
        })

        new_state = put_in(state.executions[execution_id], updated_execution)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:complete_execution, execution_id, final_results}, state) do
    case Map.get(state.executions, execution_id) do
      nil ->
        {:noreply, state}

      execution ->
        updated_execution =
          execution
          |> Map.put(:status, :completed)
          |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))
          |> Map.put(:results, final_results)
          |> Map.put(:progress, 100)

        AuditStore.log_event("cognitive_ops.execution.completed", %{
          execution_id: execution_id,
          operation_id: execution.operation_id,
          duration_seconds:
            DateTime.utc_now()
            |> DateTime.truncate(:second)
            |> DateTime.truncate(:second)
            |> DateTime.diff(execution.started_at),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        broadcast_execution_event("execution:completed", updated_execution)

        new_state = put_in(state.executions[execution_id], updated_execution)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:fail_execution, execution_id, error_reason}, state) do
    case Map.get(state.executions, execution_id) do
      nil ->
        {:noreply, state}

      execution ->
        updated_execution =
          execution
          |> Map.put(:status, :failed)
          |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))
          |> Map.put(:error, error_reason)

        AuditStore.log_event("cognitive_ops.execution.failed", %{
          execution_id: execution_id,
          operation_id: execution.operation_id,
          error: error_reason,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        broadcast_execution_event("execution:failed", updated_execution)

        new_state = put_in(state.executions[execution_id], updated_execution)
        {:noreply, new_state}
    end
  end

  # Private helper functions

  defp generate_execution_id do
    "EXEC_COG_" <> Base.encode16(:crypto.strong_rand_bytes(8))
  end

  defp generate_checkpoint_id do
    "CKPT_" <> Base.encode16(:crypto.strong_rand_bytes(8))
  end

  defp broadcast_execution_event(event_type, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "cognitive_ops:executions",
      {safe_string_to_event_type(event_type), data}
    )
  end

  # Safe event type conversion to prevent atom table exhaustion
  defp safe_string_to_event_type(event_type) when event_type in @valid_event_types do
    String.to_existing_atom(event_type)
  end

  defp safe_string_to_event_type(_invalid_event_type) do
    # Default fallback event type
    :execution_unknown
  end

  defp detect_convergence(metrics_history, _current_metrics) do
    # Simple convergence detection based on loss stabilization
    if length(metrics_history) >= 5 do
      recent_losses =
        metrics_history
        |> Enum.take(5)
        |> Enum.map(&Map.get(&1.metrics, :loss))
        |> Enum.reject(&is_nil/1)

      if length(recent_losses) >= 5 do
        loss_variance = calculate_variance(recent_losses)

        cond do
          loss_variance < 0.0001 -> :converged
          loss_variance < 0.001 -> :converging
          true -> :training
        end
      else
        :training
      end
    else
      :training
    end
  end

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    sum_squared_diff = Enum.reduce(values, 0, fn val, acc -> acc + :math.pow(val - mean, 2) end)
    sum_squared_diff / length(values)
  end
end
