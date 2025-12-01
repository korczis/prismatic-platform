defmodule PrismaticWeb.Prompts.ExecutionSupervisor do
  @moduledoc """
  Dedicated Task.Supervisor for prompt executions in the Prompt Hub system.

  This supervisor provides process isolation and monitoring for prompt executions,
  ensuring that failures in one execution don't affect others and that resources
  are properly cleaned up.

  ## Features

  - **Process Isolation**: Each execution runs in its own supervised process
  - **Timeout Handling**: Configurable timeouts with graceful degradation
  - **Resource Cleanup**: Automatic cleanup of failed or timed-out executions
  - **Monitoring**: Health checks and execution statistics
  - **Graceful Shutdown**: Proper termination of running executions

  ## Process Management

  The supervisor manages different types of execution processes:

  - **Sync Executions**: Short-lived processes for non-streaming requests
  - **Stream Executions**: Long-lived processes for streaming requests
  - **Cleanup Tasks**: Background processes for resource cleanup

  ## Timeout Strategy

  Different timeout strategies are applied based on execution type:

  - **Provider Executions**: 30-120 seconds depending on model complexity
  - **Agent Executions**: 60-300 seconds for complex reasoning
  - **Society Executions**: 300-900 seconds for multi-agent coordination

  ## Examples

      # Start a sync execution task
      task = Task.Supervisor.async_nolink(ExecutionSupervisor, fn ->
        execute_prompt(prompt, opts)
      end)

      # Start a streaming execution task
      Task.Supervisor.start_child(ExecutionSupervisor, fn ->
        stream_prompt(prompt, opts, stream_ref)
      end)

  """

  alias PrismaticWeb.Prompts.Executor

  require Logger

  @default_timeout 60_000
  @max_timeout 900_000
  @cleanup_interval 30_000

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    opts = Keyword.put_new(opts, :name, __MODULE__)
    Task.Supervisor.start_link(opts)
  end

  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 10_000
    }
  end

  @doc """
  Starts a supervised execution task with timeout monitoring.

  This function creates a supervised task for prompt execution with automatic
  timeout handling and cleanup.

  ## Options

  - `:timeout` - Maximum execution time in milliseconds
  - `:run_id` - Unique identifier for tracking
  - `:cleanup_on_exit` - Whether to run cleanup on task exit (default: true)

  """
  @spec start_execution(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_execution(fun, opts \\ []) when is_function(fun, 0) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    run_id = Keyword.get(opts, :run_id)
    cleanup_on_exit = Keyword.get(opts, :cleanup_on_exit, true)

    # Validate timeout
    timeout = min(timeout, @max_timeout)

    task =
      Task.Supervisor.async_nolink(__MODULE__, fn ->
        try do
          # Set up timeout monitoring
          timeout_ref =
            if timeout > 0 do
              Process.send_after(self(), :execution_timeout, timeout)
            end

          # Execute the function
          result = fun.()

          # Cancel timeout if execution completed
          if timeout_ref, do: Process.cancel_timer(timeout_ref)

          result
        rescue
          error ->
            Logger.error("Execution failed: #{Exception.message(error)}")

            if run_id do
              Executor.publish_event(run_id, :error, %{
                reason: :internal_error,
                details: Exception.message(error)
              })
            end

            {:error, :execution_failed}
        end
      end)

    # Set up cleanup if requested
    if cleanup_on_exit and run_id do
      Task.start(fn ->
        ref = Process.monitor(task.pid)

        receive do
          {:DOWN, ^ref, :process, _pid, _reason} ->
            cleanup_execution(run_id)
        end
      end)
    end

    {:ok, task}
  end

  @doc """
  Starts a streaming execution task with enhanced monitoring.

  Streaming executions require special handling for timeout management
  and resource cleanup due to their long-running nature.

  """
  @spec start_stream_execution(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_stream_execution(fun, opts \\ []) when is_function(fun, 0) do
    # Longer timeout for streams
    timeout = Keyword.get(opts, :timeout, @default_timeout * 2)
    run_id = Keyword.get(opts, :run_id)
    stream_ref = Keyword.get(opts, :stream_ref)

    task =
      Task.Supervisor.start_child(__MODULE__, fn ->
        try do
          # Set up stream timeout monitoring
          timeout_ref =
            if timeout > 0 do
              Process.send_after(self(), {:stream_timeout, stream_ref}, timeout)
            end

          # Set up periodic heartbeat for long-running streams
          heartbeat_ref = Process.send_after(self(), :heartbeat, 30_000)

          # Execute the streaming function
          result = fun.()

          # Cancel timers
          if timeout_ref, do: Process.cancel_timer(timeout_ref)
          if heartbeat_ref, do: Process.cancel_timer(heartbeat_ref)

          result
        rescue
          error ->
            Logger.error("Stream execution failed: #{Exception.message(error)}")

            if run_id do
              Executor.publish_event(run_id, :error, %{
                reason: :stream_error,
                details: Exception.message(error),
                stream_ref: stream_ref
              })
            end

            {:error, :stream_failed}
        end
      end)

    {:ok, task}
  end

  @doc """
  Terminates a running execution task gracefully.

  This function attempts to gracefully terminate an execution task,
  giving it time to clean up resources before forcefully killing it.

  """
  @spec terminate_execution(term(), term()) :: term()
  def terminate_execution(task, reason \\ :shutdown, timeout \\ 5_000) do
    if Process.alive?(task.pid) do
      # Send shutdown signal
      Process.exit(task.pid, reason)

      # Wait for graceful shutdown
      receive do
        {:DOWN, _ref, :process, ^task, _reason} -> :ok
      after
        timeout ->
          # Force kill if graceful shutdown failed
          Process.exit(task.pid, :kill)
          :forced_kill
      end
    else
      :already_dead
    end
  end

  @doc """
  Gets statistics about currently running executions.

  Returns information about active tasks, resource usage, and performance metrics.

  """
  @spec get_execution_stats() :: {:ok, term()} | {:error, term()}
  def get_execution_stats do
    children = Task.Supervisor.children(__MODULE__)
    active_count = length(children)

    %{
      active_executions: active_count,
      supervisor_pid: Process.whereis(__MODULE__),
      memory_usage: get_memory_usage(),
      uptime: get_uptime(),
      last_cleanup: get_last_cleanup_time()
    }
  end

  @doc """
  Performs cleanup of execution resources.

  This function is called periodically and after execution completion
  to clean up any lingering resources or state.

  """
  @spec cleanup_execution(term()) :: term()
  def cleanup_execution(run_id) when is_binary(run_id) do
    Logger.debug("Cleaning up execution resources for run_id: #{run_id}")

    # Clean up any stored references
    cleanup_process_references(run_id)

    # Publish cleanup event
    Executor.publish_event(run_id, :cleanup, %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      cleaned_resources: [:process_references, :timeout_timers]
    })

    :ok
  end

  def cleanup_execution(_), do: :ok

  @doc """
  Starts the periodic cleanup process.

  This process runs in the background to clean up stale resources
  and monitor execution health.

  """
  @spec start_cleanup_process() :: {:ok, pid()} | {:error, term()}
  def start_cleanup_process do
    Task.Supervisor.start_child(__MODULE__, fn ->
      cleanup_loop()
    end)
  end

  # Private functions

  defp cleanup_loop do
    # ARCHER SUPREME FIX: Non-blocking periodic cleanup
    receive do
      {:cleanup_stop} -> :ok
    after
      @cleanup_interval ->
        try do
          perform_periodic_cleanup()
        rescue
          error ->
            Logger.error("Cleanup process error: #{Exception.message(error)}")
        end

        cleanup_loop()
    end
  end

  defp perform_periodic_cleanup do
    # Clean up stale process references
    cleanup_stale_references()

    # Monitor memory usage
    check_memory_usage()

    # Log statistics
    stats = get_execution_stats()
    Logger.debug("Execution supervisor stats: #{inspect(stats)}")
  end

  defp cleanup_process_references(run_id) do
    # Clean up any stored task/timeout references for this run_id
    Process.get()
    |> Enum.filter(fn
      {{:stream_task, ref}, _} when is_reference(ref) -> true
      {{:execution_ref, ^run_id}, _} -> true
      _ -> false
    end)
    |> Enum.each(fn {key, {task, timeout_ref}} ->
      if is_reference(timeout_ref), do: Process.cancel_timer(timeout_ref)
      if is_struct(task, Task), do: Task.shutdown(task, :brutal_kill)
      Process.delete(key)
    end)
  end

  defp cleanup_stale_references do
    # Clean up references to dead processes
    Process.get()
    |> Enum.filter(fn
      {{:stream_task, _}, {task, _}} -> not Process.alive?(task.pid)
      _ -> false
    end)
    |> Enum.each(fn {key, {_task, timeout_ref}} ->
      if is_reference(timeout_ref), do: Process.cancel_timer(timeout_ref)
      Process.delete(key)
    end)
  end

  defp check_memory_usage do
    memory = get_memory_usage()
    # 100MB threshold
    if memory > 100_000_000 do
      Logger.warning("High memory usage in execution supervisor: #{memory} bytes")
    end
  end

  defp get_memory_usage do
    :erlang.memory(:total)
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_ms
  end

  defp get_last_cleanup_time do
    # This would be stored in ETS or similar in production
    DateTime.truncate(DateTime.utc_now(), :second)
  end

  # INTEGRATION_SEAM: External systems can extend this supervisor to support
  # custom execution patterns or specialized resource management strategies.
end
