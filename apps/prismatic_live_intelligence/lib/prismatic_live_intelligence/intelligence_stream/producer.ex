defmodule PrismaticLiveIntelligence.IntelligenceStream.Producer do
  @moduledoc """
  Broadway producer for intelligence stream events.

  Subscribes to multiple PubSub topics and converts messages into
  Broadway-compatible events for processing through the pipeline.
  """

  use GenStage
  require Logger

  @doc """
  Start producer with topic subscriptions.
  """
  def start_link(opts) do
    topics = Keyword.get(opts, :topics, [])
    GenStage.start_link(__MODULE__, %{topics: topics})
  end

  @impl true
  def init(%{topics: topics}) do
    # Subscribe to all intelligence topics
    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)
    end)

    Logger.info("Intelligence stream producer started - subscribed to #{length(topics)} topics")

    {:producer, %{
      topics: topics,
      demand: 0,
      events: :queue.new(),
      events_produced: 0
    }}
  end

  @impl true
  def handle_demand(new_demand, %{demand: existing_demand, events: events} = state) do
    total_demand = new_demand + existing_demand
    {events_to_send, remaining_events, new_demand} = take_events(events, total_demand, [])

    {:noreply, events_to_send, %{
      state |
      demand: new_demand,
      events: remaining_events,
      events_produced: state.events_produced + length(events_to_send)
    }}
  end

  @impl true
  def handle_info(message, %{events: events, demand: demand} = state) do
    broadway_message = convert_to_broadway_message(message)
    new_events = :queue.in(broadway_message, events)

    if demand > 0 do
      {events_to_send, remaining_events, new_demand} = take_events(new_events, demand, [])

      {:noreply, events_to_send, %{
        state |
        demand: new_demand,
        events: remaining_events,
        events_produced: state.events_produced + length(events_to_send)
      }}
    else
      {:noreply, [], %{state | events: new_events}}
    end
  end

  defp take_events(queue, 0, acc), do: {Enum.reverse(acc), queue, 0}

  defp take_events(queue, demand, acc) do
    case :queue.out(queue) do
      {{:value, event}, remaining_queue} ->
        take_events(remaining_queue, demand - 1, [event | acc])

      {:empty, queue} ->
        {Enum.reverse(acc), queue, demand}
    end
  end

  defp convert_to_broadway_message(message) do
    %Broadway.Message{
      data: message,
      acknowledger: {Broadway.NoopAcknowledger, nil, nil},
      batcher: determine_batcher(message),
      batch_key: generate_batch_key(message)
    }
  end

  defp determine_batcher(message) do
    case message do
      {:osint_tool_completed, _, _} -> :correlation
      {:dd_entity_created, _, _} -> :correlation
      {:academy_case_generated, _, _} -> :correlation
      {:security_threat_detected, _} -> :notification
      {:test_event, _, _} -> :correlation
      _ -> :correlation
    end
  end

  defp generate_batch_key(message) do
    case message do
      {:osint_tool_completed, tool_slug, _} -> "osint:#{tool_slug}"
      {:dd_entity_created, entity_id, _} -> "dd:#{entity_id}"
      {:academy_case_generated, case_id, _} -> "academy:#{case_id}"
      {:security_threat_detected, threat_data} ->
        severity = Map.get(threat_data, :severity, :medium)
        "security:#{severity}"
      {:test_event, event_data, _} ->
        "test:#{Map.get(event_data, :type, "unknown")}"
      _ -> "default"
    end
  end
end