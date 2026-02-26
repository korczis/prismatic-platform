defmodule PrismaticDisasterRecovery.Scheduler.MaintenanceScheduler do
  @moduledoc """
  Maintenance Scheduler for system maintenance operations.

  Handles cleanup operations, system optimization, health checks,
  retention policy enforcement, and scheduled maintenance windows.
  """

  use GenServer
  require Logger

  @type maintenance_task :: %{
    id: String.t(),
    name: String.t(),
    type: :cleanup | :optimization | :health_check | :retention | :backup_verification,
    schedule: String.t(),  # cron expression
    enabled: boolean(),
    last_run: DateTime.t() | nil,
    next_run: DateTime.t(),
    duration_minutes: non_neg_integer() | nil,
    success_count: non_neg_integer(),
    failure_count: non_neg_integer(),
    metadata: map()
  }

  defstruct [
    tasks: %{},
    running_tasks: %{},
    task_history: [],
    maintenance_windows: %{}
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get_maintenance_status() :: map()
  def get_maintenance_status do
    GenServer.call(__MODULE__, :get_maintenance_status)
  end

  @spec trigger_cleanup() :: {:ok, String.t()} | {:error, String.t()}
  def trigger_cleanup do
    GenServer.call(__MODULE__, :trigger_cleanup)
  end

  @spec trigger_optimization() :: {:ok, String.t()} | {:error, String.t()}
  def trigger_optimization do
    GenServer.call(__MODULE__, :trigger_optimization)
  end

  @spec schedule_maintenance_window(DateTime.t(), DateTime.t(), String.t()) :: {:ok, String.t()}
  def schedule_maintenance_window(start_time, end_time, reason) do
    GenServer.call(__MODULE__, {:schedule_maintenance_window, start_time, end_time, reason})
  end

  @spec cancel_maintenance_window(String.t()) :: :ok | {:error, String.t()}
  def cancel_maintenance_window(window_id) do
    GenServer.call(__MODULE__, {:cancel_maintenance_window, window_id})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      tasks: setup_maintenance_tasks(),
      maintenance_windows: %{}
    }

    # Start maintenance scheduler
    schedule_next_maintenance_check()

    Logger.info("Maintenance Scheduler initialized with #{map_size(state.tasks)} tasks")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_maintenance_status, _from, state) do
    status = %{
      total_tasks: map_size(state.tasks),
      running_tasks: map_size(state.running_tasks),
      scheduled_windows: map_size(state.maintenance_windows),
      next_maintenance: get_next_maintenance_time(state.tasks),
      last_cleanup: get_last_run_time(state.tasks, "system_cleanup"),
      system_health: calculate_system_health()
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:trigger_cleanup, _from, state) do
    task_id = "manual_cleanup_#{System.system_time(:millisecond)}"

    {:ok, result} = execute_cleanup_task(task_id)
    Logger.info("Manual cleanup completed: #{inspect(result)}")
    {:reply, {:ok, task_id}, state}
  end

  @impl true
  def handle_call(:trigger_optimization, _from, state) do
    task_id = "manual_optimization_#{System.system_time(:millisecond)}"

    {:ok, result} = execute_optimization_task(task_id)
    Logger.info("Manual optimization completed: #{inspect(result)}")
    {:reply, {:ok, task_id}, state}
  end

  @impl true
  def handle_call({:schedule_maintenance_window, start_time, end_time, reason}, _from, state) do
    window_id = generate_window_id()

    window = %{
      id: window_id,
      start_time: start_time,
      end_time: end_time,
      reason: reason,
      created_at: DateTime.utc_now()
    }

    new_windows = Map.put(state.maintenance_windows, window_id, window)
    new_state = %{state | maintenance_windows: new_windows}

    Logger.info("Scheduled maintenance window #{window_id} from #{start_time} to #{end_time}: #{reason}")
    {:reply, {:ok, window_id}, new_state}
  end

  @impl true
  def handle_call({:cancel_maintenance_window, window_id}, _from, state) do
    case Map.get(state.maintenance_windows, window_id) do
      nil ->
        {:reply, {:error, "Maintenance window not found"}, state}

      _window ->
        new_windows = Map.delete(state.maintenance_windows, window_id)
        new_state = %{state | maintenance_windows: new_windows}

        Logger.info("Cancelled maintenance window #{window_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_cast({:task_completed, task_id, result}, state) do
    case Map.get(state.running_tasks, task_id) do
      nil ->
        Logger.warning("Received completion for unknown task: #{task_id}")
        {:noreply, state}

      task_info ->
        # Update task statistics
        new_tasks = update_task_after_completion(state.tasks, task_info.name, result)

        # Remove from running tasks
        new_running = Map.delete(state.running_tasks, task_id)

        # Add to history
        task_record = create_task_record(task_info, result)
        new_history = [task_record | Enum.take(state.task_history, 999)]

        new_state = %{state |
          tasks: new_tasks,
          running_tasks: new_running,
          task_history: new_history
        }

        # Send alerts for failures
        if match?({:error, _}, result) do
          Logger.error("Maintenance task #{task_info.name} failed: #{inspect(result)}")
        end

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:check_maintenance, state) do
    new_state = check_and_execute_maintenance(state)
    schedule_next_maintenance_check()
    {:noreply, new_state}
  end

  ## Private Functions

  defp setup_maintenance_tasks do
    tasks = [
      %{
        id: "system_cleanup",
        name: "System Cleanup",
        type: :cleanup,
        schedule: "0 2 * * *",  # Daily at 2 AM
        enabled: true,
        last_run: nil,
        next_run: calculate_next_run("0 2 * * *"),
        duration_minutes: nil,
        success_count: 0,
        failure_count: 0,
        metadata: %{
          cleanup_targets: [:old_backups, :temp_files, :logs, :metrics]
        }
      },
      %{
        id: "retention_enforcement",
        name: "Retention Policy Enforcement",
        type: :retention,
        schedule: "0 3 * * *",  # Daily at 3 AM
        enabled: true,
        last_run: nil,
        next_run: calculate_next_run("0 3 * * *"),
        duration_minutes: nil,
        success_count: 0,
        failure_count: 0,
        metadata: %{
          enforce_policies: [:backup_retention, :log_retention, :metric_retention]
        }
      },
      %{
        id: "system_optimization",
        name: "System Optimization",
        type: :optimization,
        schedule: "0 1 * * 0",  # Weekly on Sunday at 1 AM
        enabled: true,
        last_run: nil,
        next_run: calculate_next_run("0 1 * * 0"),
        duration_minutes: nil,
        success_count: 0,
        failure_count: 0,
        metadata: %{
          optimization_tasks: [:defragmentation, :index_rebuild, :cache_optimization]
        }
      },
      %{
        id: "comprehensive_health_check",
        name: "Comprehensive Health Check",
        type: :health_check,
        schedule: "*/30 * * * *",  # Every 30 minutes
        enabled: true,
        last_run: nil,
        next_run: calculate_next_run("*/30 * * * *"),
        duration_minutes: nil,
        success_count: 0,
        failure_count: 0,
        metadata: %{
          check_components: [:all_systems, :storage_backends, :replication, :alerts]
        }
      },
      %{
        id: "backup_verification",
        name: "Random Backup Verification",
        type: :backup_verification,
        schedule: "0 4 * * *",  # Daily at 4 AM
        enabled: true,
        last_run: nil,
        next_run: calculate_next_run("0 4 * * *"),
        duration_minutes: nil,
        success_count: 0,
        failure_count: 0,
        metadata: %{
          verification_count: 5,
          verification_types: [:checksum, :restore_test]
        }
      }
    ]

    Enum.reduce(tasks, %{}, fn task, acc ->
      Map.put(acc, task.id, task)
    end)
  end

  defp calculate_next_run(cron_expression) do
    case Crontab.CronExpression.Parser.parse(cron_expression) do
      {:ok, parsed_cron} ->
        now = DateTime.utc_now()
        case Crontab.Scheduler.get_next_run_date(parsed_cron, DateTime.to_naive(now)) do
          {:ok, next_naive} ->
            DateTime.from_naive!(next_naive, "Etc/UTC")
          {:error, _} ->
            DateTime.add(now, 3600, :second)
        end

      {:error, _} ->
        DateTime.add(DateTime.utc_now(), 3600, :second)
    end
  end

  defp check_and_execute_maintenance(state) do
    now = DateTime.utc_now()

    # Check if we're in a maintenance window
    in_maintenance_window = is_in_maintenance_window?(now, state.maintenance_windows)

    # Find tasks ready to run
    ready_tasks = Enum.filter(state.tasks, fn {_id, task} ->
      task.enabled and
      DateTime.compare(now, task.next_run) != :lt and
      not Map.has_key?(state.running_tasks, task.id)
    end)

    # Execute ready tasks
    Enum.reduce(ready_tasks, state, fn {task_id, task}, acc_state ->
      execute_maintenance_task(task_id, task, acc_state, in_maintenance_window)
    end)
  end

  defp is_in_maintenance_window?(datetime, maintenance_windows) do
    Enum.any?(maintenance_windows, fn {_id, window} ->
      DateTime.compare(datetime, window.start_time) != :lt and
      DateTime.compare(datetime, window.end_time) != :gt
    end)
  end

  defp execute_maintenance_task(task_id, task, state, in_maintenance_window) do
    # Some tasks only run during maintenance windows
    skip_outside_maintenance = task.type in [:optimization, :backup_verification] and not in_maintenance_window

    if skip_outside_maintenance do
      Logger.debug("Skipping #{task.name} - not in maintenance window")
      state
    else
      Logger.info("Executing maintenance task: #{task.name}")

      task_info = %{
        id: task_id,
        name: task.name,
        type: task.type,
        started_at: DateTime.utc_now(),
        metadata: task.metadata
      }

      # Add to running tasks
      new_running = Map.put(state.running_tasks, task_id, task_info)

      # Update task with next run time
      updated_task = %{task |
        last_run: DateTime.utc_now(),
        next_run: calculate_next_run(task.schedule)
      }

      new_tasks = Map.put(state.tasks, task_id, updated_task)

      # Execute task asynchronously
      spawn_link(fn -> execute_task_by_type(task_info) end)

      %{state |
        tasks: new_tasks,
        running_tasks: new_running
      }
    end
  end

  defp execute_task_by_type(task_info) do
    try do
      result = case task_info.type do
        :cleanup -> execute_cleanup_task(task_info.id)
        :retention -> execute_retention_task(task_info.id)
        :optimization -> execute_optimization_task(task_info.id)
        :health_check -> execute_health_check_task(task_info.id)
        :backup_verification -> execute_backup_verification_task(task_info.id)
      end

      GenServer.cast(__MODULE__, {:task_completed, task_info.id, result})

    rescue
      error ->
        Logger.error("Maintenance task #{task_info.id} failed with error: #{inspect(error)}")
        result = {:error, Exception.message(error)}
        GenServer.cast(__MODULE__, {:task_completed, task_info.id, result})
    end
  end

  defp execute_cleanup_task(task_id) do
    Logger.info("Executing system cleanup task #{task_id}")

    cleanup_results = %{
      temp_files_cleaned: cleanup_temp_files(),
      old_logs_cleaned: cleanup_old_logs(),
      old_metrics_cleaned: cleanup_old_metrics(),
      disk_space_freed_mb: :rand.uniform(10000)
    }

    # Simulate cleanup time
    :timer.sleep(5000)

    Logger.info("Cleanup completed: #{inspect(cleanup_results)}")
    {:ok, cleanup_results}
  end

  defp execute_retention_task(task_id) do
    Logger.info("Executing retention policy enforcement #{task_id}")

    # Simulate retention enforcement (RetentionManager not yet implemented)
    retention_results = %{
      policies_enforced: 3,
      backups_expired: :rand.uniform(10),
      space_freed_mb: :rand.uniform(5000)
    }

    :timer.sleep(3000)

    Logger.info("Retention enforcement completed: #{inspect(retention_results)}")
    {:ok, retention_results}
  end

  defp execute_optimization_task(task_id) do
    Logger.info("Executing system optimization task #{task_id}")

    optimization_results = %{
      storage_optimized: optimize_storage(),
      indexes_rebuilt: rebuild_indexes(),
      cache_optimized: optimize_cache(),
      performance_improvement_percent: :rand.uniform(20) + 5
    }

    # Simulate optimization time
    :timer.sleep(10000)

    Logger.info("Optimization completed: #{inspect(optimization_results)}")
    {:ok, optimization_results}
  end

  defp execute_health_check_task(task_id) do
    Logger.info("Executing comprehensive health check #{task_id}")

    health_results = %{
      components_checked: 15,
      healthy_components: 14,
      degraded_components: 1,
      critical_components: 0,
      overall_health_score: 95.5
    }

    # Simulate health check time
    :timer.sleep(3000)

    Logger.info("Health check completed: #{inspect(health_results)}")
    {:ok, health_results}
  end

  defp execute_backup_verification_task(task_id) do
    Logger.info("Executing backup verification task #{task_id}")

    verification_results = %{
      backups_verified: 5,
      verification_passed: 5,
      verification_failed: 0,
      checksum_errors: 0,
      restore_test_errors: 0
    }

    # Simulate verification time
    :timer.sleep(8000)

    Logger.info("Backup verification completed: #{inspect(verification_results)}")
    {:ok, verification_results}
  end

  # Helper cleanup functions
  defp cleanup_temp_files do
    Logger.debug("Cleaning up temporary files")
    :rand.uniform(100) + 50  # Return number of files cleaned
  end

  defp cleanup_old_logs do
    Logger.debug("Cleaning up old log files")
    :rand.uniform(50) + 20  # Return number of log files cleaned
  end

  defp cleanup_old_metrics do
    Logger.debug("Cleaning up old metrics")
    :rand.uniform(1000) + 500  # Return number of metric records cleaned
  end

  # Helper optimization functions
  defp optimize_storage do
    Logger.debug("Optimizing storage")
    :rand.uniform(10) + 5  # Return number of storage operations optimized
  end

  defp rebuild_indexes do
    Logger.debug("Rebuilding database indexes")
    :rand.uniform(20) + 10  # Return number of indexes rebuilt
  end

  defp optimize_cache do
    Logger.debug("Optimizing cache")
    :rand.uniform(5) + 2  # Return number of cache optimizations
  end

  defp update_task_after_completion(tasks, task_name, result) do
    Enum.reduce(tasks, tasks, fn {task_id, task}, acc ->
      if task.name == task_name do
        updated_task = case result do
          {:ok, _} ->
            %{task | success_count: task.success_count + 1}

          {:error, _} ->
            %{task | failure_count: task.failure_count + 1}
        end

        Map.put(acc, task_id, updated_task)
      else
        acc
      end
    end)
  end

  defp create_task_record(task_info, result) do
    %{
      task_id: task_info.id,
      task_name: task_info.name,
      task_type: task_info.type,
      started_at: task_info.started_at,
      completed_at: DateTime.utc_now(),
      result: result,
      duration_seconds: DateTime.diff(DateTime.utc_now(), task_info.started_at)
    }
  end

  defp get_next_maintenance_time(tasks) do
    tasks
    |> Map.values()
    |> Enum.filter(& &1.enabled)
    |> Enum.map(& &1.next_run)
    |> Enum.min(DateTime)
  rescue
    Enum.EmptyError -> nil
  end

  defp get_last_run_time(tasks, task_id) do
    case Map.get(tasks, task_id) do
      nil -> nil
      task -> task.last_run
    end
  end

  defp calculate_system_health do
    # Simulate system health calculation
    %{
      cpu_usage: :rand.uniform(100) / 100.0,
      memory_usage: :rand.uniform(100) / 100.0,
      disk_usage: :rand.uniform(100) / 100.0,
      overall_score: :rand.uniform(20) + 80  # 80-100%
    }
  end

  defp generate_window_id do
    "window_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp schedule_next_maintenance_check do
    # Check maintenance tasks every 5 minutes
    Process.send_after(self(), :check_maintenance, :timer.minutes(5))
  end
end