defmodule PrismaticDd.Scheduler do
  @moduledoc """
  Periodic refresh scheduler for DD entity sources.

  Manages configurable refresh intervals per source group,
  triggering fetch+load cycles via the Client and Loader modules.
  Uses `Process.send_after/3` for scheduling (no external deps).

  ## Configuration

      config :prismatic_dd, :scheduler,
        enabled: true,
        intervals: %{
          sanctions: 1,        # hours
          parliament: 24,
          senate: 24,
          forbes: 168,         # 7 days
          local_gov: 168,
          top_firms: 24,
          ares_sweep: 24,
          isir: 24,
          court_parties: 24,
          pep: 24
        }

  ## Commands

      # Pause/resume
      Scheduler.pause()
      Scheduler.resume()

      # Get schedule status
      Scheduler.status()

      # Trigger immediate run for a group
      Scheduler.trigger(:forbes)
  """

  use GenServer

  alias Ecto.Adapters.SQL
  alias Ecto.Query.CompileError
  alias PrismaticDd.Client
  alias PrismaticDd.Loader
  alias PrismaticDd.Schemas.LoadRun

  require Logger

  @default_intervals %{
    sanctions: 1,
    forbes: 168,
    parliament: 24,
    senate: 24,
    local_gov: 168,
    isds: 168,
    pep: 24,
    top_firms: 24,
    ares_sweep: 24,
    isir: 24,
    court_parties: 24
  }

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns scheduler status including next run times.
  """
  @spec status() :: {:ok, map()}
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Pauses all scheduled runs.
  """
  @spec pause() :: :ok
  def pause do
    GenServer.call(__MODULE__, :pause, 15_000)
  end

  @doc """
  Resumes scheduled runs.
  """
  @spec resume() :: :ok
  def resume do
    GenServer.call(__MODULE__, :resume, 15_000)
  end

  @doc """
  Triggers an immediate fetch+load for a group.
  """
  @spec trigger(atom()) :: :ok
  def trigger(group) when is_atom(group) do
    GenServer.cast(__MODULE__, {:trigger, group})
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    enabled = get_config(:enabled, false)
    intervals = get_config(:intervals, @default_intervals)

    # Restore next run timestamps from database persistence
    persisted_next_runs = restore_next_runs()

    state = %{
      enabled: enabled,
      paused: false,
      intervals: intervals,
      next_runs: persisted_next_runs,
      active_runs: MapSet.new(),
      last_runs: restore_last_runs(),
      timers: %{}
    }

    state =
      if enabled do
        state = schedule_all_with_persistence(state)
        # Trigger initial seed for groups that have never run
        schedule_initial_seed(state)
      else
        Logger.info("[DD.Scheduler] Disabled by configuration")
        state
      end

    {:ok, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      enabled: state.enabled,
      paused: state.paused,
      intervals: state.intervals,
      next_runs: state.next_runs,
      active_runs: MapSet.to_list(state.active_runs),
      last_runs: state.last_runs
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:pause, _from, state) do
    state = cancel_all_timers(state)
    Logger.info("[DD.Scheduler] Paused")
    {:reply, :ok, %{state | paused: true}}
  end

  @impl true
  def handle_call(:resume, _from, state) do
    state =
      if state.enabled do
        schedule_all(%{state | paused: false})
      else
        %{state | paused: false}
      end

    Logger.info("[DD.Scheduler] Resumed")
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:trigger, group}, state) do
    if group in state.active_runs do
      Logger.warning("[DD.Scheduler] Group #{group} already running, skipping trigger")
      {:noreply, state}
    else
      state = %{state | active_runs: MapSet.put(state.active_runs, group)}

      Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
        run_pipeline(group)
      end)

      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:scheduled_run, group}, state) do
    if state.paused or group in state.active_runs do
      state = schedule_group(state, group)
      {:noreply, state}
    else
      state = %{state | active_runs: MapSet.put(state.active_runs, group)}

      Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
        run_pipeline(group)
      end)

      state = schedule_group(state, group)
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:pipeline_complete, group, result}, state) do
    state = %{
      state
      | active_runs: MapSet.delete(state.active_runs, group),
        last_runs:
          Map.put(state.last_runs, group, %{
            completed_at: DateTime.utc_now(),
            result: result
          })
    }

    broadcast({:schedule_tick, group, Map.get(state.next_runs, group)})
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp run_pipeline(group) do
    scheduler_pid = self()

    # Skip groups with no registered sources (avoids repeated error spam)
    result =
      case PrismaticDd.SourceRegistry.sources_by_group(group) do
        {:ok, []} ->
          Logger.debug("[DD.Scheduler] No sources registered for #{group}, skipping")
          {:ok, %{skipped: true, reason: :no_sources}}

        {:ok, _sources} ->
          with {:ok, _fetch_run} <- Client.fetch_group(group),
               {:ok, load_run} <- Loader.load_group(group) do
            {:ok, load_run.stats}
          else
            {:error, reason} ->
              Logger.error("[DD.Scheduler] Pipeline failed for #{group}: #{inspect(reason)}")
              {:error, reason}
          end

        {:error, reason} ->
          Logger.debug("[DD.Scheduler] Source registry unavailable for #{group}: #{inspect(reason)}")
          {:ok, %{skipped: true, reason: :registry_unavailable}}
      end

    send(scheduler_pid, {:pipeline_complete, group, result})
  end

  defp schedule_all(state) do
    Enum.reduce(state.intervals, state, fn {group, _hours}, acc ->
      schedule_group(acc, group)
    end)
  end

  defp schedule_all_with_persistence(state) do
    Enum.reduce(state.intervals, state, fn {group, _hours}, acc ->
      schedule_group_with_persistence(acc, group)
    end)
  end

  defp schedule_group(state, group) do
    hours = Map.get(state.intervals, group, 24)
    ms = hours * 60 * 60 * 1000

    old_timer = Map.get(state.timers, group)
    if old_timer, do: Process.cancel_timer(old_timer)

    timer = Process.send_after(self(), {:scheduled_run, group}, ms)
    next_run = DateTime.add(DateTime.utc_now(), hours * 3600, :second)

    %{
      state
      | timers: Map.put(state.timers, group, timer),
        next_runs: Map.put(state.next_runs, group, next_run)
    }
  end

  defp schedule_group_with_persistence(state, group) do
    hours = Map.get(state.intervals, group, 24)
    now = DateTime.utc_now()

    # Check if we have a persisted next run time that's still in the future
    persisted_next_run = Map.get(state.next_runs, group)

    {next_run, delay_ms} =
      if persisted_next_run && DateTime.after?(persisted_next_run, now) do
        # Use persisted time and calculate remaining delay
        delay = DateTime.diff(persisted_next_run, now, :millisecond)
        # Ensure non-negative
        delay = max(0, delay)
        {persisted_next_run, delay}
      else
        # Schedule for next interval
        next_run = DateTime.add(now, hours * 3600, :second)
        delay = hours * 60 * 60 * 1000
        {next_run, delay}
      end

    # Cancel old timer
    old_timer = Map.get(state.timers, group)
    if old_timer, do: Process.cancel_timer(old_timer)

    # Schedule new timer
    timer = Process.send_after(self(), {:scheduled_run, group}, delay_ms)

    # Persist the next run time
    persist_next_run(group, next_run)

    %{
      state
      | timers: Map.put(state.timers, group, timer),
        next_runs: Map.put(state.next_runs, group, next_run)
    }
  end

  @initial_seed_groups [:forbes, :parliament, :senate, :local_gov]

  defp schedule_initial_seed(state) do
    never_run_groups =
      Enum.reject(@initial_seed_groups, fn group -> Map.has_key?(state.last_runs, group) end)

    if never_run_groups != [] do
      Logger.info("[DD.Scheduler] Initial seed scheduled for groups with no history: #{inspect(never_run_groups)}")

      # Stagger initial seeds: 10s, 20s, 30s, 40s to avoid thundering herd
      never_run_groups
      |> Enum.with_index(1)
      |> Enum.each(fn {group, index} ->
        Process.send_after(self(), {:scheduled_run, group}, index * 10_000)
      end)
    end

    state
  end

  defp cancel_all_timers(state) do
    Enum.each(state.timers, fn {_group, timer} ->
      Process.cancel_timer(timer)
    end)

    %{state | timers: %{}, next_runs: %{}}
  end

  defp get_config(key, default) do
    :prismatic_dd
    |> Application.get_env(:scheduler, [])
    |> Keyword.get(key, default)
  end

  defp broadcast(message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "dd:pipeline", message)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.warning("[DD.Scheduler] Broadcast failed: #{Exception.message(e)}")
      :ok
  end

  # Persistence functions for surviving restarts

  defp restore_next_runs do
    # Query latest load runs to determine when each group last ran + interval
    query = """
    SELECT source_group, MAX(started_at) as last_run_at
    FROM dd_load_runs
    WHERE status = 'completed'
    GROUP BY source_group
    """

    results = SQL.query!(Prismatic.Repo, query)

    last_runs =
      Map.new(results.rows, fn [group, last_run_at] ->
        {String.to_existing_atom(group), last_run_at}
      end)

    # Calculate next run times based on intervals
    Map.new(@default_intervals, fn {group, hours} ->
      case Map.get(last_runs, group) do
        nil ->
          # No previous run, schedule for now
          {group, DateTime.utc_now()}

        last_run ->
          # Add interval to last run time
          next_run = DateTime.add(last_run, hours * 3600, :second)
          {group, next_run}
      end
    end)
  rescue
    error in CompileError ->
      Logger.debug("[DD.Scheduler] Database schema not ready for next runs restoration: #{inspect(error)}")
      %{}

    error in Postgrex.Error ->
      Logger.debug("[DD.Scheduler] Database connection not available for next runs: #{inspect(error)}")
      %{}

    error in DBConnection.ConnectionError ->
      Logger.debug("[DD.Scheduler] Database not connected for next runs restoration: #{inspect(error)}")
      %{}

    error ->
      Logger.debug("[DD.Scheduler] Database query failed for next runs restoration: #{inspect(error)}")
      %{}
  end

  defp restore_last_runs do
    # Query latest completed runs with stats
    query = """
    SELECT source_group, started_at, completed_at, stats
    FROM dd_load_runs
    WHERE status = 'completed'
      AND source_group IN (#{Enum.map_join(@default_intervals, ",", fn {g, _} -> "'#{g}'" end)})
    ORDER BY completed_at DESC
    LIMIT 50
    """

    results = SQL.query!(Prismatic.Repo, query)

    last_runs =
      Map.new(results.rows, fn [group, _started_at, completed_at, stats] ->
        {String.to_existing_atom(group),
         %{
           completed_at: completed_at,
           result: {:ok, stats}
         }}
      end)

    last_runs
  rescue
    error in CompileError ->
      Logger.debug("[DD.Scheduler] Database schema not ready for last runs restoration: #{inspect(error)}")
      %{}

    error in Postgrex.Error ->
      Logger.debug("[DD.Scheduler] Database connection not available for last runs: #{inspect(error)}")
      %{}

    error in DBConnection.ConnectionError ->
      Logger.debug("[DD.Scheduler] Database not connected for last runs restoration: #{inspect(error)}")
      %{}

    error ->
      Logger.debug("[DD.Scheduler] Database query failed for last runs restoration: #{inspect(error)}")
      %{}
  end

  # Store next run time in dd_load_runs table as metadata
  defp persist_next_run(group, next_run) do
    attrs = %{
      source_group: to_string(group),
      phase: "scheduled",
      status: "pending",
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      stats: %{next_run_at: next_run, scheduled_by: "scheduler"}
    }

    %LoadRun{}
    |> LoadRun.changeset(attrs)
    |> PrismaticDd.Repo.repo().insert!(on_conflict: :replace_all, conflict_target: [:source_group, :phase])
  rescue
    e in [RuntimeError, Ecto.InvalidChangesetError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("[DD.Scheduler] LoadRun persistence failed: #{Exception.message(e)}")
      :ok
  end
end
