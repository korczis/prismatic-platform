defmodule PrismaticDisasterRecovery.Scheduler.BackupScheduler do
  @moduledoc """
  Backup Scheduler for automated backup orchestration.

  Manages scheduled backup jobs, retention policies, and backup windows.
  Integrates with the BackupOrchestrator for actual backup execution.
  """

  use GenServer
  require Logger

  alias PrismaticDisasterRecovery.{Config, BackupOrchestrator}

  @type schedule_type :: :hourly | :daily | :weekly | :monthly | :custom
  @type schedule_status :: :active | :paused | :disabled

  @type backup_schedule :: %{
          id: String.t(),
          name: String.t(),
          source: String.t(),
          backup_type: BackupOrchestrator.backup_type(),
          schedule_type: schedule_type(),
          cron_expression: String.t() | nil,
          priority: BackupOrchestrator.backup_priority(),
          status: schedule_status(),
          last_run: DateTime.t() | nil,
          next_run: DateTime.t() | nil,
          retention_days: non_neg_integer(),
          metadata: map()
        }

  defstruct [
    :schedules,
    :running_jobs,
    :job_history,
    :statistics
  ]

  ## Client API

  @doc """
  Starts the BackupScheduler GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Creates a new backup schedule.
  """
  @spec create_schedule(map()) :: {:ok, String.t()} | {:error, String.t()}
  def create_schedule(params) do
    GenServer.call(__MODULE__, {:create_schedule, params})
  end

  @doc """
  Lists all schedules.
  """
  @spec list_schedules() :: [backup_schedule()]
  def list_schedules do
    GenServer.call(__MODULE__, :list_schedules)
  end

  @doc """
  Gets a specific schedule.
  """
  @spec get_schedule(String.t()) :: {:ok, backup_schedule()} | {:error, :not_found}
  def get_schedule(schedule_id) do
    GenServer.call(__MODULE__, {:get_schedule, schedule_id})
  end

  @doc """
  Updates a schedule.
  """
  @spec update_schedule(String.t(), map()) :: {:ok, backup_schedule()} | {:error, String.t()}
  def update_schedule(schedule_id, params) do
    GenServer.call(__MODULE__, {:update_schedule, schedule_id, params})
  end

  @doc """
  Deletes a schedule.
  """
  @spec delete_schedule(String.t()) :: :ok | {:error, String.t()}
  def delete_schedule(schedule_id) do
    GenServer.call(__MODULE__, {:delete_schedule, schedule_id})
  end

  @doc """
  Triggers a scheduled backup immediately.
  """
  @spec trigger_backup(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def trigger_backup(schedule_id) do
    GenServer.call(__MODULE__, {:trigger_backup, schedule_id})
  end

  @doc """
  Pauses a schedule.
  """
  @spec pause_schedule(String.t()) :: :ok | {:error, String.t()}
  def pause_schedule(schedule_id) do
    GenServer.call(__MODULE__, {:pause_schedule, schedule_id})
  end

  @doc """
  Resumes a paused schedule.
  """
  @spec resume_schedule(String.t()) :: :ok | {:error, String.t()}
  def resume_schedule(schedule_id) do
    GenServer.call(__MODULE__, {:resume_schedule, schedule_id})
  end

  @doc """
  Gets scheduler statistics.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      schedules: %{},
      running_jobs: %{},
      job_history: [],
      statistics: initial_statistics()
    }

    # Load default schedules from config
    state = load_default_schedules(state)

    # Start schedule checker
    schedule_next_check()

    Logger.info("BackupScheduler initialized with #{map_size(state.schedules)} schedules")
    {:ok, state}
  end

  @impl true
  def handle_call({:create_schedule, params}, _from, state) do
    schedule_id = generate_schedule_id()

    schedule = %{
      id: schedule_id,
      name: Map.get(params, :name, "Schedule #{schedule_id}"),
      source: Map.get(params, :source),
      backup_type: Map.get(params, :backup_type, :incremental),
      schedule_type: Map.get(params, :schedule_type, :daily),
      cron_expression: Map.get(params, :cron_expression),
      priority: Map.get(params, :priority, :medium),
      status: :active,
      last_run: nil,
      next_run: calculate_next_run(Map.get(params, :schedule_type, :daily), Map.get(params, :cron_expression)),
      retention_days: Map.get(params, :retention_days, 30),
      metadata: Map.get(params, :metadata, %{})
    }

    new_schedules = Map.put(state.schedules, schedule_id, schedule)
    new_state = %{state | schedules: new_schedules}

    Logger.info("Created backup schedule #{schedule_id}: #{schedule.name}")
    {:reply, {:ok, schedule_id}, new_state}
  end

  @impl true
  def handle_call(:list_schedules, _from, state) do
    schedules = Map.values(state.schedules)
    {:reply, schedules, state}
  end

  @impl true
  def handle_call({:get_schedule, schedule_id}, _from, state) do
    case Map.get(state.schedules, schedule_id) do
      nil -> {:reply, {:error, :not_found}, state}
      schedule -> {:reply, {:ok, schedule}, state}
    end
  end

  @impl true
  def handle_call({:update_schedule, schedule_id, params}, _from, state) do
    case Map.get(state.schedules, schedule_id) do
      nil ->
        {:reply, {:error, "Schedule not found"}, state}

      schedule ->
        updated =
          schedule
          |> Map.merge(Map.take(params, [:name, :source, :backup_type, :priority, :retention_days, :metadata]))
          |> maybe_update_schedule_timing(params)

        new_schedules = Map.put(state.schedules, schedule_id, updated)
        new_state = %{state | schedules: new_schedules}

        Logger.info("Updated backup schedule #{schedule_id}")
        {:reply, {:ok, updated}, new_state}
    end
  end

  @impl true
  def handle_call({:delete_schedule, schedule_id}, _from, state) do
    if Map.has_key?(state.schedules, schedule_id) do
      new_schedules = Map.delete(state.schedules, schedule_id)
      new_state = %{state | schedules: new_schedules}

      Logger.info("Deleted backup schedule #{schedule_id}")
      {:reply, :ok, new_state}
    else
      {:reply, {:error, "Schedule not found"}, state}
    end
  end

  @impl true
  def handle_call({:trigger_backup, schedule_id}, _from, state) do
    case Map.get(state.schedules, schedule_id) do
      nil ->
        {:reply, {:error, "Schedule not found"}, state}

      schedule ->
        case BackupOrchestrator.start_backup(schedule.source, schedule.backup_type,
               priority: schedule.priority,
               metadata: Map.put(schedule.metadata, :schedule_id, schedule_id)
             ) do
          {:ok, backup_id} ->
            # Update schedule with last run time
            updated = %{
              schedule
              | last_run: DateTime.utc_now(),
                next_run: calculate_next_run(schedule.schedule_type, schedule.cron_expression)
            }

            new_schedules = Map.put(state.schedules, schedule_id, updated)
            new_running = Map.put(state.running_jobs, backup_id, schedule_id)
            new_state = %{state | schedules: new_schedules, running_jobs: new_running}

            {:reply, {:ok, backup_id}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:pause_schedule, schedule_id}, _from, state) do
    case Map.get(state.schedules, schedule_id) do
      nil ->
        {:reply, {:error, "Schedule not found"}, state}

      schedule ->
        updated = %{schedule | status: :paused}
        new_schedules = Map.put(state.schedules, schedule_id, updated)
        new_state = %{state | schedules: new_schedules}

        Logger.info("Paused backup schedule #{schedule_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:resume_schedule, schedule_id}, _from, state) do
    case Map.get(state.schedules, schedule_id) do
      nil ->
        {:reply, {:error, "Schedule not found"}, state}

      schedule ->
        updated = %{
          schedule
          | status: :active,
            next_run: calculate_next_run(schedule.schedule_type, schedule.cron_expression)
        }

        new_schedules = Map.put(state.schedules, schedule_id, updated)
        new_state = %{state | schedules: new_schedules}

        Logger.info("Resumed backup schedule #{schedule_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats =
      Map.merge(state.statistics, %{
        total_schedules: map_size(state.schedules),
        active_schedules: Enum.count(state.schedules, fn {_, s} -> s.status == :active end),
        paused_schedules: Enum.count(state.schedules, fn {_, s} -> s.status == :paused end),
        running_jobs: map_size(state.running_jobs)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:check_schedules, state) do
    now = DateTime.utc_now()

    # Find schedules that are due
    due_schedules =
      Enum.filter(state.schedules, fn {_id, schedule} ->
        schedule.status == :active and
          schedule.next_run != nil and
          DateTime.compare(schedule.next_run, now) != :gt
      end)

    # Trigger due backups
    new_state =
      Enum.reduce(due_schedules, state, fn {schedule_id, schedule}, acc_state ->
        case BackupOrchestrator.start_backup(schedule.source, schedule.backup_type,
               priority: schedule.priority,
               metadata: Map.put(schedule.metadata, :schedule_id, schedule_id)
             ) do
          {:ok, backup_id} ->
            updated = %{
              schedule
              | last_run: DateTime.utc_now(),
                next_run: calculate_next_run(schedule.schedule_type, schedule.cron_expression)
            }

            new_schedules = Map.put(acc_state.schedules, schedule_id, updated)
            new_running = Map.put(acc_state.running_jobs, backup_id, schedule_id)

            Logger.info("Triggered scheduled backup #{backup_id} for schedule #{schedule_id}")
            %{acc_state | schedules: new_schedules, running_jobs: new_running}

          {:error, reason} ->
            Logger.error("Failed to trigger backup for schedule #{schedule_id}: #{reason}")
            acc_state
        end
      end)

    schedule_next_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:backup_completed, backup_id, result}, state) do
    case Map.get(state.running_jobs, backup_id) do
      nil ->
        {:noreply, state}

      schedule_id ->
        new_running = Map.delete(state.running_jobs, backup_id)
        new_stats = update_statistics(state.statistics, result)

        # Add to history
        history_entry = %{
          backup_id: backup_id,
          schedule_id: schedule_id,
          result: result,
          timestamp: DateTime.utc_now()
        }

        new_history = [history_entry | Enum.take(state.job_history, 999)]

        new_state = %{
          state
          | running_jobs: new_running,
            statistics: new_stats,
            job_history: new_history
        }

        {:noreply, new_state}
    end
  end

  ## Private Functions

  defp generate_schedule_id do
    "sched_" <>
      (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp initial_statistics do
    %{
      total_triggered: 0,
      successful: 0,
      failed: 0,
      last_trigger: nil
    }
  end

  defp load_default_schedules(state) do
    default_schedules = Config.get(:default_backup_schedules, [])

    Enum.reduce(default_schedules, state, fn schedule_config, acc_state ->
      schedule_id = generate_schedule_id()

      schedule = %{
        id: schedule_id,
        name: Map.get(schedule_config, :name, "Default Schedule"),
        source: Map.get(schedule_config, :source),
        backup_type: Map.get(schedule_config, :backup_type, :full),
        schedule_type: Map.get(schedule_config, :schedule_type, :daily),
        cron_expression: Map.get(schedule_config, :cron_expression),
        priority: Map.get(schedule_config, :priority, :medium),
        status: :active,
        last_run: nil,
        next_run: calculate_next_run(Map.get(schedule_config, :schedule_type, :daily), Map.get(schedule_config, :cron_expression)),
        retention_days: Map.get(schedule_config, :retention_days, 30),
        metadata: Map.get(schedule_config, :metadata, %{})
      }

      new_schedules = Map.put(acc_state.schedules, schedule_id, schedule)
      %{acc_state | schedules: new_schedules}
    end)
  end

  defp calculate_next_run(schedule_type, _cron_expression) do
    now = DateTime.utc_now()

    case schedule_type do
      :hourly -> DateTime.add(now, 3600, :second)
      :daily -> DateTime.add(now, 86400, :second)
      :weekly -> DateTime.add(now, 604_800, :second)
      :monthly -> DateTime.add(now, 2_592_000, :second)
      :custom -> DateTime.add(now, 86400, :second)
    end
  end

  defp maybe_update_schedule_timing(schedule, params) do
    if Map.has_key?(params, :schedule_type) or Map.has_key?(params, :cron_expression) do
      schedule_type = Map.get(params, :schedule_type) || schedule.schedule_type
      cron = Map.get(params, :cron_expression) || schedule.cron_expression

      %{
        schedule
        | schedule_type: schedule_type,
          cron_expression: cron,
          next_run: calculate_next_run(schedule_type, cron)
      }
    else
      schedule
    end
  end

  defp update_statistics(stats, result) do
    success_delta = if result == :ok, do: 1, else: 0
    fail_delta = if result != :ok, do: 1, else: 0

    %{
      stats
      | total_triggered: stats.total_triggered + 1,
        successful: stats.successful + success_delta,
        failed: stats.failed + fail_delta,
        last_trigger: DateTime.utc_now()
    }
  end

  defp schedule_next_check do
    # Check schedules every minute
    Process.send_after(self(), :check_schedules, :timer.minutes(1))
  end
end
