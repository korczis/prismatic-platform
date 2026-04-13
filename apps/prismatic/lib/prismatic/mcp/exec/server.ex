defmodule Prismatic.MCP.Exec.Server do
  @moduledoc """
  GenServer for MCP tool execution with queue management and concurrency control.

  Provides:
  - FIFO execution queue for pending requests
  - Max concurrent execution limit (default 4)
  - Timeout handling with automatic cancellation
  - Task isolation via Task.Supervisor
  - Execution state management

  ## State Structure

      %{
        queue: :queue,  # FIFO queue of pending executions
        in_flight: %{execution_id => task_info},
        max_concurrent: integer(),
        task_supervisor: pid()
      }

  ## Configuration

      config :prismatic, :mcp,
        max_exec_concurrency: 4,
        default_exec_timeout: 30_000
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  alias Prismatic.MCP.Tools

  @type execution_request :: %{
          tool_name: String.t(),
          args: map(),
          opts: keyword(),
          from: GenServer.from(),
          execution_id: String.t(),
          enqueued_at: integer()
        }

  @type task_info :: %{
          task: Task.t(),
          started_at: integer(),
          tool_name: String.t(),
          timeout: pos_integer(),
          from: GenServer.from()
        }

  @type state :: %{
          queue: :queue.queue(execution_request()),
          in_flight: %{String.t() => task_info()},
          max_concurrent: pos_integer(),
          task_supervisor: pid()
        }

  ## Client API

  @doc """
  Start the Exec.Server GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a tool through the queue system.

  Returns immediately with execution_id, actual execution happens async.
  """
  @spec execute(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def execute(tool_name, args, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    # Add buffer for queue time
    call_timeout = timeout + 5_000

    GenServer.call(__MODULE__, {:execute, tool_name, args, opts}, call_timeout)
  end

  @doc """
  Get current queue and execution statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Cancel a running execution by execution_id.
  """
  @spec cancel(String.t()) :: :ok | {:error, :not_found}
  def cancel(execution_id) do
    GenServer.call(__MODULE__, {:cancel, execution_id}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    max_concurrent = Keyword.get(opts, :max_concurrent, get_max_concurrent())

    # Start Task.Supervisor for execution isolation
    {:ok, supervisor} =
      Task.Supervisor.start_link(
        name: Prismatic.MCP.Exec.TaskSupervisor,
        max_children: max_concurrent * 2
      )

    state = %{
      queue: :queue.new(),
      in_flight: %{},
      max_concurrent: max_concurrent,
      task_supervisor: supervisor
    }

    Logger.info("Exec.Server started with max_concurrent=#{max_concurrent}")

    {:ok, state}
  end

  @impl true
  def handle_call({:execute, tool_name, args, opts}, from, state) do
    execution_id = generate_execution_id()
    dry_run = Keyword.get(opts, :dry_run, false)

    # Dry run executions bypass queue
    if dry_run do
      case execute_dry_run(tool_name, args) do
        {:ok, plan} -> {:reply, {:ok, plan}, state}
        {:error, reason} -> {:reply, {:error, reason}, state}
      end
    else
      # Validate tool early to avoid wrapping in task result
      case validate_tool(tool_name) do
        :ok ->
          # Add to queue or execute immediately
          request = %{
            tool_name: tool_name,
            args: args,
            opts: opts,
            from: from,
            execution_id: execution_id,
            enqueued_at: System.monotonic_time()
          }

          state = enqueue_or_execute(request, state)
          {:noreply, state}

        {:error, reason} ->
          # Return error immediately without spawning task
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      queue_length: :queue.len(state.queue),
      in_flight_count: map_size(state.in_flight),
      max_concurrent: state.max_concurrent,
      available_slots: state.max_concurrent - map_size(state.in_flight)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:cancel, execution_id}, _from, state) do
    case Map.get(state.in_flight, execution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task_info ->
        # Kill the task
        Task.Supervisor.terminate_child(state.task_supervisor, task_info.task.pid)

        # Reply to caller with cancellation
        GenServer.reply(task_info.from, {:error, :cancelled})

        # Remove from in_flight
        state = %{state | in_flight: Map.delete(state.in_flight, execution_id)}

        # Process next in queue
        state = process_queue(state)

        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_info({ref, result}, state) when is_reference(ref) do
    # Task completed successfully
    case find_execution_by_ref(ref, state.in_flight) do
      {execution_id, task_info} ->
        # Reply to caller
        GenServer.reply(task_info.from, {:ok, result})

        # Calculate duration
        duration_ms =
          System.convert_time_unit(
            System.monotonic_time() - task_info.started_at,
            :native,
            :millisecond
          )

        # Publish completion event for vector memory
        publish_execution_completion(execution_id, task_info, result, duration_ms, "success")

        # Demonitor and flush
        Process.demonitor(ref, [:flush])

        # Remove from in_flight
        state = %{state | in_flight: Map.delete(state.in_flight, execution_id)}

        # Process next in queue
        state = process_queue(state)

        {:noreply, state}

      nil ->
        # Unknown task, ignore
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    # Task died or was killed
    case find_execution_by_ref(ref, state.in_flight) do
      {execution_id, task_info} ->
        error_result =
          case reason do
            :normal -> {:error, :normal_exit}
            :killed -> {:error, :timeout}
            other -> {:error, {:task_failed, other}}
          end

        # Calculate duration
        duration_ms =
          System.convert_time_unit(
            System.monotonic_time() - task_info.started_at,
            :native,
            :millisecond
          )

        # Publish failure event for vector memory
        publish_execution_completion(execution_id, task_info, error_result, duration_ms, "failed")

        # Reply to caller with error
        GenServer.reply(task_info.from, error_result)

        # Remove from in_flight
        state = %{state | in_flight: Map.delete(state.in_flight, execution_id)}

        # Process next in queue
        state = process_queue(state)

        {:noreply, state}

      nil ->
        # Unknown task, ignore
        {:noreply, state}
    end
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, state) do
    Logger.warning("Exec.Server terminating: #{inspect(reason)}")

    # Cancel all in-flight executions
    Enum.each(state.in_flight, fn {_id, task_info} ->
      Task.Supervisor.terminate_child(state.task_supervisor, task_info.task.pid)
      GenServer.reply(task_info.from, {:error, :server_shutdown})
    end)

    # Reply to all queued requests
    :queue.to_list(state.queue)
    |> Enum.each(fn request ->
      GenServer.reply(request.from, {:error, :server_shutdown})
    end)

    :ok
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # Migration from version 1.0.0 (no changes needed for initial version)
    {:ok, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.1.0", old_state, _extra) do
    # Example migration from v1.0.0 to v1.1.0
    # Handles: queue migration, new fields, task_supervisor PID lookup
    Logger.info("Migrating Exec.Server from v1.0.0 to v1.1.0")

    # 1. Migrate queue (:queue is opaque type)
    #    Convert to list, transform items, rebuild queue
    queue_list = :queue.to_list(old_state.queue)

    migrated_queue_items =
      Enum.map(queue_list, fn request ->
        # Add new fields or transform existing ones
        request
        |> Map.put_new(:priority, :normal)
        |> Map.put_new(:metadata, %{})
      end)

    new_queue = :queue.from_list(migrated_queue_items)

    # 2. Re-lookup task_supervisor PID
    #    PIDs don't survive hot-swap, must find supervisor again
    task_supervisor =
      case Process.whereis(Prismatic.MCP.Exec.TaskSupervisor) do
        nil ->
          Logger.warning("TaskSupervisor not found during migration, starting new one")
          {:ok, supervisor} = Task.Supervisor.start_link(name: Prismatic.MCP.Exec.TaskSupervisor)
          supervisor

        pid ->
          pid
      end

    # 3. Build new state with migrated data
    new_state =
      old_state
      |> Map.put(:queue, new_queue)
      |> Map.put(:task_supervisor, task_supervisor)
      |> Map.put_new(:metrics, %{total_executions: 0, failed_executions: 0})
      |> Map.put_new(:circuit_breaker_status, :closed)

    Logger.info(
      "Exec.Server migration completed: #{map_size(new_state.in_flight)} in-flight, #{:queue.len(new_state.queue)} queued"
    )

    {:ok, new_state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change(old_vsn, state, _extra) do
    # Default: Attempt minimal migration
    # Re-lookup supervisor PID (always necessary after hot-swap)
    Logger.info("code_change called for Exec.Server from unknown version #{inspect(old_vsn)}")

    task_supervisor =
      case Process.whereis(Prismatic.MCP.Exec.TaskSupervisor) do
        nil ->
          Logger.error("TaskSupervisor not found, state may be inconsistent")
          state.task_supervisor

        pid ->
          pid
      end

    {:ok, %{state | task_supervisor: task_supervisor}}
  end

  ## Private Functions

  defp enqueue_or_execute(request, state) do
    if map_size(state.in_flight) < state.max_concurrent do
      execute_request(request, state)
    else
      # Add to queue
      queue = :queue.in(request, state.queue)
      %{state | queue: queue}
    end
  end

  defp execute_request(request, state) do
    timeout = Keyword.get(request.opts, :timeout, 30_000)

    # Start task with timeout
    task =
      Task.Supervisor.async_nolink(state.task_supervisor, fn ->
        # Execute with timeout monitoring
        _task_ref = make_ref()

        execute_task = fn ->
          # Canonical: delegate to Executor pipeline
          case Prismatic.MCP.Executor.execute(request.tool_name, request.args, source: :internal) do
            {:ok, %{data: data}} -> {:ok, data}
            {:error, %{errors: [%{message: msg} | _]}} -> {:error, msg}
            {:error, _} -> {:error, "execution failed"}
          end
        end

        # Execute with timeout
        try do
          Task.async(execute_task)
          |> Task.await(timeout)
        catch
          :exit, {:timeout, _} -> {:error, :timeout}
        end
      end)

    # Store in in_flight
    task_info = %{
      task: task,
      started_at: System.monotonic_time(),
      tool_name: request.tool_name,
      timeout: timeout,
      from: request.from
    }

    in_flight = Map.put(state.in_flight, request.execution_id, task_info)

    %{state | in_flight: in_flight}
  end

  defp process_queue(state) do
    if map_size(state.in_flight) < state.max_concurrent and :queue.len(state.queue) > 0 do
      case :queue.out(state.queue) do
        {{:value, request}, new_queue} ->
          state = %{state | queue: new_queue}
          execute_request(request, state)

        {:empty, _} ->
          state
      end
    else
      state
    end
  end

  defp find_execution_by_ref(ref, in_flight) do
    Enum.find_value(in_flight, fn {id, task_info} ->
      if task_info.task.ref == ref do
        {id, task_info}
      end
    end)
  end

  defp execute_dry_run(tool_name, args) do
    # Validate tool
    with :ok <- validate_tool(tool_name),
         {:ok, tool} <- Tools.get_tool(tool_name),
         :ok <- Tools.validate_input(tool_name, args) do
      plan = %{
        tool: tool.name,
        description: tool.description,
        category: tool.category,
        requires_auth: tool.requires_auth,
        requires_exec_permission: tool.requires_exec_permission,
        args: args,
        estimated_steps: estimate_execution_steps(tool),
        estimated_duration_ms: estimate_duration(tool),
        dry_run: true
      }

      {:ok, plan}
    end
  end

  defp validate_tool(tool_name) do
    # Canonical: use Executor registry-based check instead of prefix whitelist
    if Prismatic.MCP.Executor.tool_allowed?(tool_name) do
      :ok
    else
      Logger.warning("Tool not in registry: #{tool_name}")
      {:error, :invalid_tool}
    end
  end

  defp estimate_execution_steps(tool) do
    case tool.category do
      "blackboard" -> 2
      "agent" -> 3
      "system" -> 1
      "storage" -> 2
      "exec" -> 5
      _ -> 1
    end
  end

  defp estimate_duration(tool) do
    case tool.category do
      "blackboard" -> 50
      "agent" -> 100
      "system" -> 10
      "storage" -> 75
      "exec" -> 500
      _ -> 100
    end
  end

  defp get_max_concurrent do
    Application.get_env(:prismatic, :mcp)[:max_exec_concurrency] || 4
  end

  defp generate_execution_id do
    "exec_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp publish_execution_completion(execution_id, task_info, result, duration_ms, status) do
    # Publish to vector memory for indexing
    execution_data = %{
      id: execution_id,
      tool_name: task_info.tool_name,
      # Would need to store request data in task_info
      request: %{},
      response: result,
      status: status,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      # Would need user context in task_info
      user_id: nil,
      # Would need org context in task_info
      org_id: nil
    }

    Prismatic.Search.Events.publish_mcp_execution_complete(execution_data)
  rescue
    e ->
      Logger.error("Failed to publish execution completion: #{inspect(e)}")
      :ok
  end
end
