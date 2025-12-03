defmodule Prismatic.Mycelium.BroadwayGenStageProducer do
  @moduledoc """
  Broadway Producer that integrates with GenStage EventStreaming infrastructure.

  Bridges the existing EventStreamingAdapter and EventProducer to Broadway
  for seamless integration with the Phase 2B foundation.

  ## Architecture

  ```
  EventProducer (GenStage)
        ↓
  BroadwayGenStageProducer (Bridge)
        ↓
  BroadwayPatternPipeline
        ↓
  Pattern Processing & Propagation
  ```

  ## Features

  - **GenStage Integration**: Seamless bridge to existing infrastructure
  - **Pattern Filtering**: Only forwards pattern-related events
  - **Backpressure**: Maintains Flow control throughout pipeline
  - **Event Transformation**: Converts StreamEvents to Broadway Messages

  """

  use GenStage

  require Logger

  alias Broadway.Message
  alias Prismatic.StreamProcessing.StreamEvent

  @doc """
  Starts the Broadway GenStage Producer.

  ## Options

    * `:pipeline` - Broadway pipeline name
    * `:event_producer` - GenStage EventProducer to subscribe to
    * `:max_demand` - Maximum demand (default: 100)
    * `:min_demand` - Minimum demand (default: 50)

  """
  @spec start_link(map()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) when is_map(opts) do
    GenStage.start_link(__MODULE__, opts)
  end

  @impl true
  @spec init(map()) :: {:producer, map()}
  @impl true
  def init(opts) do
    pipeline_name = Map.get(opts, :pipeline, :unknown)
    event_producer = Map.get(opts, :event_producer, Prismatic.Orchestrator.EventProducer)

    Logger.info("[BroadwayGenStageProducer] Starting for pipeline: #{pipeline_name}")

    # Configure demand settings
    max_demand = Map.get(opts, :max_demand, 100)
    min_demand = Map.get(opts, :min_demand, 50)

    state = %{
      pipeline_name: pipeline_name,
      event_producer: event_producer,
      max_demand: max_demand,
      min_demand: min_demand,
      subscription_ref: nil,
      pattern_events_forwarded: 0,
      total_events_received: 0
    }

    {:producer, state}
  end

  @impl true
  @spec handle_demand(non_neg_integer(), map()) :: {:noreply, [Message.t()], map()}
  @impl true
  def handle_demand(demand, state) when demand > 0 do
    Logger.debug("[BroadwayGenStageProducer] Handling demand: #{demand}")

    # Subscribe to EventProducer if not already subscribed
    if state.subscription_ref == nil do
      subscribe_to_event_producer(state)
    else
      {:noreply, [], state}
    end
  end

  @impl true
  @spec handle_events([StreamEvent.t()], {pid(), term()}, map()) ::
          {:noreply, [Message.t()], map()}
  @impl true
  def handle_events(events, _from, state) do
    total_received = length(events)

    Logger.debug("[BroadwayGenStageProducer] Received #{total_received} events from GenStage")

    # Filter for pattern-related events and convert to Broadway Messages
    pattern_messages =
      events
      |> Enum.filter(&is_pattern_event?/1)
      |> Enum.map(&convert_to_broadway_message/1)

    pattern_count = length(pattern_messages)

    if pattern_count > 0 do
      Logger.debug(
        "[BroadwayGenStageProducer] Forwarding #{pattern_count}/#{total_received} pattern events"
      )
    end

    updated_state = %{
      state
      | pattern_events_forwarded: state.pattern_events_forwarded + pattern_count,
        total_events_received: state.total_events_received + total_received
    }

    {:noreply, pattern_messages, updated_state}
  end

  @impl true
  @spec handle_info(term(), map()) :: {:noreply, [], map()}
  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, %{subscription_ref: ref} = state) do
    Logger.warning("[BroadwayGenStageProducer] EventProducer connection lost: #{inspect(reason)}")

    # Clear subscription and attempt to reconnect on next demand
    updated_state = %{state | subscription_ref: nil}
    {:noreply, [], updated_state}
  end

  @impl GenStage
  def handle_info(_message, state) do
    {:noreply, [], state}
  end

  # Private helper functions

  @spec subscribe_to_event_producer(map()) :: {:noreply, [], map()}
  defp subscribe_to_event_producer(state) do
    try do
      Logger.info(
        "[BroadwayGenStageProducer] Subscribing to EventProducer: #{state.event_producer}"
      )

      subscription_ref =
        GenStage.async_subscribe(self(),
          to: state.event_producer,
          max_demand: state.max_demand,
          min_demand: state.min_demand
        )

      updated_state = %{state | subscription_ref: subscription_ref}
      {:noreply, [], updated_state}
    rescue
      error ->
        Logger.error(
          "[BroadwayGenStageProducer] Failed to subscribe to EventProducer: #{inspect(error)}"
        )

        # Keep state unchanged and retry on next demand
        {:noreply, [], state}
    end
  end

  @spec is_pattern_event?(StreamEvent.t()) :: boolean()
  defp is_pattern_event?(%StreamEvent{type: type}) do
    # Pattern-related event types
    pattern_types = [
      :pattern_encoded,
      :pattern_propagated,
      :pattern_applied,
      :pattern_rejected,
      :agent_success,
      :mycelium_propagation
    ]

    type in pattern_types
  end

  defp is_pattern_event?(_), do: false

  @spec convert_to_broadway_message(StreamEvent.t()) :: Message.t()
  defp convert_to_broadway_message(%StreamEvent{} = stream_event) do
    # Extract pattern data from StreamEvent payload
    pattern_data = extract_pattern_data(stream_event)

    %Message{
      data: pattern_data,
      acknowledger: Broadway.NoopAcknowledger.init(),
      batcher: :default,
      batch_key: determine_batch_key(pattern_data),
      batch_mode: :bulk
    }
  end

  @spec extract_pattern_data(StreamEvent.t()) :: map()
  defp extract_pattern_data(%StreamEvent{type: :pattern_encoded, payload: payload}) do
    # Pattern already encoded, extract directly
    Map.merge(payload, %{
      source_event_type: :pattern_encoded,
      extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp extract_pattern_data(%StreamEvent{type: :agent_success, payload: payload}) do
    # Raw agent success data, needs encoding
    Map.merge(payload, %{
      source_event_type: :agent_success,
      needs_encoding: true,
      extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp extract_pattern_data(%StreamEvent{type: type, payload: payload}) do
    # Other pattern-related events
    Map.merge(payload, %{
      source_event_type: type,
      extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @spec determine_batch_key(map()) :: term()
  defp determine_batch_key(%{domain: domain}) when is_atom(domain), do: domain
  defp determine_batch_key(%{agent_id: agent_id}) when is_binary(agent_id), do: agent_id
  defp determine_batch_key(_), do: :default

  @doc """
  Returns producer statistics.

  ## Examples

      iex> BroadwayGenStageProducer.get_stats(producer_pid)
      %{
        pattern_events_forwarded: 1250,
        total_events_received: 5000,
        filter_rate: 0.25,
        subscription_active: true
      }

  """
  @spec get_stats(pid()) :: map()
  def get_stats(producer_pid) when is_pid(producer_pid) do
    try do
      case GenStage.call(producer_pid, :get_stats, 5000) do
        {:ok, stats} -> stats
        {:error, reason} -> %{error: reason}
      end
    catch
      :exit, _ -> %{error: "Producer not responding"}
    end
  end

  @impl true
  @spec handle_call(:get_stats, {pid(), term()}, map()) :: {:reply, {:ok, map()}, [], map()}
  @impl true
  def handle_call(:get_stats, _from, state) do
    filter_rate =
      if state.total_events_received > 0 do
        state.pattern_events_forwarded / state.total_events_received
      else
        0.0
      end

    stats = %{
      pattern_events_forwarded: state.pattern_events_forwarded,
      total_events_received: state.total_events_received,
      filter_rate: filter_rate,
      subscription_active: not is_nil(state.subscription_ref),
      pipeline_name: state.pipeline_name
    }

    {:reply, {:ok, stats}, [], state}
  end
end
