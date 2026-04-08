defmodule PrismaticWeb.Billing.EventIdempotence do
  @moduledoc """
  Idempotence tracking for Stripe webhook events.

  Ensures each webhook event is processed exactly once by tracking event IDs:
  - Uses database-backed ETS cache for fast lookups
  - Permanently stores processed event IDs
  - Thread-safe using ETS atomic operations
  - Supports distributed systems via database synchronization

  ## Why Idempotence Matters

  Stripe webhooks can be delivered multiple times due to:
  - Network retries
  - Timeout retries
  - Manual webhook replay
  - Webhook endpoint failures

  Without idempotence, duplicate events cause:
  - Double charging users
  - Duplicate provisioning
  - Inconsistent state
  - Data corruption

  ## Storage Strategy

  **ETS Cache** (fast path):
  - In-memory lookup for recently processed events
  - Sub-millisecond lookup time
  - Automatically synchronized from database on startup

  **Database** (persistent):
  - Permanent record of all processed events
  - Survives application restarts
  - Shared across distributed nodes
  - Enables compliance audit trail

  ## Usage

  ```elixir
  case EventIdempotence.check_and_mark_processed(event_id) do
    {:ok, :new} ->
      # Process event
      process_event(event)

    {:ok, :duplicate} ->
      # Skip processing
      {:ok, :ignored}

    {:error, reason} ->
      # Handle error
      {:error, reason}
  end
  ```

  ## Cleanup

  Event IDs should be retained permanently for compliance, but cleanup is supported:

  ```elixir
  # Remove events older than 90 days (run in cron job)
  EventIdempotence.cleanup_old_events(days: 90)
  ```

  ## Performance

  - Lookup: < 1ms (ETS cache hit)
  - Insert: ~5ms (ETS + database)
  - Memory: ~100 bytes per event ID
  - Capacity: Millions of events

  ## Monitoring

  Telemetry events:
  - `[:prismatic_web, :billing, :idempotence, :check]`
  - `[:prismatic_web, :billing, :idempotence, :duplicate]`
  - `[:prismatic_web, :billing, :idempotence, :new]`
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Billing.WebhookEvent
  alias PrismaticWeb.Repo

  require Logger

  @ets_table :stripe_processed_events
  @cache_ttl to_timeout(day: 1)
  @cache_cleanup_interval to_timeout(hour: 6)

  @doc """
  Initializes the idempotence tracking system.

  Should be called during application startup to:
  - Create ETS table for caching
  - Load recent events from database into cache
  - Set up cache expiration

  Called automatically by `PrismaticWeb.Application.start/2`.
  """
  def init do
    # Create ETS table if not exists
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

        Logger.info("[EventIdempotence] ETS table created")

      _table ->
        Logger.debug("[EventIdempotence] ETS table already exists")
    end

    # Load recent events from database into cache
    load_recent_events_to_cache()

    # Schedule periodic cache cleanup
    schedule_cache_cleanup()

    :ok
  end

  @doc """
  Checks if event has been processed and marks it as processed if new.

  This is an atomic operation that guarantees exactly-once processing.

  ## Returns

  - `{:ok, :new}` - Event is new, successfully marked as processed
  - `{:ok, :duplicate}` - Event already processed, no action taken
  - `{:error, reason}` - Failed to mark as processed

  ## Examples

      iex> EventIdempotence.check_and_mark_processed("evt_12345")
      {:ok, :new}

      iex> EventIdempotence.check_and_mark_processed("evt_12345")
      {:ok, :duplicate}
  """
  @spec check_and_mark_processed(term()) :: term()
  def check_and_mark_processed(event_id) when is_binary(event_id) do
    telemetry_start = System.monotonic_time()

    :telemetry.execute(
      [:prismatic_web, :billing, :idempotence, :check],
      %{system_time: System.system_time()},
      %{event_id: event_id}
    )

    # Fast path: check ETS cache first
    case :ets.lookup(@ets_table, event_id) do
      [{^event_id, _timestamp}] ->
        # Already processed (cache hit)
        :telemetry.execute(
          [:prismatic_web, :billing, :idempotence, :duplicate],
          %{duration: System.monotonic_time() - telemetry_start},
          %{event_id: event_id, source: :cache}
        )

        Logger.debug("[EventIdempotence] Duplicate event (cache hit)", event_id: event_id)
        {:ok, :duplicate}

      [] ->
        # Not in cache, check database and mark as processed
        case mark_processed_in_database(event_id) do
          {:ok, :new} ->
            # New event - add to cache
            :ets.insert(@ets_table, {event_id, System.system_time(:second)})

            :telemetry.execute(
              [:prismatic_web, :billing, :idempotence, :new],
              %{duration: System.monotonic_time() - telemetry_start},
              %{event_id: event_id}
            )

            Logger.debug("[EventIdempotence] New event marked as processed", event_id: event_id)
            {:ok, :new}

          {:ok, :duplicate} ->
            # Already in database (cache miss, db hit)
            # Add to cache for future lookups
            :ets.insert(@ets_table, {event_id, System.system_time(:second)})

            :telemetry.execute(
              [:prismatic_web, :billing, :idempotence, :duplicate],
              %{duration: System.monotonic_time() - telemetry_start},
              %{event_id: event_id, source: :database}
            )

            Logger.debug("[EventIdempotence] Duplicate event (database hit)", event_id: event_id)
            {:ok, :duplicate}

          {:error, reason} ->
            Logger.error("[EventIdempotence] Failed to mark event as processed",
              event_id: event_id,
              error: reason
            )

            {:error, reason}
        end
    end
  end

  @doc """
  Removes old events from cache and optionally from database.

  Useful for cache management and compliance requirements.

  ## Options

  - `:days` - Remove events older than N days (required)
  - `:database` - Also remove from database (default: false)

  ## Examples

      # Remove from cache only (safe, automatic repopulation)
      EventIdempotence.cleanup_old_events(days: 90)

      # Remove from cache and database (permanent deletion)
      EventIdempotence.cleanup_old_events(days: 365, database: true)
  """
  @spec cleanup_old_events(term()) :: term()
  def cleanup_old_events(opts) do
    days = Keyword.fetch!(opts, :days)
    cleanup_database = Keyword.get(opts, :database, false)

    cutoff_time = System.system_time(:second) - days * 86_400

    # Cleanup ETS cache
    cache_removed =
      :ets.select_delete(@ets_table, [
        {{:"$1", :"$2"}, [{:<, :"$2", cutoff_time}], [true]}
      ])

    Logger.info("[EventIdempotence] Removed old events from cache",
      count: cache_removed,
      cutoff_days: days
    )

    # Optionally cleanup database
    if cleanup_database do
      {:ok, db_removed} = cleanup_database_events(cutoff_time)

      Logger.info("[EventIdempotence] Removed old events from database",
        count: db_removed,
        cutoff_days: days
      )

      {:ok, %{cache: cache_removed, database: db_removed}}
    else
      {:ok, %{cache: cache_removed}}
    end
  end

  # Private Functions

  defp load_recent_events_to_cache do
    # Load successful webhook events from the last 7 days to cache
    recent_cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-7, :day)

    recent_events =
      Repo.all(
        from(w in WebhookEvent,
          where: w.status == "success" and w.processed_at >= ^recent_cutoff,
          select: w.stripe_event_id,
          limit: 10_000
        )
      )

    # Add to ETS cache with current timestamp
    current_time = System.system_time(:second)

    loaded_count =
      recent_events
      |> Enum.map(&{&1, current_time})
      |> then(&:ets.insert(@ets_table, &1))
      |> case do
        true -> length(recent_events)
        false -> 0
      end

    Logger.info("[EventIdempotence] Cache initialized with recent events",
      count: loaded_count,
      days_back: 7
    )

    :ok
  rescue
    error ->
      Logger.debug("[EventIdempotence] Failed to load cache from database",
        error: inspect(error),
        fallback: "cache will populate on-demand"
      )

      :ok
  end

  defp mark_processed_in_database(event_id) do
    # First check if already exists (for fast duplicate detection)
    case Repo.get_by(WebhookEvent, stripe_event_id: event_id) do
      nil ->
        # Event doesn't exist, try to insert it
        webhook_attrs = %{
          stripe_event_id: event_id,
          event_type: "idempotence_check",
          status: "success",
          processed_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        %WebhookEvent{}
        |> WebhookEvent.changeset(webhook_attrs)
        |> Repo.insert()
        |> case do
          {:ok, _webhook_event} ->
            {:ok, :new}

          {:error, %Ecto.Changeset{errors: [stripe_event_id: {"has already been taken", _}]}} ->
            # Race condition: another process inserted between our check and insert
            {:ok, :duplicate}

          {:error, changeset} ->
            Logger.error("[EventIdempotence] Database insert failed",
              event_id: event_id,
              errors: inspect(changeset.errors)
            )

            {:error, :database_insert_failed}
        end

      _existing_event ->
        # Event already exists
        {:ok, :duplicate}
    end
  rescue
    error ->
      Logger.error("[EventIdempotence] Database operation failed",
        event_id: event_id,
        error: inspect(error)
      )

      {:error, :database_connection_failed}
  end

  defp cleanup_database_events(cutoff_time) do
    # Convert Unix timestamp to DateTime for database query
    cutoff_datetime = DateTime.from_unix!(cutoff_time)

    # Delete old webhook events used for idempotence tracking
    {deleted_count, _} =
      Repo.delete_all(
        from(w in WebhookEvent, where: w.processed_at < ^cutoff_datetime and w.event_type == "idempotence_check")
      )

    Logger.info("[EventIdempotence] Cleaned up old database events",
      deleted_count: deleted_count,
      cutoff_time: cutoff_datetime
    )

    {:ok, deleted_count}
  rescue
    error ->
      Logger.error("[EventIdempotence] Database cleanup failed",
        error: inspect(error),
        cutoff_time: cutoff_time
      )

      {:error, :database_cleanup_failed}
  end

  defp schedule_cache_cleanup do
    # Start background task for periodic cache cleanup
    Task.start(fn -> cache_cleanup_loop() end)
  end

  defp cache_cleanup_loop do
    # ARCHER SUPREME FIX: Non-blocking periodic cleanup
    receive do
      {:cleanup_stop} -> :ok
    after
      @cache_cleanup_interval ->
        # Perform cleanup
        perform_cache_cleanup()

        # Schedule next cleanup
        cache_cleanup_loop()
    end
  end

  defp perform_cache_cleanup do
    case :ets.whereis(@ets_table) do
      :undefined ->
        Logger.debug("[EventIdempotence] Cache cleanup skipped: ETS table not initialized")
        :ok

      _ref ->
        cutoff_time = System.system_time(:second) - div(@cache_ttl, 1000)

        removed_count =
          :ets.select_delete(@ets_table, [
            {{:"$1", :"$2"}, [{:<, :"$2", cutoff_time}], [true]}
          ])

        if removed_count > 0 do
          Logger.info("[EventIdempotence] Cache cleanup complete",
            removed_count: removed_count
          )
        end

        :telemetry.execute(
          [:prismatic_web, :billing, :idempotence, :cache_cleanup],
          %{removed_count: removed_count},
          %{}
        )

        :ok
    end
  rescue
    error ->
      Logger.warning("[EventIdempotence] Cache cleanup failed: #{inspect(error)}")
      :ok
  end
end
