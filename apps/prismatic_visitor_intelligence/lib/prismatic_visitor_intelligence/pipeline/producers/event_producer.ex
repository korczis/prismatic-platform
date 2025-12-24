defmodule PrismaticVisitorIntelligence.Pipeline.Producers.EventProducer do
  @moduledoc """
  GenStage producer for visitor events.

  This producer accepts events pushed via Broadway and emits them
  with demand-driven backpressure handling.

  ## Features

  - **Demand Management**: Only produces when consumers have demand
  - **Buffering**: Queues events when no demand available
  - **Rate Limiting**: Prevents overwhelming downstream processors
  - **Metrics**: Emits telemetry for monitoring
  """

  use GenStage

  require Logger

  @max_buffer_size 10_000
  @rate_limit_window :timer.seconds(1)
  @rate_limit_max 10_000

  defstruct [
    :demand,
    :buffer,
    :rate_counter,
    :rate_window_start,
    :metrics
  ]

  @type t :: %__MODULE__{
          demand: non_neg_integer(),
          buffer: :queue.queue(),
          rate_counter: non_neg_integer(),
          rate_window_start: integer(),
          metrics: map()
        }

  # Client API

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Push events to the producer.

  Events will be queued if there's no immediate demand.
  """
  @spec push_events([map()]) :: :ok | {:error, :buffer_full}
  def push_events(events) when is_list(events) do
    GenStage.cast(__MODULE__, {:push_events, events})
  end

  @doc """
  Get producer statistics.
  """
  @spec stats() :: map()
  def stats do
    GenStage.call(__MODULE__, :stats)
  end

  # GenStage Callbacks

  @impl GenStage
  def init(_opts) do
    Logger.info("[EventProducer] Starting producer...")

    state = %__MODULE__{
      demand: 0,
      buffer: :queue.new(),
      rate_counter: 0,
      rate_window_start: System.monotonic_time(:millisecond),
      metrics: %{
        total_received: 0,
        total_emitted: 0,
        dropped: 0
      }
    }

    # Schedule periodic rate limit reset
    schedule_rate_reset()

    {:producer, state}
  end

  @impl GenStage
  def handle_demand(incoming_demand, state) do
    new_demand = state.demand + incoming_demand

    Logger.debug("[EventProducer] Received demand: #{incoming_demand}, total: #{new_demand}")

    {events, new_buffer, remaining_demand} = take_from_buffer(state.buffer, new_demand)

    new_state = %{state | demand: remaining_demand, buffer: new_buffer}

    case events do
      [_ | _] ->
        new_metrics = update_emitted_metrics(new_state.metrics, length(events))
        emit_demand_telemetry(length(events), remaining_demand)
        {:noreply, events, %{new_state | metrics: new_metrics}}

      [] ->
        {:noreply, [], new_state}
    end
  end

  @impl GenStage
  def handle_cast({:push_events, events}, state) do
    now = System.monotonic_time(:millisecond)

    # Check rate limit
    {state, events} =
      if rate_limited?(state, length(events), now) do
        dropped = length(events)
        Logger.warning("[EventProducer] Rate limited, dropping #{dropped} events")
        new_metrics = update_dropped_metrics(state.metrics, dropped)
        {%{state | metrics: new_metrics}, []}
      else
        new_metrics = update_received_metrics(state.metrics, length(events))
        new_counter = state.rate_counter + length(events)
        {%{state | metrics: new_metrics, rate_counter: new_counter}, events}
      end

    # Check buffer capacity
    buffer_size = :queue.len(state.buffer)

    {events_to_buffer, dropped} =
      if buffer_size + length(events) > @max_buffer_size do
        available = max(0, @max_buffer_size - buffer_size)
        {Enum.take(events, available), length(events) - available}
      else
        {events, 0}
      end

    state =
      if dropped > 0 do
        Logger.warning("[EventProducer] Buffer full, dropping #{dropped} events")
        new_metrics = update_dropped_metrics(state.metrics, dropped)
        %{state | metrics: new_metrics}
      else
        state
      end

    # Add events to buffer
    new_buffer =
      Enum.reduce(events_to_buffer, state.buffer, fn event, buf ->
        :queue.in(event, buf)
      end)

    # Try to satisfy demand
    {to_emit, final_buffer, remaining_demand} = take_from_buffer(new_buffer, state.demand)

    new_state = %{state | buffer: final_buffer, demand: remaining_demand}

    case to_emit do
      [_ | _] ->
        new_metrics = update_emitted_metrics(new_state.metrics, length(to_emit))
        {:noreply, to_emit, %{new_state | metrics: new_metrics}}

      [] ->
        {:noreply, [], new_state}
    end
  end

  @impl GenStage
  def handle_call(:stats, _from, state) do
    stats = %{
      demand: state.demand,
      buffer_size: :queue.len(state.buffer),
      rate_counter: state.rate_counter,
      metrics: state.metrics
    }

    {:reply, stats, [], state}
  end

  @impl GenStage
  def handle_info(:reset_rate_limit, state) do
    schedule_rate_reset()

    {:noreply, [], %{state | rate_counter: 0, rate_window_start: System.monotonic_time(:millisecond)}}
  end

  # Private functions

  defp take_from_buffer(buffer, demand) do
    take_from_buffer(buffer, demand, [])
  end

  defp take_from_buffer(buffer, 0, acc) do
    {Enum.reverse(acc), buffer, 0}
  end

  defp take_from_buffer(buffer, demand, acc) when demand > 0 do
    case :queue.out(buffer) do
      {{:value, event}, new_buffer} ->
        take_from_buffer(new_buffer, demand - 1, [event | acc])

      {:empty, buffer} ->
        {Enum.reverse(acc), buffer, demand}
    end
  end

  defp rate_limited?(state, event_count, now) do
    window_elapsed = now - state.rate_window_start

    if window_elapsed < @rate_limit_window do
      state.rate_counter + event_count > @rate_limit_max
    else
      false
    end
  end

  defp schedule_rate_reset do
    Process.send_after(self(), :reset_rate_limit, @rate_limit_window)
  end

  defp update_received_metrics(metrics, count) do
    Map.update!(metrics, :total_received, &(&1 + count))
  end

  defp update_emitted_metrics(metrics, count) do
    Map.update!(metrics, :total_emitted, &(&1 + count))
  end

  defp update_dropped_metrics(metrics, count) do
    Map.update!(metrics, :dropped, &(&1 + count))
  end

  defp emit_demand_telemetry(emitted, remaining_demand) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :producer, :emit],
      %{count: emitted, remaining_demand: remaining_demand},
      %{}
    )
  end
end
