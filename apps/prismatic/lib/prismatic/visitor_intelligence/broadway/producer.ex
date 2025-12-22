defmodule Prismatic.VisitorIntelligence.Broadway.Producer do
  @moduledoc """
  In-memory producer for the HAWKEYE Broadway pipeline.

  Features:
  - FIFO queue with configurable max size
  - Backpressure when queue is full
  - Telemetry for queue depth monitoring
  - Graceful shutdown with queue draining
  """

  use GenStage

  require Logger

  @default_max_queue_size 10_000
  @telemetry_interval 5_000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Pushes an event to the producer queue.
  """
  def push(event) do
    GenStage.call(__MODULE__, {:push, event}, 5_000)
  catch
    :exit, _ -> {:error, :producer_unavailable}
  end

  @doc """
  Gets the current queue size.
  """
  def queue_size do
    GenStage.call(__MODULE__, :queue_size)
  end

  @doc """
  Starts the producer process.
  """
  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    max_queue_size = opts[:max_queue_size] || @default_max_queue_size

    # Start telemetry timer
    Process.send_after(self(), :emit_telemetry, @telemetry_interval)

    state = %{
      queue: :queue.new(),
      demand: 0,
      max_queue_size: max_queue_size,
      dropped_count: 0,
      processed_count: 0
    }

    Logger.info("HAWKEYE Producer started with max_queue_size=#{max_queue_size}")

    {:producer, state}
  end

  @impl true
  def handle_call({:push, event}, _from, state) do
    queue_size = :queue.len(state.queue)

    if queue_size >= state.max_queue_size do
      # Queue is full, apply backpressure
      new_state = %{state | dropped_count: state.dropped_count + 1}

      :telemetry.execute(
        [:hawkeye, :producer, :event, :dropped],
        %{count: 1, queue_size: queue_size},
        %{}
      )

      {:reply, {:error, :queue_full}, [], new_state}
    else
      # Add event to queue
      new_queue = :queue.in(event, state.queue)
      new_state = %{state | queue: new_queue}

      # Dispatch events if we have pending demand
      {events, final_state} = dispatch_events(new_state)

      :telemetry.execute(
        [:hawkeye, :producer, :event, :queued],
        %{queue_size: :queue.len(final_state.queue)},
        %{}
      )

      {:reply, :ok, events, final_state}
    end
  end

  @impl true
  def handle_call(:queue_size, _from, state) do
    {:reply, :queue.len(state.queue), [], state}
  end

  @impl true
  def handle_demand(demand, state) do
    # Store demand and dispatch available events
    new_state = %{state | demand: state.demand + demand}
    {events, final_state} = dispatch_events(new_state)

    {:noreply, events, final_state}
  end

  @impl true
  def handle_info(:emit_telemetry, state) do
    queue_size = :queue.len(state.queue)

    :telemetry.execute(
      [:hawkeye, :producer, :metrics],
      %{
        queue_size: queue_size,
        demand: state.demand,
        processed_count: state.processed_count,
        dropped_count: state.dropped_count
      },
      %{}
    )

    # Log warning if queue is getting full
    if queue_size > state.max_queue_size * 0.8 do
      Logger.warning("Producer queue at #{round(queue_size / state.max_queue_size * 100)}% capacity")
    end

    # Schedule next telemetry emission
    Process.send_after(self(), :emit_telemetry, @telemetry_interval)

    {:noreply, [], state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp dispatch_events(state) do
    available = min(:queue.len(state.queue), state.demand)

    if available == 0 do
      {[], state}
    else
      {events, new_queue} = pop_events(state.queue, available, [])

      new_state = %{
        state |
        queue: new_queue,
        demand: state.demand - available,
        processed_count: state.processed_count + available
      }

      {events, new_state}
    end
  end

  defp pop_events(queue, 0, acc), do: {Enum.reverse(acc), queue}

  defp pop_events(queue, count, acc) do
    case :queue.out(queue) do
      {{:value, event}, new_queue} ->
        pop_events(new_queue, count - 1, [event | acc])

      {:empty, new_queue} ->
        {Enum.reverse(acc), new_queue}
    end
  end
end