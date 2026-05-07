defmodule PrismaticTelemetry.ErrorTracker do
  @moduledoc """
  GenServer for tracking and aggregating errors across the platform.

  Provides error rate monitoring, alerting, and error pattern analysis.
  Maintains error statistics and triggers alerts based on configurable thresholds.
  """

  use GenServer
  require Logger

  @type error_stats :: %{
          total_count: non_neg_integer(),
          recent_errors: [map()],
          error_rates: map(),
          last_reset: DateTime.t()
        }

  # Default configuration
  @default_config %{
    max_recent_errors: 100,
    alert_threshold: 10,  # errors per minute
    rate_window_minutes: 5,
    reset_interval_minutes: 60
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec track(atom(), Exception.t(), map()) :: :ok
  def track(error_type, exception, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:track_error, error_type, exception, metadata})
  end

  @spec get_stats() :: error_stats()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.cast(__MODULE__, :reset_stats)
  end

  @spec configure(map()) :: :ok
  def configure(config) do
    GenServer.cast(__MODULE__, {:configure, config})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    state = %{
      config: config,
      total_count: 0,
      recent_errors: [],
      error_rates: %{},
      last_reset: DateTime.utc_now(),
      rate_buckets: %{}
    }

    # Schedule periodic cleanup and rate calculation
    schedule_cleanup(config.reset_interval_minutes * 60_000)

    {:ok, state}
  end

  @impl true
  def handle_cast({:track_error, error_type, exception, metadata}, state) do
    error_entry = %{
      type: error_type,
      exception: exception.__struct__,
      message: Exception.message(exception),
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      node: Node.self()
    }

    new_state =
      state
      |> increment_total_count()
      |> add_recent_error(error_entry)
      |> update_error_rates(error_type)
      |> check_alert_threshold(error_type)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :error_tracker, :error_tracked],
      %{count: 1},
      %{
        error_type: error_type,
        exception: exception.__struct__,
        total_count: new_state.total_count
      }
    )

    # Log structured error
    PrismaticTelemetry.error("Error tracked by ErrorTracker", %{
      error_type: error_type,
      exception: exception.__struct__,
      message: Exception.message(exception),
      total_errors: new_state.total_count,
      metadata: metadata
    })

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:reset_stats, state) do
    new_state = %{
      state
      | total_count: 0,
        recent_errors: [],
        error_rates: %{},
        last_reset: DateTime.utc_now(),
        rate_buckets: %{}
    }

    Logger.info("ErrorTracker stats reset")

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:configure, config}, state) do
    new_config = Map.merge(state.config, config)
    Logger.info("ErrorTracker configuration updated", new_config: new_config)
    {:noreply, %{state | config: new_config}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_count: state.total_count,
      recent_errors: state.recent_errors,
      error_rates: state.error_rates,
      last_reset: state.last_reset,
      uptime_minutes: DateTime.diff(DateTime.utc_now(), state.last_reset, :second) / 60
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_old_data(state)

    # Schedule next cleanup
    schedule_cleanup(state.config.reset_interval_minutes * 60_000)

    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec increment_total_count(map()) :: map()
  defp increment_total_count(state) do
    %{state | total_count: state.total_count + 1}
  end

  @spec add_recent_error(map(), map()) :: map()
  defp add_recent_error(state, error_entry) do
    recent_errors =
      [error_entry | state.recent_errors]
      |> Enum.take(state.config.max_recent_errors)

    %{state | recent_errors: recent_errors}
  end

  @spec update_error_rates(map(), atom()) :: map()
  defp update_error_rates(state, error_type) do
    now = DateTime.utc_now()
    bucket_key = get_rate_bucket_key(now, state.config.rate_window_minutes)

    # Update rate buckets
    rate_buckets =
      state.rate_buckets
      |> Map.update(bucket_key, %{error_type => 1}, fn bucket ->
        Map.update(bucket, error_type, 1, &(&1 + 1))
      end)
      |> cleanup_old_buckets(now, state.config.rate_window_minutes)

    # Calculate current rates
    error_rates = calculate_error_rates(rate_buckets, state.config.rate_window_minutes)

    %{state | rate_buckets: rate_buckets, error_rates: error_rates}
  end

  @spec check_alert_threshold(map(), atom()) :: map()
  defp check_alert_threshold(state, error_type) do
    current_rate = Map.get(state.error_rates, error_type, 0)

    if current_rate >= state.config.alert_threshold do
      # Emit alert
      :telemetry.execute(
        [:prismatic, :error_tracker, :alert],
        %{rate: current_rate, threshold: state.config.alert_threshold},
        %{error_type: error_type}
      )

      PrismaticTelemetry.alert("High error rate detected", %{
        error_type: error_type,
        current_rate: current_rate,
        threshold: state.config.alert_threshold,
        recent_errors: Enum.take(state.recent_errors, 5)
      })
    end

    state
  end

  @spec schedule_cleanup(pos_integer()) :: reference()
  defp schedule_cleanup(interval_ms) do
    Process.send_after(self(), :cleanup, interval_ms)
  end

  @spec cleanup_old_data(map()) :: map()
  defp cleanup_old_data(state) do
    cutoff = DateTime.add(DateTime.utc_now(), -state.config.rate_window_minutes, :minute)

    # Remove old recent errors
    recent_errors =
      state.recent_errors
      |> Enum.filter(&(DateTime.compare(&1.timestamp, cutoff) == :gt))

    %{state | recent_errors: recent_errors}
  end

  @spec get_rate_bucket_key(DateTime.t(), pos_integer()) :: String.t()
  defp get_rate_bucket_key(datetime, window_minutes) do
    # Round to window boundaries
    minute = datetime.minute - rem(datetime.minute, window_minutes)
    rounded = %{datetime | minute: minute, second: 0, microsecond: {0, 0}}
    DateTime.to_iso8601(rounded)
  end

  @spec cleanup_old_buckets(map(), DateTime.t(), pos_integer()) :: map()
  defp cleanup_old_buckets(buckets, now, window_minutes) do
    cutoff = DateTime.add(now, -window_minutes * 2, :minute)
    cutoff_key = get_rate_bucket_key(cutoff, window_minutes)

    buckets
    |> Enum.filter(fn {bucket_key, _} -> bucket_key >= cutoff_key end)
    |> Enum.into(%{})
  end

  @spec calculate_error_rates(map(), pos_integer()) :: map()
  defp calculate_error_rates(rate_buckets, window_minutes) do
    rate_buckets
    |> Enum.flat_map(fn {_bucket, error_counts} -> Map.to_list(error_counts) end)
    |> Enum.group_by(fn {error_type, _count} -> error_type end, fn {_error_type, count} -> count end)
    |> Enum.map(fn {error_type, counts} ->
      total_count = Enum.sum(counts)
      rate_per_minute = total_count / window_minutes
      {error_type, rate_per_minute}
    end)
    |> Enum.into(%{})
  end
end
