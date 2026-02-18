defmodule AppAiDrift.Ingestion.API do
  @moduledoc """
  High-performance event ingestion API for AI Drift detection.

  Handles bulk event ingestion with batching, validation, and multi-tenant isolation.
  Designed for >10,000 events/sec throughput with sub-100ms latency.
  """

  use GenServer
  require Logger

  alias AppAiDrift.Core.EventSchema
  alias AppAiDrift.Ingestion.{BatchProcessor, RateLimiter, Validator}

  @type state :: %{
          buffer: list(EventSchema.t()),
          buffer_size: non_neg_integer(),
          flush_timer: reference() | nil,
          stats: map()
        }

  # Configuration
  @max_buffer_size 1000
  @flush_interval_ms 1000
  @max_batch_size 500

  # Client API

  @doc """
  Starts the ingestion API server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ingests a single event asynchronously.

  ## Examples

      iex> API.ingest_event(%{
      ...>   event_type: :inference,
      ...>   system_id: "model_v1",
      ...>   tenant_id: "tenant_123",
      ...>   timestamp: DateTime.utc_now(),
      ...>   payload: %{prediction: 0.95}
      ...> })
      :ok
  """
  @spec ingest_event(map()) :: :ok | {:error, term()}
  def ingest_event(event_params) do
    GenServer.cast(__MODULE__, {:ingest, event_params})
  end

  @doc """
  Ingests multiple events in bulk.

  ## Examples

      iex> API.ingest_bulk([event1, event2, event3])
      {:ok, %{accepted: 3, rejected: 0}}
  """
  @spec ingest_bulk(list(map())) :: {:ok, map()} | {:error, term()}
  def ingest_bulk(events) when is_list(events) do
    GenServer.call(__MODULE__, {:ingest_bulk, events})
  end

  @doc """
  Gets current ingestion statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Manually flushes the buffer.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Process.flag(:trap_exit, true)

    state = %{
      buffer: [],
      buffer_size: 0,
      flush_timer: schedule_flush(),
      stats: %{
        events_received: 0,
        events_processed: 0,
        events_rejected: 0,
        batches_flushed: 0,
        last_flush: nil
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:ingest, event_params}, state) do
    case validate_and_enrich(event_params) do
      {:ok, event} ->
        new_state = add_to_buffer(event, state)
        {:noreply, maybe_flush_buffer(new_state)}

      {:error, reason} ->
        Logger.warning("Event rejected: #{inspect(reason)}")
        new_state = update_stats(state, :events_rejected, 1)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_call({:ingest_bulk, events}, _from, state) do
    {accepted, rejected, new_buffer} = process_bulk_events(events, state.buffer)

    new_state = %{
      state
      | buffer: new_buffer,
        buffer_size: length(new_buffer),
        stats:
          state.stats
          |> Map.update!(:events_received, &(&1 + length(events)))
          |> Map.update!(:events_rejected, &(&1 + rejected))
    }

    final_state = maybe_flush_buffer(new_state)

    {:reply, {:ok, %{accepted: accepted, rejected: rejected}}, final_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        buffer_size: state.buffer_size,
        uptime_ms: System.monotonic_time(:millisecond)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    new_state = flush_buffer(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:flush_timer, state) do
    new_state = flush_buffer(state)
    {:noreply, %{new_state | flush_timer: schedule_flush()}}
  end

  @impl true
  def terminate(_reason, state) do
    # Flush remaining events before termination
    if state.buffer_size > 0 do
      flush_buffer(state)
    end

    :ok
  end

  # Private Functions

  defp validate_and_enrich(event_params) do
    with {:ok, validated} <- Validator.validate_event(event_params),
         {:ok, enriched} <- enrich_event(validated),
         {:ok, _} <- RateLimiter.check_rate(validated.tenant_id) do
      {:ok, struct(EventSchema, enriched)}
    end
  end

  defp enrich_event(event) do
    enriched =
      event
      |> Map.put_new(:timestamp, DateTime.utc_now())
      |> Map.update(:metadata, %{}, fn meta ->
        Map.merge(meta, %{
          ingested_at: DateTime.utc_now(),
          node: node(),
          version: "1.0.0"
        })
      end)

    {:ok, enriched}
  end

  defp add_to_buffer(event, %{buffer: buffer, stats: stats} = state) do
    %{
      state
      | buffer: [event | buffer],
        buffer_size: state.buffer_size + 1,
        stats: Map.update!(stats, :events_received, &(&1 + 1))
    }
  end

  defp maybe_flush_buffer(%{buffer_size: size} = state) when size >= @max_buffer_size do
    flush_buffer(state)
  end

  defp maybe_flush_buffer(state), do: state

  defp flush_buffer(%{buffer: [], buffer_size: 0} = state), do: state

  defp flush_buffer(%{buffer: buffer, stats: stats} = state) do
    batch_size = min(length(buffer), @max_batch_size)
    {batch, remaining} = Enum.split(buffer, batch_size)

    {:ok, processed_count} = BatchProcessor.process_batch(Enum.reverse(batch))

    %{
      state
      | buffer: remaining,
        buffer_size: length(remaining),
        stats:
          stats
          |> Map.update!(:events_processed, &(&1 + processed_count))
          |> Map.update!(:batches_flushed, &(&1 + 1))
          |> Map.put(:last_flush, DateTime.utc_now())
    }
  end

  defp process_bulk_events(events, buffer) do
    Enum.reduce(events, {0, 0, buffer}, fn event, {accepted, rejected, acc_buffer} ->
      case validate_and_enrich(event) do
        {:ok, validated} ->
          {accepted + 1, rejected, [validated | acc_buffer]}

        {:error, _} ->
          {accepted, rejected + 1, acc_buffer}
      end
    end)
  end

  defp schedule_flush do
    Process.send_after(self(), :flush_timer, @flush_interval_ms)
  end

  defp update_stats(state, key, increment) do
    %{state | stats: Map.update!(state.stats, key, &(&1 + increment))}
  end
end

defmodule AppAiDrift.Ingestion.Validator do
  @moduledoc false

  @doc """
  Validates incoming event parameters.
  """
  def validate_event(params) do
    required_fields = [:event_type, :system_id, :tenant_id, :payload]

    missing_fields = required_fields -- Map.keys(params)

    if Enum.empty?(missing_fields) do
      {:ok, params}
    else
      {:error, {:missing_fields, missing_fields}}
    end
  end
end

defmodule AppAiDrift.Ingestion.RateLimiter do
  @moduledoc """
  ETS-based sliding window rate limiter for tenant event ingestion.

  Uses a fixed window counter per tenant with automatic expiry.
  Default: 10,000 events per minute per tenant.
  """

  @rate_limit_table :ai_drift_rate_limits
  @default_limit 10_000
  @window_ms 60_000

  @doc """
  Checks rate limits for a tenant. Returns `{:ok, :allowed}` if within limits,
  `{:error, :rate_limited}` if the tenant has exceeded the configured threshold.
  """
  @spec check_rate(String.t()) :: {:ok, :allowed} | {:error, :rate_limited}
  def check_rate(tenant_id) do
    ensure_table()
    now = System.monotonic_time(:millisecond)
    limit = Application.get_env(:ai_drift, :rate_limit, @default_limit)

    case :ets.lookup(@rate_limit_table, tenant_id) do
      [{^tenant_id, count, window_start}] when now - window_start < @window_ms ->
        if count >= limit do
          {:error, :rate_limited}
        else
          :ets.update_counter(@rate_limit_table, tenant_id, {2, 1})
          {:ok, :allowed}
        end

      _ ->
        # Window expired or first request -- start new window
        :ets.insert(@rate_limit_table, {tenant_id, 1, now})
        {:ok, :allowed}
    end
  end

  defp ensure_table do
    case :ets.whereis(@rate_limit_table) do
      :undefined ->
        :ets.new(@rate_limit_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end
  end
end

defmodule AppAiDrift.Ingestion.BatchProcessor do
  @moduledoc """
  Processes batches of AI drift events by broadcasting to the detection pipeline
  via PubSub and persisting to telemetry.
  """

  require Logger

  @doc """
  Processes a batch of validated events. Broadcasts each event to the drift
  detection pipeline via PubSub and emits telemetry for monitoring.

  Returns `{:ok, count}` with the number of successfully processed events.
  """
  @spec process_batch(list(map())) :: {:ok, non_neg_integer()}
  def process_batch([]), do: {:ok, 0}

  def process_batch(events) when is_list(events) do
    start_time = System.monotonic_time(:millisecond)

    processed_count =
      events
      |> Enum.reduce(0, fn event, acc ->
        case process_single_event(event) do
          :ok ->
            acc + 1

          {:error, reason} ->
            Logger.warning("Failed to process event: #{inspect(reason)}")
            acc
        end
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:ai_drift, :batch, :processed],
      %{count: processed_count, duration_ms: duration_ms, batch_size: length(events)},
      %{}
    )

    {:ok, processed_count}
  end

  defp process_single_event(event) do
    # Broadcast to drift detection pipeline
    topic = "ai_drift:events:#{Map.get(event, :tenant_id, "default")}"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:ai_drift_event, event}
    )
  rescue
    error ->
      {:error, error}
  end
end
