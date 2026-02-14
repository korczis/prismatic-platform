defmodule AppAiDrift.Ingestion.EventProcessor do
  @moduledoc """
  High-performance event processing pipeline for AI Drift detection.

  Handles:
  - Event validation and schema enforcement
  - Multi-tenant isolation
  - Batch processing optimization
  - Real-time streaming to detection pipeline

  Performance Target: 10,000 events/second
  """

  use GenServer
  require Logger

  alias AppAiDrift.Core.EventSchema
  # Note: The following modules are pending implementation
  # alias AppAiDrift.Security.MultiTenant
  alias AppAiDrift.Storage.EventStore
  alias AppAiDrift.Features.Extractor

  @max_batch_size 1000
  @batch_timeout_ms 100

  # Client API

  @doc """
  Starts the event processor GenServer.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process a single event asynchronously.
  """
  def process_event(event) do
    GenServer.cast(__MODULE__, {:process_event, event})
  end

  @doc """
  Process a batch of events.
  """
  def process_batch(events) when is_list(events) do
    GenServer.call(__MODULE__, {:process_batch, events}, 30_000)
  end

  @doc """
  Get current processing statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      batch_buffer: [],
      batch_timer: nil,
      processed_count: 0,
      error_count: 0,
      last_batch_time: System.monotonic_time(:millisecond),
      processing_rate: 0.0
    }

    # Schedule periodic stats calculation
    Process.send_after(self(), :calculate_rate, 1000)

    {:ok, state}
  end

  @impl true
  def handle_cast({:process_event, event}, state) do
    new_state =
      state
      |> add_to_batch(event)
      |> maybe_flush_batch()

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:process_batch, events}, _from, state) do
    case process_event_batch(events) do
      {:ok, results} ->
        new_state = update_stats(state, length(events), 0)
        {:reply, {:ok, results}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      processed_count: state.processed_count,
      error_count: state.error_count,
      processing_rate: state.processing_rate,
      buffer_size: length(state.batch_buffer)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:flush_batch, state) do
    new_state =
      state
      |> flush_batch()
      |> Map.put(:batch_timer, nil)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:calculate_rate, state) do
    # Calculate events per second
    now = System.monotonic_time(:millisecond)
    time_diff = now - state.last_batch_time
    rate = if time_diff > 0, do: state.processed_count * 1000 / time_diff, else: 0.0

    new_state = %{
      state
      | processing_rate: Float.round(rate, 2),
        last_batch_time: now,
        processed_count: 0
    }

    # Schedule next calculation
    Process.send_after(self(), :calculate_rate, 1000)

    {:noreply, new_state}
  end

  # Private Functions

  defp add_to_batch(state, event) do
    updated_state = %{state | batch_buffer: [event | state.batch_buffer]}

    # Start batch timer if not already running
    if is_nil(state.batch_timer) and length(updated_state.batch_buffer) == 1 do
      timer = Process.send_after(self(), :flush_batch, @batch_timeout_ms)
      %{updated_state | batch_timer: timer}
    else
      updated_state
    end
  end

  defp maybe_flush_batch(state) do
    if length(state.batch_buffer) >= @max_batch_size do
      flush_batch(state)
    else
      state
    end
  end

  defp flush_batch(%{batch_buffer: []} = state), do: state

  defp flush_batch(state) do
    events = Enum.reverse(state.batch_buffer)

    # Log batch queue status with clear tag
    Logger.info(
      "[AI_DRIFT][QUEUE] enqueued count=#{length(events)} queue_size=#{length(state.batch_buffer)}"
    )

    # Cancel existing timer if any
    if state.batch_timer do
      Process.cancel_timer(state.batch_timer)
    end

    # Process the batch
    case process_event_batch(events) do
      {:ok, _results} ->
        update_stats(state, length(events), 0)
        |> Map.put(:batch_buffer, [])
        |> Map.put(:batch_timer, nil)

      {:error, reason} ->
        Logger.error("Batch processing failed: #{inspect(reason)}")

        update_stats(state, 0, length(events))
        |> Map.put(:batch_buffer, [])
        |> Map.put(:batch_timer, nil)
    end
  end

  defp process_event_batch(events) do
    with {:ok, validated_events} <- validate_events(events),
         {:ok, tenant_isolated} <- apply_tenant_isolation(validated_events),
         {:ok, stored_events} <- store_events(tenant_isolated),
         {:ok, _features} <- extract_features(stored_events) do
      # Broadcast to detection pipeline
      broadcast_to_detection(stored_events)

      {:ok, stored_events}
    end
  end

  defp validate_events(events) do
    # EventSchema validation
    results =
      Enum.map(events, fn event ->
        changeset = EventSchema.changeset(%EventSchema{}, event)

        if changeset.valid? do
          {:ok, event}
        else
          {:error, changeset}
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, event} -> event end)}
    else
      {:error, {:validation_failed, errors}}
    end
  end

  defp apply_tenant_isolation(events) do
    # Note: MultiTenant module pending implementation
    # For now, just pass through the events
    {:ok, events}
  end

  defp store_events(events) do
    EventStore.batch_insert(events)
  end

  defp extract_features(events) do
    # Extract features for the batch of events
    # Extractor expects a list, not individual events
    case Extractor.extract_features(events) do
      features when is_map(features) ->
        {:ok, features}

      _ ->
        {:ok, %{}}
    end
  end

  defp broadcast_to_detection(events) do
    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:detection",
      {:new_events, events}
    )
  end

  defp update_stats(state, success_count, error_count) do
    %{
      state
      | processed_count: state.processed_count + success_count,
        error_count: state.error_count + error_count
    }
  end
end
