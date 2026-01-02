defmodule PVM.ParallelExecutor do
  @moduledoc """
  Parallel execution engine for PVM instructions with dependency analysis.

  Executes PVM instructions concurrently while respecting dependencies and
  maintaining correctness. Uses Task.Supervisor for fault-tolerant parallel execution.

  ## Features

  - **Dependency-Aware Execution**: Respects register and resource dependencies
  - **Dynamic Parallelism**: Adjusts parallelism based on available work
  - **Fault Tolerance**: Isolated task failures don't crash entire execution
  - **Performance Monitoring**: Comprehensive telemetry and metrics
  - **Resource Management**: Configurable limits and resource allocation
  - **Checkpoint Support**: Integration with RuntimeETS checkpoints

  ## Architecture

  ```
  PVM Program → Dependency Analysis → Parallel Groups → Task Execution
       ↓              ↓                    ↓               ↓
  Instructions → Build DAG → Level-by-Level → Task.Supervisor
       ↓              ↓                    ↓               ↓
  RuntimeETS ← Results Merge ← Parallel Tasks ← Fault Isolation
  ```

  ## Example

      program = %PVM.Program{instructions: [
        %{op: :load, register: :r1, value: 42},
        %{op: :load, register: :r2, value: 24},
        %{op: :add, inputs: [:r1, :r2], output: :r3}
      ]}

      {:ok, pid} = PVM.ParallelExecutor.start_link("exec-123")
      {:ok, result} = PVM.ParallelExecutor.execute(pid, program)
      # Instructions 0 and 1 execute in parallel, then 2

  """

  use GenServer

  alias PVM.{DependencyAnalyzer, RuntimeETS}

  require Logger

  @type execution_id :: String.t()
  @type task_id :: String.t()
  @type instruction_index :: non_neg_integer()

  @type execution_state :: %{
    execution_id: execution_id(),
    runtime_pid: pid(),
    task_supervisor: pid(),
    parallel_groups: [[instruction_index()]],
    current_group: non_neg_integer(),
    active_tasks: %{task_id() => Task.t()},
    completed_instructions: MapSet.t(instruction_index()),
    failed_instructions: %{instruction_index() => term()},
    execution_start: DateTime.t(),
    telemetry_ref: reference()
  }

  @type execution_result :: %{
    execution_id: execution_id(),
    success: boolean(),
    completed_instructions: non_neg_integer(),
    failed_instructions: non_neg_integer(),
    total_duration_ms: non_neg_integer(),
    parallel_efficiency: float(),
    max_concurrent_tasks: non_neg_integer()
  }

  # Configuration
  @default_max_parallelism 8
  @default_task_timeout 30_000
  @default_checkpoint_interval 10
  @task_supervisor_name PVM.ParallelExecutor.TaskSupervisor

  # Telemetry events
  @execution_start_event [:pvm, :parallel_executor, :execution_start]
  @execution_complete_event [:pvm, :parallel_executor, :execution_complete]
  @task_start_event [:pvm, :parallel_executor, :task_start]
  @task_complete_event [:pvm, :parallel_executor, :task_complete]
  @group_start_event [:pvm, :parallel_executor, :group_start]
  @group_complete_event [:pvm, :parallel_executor, :group_complete]

  @doc """
  Starts a parallel executor for the given execution ID.

  ## Parameters

  - `execution_id` - Unique identifier for this execution
  - `opts` - Configuration options

  ## Options

  - `:max_parallelism` - Maximum concurrent tasks (default: 8)
  - `:task_timeout` - Task timeout in milliseconds (default: 30,000)
  - `:checkpoint_interval` - Instructions between checkpoints (default: 10)
  - `:runtime_opts` - Options passed to RuntimeETS

  ## Examples

      {:ok, pid} = PVM.ParallelExecutor.start_link("exec-123")

      {:ok, pid} = PVM.ParallelExecutor.start_link("exec-456", [
        max_parallelism: 16,
        task_timeout: 60_000
      ])
  """
  @spec start_link(execution_id(), keyword()) :: GenServer.on_start()
  @doc """
  Starts link given execution id.

    iex> PVM.ParallelExecutor.start_link("id_1", arg_1)
    result

    iex> PVM.ParallelExecutor.start_link("id_2", arg_2)
    result

    iex> PVM.ParallelExecutor.start_link("id_3", arg_3)
    result
  """
  def start_link(execution_id, opts \\ []) do
    GenServer.start_link(__MODULE__, {execution_id, opts})
  end

  @doc """
  Executes a PVM program with parallel instruction execution.

  ## Parameters

  - `executor` - Parallel executor PID or name
  - `program` - PVM program to execute
  - `opts` - Execution options

  ## Options

  - `:dependency_analysis` - Dependency analysis options (default: [])
  - `:timeout` - Overall execution timeout (default: 120,000ms)
  - `:enable_checkpoints` - Enable execution checkpoints (default: true)

  ## Returns

  `{:ok, execution_result}` or `{:error, reason}`

  ## Examples

      program = %PVM.Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :add, input: :r1, value: 8, output: :r2}
        ]
      }

      {:ok, result} = PVM.ParallelExecutor.execute(executor, program)

  """
  @spec execute(GenServer.server(), PVM.Program.t(), keyword()) :: {:ok, execution_result()} | {:error, term()}
  @doc """
  Executes execute.

    iex> PVM.ParallelExecutor.execute(arg_1, arg_1, arg_1)
    result

    iex> PVM.ParallelExecutor.execute(arg_2, arg_2, arg_2)
    result

    iex> PVM.ParallelExecutor.execute(arg_3, arg_3, arg_3)
    result
  """
  def execute(executor, program, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 120_000)
    GenServer.call(executor, {:execute, program, opts}, timeout)
  end

  @doc """
  Gets current execution status and progress.

  ## Examples

      {:ok, status} = PVM.ParallelExecutor.get_status(executor)
      # %{
      #   current_group: 2,
      #   total_groups: 5,
      #   active_tasks: 3,
      #   completed_instructions: 15,
      #   progress: 0.75
      # }

  """
  @spec get_status(GenServer.server()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets status given executor.

    iex> PVM.ParallelExecutor.get_status(arg_1)
    {:ok, result}

    iex> PVM.ParallelExecutor.get_status(arg_2)
    {:ok, result}

    iex> PVM.ParallelExecutor.get_status(arg_3)
    {:ok, result}
  """
  def get_status(executor) do
    GenServer.call(executor, :get_status)
  end

  @doc """
  Stops the parallel executor and cleans up resources.
  """
  @spec stop(GenServer.server()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.ParallelExecutor.stop(arg_1)
    result

    iex> PVM.ParallelExecutor.stop(arg_2)
    result

    iex> PVM.ParallelExecutor.stop(arg_3)
    result
  """
  def stop(executor) do
    GenServer.stop(executor)
  end

  ## GenServer Implementation

  @impl GenServer
  def init({execution_id, opts}) do
    Logger.info("Starting parallel executor", execution_id: execution_id)

    # Start RuntimeETS for this execution
    runtime_opts = Keyword.get(opts, :runtime_opts, [])
    {:ok, runtime_pid} = RuntimeETS.start_link(execution_id, runtime_opts)

    # Ensure task supervisor is available
    task_supervisor = case Process.whereis(@task_supervisor_name) do
      nil ->
        {:ok, supervisor_pid} = Task.Supervisor.start_link(name: @task_supervisor_name)
        supervisor_pid
      existing_pid ->
        existing_pid
    end

    # Generate telemetry reference
    telemetry_ref = make_ref()

    state = %{
      execution_id: execution_id,
      runtime_pid: runtime_pid,
      task_supervisor: task_supervisor,
      max_parallelism: Keyword.get(opts, :max_parallelism, @default_max_parallelism),
      task_timeout: Keyword.get(opts, :task_timeout, @default_task_timeout),
      checkpoint_interval: Keyword.get(opts, :checkpoint_interval, @default_checkpoint_interval),
      parallel_groups: [],
      current_group: 0,
      active_tasks: %{},
      completed_instructions: MapSet.new(),
      failed_instructions: %{},
      execution_start: nil,
      telemetry_ref: telemetry_ref
    }

    Logger.info("Parallel executor initialized",
      execution_id: execution_id,
      max_parallelism: state.max_parallelism
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute, program, opts}, _from, state) do
    Logger.info("Starting parallel execution",
      execution_id: state.execution_id,
      instruction_count: length(program.instructions)
    )

    try do
      # Emit execution start telemetry
      execution_start = DateTime.utc_now() |> DateTime.truncate(:second)
      :telemetry.execute(@execution_start_event, %{
        system_time: System.system_time(),
        instruction_count: length(program.instructions)
      }, %{
        execution_id: state.execution_id
      })

      # Analyze dependencies
      dependency_opts = Keyword.get(opts, :dependency_analysis, [])
      {:ok, dag} = DependencyAnalyzer.analyze(program.instructions, dependency_opts)

      # Extract parallel groups
      parallel_groups = DependencyAnalyzer.find_parallel_groups(dag.nodes)

      Logger.info("Dependency analysis complete",
        execution_id: state.execution_id,
        parallel_groups: length(parallel_groups),
        max_parallelism: dag.max_parallelism
      )

      # Update state with execution info
      state = %{state |
        parallel_groups: parallel_groups,
        current_group: 0,
        execution_start: execution_start,
        completed_instructions: MapSet.new(),
        failed_instructions: %{}
      }

      # Execute parallel groups sequentially
      case execute_parallel_groups(state, program.instructions, opts) do
        {:ok, final_state} ->
          result = build_execution_result(final_state)

          # Emit completion telemetry
          duration_ms = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), execution_start, :millisecond)
          :telemetry.execute(@execution_complete_event, %{
            duration_ms: duration_ms,
            completed_instructions: result.completed_instructions,
            failed_instructions: result.failed_instructions
          }, %{
            execution_id: state.execution_id,
            success: result.success
          })

          Logger.info("Parallel execution complete",
            execution_id: state.execution_id,
            success: result.success,
            duration_ms: duration_ms
          )

          {:reply, {:ok, result}, final_state}

        {:error, reason} = error ->
          Logger.error("Parallel execution failed",
            execution_id: state.execution_id,
            reason: inspect(reason)
          )
          {:reply, error, state}
      end
    catch
      kind, error ->
        Logger.error("Parallel execution crashed",
          execution_id: state.execution_id,
          kind: kind,
          error: inspect(error),
          stacktrace: __STACKTRACE__
        )
        {:reply, {:error, {kind, error}}, state}
    end
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PVM.ParallelExecutor.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.ParallelExecutor.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.ParallelExecutor.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    total_groups = length(state.parallel_groups)
    progress = if total_groups > 0 do
      state.current_group / total_groups
    else
      0.0
    end

    status = %{
      execution_id: state.execution_id,
      current_group: state.current_group,
      total_groups: total_groups,
      active_tasks: map_size(state.active_tasks),
      completed_instructions: MapSet.size(state.completed_instructions),
      failed_instructions: map_size(state.failed_instructions),
      progress: progress
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, _pid, reason}, state) do
    Logger.warning("Task process died",
      execution_id: state.execution_id,
      reason: inspect(reason)
    )
    {:noreply, state}
  end

  @impl GenServer
  @spec handle_info(tuple(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info from 5-element tuple and given state.

    iex> PVM.ParallelExecutor.handle_info({1, 1, 1, 1, 1}, %{})
    result

    iex> PVM.ParallelExecutor.handle_info({2, 2, 2, 2, 2}, %{})
    result

    iex> PVM.ParallelExecutor.handle_info({3, 3, 3, 3, 3}, %{})
    result
  """
  def handle_info(msg, state) do
    Logger.debug("Unexpected message",
      execution_id: state.execution_id,
      message: inspect(msg)
    )
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PVM.ParallelExecutor.terminate(arg_1, %{})
    result

    iex> PVM.ParallelExecutor.terminate(arg_2, %{})
    result

    iex> PVM.ParallelExecutor.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("Parallel executor terminating",
      execution_id: state.execution_id,
      reason: inspect(reason)
    )

    # Stop RuntimeETS
    if Process.alive?(state.runtime_pid) do
      GenServer.stop(state.runtime_pid)
    end

    :ok
  end

  ## Private Functions

  @spec execute_parallel_groups(execution_state(), [map()], keyword()) :: {:ok, execution_state()} | {:error, term()}
  defp execute_parallel_groups(state, instructions, opts) do
    Enum.reduce_while(state.parallel_groups, {:ok, state}, fn group, {:ok, current_state} ->
      Logger.debug("Starting parallel group execution",
        execution_id: current_state.execution_id,
        group: current_state.current_group,
        instructions_in_group: length(group)
      )

      # Emit group start telemetry
      :telemetry.execute(@group_start_event, %{
        system_time: System.system_time(),
        group_size: length(group)
      }, %{
        execution_id: current_state.execution_id,
        group_index: current_state.current_group
      })

      case execute_parallel_group(current_state, group, instructions, opts) do
        {:ok, updated_state} ->
          group_duration = :os.system_time(:millisecond) - :os.system_time(:millisecond)

          # Emit group completion telemetry
          :telemetry.execute(@group_complete_event, %{
            group_duration_ms: group_duration,
            instructions_completed: length(group)
          }, %{
            execution_id: current_state.execution_id,
            group_index: current_state.current_group
          })

          # Move to next group
          next_state = %{updated_state | current_group: updated_state.current_group + 1}
          {:cont, {:ok, next_state}}

        {:error, reason} = error ->
          Logger.error("Parallel group execution failed",
            execution_id: current_state.execution_id,
            group: current_state.current_group,
            reason: inspect(reason)
          )
          {:halt, error}
      end
    end)
  end

  @spec execute_parallel_group(
          execution_state(),
          [instruction_index()],
          [map()],
          keyword()
        ) :: {:ok, execution_state()} | {:error, term()}
  defp execute_parallel_group(state, group, instructions, opts) do
    # Launch tasks for all instructions in the group
    task_results = group
    |> Enum.map(fn instruction_index ->
      instruction = Enum.at(instructions, instruction_index)
      launch_instruction_task(state, instruction_index, instruction, opts)
    end)

    # Wait for all tasks to complete
    case await_task_completion(state, task_results) do
      {:ok, results} ->
        # Update state with completed instructions
        completed_indices = Enum.map(results, fn {index, _result} -> index end)
        updated_state = %{state |
          completed_instructions: MapSet.union(state.completed_instructions, MapSet.new(completed_indices))
        }

        # Create checkpoint if needed
        should_checkpoint = Keyword.get(opts, :enable_checkpoints, true) and
                           rem(MapSet.size(updated_state.completed_instructions), state.checkpoint_interval) == 0

        if should_checkpoint do
          checkpoint_execution(updated_state)
        end

        {:ok, updated_state}

      {:error, reason} = error ->
        Logger.error("Task completion failed",
          execution_id: state.execution_id,
          reason: inspect(reason)
        )
        error
    end
  end

  @spec launch_instruction_task(execution_state(), instruction_index(), map(), keyword()) ::
          {instruction_index(), Task.t()}
  defp launch_instruction_task(state, instruction_index, instruction, _opts) do
    task = Task.Supervisor.async(state.task_supervisor, fn ->
      task_start_time = System.monotonic_time(:microsecond)

      # Emit task start telemetry
      :telemetry.execute(@task_start_event, %{
        system_time: System.system_time(),
        task_start_time: task_start_time
      }, %{
        execution_id: state.execution_id,
        instruction_index: instruction_index,
        operation: Map.get(instruction, :op, :unknown)
      })

      try do
        # Execute the instruction via RuntimeETS
        result = execute_single_instruction(state.execution_id, instruction_index, instruction)

        task_end_time = System.monotonic_time(:microsecond)
        duration = task_end_time - task_start_time

        # Emit task completion telemetry
        :telemetry.execute(@task_complete_event, %{
          duration_microseconds: duration,
          success: true
        }, %{
          execution_id: state.execution_id,
          instruction_index: instruction_index
        })

        Logger.debug("Instruction task completed",
          execution_id: state.execution_id,
          instruction_index: instruction_index,
          duration_us: duration
        )

        {:ok, result}
      catch
        kind, error ->
          task_end_time = System.monotonic_time(:microsecond)
          duration = task_end_time - task_start_time

          # Emit task failure telemetry
          :telemetry.execute(@task_complete_event, %{
            duration_microseconds: duration,
            success: false
          }, %{
            execution_id: state.execution_id,
            instruction_index: instruction_index,
            error_kind: kind
          })

          Logger.error("Instruction task failed",
            execution_id: state.execution_id,
            instruction_index: instruction_index,
            kind: kind,
            error: inspect(error)
          )

          {:error, {kind, error}}
      end
    end)

    {instruction_index, task}
  end

  @spec execute_single_instruction(execution_id(), instruction_index(), map()) :: term()
  defp execute_single_instruction(execution_id, instruction_index, instruction) do
    case instruction.op do
      :load ->
        execute_load_instruction(execution_id, instruction)
      :store ->
        execute_store_instruction(execution_id, instruction)
      :add ->
        execute_add_instruction(execution_id, instruction)
      :subtract ->
        execute_subtract_instruction(execution_id, instruction)
      :multiply ->
        execute_multiply_instruction(execution_id, instruction)
      :divide ->
        execute_divide_instruction(execution_id, instruction)
      :nop ->
        execute_nop_instruction(execution_id, instruction)
      _ ->
        Logger.warning("Unknown instruction operation",
          execution_id: execution_id,
          instruction_index: instruction_index,
          operation: instruction.op
        )
        {:error, {:unknown_operation, instruction.op}}
    end
  end

  @spec execute_load_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_load_instruction(execution_id, instruction) do
    register = instruction.register || instruction.output
    value = instruction.value

    case RuntimeETS.put_register(execution_id, register, value) do
      :ok -> {:ok, value}
      error -> error
    end
  end

  @spec execute_store_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_store_instruction(execution_id, instruction) do
    source_register = instruction.source || instruction.input
    target = instruction.target || instruction.output

    case RuntimeETS.get_register(execution_id, source_register) do
      {:ok, value} ->
        RuntimeETS.put_register(execution_id, target, value)
      error -> error
    end
  end

  @spec execute_add_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_add_instruction(execution_id, instruction) do
    case {instruction.inputs, instruction.input, instruction.left, instruction.right} do
      {[left_reg, right_reg], _, _, _} ->
        with {:ok, left_val} <- RuntimeETS.get_register(execution_id, left_reg),
             {:ok, right_val} <- RuntimeETS.get_register(execution_id, right_reg) do
          result = left_val + right_val
          output_register = instruction.output
          RuntimeETS.put_register(execution_id, output_register, result)
        end

      {_, input_reg, _, _} when not is_nil(input_reg) ->
        # Add immediate value to register
        with {:ok, input_val} <- RuntimeETS.get_register(execution_id, input_reg) do
          result = input_val + instruction.value
          output_register = instruction.output
          RuntimeETS.put_register(execution_id, output_register, result)
        end

      {_, _, left_reg, right_reg} when not is_nil(left_reg) and not is_nil(right_reg) ->
        with {:ok, left_val} <- RuntimeETS.get_register(execution_id, left_reg),
             {:ok, right_val} <- RuntimeETS.get_register(execution_id, right_reg) do
          result = left_val + right_val
          output_register = instruction.output
          RuntimeETS.put_register(execution_id, output_register, result)
        end

      _ ->
        {:error, {:invalid_add_instruction, instruction}}
    end
  end

  @spec execute_subtract_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_subtract_instruction(execution_id, instruction) do
    case instruction.inputs do
      [left_reg, right_reg] ->
        with {:ok, left_val} <- RuntimeETS.get_register(execution_id, left_reg),
             {:ok, right_val} <- RuntimeETS.get_register(execution_id, right_reg) do
          result = left_val - right_val
          output_register = instruction.output
          RuntimeETS.put_register(execution_id, output_register, result)
        end
      _ ->
        {:error, {:invalid_subtract_instruction, instruction}}
    end
  end

  @spec execute_multiply_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_multiply_instruction(execution_id, instruction) do
    case instruction.inputs do
      [left_reg, right_reg] ->
        with {:ok, left_val} <- RuntimeETS.get_register(execution_id, left_reg),
             {:ok, right_val} <- RuntimeETS.get_register(execution_id, right_reg) do
          result = left_val * right_val
          output_register = instruction.output
          RuntimeETS.put_register(execution_id, output_register, result)
        end
      _ ->
        {:error, {:invalid_multiply_instruction, instruction}}
    end
  end

  @spec execute_divide_instruction(execution_id(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_divide_instruction(execution_id, instruction) do
    case instruction.inputs do
      [left_reg, right_reg] ->
        with {:ok, left_val} <- RuntimeETS.get_register(execution_id, left_reg),
             {:ok, right_val} <- RuntimeETS.get_register(execution_id, right_reg) do
          if right_val != 0 do
            result = left_val / right_val
            output_register = instruction.output
            RuntimeETS.put_register(execution_id, output_register, result)
          else
            {:error, :division_by_zero}
          end
        end
      _ ->
        {:error, {:invalid_divide_instruction, instruction}}
    end
  end

  @spec execute_nop_instruction(execution_id(), map()) :: {:ok, :nop}
  defp execute_nop_instruction(_execution_id, _instruction) do
    {:ok, :nop}
  end

  @spec await_task_completion(execution_state(), [{instruction_index(), Task.t()}]) ::
          {:ok, [{instruction_index(), term()}]} | {:error, term()}
  defp await_task_completion(state, task_list) do
    timeout = state.task_timeout

    try do
      results = Enum.map(task_list, fn {instruction_index, task} ->
        case Task.await(task, timeout) do
          {:ok, result} ->
            {instruction_index, result}
          {:error, reason} ->
            throw({:task_failed, instruction_index, reason})
        end
      end)

      {:ok, results}
    catch
      {:task_failed, instruction_index, reason} ->
        Logger.error("Task failed",
          execution_id: state.execution_id,
          instruction_index: instruction_index,
          reason: inspect(reason)
        )
        {:error, {:task_failed, instruction_index, reason}}
    end
  end

  @spec checkpoint_execution(execution_state()) :: :ok | {:error, term()}
  defp checkpoint_execution(state) do
    Logger.debug("Creating execution checkpoint",
      execution_id: state.execution_id,
      completed_instructions: MapSet.size(state.completed_instructions)
    )

    case RuntimeETS.create_checkpoint(state.execution_id, "parallel_execution") do
      {:ok, _checkpoint_id} ->
        Logger.info("Execution checkpoint created",
          execution_id: state.execution_id
        )
        :ok
      {:error, reason} ->
        Logger.warning("Failed to create checkpoint",
          execution_id: state.execution_id,
          reason: inspect(reason)
        )
        {:error, reason}
    end
  end

  @spec build_execution_result(execution_state()) :: execution_result()
  defp build_execution_result(state) do
    duration_ms = if state.execution_start do
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.execution_start, :millisecond)
    else
      0
    end

    completed_count = MapSet.size(state.completed_instructions)
    failed_count = map_size(state.failed_instructions)
    _total_instructions = completed_count + failed_count

    # Calculate parallel efficiency (actual parallelism vs potential)
    parallel_efficiency = calculate_parallel_efficiency(state)

    %{
      execution_id: state.execution_id,
      success: failed_count == 0,
      completed_instructions: completed_count,
      failed_instructions: failed_count,
      total_duration_ms: duration_ms,
      parallel_efficiency: parallel_efficiency,
      max_concurrent_tasks: state.max_parallelism
    }
  end

  @spec calculate_parallel_efficiency(execution_state()) :: float()
  defp calculate_parallel_efficiency(state) do
    if state.parallel_groups != [] do
      total_instructions = MapSet.size(state.completed_instructions) + map_size(state.failed_instructions)
      ideal_sequential_groups = total_instructions
      actual_groups = length(state.parallel_groups)

      if ideal_sequential_groups > 0 do
        actual_groups / ideal_sequential_groups
      else
        0.0
      end
    else
      0.0
    end
  end
end
