defmodule Prismatic.StreamProcessing.EventProducer do
  @moduledoc """
  GenStage Event Producer for Phase 2 Stream Processing (PLAT-4010).

  Bridges existing Phoenix.PubSub events into GenStage pipeline, enabling
  structured stream processing with backpressure for society coordination events.

  ## Architecture

  This producer subscribes to existing PubSub topics established in Phase 1
  and transforms them into structured GenStage events:

      Phoenix.PubSub → EventProducer → EventProcessor → EventConsumer
                         ↓
                   Structured Events with Demand-Based Flow Control

  ## PubSub Topic Subscriptions

  Subscribes to all event-driven topics from Phase 1:
  - `societies:coordination_needed`
  - `societies:member_added`
  - `societies:member_removed`
  - `societies:task_failed`
  - `societies:efficiency_low`
  - `agents:performance_degraded`
  - `system:resource_threshold`
  - `system:optimization_trigger`
  - `societies:structure_suboptimal`

  ## Event Structure

  Transforms PubSub messages into structured events:

      %StreamEvent{
        id: "event_uuid",
        type: :society_coordination | :agent_performance | :system_optimization,
        source_topic: "societies:coordination_needed",
        payload: %{...},
        timestamp: ~U[2025-11-07 15:30:00.000000Z],
        priority: :critical | :high | :normal | :low,
        metadata: %{correlation_id: "...", trace_id: "..."}
      }

  ## Performance Targets

  - **Throughput**: 1,000+ concurrent events
  - **Latency**: <10ms event transformation
  - **Backpressure**: Automatic demand-driven flow control
  - **Reliability**: Zero event loss during normal operations
  """

  use GenStage

  require Logger

  alias Phoenix.PubSub
  alias Prismatic.StreamProcessing.StreamEvent

  @pubsub_topics [
    "societies:coordination_needed",
    "societies:member_added",
    "societies:member_removed",
    "societies:task_failed",
    "societies:efficiency_low",
    "agents:performance_degraded",
    "system:resource_threshold",
    "system:optimization_trigger",
    "societies:structure_suboptimal"
  ]

  defstruct [
    :pubsub,
    :demand,
    :queue,
    :subscriptions,
    :stats
  ]

  @type state :: %__MODULE__{
          pubsub: atom(),
          demand: non_neg_integer(),
          queue: :queue.queue(StreamEvent.t()),
          subscriptions: [String.t()],
          stats: map()
        }

  @doc """
  Starts the GenStage Event Producer.

  ## Options

    * `:pubsub` - PubSub server name (default: Prismatic.PubSub)
    * `:name` - Name for the producer (default: __MODULE__)

  ## Examples

      {:ok, pid} = EventProducer.start_link([])
      {:ok, pid} = EventProducer.start_link([pubsub: MyApp.PubSub])
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns current producer statistics.

  ## Examples

      iex> EventProducer.get_stats()
      %{
        events_produced: 1245,
        queue_length: 23,
        demand: 500,
        subscriptions: 9,
        uptime_ms: 125_000
      }
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Forces producer to flush all queued events.

  ## Examples

      iex> EventProducer.flush_queue()
      :ok
  """
  @spec flush_queue() :: term()
  def flush_queue do
    GenServer.call(__MODULE__, :flush_queue, 30_000)
  end

  # GenStage Callbacks

  @impl true
  def init(opts) do
    pubsub = Keyword.get(opts, :pubsub, Prismatic.PubSub)

    Logger.info(
      "[EventProducer] Starting GenStage event producer for #{length(@pubsub_topics)} PubSub topics"
    )

    # Subscribe to all PubSub topics
    Enum.each(@pubsub_topics, fn topic ->
      PubSub.subscribe(pubsub, topic)
      Logger.debug("[EventProducer] Subscribed to topic: #{topic}")
    end)

    state = %__MODULE__{
      pubsub: pubsub,
      demand: 0,
      queue: :queue.new(),
      subscriptions: @pubsub_topics,
      stats: %{
        events_produced: 0,
        events_queued: 0,
        started_at: System.monotonic_time(:millisecond)
      }
    }

    Logger.info(
      "[EventProducer] GenStage producer initialized with #{length(@pubsub_topics)} subscriptions"
    )

    {:producer, state, dispatcher: GenStage.BroadcastDispatcher}
  end

  @impl true
  @spec handle_demand(term(), term()) :: term()
  @impl true
  def handle_demand(incoming_demand, state) do
    Logger.debug("[EventProducer] Received demand: #{incoming_demand}, current: #{state.demand}")

    total_demand = state.demand + incoming_demand
    {events, new_queue} = take_events(state.queue, total_demand)

    remaining_demand = total_demand - length(events)

    updated_stats = update_stats(state.stats, :demand_received, incoming_demand)
    new_state = %{state | demand: remaining_demand, queue: new_queue, stats: updated_stats}

    Logger.debug(
      "[EventProducer] Dispatching #{length(events)} events, remaining demand: #{remaining_demand}"
    )

    {:noreply, events, new_state}
  end

  @impl true
  def handle_info({:coordination_needed, society_id, reason}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:coordination_needed",
        %{
          society_id: society_id,
          reason: reason,
          action_required: true
        },
        :high
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:member_added, society_id, member_data}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:member_added",
        %{
          society_id: society_id,
          member: member_data,
          action_required: false
        },
        :normal
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:member_removed, society_id, member_id}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:member_removed",
        %{
          society_id: society_id,
          member_id: member_id,
          action_required: false
        },
        :normal
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:task_failed, task_info}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:task_failed",
        %{
          task_info: task_info,
          action_required: true,
          retry_suggested: true
        },
        :high
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:efficiency_low, metrics}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:efficiency_low",
        %{
          metrics: metrics,
          action_required: true,
          optimization_needed: true
        },
        :high
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:performance_degraded, agent_metrics}, state) do
    event =
      create_stream_event(
        :agent_performance,
        "agents:performance_degraded",
        %{
          metrics: agent_metrics,
          action_required: true,
          intervention_needed: true
        },
        :critical
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:resource_threshold, threshold_data}, state) do
    event =
      create_stream_event(
        :system_optimization,
        "system:resource_threshold",
        %{
          threshold_data: threshold_data,
          action_required: true,
          scaling_needed: true
        },
        :critical
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:optimization_trigger, trigger_reason}, state) do
    event =
      create_stream_event(
        :system_optimization,
        "system:optimization_trigger",
        %{
          trigger_reason: trigger_reason,
          action_required: true,
          immediate: false
        },
        :high
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info({:structure_suboptimal, analysis}, state) do
    event =
      create_stream_event(
        :society_coordination,
        "societies:structure_suboptimal",
        %{
          analysis: analysis,
          action_required: true,
          restructure_needed: true
        },
        :high
      )

    handle_new_event(event, state)
  end

  @impl true
  def handle_info(unknown_message, state) do
    Logger.warning("[EventProducer] Received unknown PubSub message: #{inspect(unknown_message)}")
    {:noreply, [], state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    current_stats =
      Map.merge(state.stats, %{
        queue_length: :queue.len(state.queue),
        demand: state.demand,
        subscriptions: length(state.subscriptions),
        uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at
      })

    {:reply, current_stats, [], state}
  end

  @impl true
  def handle_call(:flush_queue, _from, state) do
    {events, empty_queue} = take_all_events(state.queue)
    updated_stats = update_stats(state.stats, :queue_flushed, length(events))
    new_state = %{state | queue: empty_queue, stats: updated_stats}

    Logger.info("[EventProducer] Flushed #{length(events)} events from queue")
    {:reply, :ok, events, new_state}
  end

  # Private helper functions

  defp handle_new_event(event, state) do
    if state.demand > 0 do
      # Immediately dispatch if there's demand
      new_demand = state.demand - 1
      updated_stats = update_stats(state.stats, :events_produced, 1)
      new_state = %{state | demand: new_demand, stats: updated_stats}

      Logger.debug("[EventProducer] Immediately dispatching event: #{event.type}")
      {:noreply, [event], new_state}
    else
      # Queue for later dispatch
      new_queue = :queue.in(event, state.queue)

      updated_stats =
        state.stats
        |> update_stats(:events_queued, 1)
        |> update_stats(:total_events_queued, 1)

      new_state = %{state | queue: new_queue, stats: updated_stats}

      Logger.debug(
        "[EventProducer] Queued event: #{event.type}, queue length: #{:queue.len(new_queue)}"
      )

      {:noreply, [], new_state}
    end
  end

  defp create_stream_event(type, source_topic, payload, priority) do
    StreamEvent.new(type, source_topic, payload,
      priority: priority,
      metadata: %{
        correlation_id: Ecto.UUID.generate(),
        trace_id: "stream_#{System.unique_integer()}",
        producer: __MODULE__
      }
    )
  end

  defp take_events(queue, max_events) when max_events <= 0 do
    {[], queue}
  end

  defp take_events(queue, max_events) do
    take_events_recursive(queue, max_events, [])
  end

  defp take_events_recursive(queue, 0, acc) do
    {Enum.reverse(acc), queue}
  end

  defp take_events_recursive(queue, max_events, acc) do
    case :queue.out(queue) do
      {{:value, event}, new_queue} ->
        take_events_recursive(new_queue, max_events - 1, [event | acc])

      {:empty, queue} ->
        {Enum.reverse(acc), queue}
    end
  end

  defp take_all_events(queue) do
    events = :queue.to_list(queue)
    {events, :queue.new()}
  end

  defp update_stats(stats, key, value) do
    Map.update(stats, key, value, fn current -> current + value end)
  end
end
