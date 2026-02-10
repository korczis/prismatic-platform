defmodule AiDrift.Ingestion.API do
  @moduledoc """
  High-performance event ingestion API for AI Drift detection.

  Handles bulk event ingestion with batching, validation, and multi-tenant isolation.
  Designed for >10,000 events/sec throughput with sub-100ms latency.
  """

  use GenServer
  require Logger

  alias AiDrift.Core.EventSchema
  alias AiDrift.Ingestion.{BatchProcessor, RateLimiter, Validator}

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

      iex> AiDrift.Ingestion.API.ingest_event(%{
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

      # When the GenServer is started:
      # iex> AiDrift.Ingestion.API.start_link()
      # iex> events = [
      # ...>   %{event_type: "test", system_id: "sys1", tenant_id: "t1", payload: %{}},
      # ...>   %{event_type: "test", system_id: "sys2", tenant_id: "t1", payload: %{}},
      # ...>   %{event_type: "test", system_id: "sys3", tenant_id: "t1", payload: %{}}
      # ...> ]
      # iex> AiDrift.Ingestion.API.ingest_bulk(events)
      # {:ok, %{accepted: 3, rejected: 0}}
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

defmodule AiDrift.Ingestion.Validator do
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

defmodule AiDrift.Ingestion.RateLimiter do
  @moduledoc """
  Token bucket rate limiter for tenant and user-based rate limiting.

  Implements configurable rate limits:
  - 60 requests per minute per tenant (default)
  - 120 requests per minute per authenticated user (default)
  """

  require Logger

  @ets_table :ai_drift_ingestion_rate_limiter
  @tenant_limit_per_minute 60
  @user_limit_per_minute 120
  @burst_size 10

  @doc """
  Initialize the rate limiter ETS table.
  Must be called during application startup.
  """
  def init do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :public,
          :named_table,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])
        Logger.info("Initialized rate limiter ETS table: #{@ets_table}")
        schedule_cleanup()
        :ok

      _tid ->
        :ok
    end
  end

  @doc """
  Checks rate limits for a tenant or user.

  ## Examples

      iex> RateLimiter.check_rate("tenant_123")
      {:ok, :allowed}

      iex> RateLimiter.check_rate("tenant_123", user_id: "user_456")
      {:ok, :allowed}

      iex> RateLimiter.check_rate("tenant_overloaded")
      {:error, {:rate_limited, retry_after: 5}}
  """
  def check_rate(tenant_id, opts \\ []) do
    ensure_table_exists()

    user_id = Keyword.get(opts, :user_id)

    # Check user rate limit first if user_id provided
    if user_id do
      case check_user_rate(user_id) do
        {:ok, :allowed} ->
          # Also check tenant rate limit
          check_tenant_rate(tenant_id)

        error ->
          error
      end
    else
      # Only check tenant rate limit
      check_tenant_rate(tenant_id)
    end
  end

  defp check_tenant_rate(tenant_id) do
    key = {:tenant, tenant_id}
    limit_per_minute = get_tenant_limit()
    check_bucket(key, limit_per_minute)
  end

  defp check_user_rate(user_id) do
    key = {:user, user_id}
    limit_per_minute = get_user_limit()
    check_bucket(key, limit_per_minute)
  end

  defp check_bucket(key, limit_per_minute) do
    now = System.system_time(:millisecond)
    refill_rate = limit_per_minute / 60_000  # tokens per millisecond
    max_tokens = @burst_size

    case :ets.lookup(@ets_table, key) do
      [] ->
        # First request, initialize bucket
        tokens = max_tokens - 1
        :ets.insert(@ets_table, {key, tokens, now})
        {:ok, :allowed}

      [{^key, current_tokens, last_refill}] ->
        # Calculate tokens to add based on time passed
        time_passed = now - last_refill
        tokens_to_add = time_passed * refill_rate
        new_tokens = min(current_tokens + tokens_to_add, max_tokens)

        if new_tokens >= 1 do
          # Consume one token
          remaining = new_tokens - 1
          :ets.insert(@ets_table, {key, remaining, now})
          {:ok, :allowed}
        else
          # Rate limited - calculate retry after
          tokens_needed = 1 - new_tokens
          retry_after_ms = tokens_needed / refill_rate
          retry_after_seconds = ceil(retry_after_ms / 1000)
          {:error, {:rate_limited, retry_after: retry_after_seconds}}
        end
    end
  end

  defp get_tenant_limit do
    case System.get_env("AI_DRIFT_TENANT_RATE_LIMIT") do
      nil -> @tenant_limit_per_minute
      value -> String.to_integer(value)
    end
  end

  defp get_user_limit do
    case System.get_env("AI_DRIFT_USER_RATE_LIMIT") do
      nil -> @user_limit_per_minute
      value -> String.to_integer(value)
    end
  end

  defp ensure_table_exists do
    if :ets.whereis(@ets_table) == :undefined do
      init()
    end
  end

  defp schedule_cleanup do
    # Schedule periodic cleanup of old entries
    Process.send_after(self(), {:cleanup, @ets_table}, 5 * 60 * 1000)
  end

  @doc """
  Cleans up rate limiter entries older than 10 minutes.
  Called periodically to prevent memory leaks.
  """
  def cleanup_old_entries do
    now = System.system_time(:millisecond)
    cutoff = now - (10 * 60 * 1000)  # 10 minutes ago

    # Delete entries older than cutoff
    :ets.select_delete(@ets_table, [
      {{:_, :_, :"$1"}, [{:<, :"$1", cutoff}], [true]}
    ])

    schedule_cleanup()
  end
end

defmodule AiDrift.Ingestion.BatchProcessor do
  @moduledoc """
  Batch event processor with transaction support and validation.

  Handles bulk event processing with:
  - Atomic transaction processing
  - Detailed validation and error reporting
  - Maximum batch size enforcement (1000 events)
  - Automatic retry logic for transient failures
  """

  require Logger
  alias AiDrift.Repo
  alias AiDrift.Core.Event
  alias Ecto.Multi

  @max_batch_size 1000
  @max_retry_attempts 3

  @doc """
  Processes a batch of events with validation and atomic persistence.

  Returns detailed results including:
  - Number of successfully processed events
  - Number of failed events
  - Detailed error information for each failed event

  ## Examples

      iex> BatchProcessor.process_batch([event1, event2, event3])
      {:ok, 3}

      iex> BatchProcessor.process_batch([invalid_event])
      {:error, {:validation_failed, [changeset]}}
  """
  def process_batch(events) when is_list(events) do
    if length(events) > @max_batch_size do
      {:error, {:batch_too_large, max: @max_batch_size, actual: length(events)}}
    else
      case validate_batch(events) do
        {:ok, valid_events} ->
          persist_batch_with_retry(valid_events)

        {:error, reason} = error ->
          Logger.error("Batch validation failed: #{inspect(reason)}")
          error
      end
    end
  end

  def process_batch(_), do: {:error, :invalid_batch_format}

  @doc """
  Processes a batch and returns detailed results.

  Useful for API responses that need to know exactly which events succeeded/failed.
  """
  def process_batch_with_details(events) when is_list(events) do
    # Check batch size first
    if length(events) > @max_batch_size do
      {:error, {:batch_too_large, max: @max_batch_size, actual: length(events)}}
    else
      results =
        events
        |> Enum.with_index()
        |> Enum.map(fn {event, index} ->
          case validate_event(event) do
            {:ok, valid_event} ->
              {index, {:ok, valid_event}}

            {:error, changeset} ->
              {index, {:error, format_validation_error(changeset)}}
          end
        end)

    {valid_events, errors} =
      Enum.split_with(results, fn {_idx, result} ->
        match?({:ok, _}, result)
      end)

    if Enum.empty?(valid_events) do
      {:error, {:all_failed, format_errors(errors)}}
    else
      events_to_persist = Enum.map(valid_events, fn {_idx, {:ok, event}} -> event end)

      case persist_batch_with_retry(events_to_persist) do
        {:ok, count} ->
          {:ok, %{
            processed: count,
            failed: length(errors),
            errors: format_errors(errors),
            event_ids: get_event_ids(events_to_persist)
          }}

        {:error, reason} ->
          {:error, {:persistence_failed, reason}}
      end
    end
    end
  end

  defp validate_batch(events) do
    results = Enum.map(events, &validate_event/1)

    case Enum.split_with(results, &match?({:ok, _}, &1)) do
      {valid_results, []} ->
        valid_events = Enum.map(valid_results, fn {:ok, event} -> event end)
        {:ok, valid_events}

      {_, errors} ->
        changesets =
          errors
          |> Enum.map(fn {:error, changeset} -> changeset end)
          |> Enum.take(10)  # Limit error reporting

        {:error, {:validation_failed, changesets}}
    end
  end

  defp validate_event(event_params) do
    changeset = Event.changeset(%Event{}, event_params)

    if changeset.valid? do
      # Apply default values and ensure required fields
      enriched =
        event_params
        |> ensure_timestamp()
        |> ensure_metadata()
        |> atomize_keys()

      {:ok, enriched}
    else
      {:error, changeset}
    end
  end

  defp persist_batch_with_retry(events, attempt \\ 1) do
    case persist_batch(events) do
      {:ok, count} ->
        {:ok, count}

      {:error, reason} when attempt < @max_retry_attempts ->
        Logger.warning("Batch persistence failed (attempt #{attempt}/#{@max_retry_attempts}): #{inspect(reason)}")
        # Exponential backoff: 100ms, 200ms, 400ms
        backoff_ms = round(100 * :math.pow(2, attempt - 1))

        receive do
        after
          backoff_ms -> :ok
        end

        persist_batch_with_retry(events, attempt + 1)

      {:error, reason} = error ->
        Logger.error("Batch persistence failed after #{@max_retry_attempts} attempts: #{inspect(reason)}")
        error
    end
  end

  defp persist_batch(events) do
    multi =
      events
      |> Enum.with_index()
      |> Enum.reduce(Multi.new(), fn {event, index}, multi ->
        Multi.insert(multi, {:event, index}, Event.changeset(%Event{}, event))
      end)

    case Repo.transaction(multi) do
      {:ok, results} ->
        count = map_size(results)
        Logger.info("Successfully persisted batch of #{count} events")
        {:ok, count}

      {:error, failed_op, changeset, _changes} ->
        Logger.error("Transaction failed at operation #{inspect(failed_op)}: #{inspect(changeset.errors)}")
        {:error, {:transaction_failed, failed_op, changeset}}
    end
  rescue
    exception ->
      Logger.error("Database error during batch persistence: #{Exception.message(exception)}")
      {:error, {:database_error, Exception.message(exception)}}
  end

  defp ensure_timestamp(%{timestamp: _} = event), do: event
  defp ensure_timestamp(event) do
    Map.put(event, :timestamp, DateTime.utc_now() |> DateTime.truncate(:microsecond))
  end

  defp ensure_metadata(%{metadata: _} = event), do: event
  defp ensure_metadata(event) do
    Map.put(event, :metadata, %{
      ingested_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
      batch_processed: true
    })
  end

  defp atomize_keys(map) when is_map(map) do
    # Safely convert string keys to atoms for known fields
    known_fields = [
      :event_type, :system_id, :tenant_id, :timestamp,
      :payload, :features, :metadata, :confidence,
      :outcome, :baseline_version
    ]

    Map.new(map, fn
      {key, value} when is_binary(key) ->
        atom_key = String.to_existing_atom(key)
        if atom_key in known_fields do
          {atom_key, value}
        else
          {key, value}
        end

      {key, value} ->
        {key, value}
    end)
  rescue
    ArgumentError ->
      # If atom doesn't exist, keep original map
      map
  end

  defp get_event_ids(events) do
    # Generate UUIDs for events that will be created
    Enum.map(events, fn _event ->
      Ecto.UUID.generate()
    end)
  end

  defp format_validation_error(%Ecto.Changeset{} = changeset) do
    errors =
      Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
        Enum.reduce(opts, msg, fn {key, value}, acc ->
          String.replace(acc, "%{#{key}}", to_string(value))
        end)
      end)

    %{
      fields: errors,
      message: format_error_message(errors)
    }
  end

  defp format_validation_error(error), do: %{message: inspect(error)}

  defp format_error_message(errors) do
    errors
    |> Enum.map(fn {field, messages} ->
      "#{field}: #{Enum.join(messages, ", ")}"
    end)
    |> Enum.join("; ")
  end

  defp format_errors(error_results) do
    Enum.map(error_results, fn {index, {:error, error}} ->
      %{
        index: index,
        error: error
      }
    end)
  end
end
