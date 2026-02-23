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
  require Logger

  alias PrismaticDd.{Client, Loader}

  @default_intervals %{
    sanctions: 1,
    forbes: 168,
    parliament: 24,
    senate: 24,
    local_gov: 168,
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
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  Pauses all scheduled runs.
  """
  @spec pause() :: :ok
  def pause do
    GenServer.call(__MODULE__, :pause)
  end

  @doc """
  Resumes scheduled runs.
  """
  @spec resume() :: :ok
  def resume do
    GenServer.call(__MODULE__, :resume)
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

    state = %{
      enabled: enabled,
      paused: false,
      intervals: intervals,
      next_runs: %{},
      active_runs: MapSet.new(),
      last_runs: %{},
      timers: %{}
    }

    state =
      if enabled do
        schedule_all(state)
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
        last_runs: Map.put(state.last_runs, group, %{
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

    result =
      with {:ok, _fetch_run} <- Client.fetch_group(group),
           {:ok, load_run} <- Loader.load_group(group) do
        {:ok, load_run.stats}
      else
        {:error, reason} ->
          Logger.error("[DD.Scheduler] Pipeline failed for #{group}: #{inspect(reason)}")
          {:error, reason}
      end

    send(scheduler_pid, {:pipeline_complete, group, result})
  end

  defp schedule_all(state) do
    Enum.reduce(state.intervals, state, fn {group, _hours}, acc ->
      schedule_group(acc, group)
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
    _ -> :ok
  end
end
