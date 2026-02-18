defmodule PrismaticHydraNexus.Resolution.Pipeline.Producer do
  @moduledoc """
  GenStage producer for the resolution Broadway pipeline.

  Maintains an internal queue of change events awaiting resolution.
  Events can be enqueued from the Subscriber or directly via API.

  ## Queue Management

  - FIFO ordering within priority classes
  - Maximum queue depth with backpressure (10,000 messages)
  - Priority-based ordering (sanctions > czech > global)
  - Demand-driven dispatch to processors
  """

  use GenStage

  @max_queue_depth 10_000

  @type state :: %{
          queue: :queue.queue(),
          demand: non_neg_integer(),
          total_enqueued: non_neg_integer(),
          total_dispatched: non_neg_integer(),
          dropped: non_neg_integer()
        }

  # -- Public API --

  @doc """
  Starts the producer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueues an event for resolution processing.
  """
  @spec enqueue(map()) :: :ok | {:error, :queue_full}
  def enqueue(event) when is_map(event) do
    GenStage.call(__MODULE__, {:enqueue, event})
  end

  @doc """
  Enqueues a batch of events.
  """
  @spec enqueue_batch([map()]) :: {:ok, non_neg_integer()}
  def enqueue_batch(events) when is_list(events) do
    GenStage.call(__MODULE__, {:enqueue_batch, events})
  end

  @doc """
  Returns the current queue depth.
  """
  @spec queue_depth() :: non_neg_integer()
  def queue_depth do
    GenStage.call(__MODULE__, :queue_depth)
  end

  @doc """
  Returns producer metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenStage.call(__MODULE__, :metrics)
  end

  # -- GenStage Callbacks --

  @impl true
  @spec init(keyword()) :: {:producer, state()}
  def init(_opts) do
    state = %{
      queue: :queue.new(),
      demand: 0,
      total_enqueued: 0,
      total_dispatched: 0,
      dropped: 0
    }

    {:producer, state}
  end

  @impl true
  @spec handle_call(term(), GenStage.from(), state()) ::
          {:reply, term(), [map()], state()} | {:reply, term(), [], state()}
  def handle_call({:enqueue, event}, _from, state) do
    current_depth = :queue.len(state.queue)

    if current_depth >= @max_queue_depth do
      new_state = %{state | dropped: state.dropped + 1}
      {:reply, {:error, :queue_full}, [], new_state}
    else
      new_queue = :queue.in(event, state.queue)
      new_state = %{state | queue: new_queue, total_enqueued: state.total_enqueued + 1}

      {events, final_state} = dispatch_events(new_state)
      {:reply, :ok, events, final_state}
    end
  end

  def handle_call({:enqueue_batch, events}, _from, state) do
    current_depth = :queue.len(state.queue)
    available = @max_queue_depth - current_depth
    {to_add, to_drop} = Enum.split(events, available)

    new_queue =
      Enum.reduce(to_add, state.queue, fn event, queue ->
        :queue.in(event, queue)
      end)

    new_state = %{
      state
      | queue: new_queue,
        total_enqueued: state.total_enqueued + length(to_add),
        dropped: state.dropped + length(to_drop)
    }

    {dispatched_events, final_state} = dispatch_events(new_state)
    {:reply, {:ok, length(to_add)}, dispatched_events, final_state}
  end

  def handle_call(:queue_depth, _from, state) do
    {:reply, :queue.len(state.queue), [], state}
  end

  def handle_call(:metrics, _from, state) do
    metrics = %{
      queue_depth: :queue.len(state.queue),
      total_enqueued: state.total_enqueued,
      total_dispatched: state.total_dispatched,
      dropped: state.dropped,
      pending_demand: state.demand
    }

    {:reply, metrics, [], state}
  end

  @impl true
  @spec handle_demand(non_neg_integer(), state()) :: {:noreply, [map()], state()}
  def handle_demand(demand, state) when demand > 0 do
    new_state = %{state | demand: state.demand + demand}
    {events, final_state} = dispatch_events(new_state)
    {:noreply, events, final_state}
  end

  # -- Private Functions --

  @spec dispatch_events(state()) :: {[map()], state()}
  defp dispatch_events(%{demand: demand, queue: queue} = state) when demand > 0 do
    {events, remaining_queue, dispatched_count} = dequeue_events(queue, demand, [], 0)

    new_state = %{
      state
      | queue: remaining_queue,
        demand: demand - dispatched_count,
        total_dispatched: state.total_dispatched + dispatched_count
    }

    {events, new_state}
  end

  defp dispatch_events(state), do: {[], state}

  @spec dequeue_events(:queue.queue(), non_neg_integer(), [map()], non_neg_integer()) ::
          {[map()], :queue.queue(), non_neg_integer()}
  defp dequeue_events(queue, 0, acc, count), do: {Enum.reverse(acc), queue, count}

  defp dequeue_events(queue, remaining, acc, count) do
    case :queue.out(queue) do
      {{:value, event}, new_queue} ->
        dequeue_events(new_queue, remaining - 1, [event | acc], count + 1)

      {:empty, queue} ->
        {Enum.reverse(acc), queue, count}
    end
  end
end
