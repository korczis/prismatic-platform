defmodule Prismatic.VisitorIntelligence.Broadway.EventProcessor do
  @moduledoc """
  Broadway Event Processor for Visitor Intelligence Pipeline.

  Implements a high-throughput GenStage-based processor for visitor events
  with backpressure handling, batching, and 3NL integration.

  ## Architecture

  ```
  Producer → Processor (this module) → Batcher → Consumer
     ↓           ↓                        ↓          ↓
  Events    Validation              Aggregation   Storage
            Enrichment              Batching      Analytics
            3NL Analysis            Deduplication Telemetry
  ```

  ## Features

  - Concurrent event processing with configurable concurrency
  - Automatic backpressure propagation
  - Event deduplication with TTL-based cache
  - 3NL integration for real-time intent analysis
  - Comprehensive telemetry and metrics emission
  - Dead letter queue for failed events
  """

  use GenStage
  require Logger

  alias Prismatic.VisitorIntelligence.{IntentExtractor, SafeCandidate, Telemetry}

  @default_concurrency System.schedulers_online() * 2
  @dedup_ttl_seconds 60
  @batch_timeout_ms 5_000

  @type event :: %{
          event_id: String.t(),
          visitor_id: String.t(),
          workspace_id: String.t(),
          event_type: atom(),
          payload: map(),
          timestamp: DateTime.t()
        }

  @type processor_state :: %{
          name: atom(),
          concurrency: pos_integer(),
          dedup_table: atom(),
          stats: %{
            processed: non_neg_integer(),
            failed: non_neg_integer(),
            deduplicated: non_neg_integer()
          },
          config: map()
        }

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @doc """
  Starts the EventProcessor as a GenStage producer-consumer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    Logger.info("[EventProcessor] Starting visitor event processor")

    # Create deduplication ETS table
    dedup_table =
      :ets.new(:event_dedup, [
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    state = %{
      name: Keyword.get(opts, :name, __MODULE__),
      concurrency: Keyword.get(opts, :concurrency, @default_concurrency),
      dedup_table: dedup_table,
      stats: %{
        processed: 0,
        failed: 0,
        deduplicated: 0
      },
      config: %{
        enable_3nl: Keyword.get(opts, :enable_3nl, true),
        enable_dedup: Keyword.get(opts, :enable_dedup, true),
        dead_letter_enabled: Keyword.get(opts, :dead_letter_enabled, true),
        batch_size: Keyword.get(opts, :batch_size, 100)
      }
    }

    # Schedule periodic cleanup
    schedule_dedup_cleanup()

    {:producer_consumer, state}
  end

  @impl true
  def handle_events(events, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Process events in parallel
    {processed_events, new_state} = process_events_batch(events, state)

    duration = System.monotonic_time(:microsecond) - start_time

    # Emit telemetry
    Telemetry.emit_event(:events_processed, %{
      batch_size: length(events),
      processed_count: length(processed_events),
      duration_us: duration,
      events_per_second: if(duration > 0, do: length(events) / (duration / 1_000_000), else: 0)
    })

    {:noreply, processed_events, new_state}
  end

  @impl true
  def handle_info(:cleanup_dedup, state) do
    cleanup_expired_dedup(state.dedup_table)
    schedule_dedup_cleanup()
    {:noreply, [], state}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, [], state}

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, {:ok, state.stats}, [], state}
  end

  # ============================================================================
  # Event Processing Pipeline
  # ============================================================================

  @spec process_events_batch(list(event()), processor_state()) :: {list(map()), processor_state()}
  defp process_events_batch(events, state) do
    # Process each event
    results =
      events
      |> maybe_deduplicate(state)
      |> Task.async_stream(
        fn event -> process_single_event(event, state.config) end,
        max_concurrency: state.concurrency,
        timeout: @batch_timeout_ms,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {:ok, processed}} -> {:ok, processed}
        {:ok, {:error, reason}} -> {:error, reason}
        {:exit, reason} -> {:error, {:timeout, reason}}
      end)

    # Separate successful and failed events
    {successes, failures} =
      Enum.split_with(results, fn
        {:ok, _} -> true
        {:error, _} -> false
      end)

    processed_events = Enum.map(successes, fn {:ok, event} -> event end)

    # Handle failed events
    if state.config.dead_letter_enabled do
      Enum.each(failures, fn {:error, reason} ->
        handle_dead_letter(reason)
      end)
    end

    # Update stats
    new_stats = %{
      state.stats
      | processed: state.stats.processed + length(processed_events),
        failed: state.stats.failed + length(failures)
    }

    {processed_events, %{state | stats: new_stats}}
  end

  @spec process_single_event(event(), map()) :: {:ok, map()} | {:error, term()}
  defp process_single_event(event, config) do
    with {:ok, validated} <- validate_event(event),
         {:ok, safe_data} <- SafeCandidate.validate_and_enrich(validated),
         {:ok, analyzed} <- maybe_analyze_intent(safe_data, config) do
      enriched = %{
        event: event,
        validated: validated,
        safe_data: safe_data,
        intent_analysis: analyzed,
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, enriched}
    else
      {:error, reason} ->
        Logger.warning("[EventProcessor] Event processing failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec validate_event(event()) :: {:ok, map()} | {:error, term()}
  defp validate_event(event) do
    required_fields = [:event_id, :visitor_id, :workspace_id, :event_type]

    missing =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(event, field) or is_nil(Map.get(event, field))
      end)

    if Enum.empty?(missing) do
      {:ok, event}
    else
      {:error, {:missing_fields, missing}}
    end
  end

  @spec maybe_analyze_intent(map(), map()) :: {:ok, map() | nil} | {:error, term()}
  defp maybe_analyze_intent(safe_data, config) do
    if config.enable_3nl do
      # Build intent analysis input from safe data
      intent_input = %{
        visitor_id: Map.get(safe_data, :visitor_id, "unknown"),
        workspace_id: Map.get(safe_data, :workspace_id, "default"),
        current_url: Map.get(safe_data, :page_url),
        referrer: Map.get(safe_data, :referrer),
        search_query: Map.get(safe_data, :search_query),
        page_views: Map.get(safe_data, :pages_visited, []),
        session_duration: Map.get(safe_data, :time_on_page, 0),
        interaction_events: [],
        metadata: Map.get(safe_data, :metadata, %{})
      }

      case IntentExtractor.analyze_intent(intent_input) do
        {:ok, result} -> {:ok, result}
        {:error, _reason} -> {:ok, nil}
      end
    else
      {:ok, nil}
    end
  end

  # ============================================================================
  # Deduplication
  # ============================================================================

  @spec maybe_deduplicate(list(event()), processor_state()) :: list(event())
  defp maybe_deduplicate(events, state) do
    if state.config.enable_dedup do
      events
      |> Enum.filter(fn event ->
        event_key = generate_dedup_key(event)

        case :ets.lookup(state.dedup_table, event_key) do
          [] ->
            # Not seen before, add to dedup table
            expiry = System.system_time(:second) + @dedup_ttl_seconds
            :ets.insert(state.dedup_table, {event_key, expiry})
            true

          [{^event_key, _expiry}] ->
            # Already processed
            false
        end
      end)
    else
      events
    end
  end

  @spec generate_dedup_key(event()) :: String.t()
  defp generate_dedup_key(event) do
    data =
      "#{event.workspace_id}:#{event.visitor_id}:#{event.event_id}:#{event.event_type}"

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end

  @spec cleanup_expired_dedup(atom()) :: :ok
  defp cleanup_expired_dedup(table) do
    now = System.system_time(:second)

    :ets.foldl(
      fn {key, expiry}, acc ->
        if expiry < now do
          :ets.delete(table, key)
        end

        acc
      end,
      :ok,
      table
    )
  end

  @spec schedule_dedup_cleanup() :: reference()
  defp schedule_dedup_cleanup do
    Process.send_after(self(), :cleanup_dedup, :timer.minutes(1))
  end

  # ============================================================================
  # Dead Letter Queue
  # ============================================================================

  @spec handle_dead_letter(term()) :: :ok
  defp handle_dead_letter(reason) do
    Logger.error("[EventProcessor] Dead letter: #{inspect(reason)}")

    Telemetry.emit_event(:dead_letter, %{
      reason: inspect(reason),
      timestamp: DateTime.utc_now()
    })

    :ok
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns current processor statistics.
  """
  @spec get_stats(atom()) :: {:ok, map()} | {:error, term()}
  def get_stats(name \\ __MODULE__) do
    GenStage.call(name, :get_stats)
  end

  @doc """
  Synchronously processes a single event (for testing).
  """
  @spec process_event(event(), map()) :: {:ok, map()} | {:error, term()}
  def process_event(event, config \\ %{enable_3nl: true}) do
    process_single_event(event, config)
  end
end
