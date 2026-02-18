defmodule PrismaticWeb.Telemetry.DashboardMetrics do
  @moduledoc """
  GenServer for tracking peak and best dashboard metrics per day.

  Tracks:
  - Peak operations per second per day (reset at midnight UTC)
  - Best (lowest) latency per day (reset at midnight UTC)
  - Latency trend (3-sample moving average)

  ## Mycelial Integration

  - Telemetry: Emits metrics on updates
  - PubSub: Broadcasts metric updates to all dashboard instances
  - Blackboard: Persists daily peaks/bests for cross-session visibility
  - Loading: Provides immediate metric access without blocking
  """

  use GenServer

  alias Phoenix.PubSub
  alias Prismatic.Blackboard

  require Logger

  @type state :: %{
          peak_ops_today: non_neg_integer(),
          best_latency_today: non_neg_integer(),
          latency_samples: [non_neg_integer()],
          last_reset: DateTime.t(),
          current_date: Date.t()
        }

  ## Client API

  @doc """
  Start the dashboard metrics tracker.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Update operations per second metric and track peak.

  Returns `{:ok, map}` with the current and peak ops values.

  ## Examples

      PrismaticWeb.Telemetry.DashboardMetrics.update_ops(1500)
      #=> {:ok, %{peak_ops_today: 1500, current_ops: 1500, updated_peak: true}}
  """
  @spec update_ops(non_neg_integer()) :: {:ok, map()}
  def update_ops(current_ops) when is_integer(current_ops) and current_ops >= 0 do
    GenServer.call(__MODULE__, {:update_ops, current_ops}, 30_000)
  end

  @doc """
  Update latency metric and track best (lowest).

  Returns `{:ok, map}` with the current latency, best latency, and trend direction.

  ## Examples

      PrismaticWeb.Telemetry.DashboardMetrics.update_latency(25)
      #=> {:ok, %{best_latency_today: 25, current_latency: 25, trend: :stable, updated_best: true}}
  """
  @spec update_latency(non_neg_integer()) :: {:ok, map()}
  def update_latency(current_latency) when is_integer(current_latency) and current_latency >= 0 do
    GenServer.call(__MODULE__, {:update_latency, current_latency}, 30_000)
  end

  @doc """
  Get current tracked metrics.

  Returns a map with peak ops, best latency, trend, and reset timestamp for the current day.

  ## Examples

      PrismaticWeb.Telemetry.DashboardMetrics.get_metrics()
      #=> %{
      #=>   peak_ops_today: 1500,
      #=>   best_latency_today: 25,
      #=>   latency_trend: :down,
      #=>   last_reset: ~U[2025-10-26 00:00:00Z],
      #=>   current_date: ~D[2025-10-26]
      #=> }
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Safely get current tracked metrics, returning defaults if the GenServer is not running.

  This is the preferred function for dashboard consumers that need to be resilient
  to startup ordering or lightweight deployment modes where this GenServer may not be started.
  """
  @spec get_metrics_safe() :: map()
  def get_metrics_safe do
    if GenServer.whereis(__MODULE__) do
      try do
        get_metrics()
      catch
        :exit, _ ->
          Logger.warning("DashboardMetrics GenServer call failed, returning defaults")
          default_metrics()
      end
    else
      default_metrics()
    end
  end

  @doc false
  @spec default_metrics() :: map()
  def default_metrics do
    %{
      peak_ops_today: 0,
      best_latency_today: 999_999,
      latency_trend: :stable,
      last_reset: DateTime.truncate(DateTime.utc_now(), :second),
      current_date: Date.utc_today()
    }
  end

  @doc """
  Manually reset daily metrics (primarily for testing).
  """
  @spec reset_daily_metrics() :: :ok
  def reset_daily_metrics do
    GenServer.cast(__MODULE__, :reset_daily_metrics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Load persisted metrics from Blackboard
    today = Date.utc_today()

    state =
      try do
        # get_frame currently always returns nil (stub implementation)
        _frame = Blackboard.get_frame("dashboard:metrics:daily:#{today}")

        # Always use default state until get_frame is fully implemented
        %{
          peak_ops_today: 0,
          best_latency_today: 999_999,
          latency_samples: [],
          last_reset: DateTime.truncate(DateTime.utc_now(), :second),
          current_date: today
        }

        # Future implementation when get_frame returns actual frames:
        # case Blackboard.get_frame("dashboard:metrics:daily:#{today}") do
        #   frame when is_map(frame) ->
        #     content = Map.get(frame, :content, %{})
        #     %{
        #       peak_ops_today: Map.get(content, :peak_ops_today, 0),
        #       best_latency_today: Map.get(content, :best_latency_today, 999_999),
        #       latency_samples: Map.get(content, :latency_samples, []),
        #       last_reset: Map.get(content, :last_reset, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)),
        #       current_date: today
        #     }
        #   nil -> %{...defaults...}
        # end
      rescue
        ArgumentError ->
          # ETS table not yet initialized (startup order issue)
          Logger.debug("Blackboard ETS table not yet available, using default metrics")

          %{
            peak_ops_today: 0,
            best_latency_today: 999_999,
            latency_samples: [],
            last_reset: DateTime.truncate(DateTime.utc_now(), :second),
            current_date: today
          }
      end

    # Schedule daily reset at midnight UTC
    schedule_midnight_reset()

    Logger.info("Dashboard metrics tracker started",
      peak_ops: state.peak_ops_today,
      best_latency: state.best_latency_today,
      date: today
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:update_ops, current_ops}, _from, state) do
    state = check_and_reset_if_new_day(state)

    new_peak = max(current_ops, state.peak_ops_today)
    updated = new_peak > state.peak_ops_today

    new_state = %{state | peak_ops_today: new_peak}

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :dashboard, :metrics, :ops_updated],
      %{current_ops: current_ops, peak_ops_today: new_peak},
      %{
        updated_peak: updated,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )

    # Broadcast to other dashboard instances if peak updated
    if updated do
      PubSub.broadcast(
        Prismatic.PubSub,
        "dashboard:global",
        {:peak_ops_updated,
         %{
           peak_ops_today: new_peak,
           timestamp: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      # Persist to Blackboard
      persist_to_blackboard(new_state)
    end

    result = %{
      peak_ops_today: new_peak,
      current_ops: current_ops,
      updated_peak: updated
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:update_latency, current_latency}, _from, state) do
    state = check_and_reset_if_new_day(state)

    new_best = min(current_latency, state.best_latency_today)
    updated = new_best < state.best_latency_today

    # Update latency samples (keep last 3 for trend)
    new_samples = Enum.take([current_latency | state.latency_samples], 3)
    trend = calculate_trend(new_samples)

    new_state = %{
      state
      | best_latency_today: new_best,
        latency_samples: new_samples
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :dashboard, :metrics, :latency_updated],
      %{current_latency: current_latency, best_latency_today: new_best},
      %{
        updated_best: updated,
        trend: trend,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    )

    # Broadcast to other dashboard instances if best updated
    if updated do
      PubSub.broadcast(
        Prismatic.PubSub,
        "dashboard:global",
        {:best_latency_updated,
         %{
           best_latency_today: new_best,
           trend: trend,
           timestamp: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      # Persist to Blackboard
      persist_to_blackboard(new_state)
    end

    result = %{
      best_latency_today: new_best,
      current_latency: current_latency,
      trend: trend,
      updated_best: updated
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    state = check_and_reset_if_new_day(state)

    metrics = %{
      peak_ops_today: state.peak_ops_today,
      best_latency_today: state.best_latency_today,
      latency_trend: calculate_trend(state.latency_samples),
      last_reset: state.last_reset,
      current_date: state.current_date
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_cast(:reset_daily_metrics, state) do
    new_state = reset_metrics(state)
    persist_to_blackboard(new_state)

    Logger.info("Dashboard daily metrics manually reset",
      date: new_state.current_date
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:midnight_reset, state) do
    new_state = reset_metrics(state)
    persist_to_blackboard(new_state)

    # Schedule next midnight reset
    schedule_midnight_reset()

    Logger.info("Dashboard daily metrics auto-reset at midnight",
      date: new_state.current_date
    )

    # Broadcast reset to all dashboard instances
    PubSub.broadcast(
      Prismatic.PubSub,
      "dashboard:global",
      {:daily_metrics_reset,
       %{
         date: new_state.current_date,
         timestamp: DateTime.truncate(DateTime.utc_now(), :second)
       }}
    )

    {:noreply, new_state}
  end

  ## Private Functions

  @spec check_and_reset_if_new_day(state()) :: state()
  defp check_and_reset_if_new_day(state) do
    today = Date.utc_today()

    if Date.after?(today, state.current_date) do
      reset_metrics(state)
    else
      state
    end
  end

  @spec reset_metrics(state()) :: state()
  defp reset_metrics(_old_state) do
    %{
      peak_ops_today: 0,
      best_latency_today: 999_999,
      latency_samples: [],
      last_reset: DateTime.truncate(DateTime.utc_now(), :second),
      current_date: Date.utc_today()
    }
  end

  @spec calculate_trend([non_neg_integer()]) :: :up | :down | :stable
  defp calculate_trend([]), do: :stable
  defp calculate_trend([_single]), do: :stable

  defp calculate_trend(samples) when length(samples) >= 2 do
    # Calculate moving average trend
    # More recent samples are at head of list
    [latest | rest] = samples
    avg_previous = Enum.sum(rest) / length(rest)

    cond do
      latest < avg_previous - 2 -> :down
      latest > avg_previous + 2 -> :up
      true -> :stable
    end
  end

  @spec schedule_midnight_reset() :: reference()
  defp schedule_midnight_reset do
    # Calculate milliseconds until next midnight UTC
    now = DateTime.truncate(DateTime.utc_now(), :second)
    tomorrow = Date.add(Date.utc_today(), 1)
    midnight = DateTime.new!(tomorrow, ~T[00:00:00], "Etc/UTC")

    ms_until_midnight = DateTime.diff(midnight, now, :millisecond)

    # Schedule reset message
    Process.send_after(self(), :midnight_reset, ms_until_midnight)
  end

  @spec persist_to_blackboard(state()) :: :ok | {:error, term()}
  defp persist_to_blackboard(state) do
    Blackboard.post_frame(%{
      id: "dashboard:metrics:daily:#{state.current_date}",
      type: "dashboard_daily_metrics",
      source: "dashboard_metrics_tracker",
      content: %{
        peak_ops_today: state.peak_ops_today,
        best_latency_today: state.best_latency_today,
        latency_samples: state.latency_samples,
        last_reset: state.last_reset,
        date: state.current_date,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    })
  rescue
    error ->
      Logger.warning("Failed to persist dashboard metrics to Blackboard",
        error: inspect(error)
      )

      {:error, error}
  end
end
