defmodule PrismaticSystem.StreamBroadcaster do
  @moduledoc """
  Handles real-time streaming of system events to LiveView interfaces.

  The StreamBroadcaster manages event streaming with proper backpressure handling
  to prevent UI flooding during high-volume periods or restart storms. It implements:

  - Ring buffer for event storage (configurable size, default 500 events)
  - Rate limiting to prevent UI flooding
  - Event grouping/deduplication for similar events
  - Selective streaming based on event importance
  - PubSub broadcasting to LiveView clients

  Architecture:
  ```
  EventRouter → StreamBroadcaster → Ring Buffer → Rate Limiter → PubSub → LiveView
  ```

  The broadcaster ensures that even during system stress (restart storms, high log
  volume), the LiveView interface remains responsive and doesn't crash browsers.
  """

  use GenServer
  require Logger

  alias PrismaticSystem.Events.SystemEvent

  @default_buffer_size 500
  # events per second
  @default_rate_limit 10
  # milliseconds
  @default_grouping_window 1000
  @pubsub_topic "system_events"

  @type buffer_event :: %{
          event: SystemEvent.t(),
          count: integer(),
          first_seen: integer(),
          last_seen: integer()
        }

  @type state :: %{
          buffer: :queue.queue(buffer_event()),
          buffer_size: integer(),
          max_buffer_size: integer(),
          rate_limit: integer(),
          rate_counter: integer(),
          rate_window_start: integer(),
          grouping_window: integer(),
          grouped_events: map(),
          stats: map()
        }

  # Public API

  @doc """
  Starts the StreamBroadcaster GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Broadcasts a system event to all subscribed LiveView clients.

  The event will be processed through the ring buffer, rate limiter, and
  grouping logic before being broadcast via PubSub.
  """
  @spec broadcast(SystemEvent.t()) :: :ok
  def broadcast(%SystemEvent{} = event) do
    GenServer.cast(__MODULE__, {:broadcast_event, event})
  end

  @doc """
  Subscribes the current process to system event streams.

  This is typically called from LiveView mount/3 callbacks.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
  end

  @doc """
  Unsubscribes the current process from system event streams.
  """
  @spec unsubscribe() :: :ok
  def unsubscribe do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @pubsub_topic)
  end

  @doc """
  Gets the current event buffer for initial LiveView loading.

  Returns up to `limit` most recent events.
  """
  @spec get_recent_events(integer()) :: list(map())
  def get_recent_events(limit \\ 50) do
    GenServer.call(__MODULE__, {:get_recent_events, limit}, 15_000)
  end

  @doc """
  Gets current broadcaster statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Resets broadcaster statistics.
  """
  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.call(__MODULE__, :reset_stats, 15_000)
  end

  @doc """
  Updates broadcaster configuration.
  """
  @spec update_config(keyword()) :: :ok
  def update_config(opts) do
    GenServer.call(__MODULE__, {:update_config, opts}, 15_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    max_buffer_size = Keyword.get(opts, :buffer_size, @default_buffer_size)
    rate_limit = Keyword.get(opts, :rate_limit, @default_rate_limit)
    grouping_window = Keyword.get(opts, :grouping_window, @default_grouping_window)

    # Start rate limiting timer
    :timer.send_interval(1000, :reset_rate_counter)

    # Start grouping window timer
    :timer.send_interval(grouping_window, :flush_grouped_events)

    state = %{
      buffer: :queue.new(),
      buffer_size: 0,
      max_buffer_size: max_buffer_size,
      rate_limit: rate_limit,
      rate_counter: 0,
      rate_window_start: System.system_time(:millisecond),
      grouping_window: grouping_window,
      grouped_events: %{},
      stats: %{
        events_received: 0,
        events_broadcast: 0,
        events_dropped_rate_limit: 0,
        events_dropped_buffer_full: 0,
        events_grouped: 0,
        buffer_overflows: 0,
        last_reset: System.system_time(:millisecond)
      }
    }

    Logger.info(
      "StreamBroadcaster started with buffer_size=#{max_buffer_size}, rate_limit=#{rate_limit}/s"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:broadcast_event, event}, state) do
    new_state =
      state
      |> increment_stat(:events_received)
      |> process_event(event)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call({:get_recent_events, limit}, _from, state) do
    events =
      state.buffer
      |> :queue.to_list()
      |> Enum.take(limit)
      |> Enum.map(&format_buffer_event_for_ui/1)

    {:reply, events, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    enhanced_stats =
      Map.merge(state.stats, %{
        buffer_size: state.buffer_size,
        max_buffer_size: state.max_buffer_size,
        rate_limit: state.rate_limit,
        rate_counter: state.rate_counter,
        grouped_events_count: map_size(state.grouped_events)
      })

    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_call(:reset_stats, _from, state) do
    new_stats = %{
      events_received: 0,
      events_broadcast: 0,
      events_dropped_rate_limit: 0,
      events_dropped_buffer_full: 0,
      events_grouped: 0,
      buffer_overflows: 0,
      last_reset: System.system_time(:millisecond)
    }

    {:reply, :ok, %{state | stats: new_stats}}
  end

  @impl GenServer
  def handle_call({:update_config, opts}, _from, state) do
    new_state =
      Enum.reduce(opts, state, fn
        {:buffer_size, size}, acc when is_integer(size) and size > 0 ->
          %{acc | max_buffer_size: size}

        {:rate_limit, limit}, acc when is_integer(limit) and limit > 0 ->
          %{acc | rate_limit: limit}

        {:grouping_window, window}, acc when is_integer(window) and window > 0 ->
          %{acc | grouping_window: window}

        {_key, _value}, acc ->
          acc
      end)

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_info(:reset_rate_counter, state) do
    {:noreply, %{state | rate_counter: 0, rate_window_start: System.system_time(:millisecond)}}
  end

  @impl GenServer
  def handle_info(:flush_grouped_events, state) do
    new_state = flush_grouped_events(state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp process_event(state, event) do
    # Check rate limit first
    if state.rate_counter >= state.rate_limit do
      increment_stat(state, :events_dropped_rate_limit)
    else
      # Check if this event should be grouped
      if should_group_event?(event) do
        group_event(state, event)
      else
        # Direct broadcast for high-priority events
        broadcast_immediately(state, event)
      end
    end
  end

  defp should_group_event?(%SystemEvent{level: level, kind: kind}) do
    # Group similar low-priority events to reduce noise
    case {level, kind} do
      {:info, :log} -> true
      {:debug, :log} -> true
      {:info, :telemetry} -> true
      {_, _} -> false
    end
  end

  defp group_event(state, event) do
    grouping_key = generate_grouping_key(event)
    now = System.system_time(:millisecond)

    updated_grouped =
      Map.update(
        state.grouped_events,
        grouping_key,
        %{
          event: event,
          count: 1,
          first_seen: now,
          last_seen: now
        },
        fn existing ->
          %{existing | count: existing.count + 1, last_seen: now}
        end
      )

    increment_stat(%{state | grouped_events: updated_grouped}, :events_grouped)
  end

  defp broadcast_immediately(state, event) do
    if state.buffer_size >= state.max_buffer_size do
      # Buffer is full, drop oldest event
      {_dropped, new_buffer} = :queue.out(state.buffer)

      new_state =
        %{state | buffer: new_buffer, buffer_size: state.buffer_size - 1}
        |> increment_stat(:buffer_overflows)

      add_to_buffer_and_broadcast(new_state, event)
    else
      add_to_buffer_and_broadcast(state, event)
    end
  end

  defp add_to_buffer_and_broadcast(state, event) do
    # Add to ring buffer
    buffer_event = %{
      event: event,
      count: 1,
      first_seen: event.ts,
      last_seen: event.ts
    }

    new_buffer = :queue.in(buffer_event, state.buffer)

    new_state = %{
      state
      | buffer: new_buffer,
        buffer_size: state.buffer_size + 1,
        rate_counter: state.rate_counter + 1
    }

    # Broadcast to subscribers
    ui_event = format_buffer_event_for_ui(buffer_event)
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, {:system_event, ui_event})

    increment_stat(new_state, :events_broadcast)
  end

  defp flush_grouped_events(state) do
    now = System.system_time(:millisecond)

    # Convert grouped events to broadcast events
    {to_broadcast, remaining} =
      Enum.split_with(
        state.grouped_events,
        fn {_key, group} ->
          now - group.last_seen >= state.grouping_window
        end
      )

    # Broadcast grouped events
    new_state =
      Enum.reduce(to_broadcast, state, fn {_key, group}, acc ->
        if acc.rate_counter < acc.rate_limit do
          add_to_buffer_and_broadcast(acc, group.event)
        else
          increment_stat(acc, :events_dropped_rate_limit)
        end
      end)

    %{new_state | grouped_events: Map.new(remaining)}
  end

  defp generate_grouping_key(%SystemEvent{source: source, kind: kind, level: level}) do
    {source, kind, level}
  end

  defp format_buffer_event_for_ui(buffer_event) do
    ui_event = SystemEvent.format_for_ui(buffer_event.event)

    Map.merge(ui_event, %{
      count: buffer_event.count,
      first_seen: format_timestamp(buffer_event.first_seen),
      last_seen: format_timestamp(buffer_event.last_seen),
      is_grouped: buffer_event.count > 1
    })
  end

  defp format_timestamp(ts) when is_integer(ts) do
    ts
    |> DateTime.from_unix!(:millisecond)
    |> DateTime.to_string()
  end

  defp format_timestamp(_), do: DateTime.utc_now() |> DateTime.to_string()

  defp increment_stat(state, key) do
    new_stats = Map.update!(state.stats, key, &(&1 + 1))
    %{state | stats: new_stats}
  end
end
