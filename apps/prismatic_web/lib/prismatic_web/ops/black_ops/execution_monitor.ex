defmodule PrismaticWeb.Ops.BlackOps.ExecutionMonitor do
  @moduledoc """
  Real-time execution monitoring for Black Operations.

  Features:
  - Live progress tracking with percentage completion
  - Stage-by-stage execution monitoring
  - Performance metrics (throughput, latency, resource usage)
  - Error detection and automatic rollback triggers
  - Emergency abort capability
  - Comprehensive audit trail generation
  - Resource consumption monitoring
  """

  use GenServer

  alias PrismaticWeb.Ops.AuditStore

  require Logger

  @type execution_id :: String.t()
  @type stage_status :: :pending | :running | :completed | :failed | :aborted
  @type execution_state :: %{
          execution_id: execution_id(),
          operation_id: String.t(),
          status: :initializing | :running | :completed | :failed | :aborted,
          start_time: DateTime.t(),
          end_time: DateTime.t() | nil,
          stages: [map()],
          current_stage: non_neg_integer(),
          progress_percentage: float(),
          metrics: map(),
          errors: [String.t()],
          audit_events: [map()]
        }

  # Client API

  @doc """
  Start monitoring a new Black Ops execution.
  """
  @spec start_execution(term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_execution(operation_id, executor_id, parameters) do
    execution_id = generate_execution_id()

    initial_state = %{
      execution_id: execution_id,
      operation_id: operation_id,
      executor_id: executor_id,
      parameters: parameters,
      status: :initializing,
      start_time: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      end_time: nil,
      stages: [],
      current_stage: 0,
      progress_percentage: 0.0,
      metrics: %{
        operations_count: 0,
        errors_count: 0,
        warnings_count: 0,
        bytes_processed: 0,
        items_processed: 0
      },
      errors: [],
      warnings: [],
      audit_events: []
    }

    # Start GenServer for this execution
    {:ok, pid} = GenServer.start_link(__MODULE__, initial_state, name: via_tuple(execution_id))

    # Log execution start
    AuditStore.log_event("execution.started", %{
      execution_id: execution_id,
      operation_id: operation_id,
      executor_id: executor_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:ok, execution_id, pid}
  end

  @doc """
  Update execution progress.
  """
  @spec update_progress(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(execution_id, stage_name, progress_data) do
    GenServer.call(via_tuple(execution_id), {:update_progress, stage_name, progress_data})
  end

  @doc """
  Mark stage as completed.
  """
  @spec complete_stage(term(), term(), term()) :: term()
  def complete_stage(execution_id, stage_name, result_data) do
    GenServer.call(via_tuple(execution_id), {:complete_stage, stage_name, result_data})
  end

  @doc """
  Report error during execution.
  """
  @spec report_error(term(), term(), term(), term()) :: term()
  def report_error(execution_id, error_type, error_message, severity \\ :error) do
    GenServer.call(via_tuple(execution_id), {:report_error, error_type, error_message, severity})
  end

  @doc """
  Get current execution status.
  """
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(execution_id) do
    GenServer.call(via_tuple(execution_id), :get_status)
  end

  @doc """
  Emergency abort execution.
  """
  @spec emergency_abort(term(), term(), term()) :: term()
  def emergency_abort(execution_id, abort_reason, abort_authority) do
    GenServer.call(via_tuple(execution_id), {:emergency_abort, abort_reason, abort_authority})
  end

  @doc """
  Complete execution successfully.
  """
  @spec complete_execution(term(), term()) :: term()
  def complete_execution(execution_id, final_result) do
    GenServer.call(via_tuple(execution_id), {:complete_execution, final_result})
  end

  # GenServer callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(initial_state) do
    # Schedule periodic metrics collection
    Process.send_after(self(), :collect_metrics, 1000)

    {:ok, initial_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:update_progress, stage_name, progress_data}, _from, state) do
    updated_stages = update_stage_progress(state.stages, stage_name, progress_data)
    progress_percentage = calculate_overall_progress(updated_stages)

    new_state = %{
      state
      | stages: updated_stages,
        progress_percentage: progress_percentage,
        metrics: update_metrics(state.metrics, progress_data)
    }

    # Broadcast progress update
    broadcast_progress_update(state.execution_id, new_state)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:complete_stage, stage_name, result_data}, _from, state) do
    updated_stages = mark_stage_completed(state.stages, stage_name, result_data)
    next_stage = state.current_stage + 1

    new_state = %{
      state
      | stages: updated_stages,
        current_stage: next_stage,
        progress_percentage: calculate_overall_progress(updated_stages)
    }

    # Log stage completion
    AuditStore.log_event("execution.stage_completed", %{
      execution_id: state.execution_id,
      stage_name: stage_name,
      result_data: result_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:report_error, error_type, error_message, severity}, _from, state) do
    error_entry = %{
      type: error_type,
      message: error_message,
      severity: severity,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_errors = [error_entry | state.errors]
    updated_metrics = Map.update!(state.metrics, :errors_count, &(&1 + 1))

    new_state = %{state | errors: updated_errors, metrics: updated_metrics}

    # Check if error severity requires automatic abort
    new_state =
      if severity == :critical do
        trigger_automatic_abort(new_state, "Critical error: #{error_message}")
      else
        new_state
      end

    # Log error
    AuditStore.log_event("execution.error", %{
      execution_id: state.execution_id,
      error_type: error_type,
      error_message: error_message,
      severity: severity,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      execution_id: state.execution_id,
      operation_id: state.operation_id,
      status: state.status,
      progress_percentage: state.progress_percentage,
      current_stage: state.current_stage,
      total_stages: length(state.stages),
      start_time: state.start_time,
      elapsed_seconds:
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.truncate(:second)
        |> DateTime.diff(state.start_time),
      metrics: state.metrics,
      errors_count: length(state.errors),
      latest_errors: Enum.take(state.errors, 5)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:emergency_abort, abort_reason, abort_authority}, _from, state) do
    Logger.warning("EMERGENCY ABORT: #{state.execution_id} - Reason: #{abort_reason}, Authority: #{abort_authority}")

    aborted_state = %{
      state
      | status: :aborted,
        end_time: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Log emergency abort
    AuditStore.log_event("execution.emergency_abort", %{
      execution_id: state.execution_id,
      abort_reason: abort_reason,
      abort_authority: abort_authority,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    # Broadcast abort notification
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "ops:black_ops:#{state.execution_id}",
      {:execution_aborted, aborted_state}
    )

    {:reply, :ok, aborted_state}
  end

  @impl true
  def handle_call({:complete_execution, final_result}, _from, state) do
    completed_state = %{
      state
      | status: :completed,
        end_time: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        final_result: final_result
    }

    # Log completion
    AuditStore.log_event("execution.completed", %{
      execution_id: state.execution_id,
      duration_seconds: DateTime.diff(completed_state.end_time, state.start_time),
      final_metrics: completed_state.metrics,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    # Broadcast completion
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "ops:black_ops:#{state.execution_id}",
      {:execution_completed, completed_state}
    )

    {:reply, :ok, completed_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:collect_metrics, state) do
    # Collect current system metrics
    current_metrics = collect_system_metrics()

    new_state = %{state | metrics: Map.merge(state.metrics, current_metrics)}

    # Schedule next collection
    Process.send_after(self(), :collect_metrics, 1000)

    {:noreply, new_state}
  end

  # Private helper functions

  defp generate_execution_id do
    "EXEC_#{System.unique_integer([:positive, :monotonic])}_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16()}"
  end

  defp via_tuple(execution_id) do
    {:via, Registry, {PrismaticWeb.Ops.ExecutionRegistry, execution_id}}
  end

  defp update_stage_progress(stages, stage_name, progress_data) do
    Enum.map(stages, fn stage ->
      if stage.name == stage_name do
        Map.merge(stage, %{
          progress: progress_data.progress || stage.progress,
          status: :running,
          last_update: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })
      else
        stage
      end
    end)
  end

  defp mark_stage_completed(stages, stage_name, result_data) do
    Enum.map(stages, fn stage ->
      if stage.name == stage_name do
        Map.merge(stage, %{
          status: :completed,
          progress: 100.0,
          result: result_data,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })
      else
        stage
      end
    end)
  end

  defp calculate_overall_progress(stages) do
    if Enum.empty?(stages) do
      0.0
    else
      total_progress =
        Enum.reduce(stages, 0.0, fn stage, acc ->
          acc + Map.get(stage, :progress, 0.0)
        end)

      total_progress / length(stages)
    end
  end

  defp update_metrics(current_metrics, progress_data) do
    current_metrics
    |> Map.update(:operations_count, 1, &(&1 + 1))
    |> Map.update(
      :items_processed,
      Map.get(progress_data, :items_processed, 0),
      &(&1 + Map.get(progress_data, :items_processed, 0))
    )
    |> Map.update(
      :bytes_processed,
      Map.get(progress_data, :bytes_processed, 0),
      &(&1 + Map.get(progress_data, :bytes_processed, 0))
    )
  end

  defp collect_system_metrics do
    # Collect current system resource usage
    %{
      cpu_usage: get_cpu_usage(),
      memory_usage: get_memory_usage(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp get_cpu_usage do
    # Simplified CPU usage (in production, use proper system metrics)
    case :cpu_sup.avg1() do
      # Load average
      avg when is_integer(avg) -> avg / 256
      _ -> 0.0
    end
  end

  defp get_memory_usage do
    # Memory usage in MB
    memory_data = :erlang.memory()
    total = Keyword.get(memory_data, :total, 0)
    total / (1024 * 1024)
  end

  defp trigger_automatic_abort(state, reason) do
    Logger.error("AUTOMATIC ABORT TRIGGERED: #{state.execution_id} - #{reason}")

    %{
      state
      | status: :aborted,
        end_time: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp broadcast_progress_update(execution_id, state) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "ops:black_ops:#{execution_id}",
      {:progress_update,
       %{
         execution_id: execution_id,
         progress_percentage: state.progress_percentage,
         current_stage: state.current_stage,
         metrics: state.metrics
       }}
    )
  end
end
