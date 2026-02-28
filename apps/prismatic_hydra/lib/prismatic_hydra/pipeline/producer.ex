defmodule PrismaticHydra.Pipeline.Producer do
  @moduledoc """
  Schedule-driven Broadway producer for adapter execution messages.

  Generates messages for adapter invocation based on scheduling policies.
  Each message represents a single adapter+entity polling request that
  the processor will execute.

  ## Message Format

  Messages produced contain:

      %{
        adapter_key: "czech_ares",
        adapter_module: PrismaticOsintSources.Adapters.Czech.Ares,
        category: :czech,
        entity_key: "12345678",
        operation: :search,
        params: %{query: "ACME"},
        priority: 2,
        scheduled_at: ~U[2026-02-18 10:30:00Z],
        attempt: 1,
        max_attempts: 3
      }

  ## Demand Handling

  The producer responds to Broadway demand by generating messages from
  a configurable message source. In production, this would be driven by
  a scheduler that tracks entity polling schedules. For initial deployment,
  messages can be pushed externally via `push_messages/1`.
  """

  use GenStage

  require Logger

  @type message :: %{
          adapter_key: String.t(),
          adapter_module: module(),
          category: atom(),
          entity_key: String.t(),
          operation: atom(),
          params: map(),
          priority: 1..10,
          scheduled_at: DateTime.t(),
          attempt: non_neg_integer(),
          max_attempts: non_neg_integer()
        }

  # -- Public API --

  @doc """
  Starts the producer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Pushes messages into the producer queue for processing.

  Used by external schedulers or manual triggers to enqueue work.
  """
  @spec push_messages(GenServer.server(), [message()]) :: :ok
  def push_messages(producer \\ __MODULE__, messages) when is_list(messages) do
    GenStage.cast(producer, {:push_messages, messages})
  end

  @doc """
  Pushes a single message into the producer queue.
  """
  @spec push_message(GenServer.server(), message()) :: :ok
  def push_message(producer \\ __MODULE__, message) when is_map(message) do
    push_messages(producer, [message])
  end

  @doc """
  Returns the current queue depth.
  """
  @spec queue_depth(GenServer.server()) :: non_neg_integer()
  def queue_depth(producer \\ __MODULE__) do
    GenStage.call(producer, :queue_depth)
  end

  # -- GenStage Callbacks --

  @impl true
  def init(opts) do
    Logger.info("[Hydra.Producer] Starting pipeline producer")

    state = %{
      queue: :queue.new(),
      demand: 0,
      category_filter: Keyword.get(opts, :category_filter, nil),
      total_produced: 0
    }

    emit_telemetry(:producer_started, %{category_filter: state.category_filter})
    {:producer, state}
  end

  @impl true
  def handle_demand(incoming_demand, state) when incoming_demand > 0 do
    {messages, new_state} = dispatch_messages(state.demand + incoming_demand, state)
    {:noreply, messages, new_state}
  end

  @impl true
  def handle_cast({:push_messages, messages}, state) do
    filtered = filter_messages(messages, state.category_filter)
    new_queue = Enum.reduce(filtered, state.queue, fn msg, q -> :queue.in(msg, q) end)
    new_state = %{state | queue: new_queue}

    {dispatched, final_state} = dispatch_messages(new_state.demand, new_state)
    {:noreply, dispatched, final_state}
  end

  @impl true
  def handle_call(:queue_depth, _from, state) do
    {:reply, :queue.len(state.queue), [], state}
  end

  # -- Private Functions --

  @spec dispatch_messages(non_neg_integer(), map()) :: {[message()], map()}
  defp dispatch_messages(demand, state) when demand <= 0 do
    {[], %{state | demand: demand}}
  end

  defp dispatch_messages(demand, state) do
    {messages, remaining_queue, consumed} = dequeue_up_to(state.queue, demand)

    new_state = %{
      state
      | queue: remaining_queue,
        demand: demand - consumed,
        total_produced: state.total_produced + consumed
    }

    if consumed > 0 do
      emit_telemetry(:messages_dispatched, %{count: consumed, remaining_demand: new_state.demand})
    end

    {messages, new_state}
  end

  @spec dequeue_up_to(:queue.queue(), non_neg_integer()) :: {[message()], :queue.queue(), non_neg_integer()}
  defp dequeue_up_to(queue, count) do
    dequeue_up_to(queue, count, [], 0)
  end

  @spec dequeue_up_to(:queue.queue(), non_neg_integer(), [message()], non_neg_integer()) ::
          {[message()], :queue.queue(), non_neg_integer()}
  defp dequeue_up_to(queue, 0, acc, consumed), do: {Enum.reverse(acc), queue, consumed}

  defp dequeue_up_to(queue, remaining, acc, consumed) do
    case :queue.out(queue) do
      {{:value, msg}, new_queue} ->
        dequeue_up_to(new_queue, remaining - 1, [msg | acc], consumed + 1)

      {:empty, queue} ->
        {Enum.reverse(acc), queue, consumed}
    end
  end

  @spec filter_messages([message()], atom() | nil) :: [message()]
  defp filter_messages(messages, nil), do: messages

  defp filter_messages(messages, category_filter) do
    Enum.filter(messages, fn msg -> msg.category == category_filter end)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :producer, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
