defmodule AppAiDrift.Governance.TimingContext do
  @moduledoc """
  Decision Process Timing Context for Notification Scheduling.

  Captures and analyzes timing patterns of AI decision processes to enable
  intelligent notification scheduling without behavioral analysis. This module
  focuses purely on temporal patterns for governance purposes.

  ## Key Capabilities

  - Business hours detection and timezone awareness
  - Maintenance window identification
  - Peak/off-peak period analysis
  - Notification delay optimization
  - Time-based aggregation for batch notifications

  ## HRAiME Compliance

  This module maintains strict non-interventionist principles:
  - NO behavioral analysis of individuals
  - NO performance evaluation
  - NO workflow control
  - ONLY temporal context for notification timing
  - Purely administrative scheduling support
  """

  use GenServer
  require Logger

  @type timing_pattern :: %{
          business_hours: map(),
          maintenance_windows: list(map()),
          peak_periods: list(map()),
          quiet_periods: list(map()),
          timezone: String.t(),
          notification_preferences: map()
        }

  @type notification_schedule :: %{
          immediate: boolean(),
          scheduled_time: DateTime.t() | nil,
          batch_with: list(String.t()),
          priority_override: atom() | nil,
          reason: String.t()
        }

  @type state :: %{
          patterns: %{String.t() => timing_pattern()},
          pending_notifications: list(map()),
          batch_windows: map(),
          global_config: map()
        }

  # Client API

  @doc """
  Starts the Timing Context GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records timing context for a decision event.

  ## Examples

      iex> record_timing(event_id, system_id, DateTime.utc_now())
      :ok
  """
  @spec record_timing(String.t(), String.t(), DateTime.t()) :: :ok
  def record_timing(event_id, system_id, timestamp) do
    GenServer.cast(__MODULE__, {:record_timing, event_id, system_id, timestamp})
  end

  @doc """
  Determines optimal notification schedule based on timing context.

  ## Examples

      iex> schedule_notification(drift_event, :high)
      {:ok, %{scheduled_time: ~U[2024-01-15 09:00:00Z], reason: "Next business hours"}}
  """
  @spec schedule_notification(map(), atom()) :: {:ok, notification_schedule()}
  def schedule_notification(event, priority) do
    GenServer.call(__MODULE__, {:schedule_notification, event, priority})
  end

  @doc """
  Updates timing pattern configuration for a system.
  """
  @spec update_pattern(String.t(), timing_pattern()) :: :ok
  def update_pattern(system_id, pattern) do
    GenServer.cast(__MODULE__, {:update_pattern, system_id, pattern})
  end

  @doc """
  Retrieves notification queue status.
  """
  @spec get_queue_status() :: {:ok, map()}
  def get_queue_status do
    GenServer.call(__MODULE__, :get_queue_status)
  end

  @doc """
  Processes pending notifications for dispatch.
  """
  @spec process_pending_notifications() :: {:ok, list(map())}
  def process_pending_notifications do
    GenServer.call(__MODULE__, :process_pending_notifications)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      patterns: load_default_patterns(),
      pending_notifications: [],
      batch_windows: configure_batch_windows(),
      global_config: %{
        default_timezone: "UTC",
        business_hours: %{
          start: 9,
          end: 18,
          # Monday through Friday
          days: [1, 2, 3, 4, 5]
        },
        batch_delay_minutes: 15,
        quiet_hours: %{
          start: 22,
          end: 6
        }
      }
    }

    # Schedule periodic notification processing
    schedule_notification_processing()

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_timing, event_id, system_id, timestamp}, state) do
    # Record timing information (for pattern analysis, not behavioral tracking)
    _timing_entry = %{
      event_id: event_id,
      system_id: system_id,
      timestamp: timestamp,
      hour: timestamp.hour,
      day_of_week: Date.day_of_week(timestamp),
      is_business_hours: is_business_hours?(timestamp, state.global_config),
      is_quiet_hours: is_quiet_hours?(timestamp, state.global_config)
    }

    # Update patterns (would persist to database in production)
    Logger.debug("[TimingContext] Recorded timing for event #{event_id}")

    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_pattern, system_id, pattern}, state) do
    new_patterns = Map.put(state.patterns, system_id, pattern)
    {:noreply, %{state | patterns: new_patterns}}
  end

  @impl true
  def handle_call({:schedule_notification, event, priority}, _from, state) do
    system_id = event[:system_id]
    pattern = Map.get(state.patterns, system_id, state.patterns["default"])

    schedule = determine_notification_schedule(event, priority, pattern, state.global_config)

    # Add to pending if not immediate
    new_state =
      if not schedule.immediate do
        pending_entry = %{
          event_id: event[:id],
          system_id: system_id,
          scheduled_time: schedule.scheduled_time,
          priority: priority,
          added_at: DateTime.utc_now()
        }

        %{state | pending_notifications: [pending_entry | state.pending_notifications]}
      else
        state
      end

    Logger.info(
      "[TimingContext] Scheduled notification for event #{event[:id]}: #{schedule.reason}"
    )

    {:reply, {:ok, schedule}, new_state}
  end

  @impl true
  def handle_call(:get_queue_status, _from, state) do
    status = %{
      pending_count: length(state.pending_notifications),
      next_batch_time: calculate_next_batch_time(state.batch_windows),
      by_priority: group_by_priority(state.pending_notifications),
      oldest_pending: find_oldest_pending(state.pending_notifications)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:process_pending_notifications, _from, state) do
    now = DateTime.utc_now()

    {ready, remaining} =
      Enum.split_with(state.pending_notifications, fn notification ->
        DateTime.compare(notification.scheduled_time, now) != :gt
      end)

    # Group ready notifications for batching
    batched = batch_notifications(ready, state.batch_windows)

    new_state = %{state | pending_notifications: remaining}

    Logger.info(
      "[TimingContext] Processing #{length(ready)} notifications in #{map_size(batched)} batches"
    )

    {:reply, {:ok, batched}, new_state}
  end

  @impl true
  def handle_info(:process_notifications, state) do
    # Automatic processing of due notifications
    {:ok, _batched} = process_pending_notifications()

    schedule_notification_processing()
    {:noreply, state}
  end

  # Private Functions

  defp determine_notification_schedule(event, priority, pattern, config) do
    now = DateTime.utc_now()

    cond do
      # Critical priority: always immediate
      priority == :critical ->
        %{
          immediate: true,
          scheduled_time: now,
          batch_with: [],
          priority_override: :critical,
          reason: "Critical priority - immediate notification required"
        }

      # Emergency response category: immediate
      event[:category] == :emergency_response ->
        %{
          immediate: true,
          scheduled_time: now,
          batch_with: [],
          priority_override: :emergency,
          reason: "Emergency response - immediate notification required"
        }

      # During quiet hours and not critical: delay to business hours
      is_quiet_hours?(now, config) and priority != :high ->
        next_business = next_business_hours_start(now, config)

        %{
          immediate: false,
          scheduled_time: next_business,
          batch_with: ["quiet_hours_batch"],
          priority_override: nil,
          reason: "Delayed to business hours (quiet period)"
        }

      # Low priority during business hours: batch
      priority == :low and is_business_hours?(now, config) ->
        batch_time = next_batch_window(now, pattern.notification_preferences)

        %{
          immediate: false,
          scheduled_time: batch_time,
          batch_with: ["low_priority_batch"],
          priority_override: nil,
          reason: "Batched with other low priority notifications"
        }

      # During maintenance window: delay notification
      in_maintenance_window?(now, pattern.maintenance_windows) ->
        end_time = maintenance_window_end(now, pattern.maintenance_windows)

        %{
          immediate: false,
          scheduled_time: end_time,
          batch_with: ["maintenance_batch"],
          priority_override: nil,
          reason: "Delayed until maintenance window ends"
        }

      # Default: reasonable delay for batching
      true ->
        delay_minutes = config.batch_delay_minutes
        scheduled_time = DateTime.add(now, delay_minutes * 60, :second)

        %{
          immediate: false,
          scheduled_time: scheduled_time,
          batch_with: ["standard_batch"],
          priority_override: nil,
          reason: "Standard batching delay (#{delay_minutes} minutes)"
        }
    end
  end

  defp is_business_hours?(timestamp, config) do
    hour = timestamp.hour
    day = Date.day_of_week(timestamp)

    day in config.business_hours.days and
      hour >= config.business_hours.start and
      hour < config.business_hours.end
  end

  defp is_quiet_hours?(timestamp, config) do
    hour = timestamp.hour
    quiet_start = config.quiet_hours.start
    quiet_end = config.quiet_hours.end

    if quiet_start > quiet_end do
      # Spans midnight
      hour >= quiet_start or hour < quiet_end
    else
      hour >= quiet_start and hour < quiet_end
    end
  end

  defp next_business_hours_start(timestamp, config) do
    # Find next business hours start
    next_candidate =
      if is_business_hours?(timestamp, config) do
        timestamp
      else
        # Move to next day if needed
        next_day = DateTime.add(timestamp, 86_400, :second)

        if Date.day_of_week(next_day) in config.business_hours.days do
          %{next_day | hour: config.business_hours.start, minute: 0, second: 0}
        else
          # Find next business day
          days_to_add =
            days_until_business_day(Date.day_of_week(next_day), config.business_hours.days)

          DateTime.add(next_day, days_to_add * 86_400, :second)
          |> Map.put(:hour, config.business_hours.start)
          |> Map.put(:minute, 0)
          |> Map.put(:second, 0)
        end
      end

    next_candidate
  end

  defp days_until_business_day(current_day, business_days) do
    # Calculate days until next business day
    Enum.map(business_days, fn bday ->
      diff = bday - current_day
      if diff <= 0, do: diff + 7, else: diff
    end)
    |> Enum.min()
  end

  defp in_maintenance_window?(timestamp, maintenance_windows) do
    Enum.any?(maintenance_windows, fn window ->
      hour = timestamp.hour
      day = Date.day_of_week(timestamp)

      day == window.day_of_week and
        hour >= window.start_hour and
        hour < window.end_hour
    end)
  end

  defp maintenance_window_end(timestamp, maintenance_windows) do
    current_window =
      Enum.find(maintenance_windows, fn window ->
        hour = timestamp.hour
        day = Date.day_of_week(timestamp)

        day == window.day_of_week and
          hour >= window.start_hour and
          hour < window.end_hour
      end)

    if current_window do
      %{timestamp | hour: current_window.end_hour, minute: 0, second: 0}
    else
      # Default 1 hour
      DateTime.add(timestamp, 3600, :second)
    end
  end

  defp next_batch_window(timestamp, preferences) do
    batch_interval = preferences[:batch_interval_minutes] || 15
    DateTime.add(timestamp, batch_interval * 60, :second)
  end

  defp batch_notifications(notifications, _batch_windows) do
    # Group notifications by system_id and priority
    notifications
    |> Enum.group_by(fn n -> {n.system_id, n.priority} end)
    |> Enum.map(fn {{system_id, priority}, items} ->
      {
        "batch_#{system_id}_#{priority}",
        %{
          system_id: system_id,
          priority: priority,
          notifications: items,
          count: length(items),
          created_at: DateTime.utc_now()
        }
      }
    end)
    |> Map.new()
  end

  defp load_default_patterns do
    %{
      "default" => %{
        business_hours: %{
          start: 9,
          end: 18,
          timezone: "UTC",
          days: [1, 2, 3, 4, 5]
        },
        maintenance_windows: [
          %{
            # Sunday
            day_of_week: 7,
            start_hour: 2,
            end_hour: 6,
            name: "Weekly Maintenance"
          }
        ],
        peak_periods: [
          %{start_hour: 10, end_hour: 12, name: "Morning Peak"},
          %{start_hour: 14, end_hour: 16, name: "Afternoon Peak"}
        ],
        quiet_periods: [
          %{start_hour: 22, end_hour: 6, name: "Night Quiet"}
        ],
        timezone: "UTC",
        notification_preferences: %{
          batch_interval_minutes: 15,
          max_batch_size: 50,
          priority_thresholds: %{
            immediate: [:critical, :emergency],
            delayed: [:low],
            standard: [:medium, :high]
          }
        }
      }
    }
  end

  defp configure_batch_windows do
    %{
      morning: %{start: 9, end: 12},
      afternoon: %{start: 13, end: 17},
      evening: %{start: 17, end: 20}
    }
  end

  defp calculate_next_batch_time(batch_windows) do
    now = DateTime.utc_now()
    current_hour = now.hour

    next_window =
      batch_windows
      |> Enum.map(fn {name, window} ->
        if current_hour < window.start do
          {name, window.start - current_hour}
        else
          {name, 24 - current_hour + window.start}
        end
      end)
      |> Enum.min_by(&elem(&1, 1))
      |> elem(0)

    window = batch_windows[next_window]
    %{now | hour: window.start, minute: 0, second: 0}
  end

  defp group_by_priority(notifications) do
    notifications
    |> Enum.group_by(& &1.priority)
    |> Enum.map(fn {priority, items} -> {priority, length(items)} end)
    |> Map.new()
  end

  defp find_oldest_pending([]), do: nil

  defp find_oldest_pending(notifications) do
    notifications
    |> Enum.min_by(& &1.added_at, DateTime, fn -> nil end)
  end

  defp schedule_notification_processing do
    # Process every minute
    Process.send_after(self(), :process_notifications, 60_000)
  end
end
