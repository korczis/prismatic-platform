defmodule PrismaticHydra.Emit.EventBus do
  @moduledoc """
  PubSub event emission for real-time change notifications.

  Publishes structured change events to Phoenix.PubSub topics, enabling
  downstream consumers (NEXUS entity resolution, LiveView dashboards,
  webhook delivery) to react to intelligence changes in real time.

  ## Event Topics

  - `hydra:changes` - All change events (firehose)
  - `hydra:changes:{category}` - Per-category change events
  - `hydra:changes:{adapter_key}` - Per-adapter change events
  - `hydra:pipeline:{pipeline_name}` - Pipeline lifecycle events
  - `hydra:errors` - Error events for monitoring

  ## Event Structure

  All events follow a standard envelope:

      %{
        event_type: :change_detected | :pipeline_started | :pipeline_completed | :error,
        source: "prismatic_hydra",
        timestamp: ~U[2026-02-18 10:30:00Z],
        payload: %{...},
        metadata: %{correlation_id: "...", pipeline: "czech"}
      }

  ## Usage

      # Subscribe to all changes
      EventBus.subscribe("hydra:changes")

      # Subscribe to Czech adapter changes
      EventBus.subscribe("hydra:changes:czech")

      # Emit a change event
      EventBus.emit_change(%{
        adapter_key: "czech_ares",
        entity_key: "12345678",
        classification: :modified,
        data: %{...}
      })
  """

  @pubsub_name PrismaticHydra.PubSub

  @type event_type ::
          :change_detected
          | :pipeline_started
          | :pipeline_completed
          | :pipeline_error
          | :adapter_error
          | :dead_letter_enqueued

  @type event :: %{
          event_type: event_type(),
          source: String.t(),
          timestamp: DateTime.t(),
          payload: map(),
          metadata: map()
        }

  # -- Public API --

  @doc """
  Subscribes the calling process to a topic.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.subscribe(@pubsub_name, topic)
  end

  @doc """
  Unsubscribes the calling process from a topic.
  """
  @spec unsubscribe(String.t()) :: :ok
  def unsubscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.unsubscribe(@pubsub_name, topic)
  end

  @doc """
  Emits a change detection event.

  Broadcasts to the firehose topic, category topic, and adapter topic.
  """
  @spec emit_change(map()) :: :ok
  def emit_change(change) when is_map(change) do
    adapter_key = Map.fetch!(change, :adapter_key)
    category = extract_category(adapter_key)

    event = build_event(:change_detected, change, %{
      adapter_key: adapter_key,
      category: category
    })

    broadcast("hydra:changes", event)
    broadcast("hydra:changes:#{category}", event)
    broadcast("hydra:changes:#{adapter_key}", event)

    emit_telemetry(:change_emitted, %{
      adapter_key: adapter_key,
      category: category,
      classification: Map.get(change, :classification)
    })

    :ok
  end

  @doc """
  Emits a pipeline lifecycle event.
  """
  @spec emit_pipeline_event(atom(), atom(), map()) :: :ok
  def emit_pipeline_event(pipeline_name, event_type, payload \\ %{})
      when is_atom(pipeline_name) and event_type in [:pipeline_started, :pipeline_completed, :pipeline_error] do
    event = build_event(event_type, payload, %{pipeline: pipeline_name})

    broadcast("hydra:pipeline:#{pipeline_name}", event)
    broadcast("hydra:changes", event)

    emit_telemetry(:pipeline_event_emitted, %{
      pipeline: pipeline_name,
      event_type: event_type
    })

    :ok
  end

  @doc """
  Emits an error event for monitoring.
  """
  @spec emit_error(map()) :: :ok
  def emit_error(error_info) when is_map(error_info) do
    event = build_event(:adapter_error, error_info, %{})

    broadcast("hydra:errors", event)
    broadcast("hydra:changes", event)

    emit_telemetry(:error_emitted, %{
      adapter_key: Map.get(error_info, :adapter_key),
      error: Map.get(error_info, :error)
    })

    :ok
  end

  @doc """
  Emits a batch of change events efficiently.
  """
  @spec emit_changes_batch([map()]) :: :ok
  def emit_changes_batch(changes) when is_list(changes) do
    Enum.each(changes, &emit_change/1)
    :ok
  end

  # -- Private Functions --

  @spec build_event(event_type(), map(), map()) :: event()
  defp build_event(event_type, payload, metadata) do
    %{
      event_type: event_type,
      source: "prismatic_hydra",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      payload: payload,
      metadata: Map.merge(%{correlation_id: generate_correlation_id()}, metadata)
    }
  end

  @spec broadcast(String.t(), event()) :: :ok
  defp broadcast(topic, event) do
    Phoenix.PubSub.broadcast(@pubsub_name, topic, {:hydra_event, event})
  rescue
    # ZERO:RESCUE_OK - Fire-and-forget pubsub: failure must not propagate up the pipeline.
    _ -> :ok
  end

  @spec extract_category(String.t()) :: String.t()
  defp extract_category(adapter_key) do
    case String.split(adapter_key, "_", parts: 2) do
      [category | _rest] -> category
      _ -> "unknown"
    end
  end

  @spec generate_correlation_id() :: String.t()
  defp generate_correlation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :event_bus, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
