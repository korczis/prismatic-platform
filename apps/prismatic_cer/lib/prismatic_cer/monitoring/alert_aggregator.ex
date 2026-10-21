defmodule PrismaticCer.Monitoring.AlertAggregator do
  @moduledoc """
  Alert aggregation and deduplication system.

  Prevents alert spam by:
  - Aggregating similar alerts within a time window
  - Deduplicating identical alerts
  - Rate limiting per entity
  - Batch delivery optimization

  ## Aggregation Rules

  - Same entity + same type within 5 minutes = aggregated
  - Identical alerts within 1 hour = deduplicated
  - Maximum 10 alerts per entity per hour
  - Critical alerts bypass rate limiting

  ## Architecture

  ```
  Incoming Alert
       |
       v
  +------------------+
  | Deduplication    | --> Duplicate? Drop
  +------------------+
       |
       v
  +------------------+
  | Rate Limiter     | --> Rate exceeded? Queue or Drop
  +------------------+
       |
       v
  +------------------+
  | Aggregation      | --> Aggregate with pending alerts
  +------------------+
       |
       v
  +------------------+
  | Delivery Queue   | --> Batch delivery
  +------------------+
  ```
  """

  use GenServer

  require Logger

  alias PrismaticCer.Monitoring.WebhookDelivery
  alias PrismaticCer.Telemetry

  @type entity_id :: String.t()
  @type alert :: map()
  @type aggregation_opts :: keyword()

  # Configuration
  # 5 minutes
  @aggregation_window_ms 5 * 60 * 1_000
  # 1 hour
  @dedup_window_ms 60 * 60 * 1_000
  @rate_limit_per_hour 10
  # 30 seconds
  @flush_interval_ms 30_000
  @max_pending_alerts 100

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the AlertAggregator GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Submits an alert for processing.

  The alert will be deduplicated, rate limited, and aggregated
  before being delivered via webhook.

  ## Parameters

  - `entity_id` - Entity that triggered the alert
  - `alert` - Alert data map
  - `opts` - Options:
    - `:webhook_url` - Override default webhook URL
    - `:bypass_rate_limit` - Bypass rate limiting (default: false)
    - `:priority` - Alert priority (:critical, :high, :normal, :low)

  ## Returns

  - `:ok` - Alert queued for processing
  - `{:error, :rate_limited}` - Rate limit exceeded
  - `{:error, :duplicate}` - Duplicate alert dropped
  """
  @spec submit_alert(entity_id(), alert(), aggregation_opts()) ::
          :ok | {:error, :rate_limited | :duplicate}
  def submit_alert(entity_id, alert, opts \\ []) do
    GenServer.call(__MODULE__, {:submit_alert, entity_id, alert, opts}, 5_000)
  end

  @doc """
  Forces immediate flush of all pending alerts.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush, 30_000)
  end

  @doc """
  Gets aggregator statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Gets pending alerts for an entity.
  """
  @spec get_pending_alerts(entity_id()) :: [alert()]
  def get_pending_alerts(entity_id) do
    GenServer.call(__MODULE__, {:get_pending, entity_id}, 5_000)
  end

  @doc """
  Clears all pending alerts (for testing/admin).
  """
  @spec clear_all() :: :ok
  def clear_all do
    GenServer.call(__MODULE__, :clear_all, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    # Schedule periodic flush
    schedule_flush()

    state = %{
      # Map of entity_id => [pending_alerts]
      pending: %{},
      # Map of entity_id => %{webhook_url: url, count: n, last_alert: time}
      entity_config: %{},
      # Deduplication cache: fingerprint => timestamp
      seen_fingerprints: %{},
      # Rate limit tracking: entity_id => [timestamps]
      rate_limits: %{},
      # Statistics
      stats: %{
        alerts_submitted: 0,
        alerts_delivered: 0,
        alerts_deduplicated: 0,
        alerts_rate_limited: 0,
        alerts_aggregated: 0,
        batches_sent: 0
      }
    }

    Logger.info("AlertAggregator started")
    {:ok, state}
  end

  @impl true
  def handle_call({:submit_alert, entity_id, alert, opts}, _from, state) do
    priority = Keyword.get(opts, :priority, :normal)
    bypass_rate_limit = Keyword.get(opts, :bypass_rate_limit, false) or priority == :critical
    webhook_url = Keyword.get(opts, :webhook_url)

    # Generate fingerprint for deduplication
    fingerprint = generate_fingerprint(entity_id, alert)

    cond do
      # Check for duplicate
      duplicate?(state, fingerprint) ->
        new_state = update_stats(state, :alerts_deduplicated)
        Logger.debug("Alert deduplicated: #{entity_id}")
        {:reply, {:error, :duplicate}, new_state}

      # Check rate limit (unless bypassed)
      not bypass_rate_limit and rate_limited?(state, entity_id) ->
        new_state = update_stats(state, :alerts_rate_limited)
        Logger.debug("Alert rate limited: #{entity_id}")
        {:reply, {:error, :rate_limited}, new_state}

      true ->
        # Add to pending alerts
        new_state =
          state
          |> add_pending_alert(entity_id, alert, webhook_url)
          |> record_fingerprint(fingerprint)
          |> record_rate_limit(entity_id)
          |> update_stats(:alerts_submitted)

        # For critical alerts, flush immediately
        if priority == :critical do
          send(self(), {:flush_entity, entity_id})
        end

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:flush, _from, state) do
    new_state = flush_all_pending(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    full_stats =
      state.stats
      |> Map.put(:pending_count, count_pending(state))
      |> Map.put(:entities_with_pending, map_size(state.pending))

    {:reply, full_stats, state}
  end

  @impl true
  def handle_call({:get_pending, entity_id}, _from, state) do
    pending = Map.get(state.pending, entity_id, [])
    {:reply, pending, state}
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    new_state = %{state | pending: %{}, seen_fingerprints: %{}}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:flush, state) do
    new_state = flush_ready_alerts(state)
    schedule_flush()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:flush_entity, entity_id}, state) do
    new_state = flush_entity_alerts(state, entity_id)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_expired(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Alert Processing
  # ============================================================================

  defp add_pending_alert(state, entity_id, alert, webhook_url) do
    now = System.monotonic_time(:millisecond)

    enriched_alert =
      alert
      |> Map.put(:queued_at, now)
      |> Map.put(:entity_id, entity_id)
      |> Map.put_new(:severity, :info)

    # Get existing pending alerts
    existing = Map.get(state.pending, entity_id, [])

    # Try to aggregate with existing alert of same type
    {aggregated, updated_alerts} = try_aggregate(existing, enriched_alert)

    new_pending =
      if aggregated do
        update_in(state.pending, [Access.key(entity_id, [])], fn _ -> updated_alerts end)
      else
        # Add as new alert (limit pending alerts)
        alerts =
          if length(existing) >= @max_pending_alerts do
            # Drop oldest non-critical alert
            Enum.reject(existing, &(&1.severity != :critical))
            |> Enum.take(@max_pending_alerts - 1)
          else
            existing
          end

        Map.put(state.pending, entity_id, [enriched_alert | alerts])
      end

    # Update entity config
    new_config =
      Map.update(
        state.entity_config,
        entity_id,
        %{webhook_url: webhook_url, count: 1},
        fn config ->
          %{config | webhook_url: webhook_url || config.webhook_url, count: config.count + 1}
        end
      )

    %{state | pending: new_pending, entity_config: new_config}
  end

  defp try_aggregate(existing_alerts, new_alert) do
    now = System.monotonic_time(:millisecond)
    alert_type = Map.get(new_alert, :type)

    # Find aggregatable alert (same type within window)
    case Enum.find_index(existing_alerts, fn existing ->
           Map.get(existing, :type) == alert_type and
             now - existing.queued_at < @aggregation_window_ms
         end) do
      nil ->
        {false, existing_alerts}

      index ->
        {existing_alert, rest} = List.pop_at(existing_alerts, index)

        aggregated = %{
          existing_alert
          | aggregation_count: Map.get(existing_alert, :aggregation_count, 1) + 1,
            last_occurrence: now,
            details:
              merge_details(
                Map.get(existing_alert, :details),
                Map.get(new_alert, :details)
              )
        }

        {true, [aggregated | rest]}
    end
  end

  defp merge_details(nil, new), do: new
  defp merge_details(existing, nil), do: existing

  defp merge_details(existing, new) when is_map(existing) and is_map(new) do
    Map.merge(existing, new, fn _k, v1, v2 ->
      if is_list(v1) and is_list(v2) do
        v1 ++ v2
      else
        v2
      end
    end)
  end

  defp merge_details(_existing, new), do: new

  # ============================================================================
  # Private Functions - Deduplication
  # ============================================================================

  defp generate_fingerprint(entity_id, alert) do
    data =
      Jason.encode!(%{
        entity_id: entity_id,
        type: Map.get(alert, :type),
        source: Map.get(alert, :source),
        # Exclude timestamps from fingerprint
        details:
          Map.get(alert, :details, %{})
          |> Map.drop([:detected_at, :triggered_at])
      })

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  defp duplicate?(state, fingerprint) do
    case Map.get(state.seen_fingerprints, fingerprint) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @dedup_window_ms
    end
  end

  defp record_fingerprint(state, fingerprint) do
    now = System.monotonic_time(:millisecond)
    %{state | seen_fingerprints: Map.put(state.seen_fingerprints, fingerprint, now)}
  end

  # ============================================================================
  # Private Functions - Rate Limiting
  # ============================================================================

  defp rate_limited?(state, entity_id) do
    now = System.monotonic_time(:millisecond)
    one_hour_ago = now - 60 * 60 * 1_000

    case Map.get(state.rate_limits, entity_id) do
      nil ->
        false

      timestamps ->
        # Count alerts in the last hour
        recent_count = Enum.count(timestamps, &(&1 > one_hour_ago))
        recent_count >= @rate_limit_per_hour
    end
  end

  defp record_rate_limit(state, entity_id) do
    now = System.monotonic_time(:millisecond)
    one_hour_ago = now - 60 * 60 * 1_000

    new_limits =
      Map.update(state.rate_limits, entity_id, [now], fn timestamps ->
        # Keep only timestamps from the last hour, add new one
        [now | Enum.filter(timestamps, &(&1 > one_hour_ago))]
      end)

    %{state | rate_limits: new_limits}
  end

  # ============================================================================
  # Private Functions - Flushing
  # ============================================================================

  defp schedule_flush do
    Process.send_after(self(), :flush, @flush_interval_ms)
  end

  defp flush_all_pending(state) do
    Enum.reduce(Map.keys(state.pending), state, fn entity_id, acc ->
      flush_entity_alerts(acc, entity_id)
    end)
  end

  defp flush_ready_alerts(state) do
    now = System.monotonic_time(:millisecond)

    # Find entities with alerts older than aggregation window
    ready_entities =
      state.pending
      |> Enum.filter(fn {_entity_id, alerts} ->
        Enum.any?(alerts, fn alert ->
          now - alert.queued_at >= @aggregation_window_ms
        end)
      end)
      |> Enum.map(&elem(&1, 0))

    Enum.reduce(ready_entities, state, fn entity_id, acc ->
      flush_entity_alerts(acc, entity_id)
    end)
  end

  defp flush_entity_alerts(state, entity_id) do
    alerts = Map.get(state.pending, entity_id, [])

    if alerts != [] do
      config = Map.get(state.entity_config, entity_id, %{})
      webhook_url = Map.get(config, :webhook_url)

      if webhook_url do
        # Prepare alerts for delivery
        prepared_alerts =
          alerts
          |> Enum.map(&prepare_alert_for_delivery/1)
          |> Enum.reverse()

        # Deliver batch
        case WebhookDelivery.deliver_batch(webhook_url, prepared_alerts) do
          {:ok, delivery_id} ->
            Logger.info("Flushed #{length(alerts)} alerts for #{entity_id}: #{delivery_id}")

            # Emit telemetry
            Telemetry.emit_monitoring_check(entity_id, :alert_flush, %{
              count: length(alerts),
              delivery_id: delivery_id
            })

          {:error, reason} ->
            Logger.warning("Failed to flush alerts for #{entity_id}: #{inspect(reason)}")
        end
      else
        Logger.debug("No webhook URL configured for #{entity_id}, dropping alerts")
      end

      # Clear pending alerts and update stats
      state
      |> put_in([:pending, entity_id], [])
      |> update_stats(:alerts_delivered, length(alerts))
      |> update_stats(:batches_sent)
    else
      state
    end
  end

  defp prepare_alert_for_delivery(alert) do
    alert
    |> Map.drop([:queued_at])
    |> Map.put(:aggregation_count, Map.get(alert, :aggregation_count, 1))
  end

  # ============================================================================
  # Private Functions - Cleanup
  # ============================================================================

  defp cleanup_expired(state) do
    now = System.monotonic_time(:millisecond)

    # Clean expired fingerprints
    new_fingerprints =
      state.seen_fingerprints
      |> Enum.filter(fn {_fp, ts} -> now - ts < @dedup_window_ms end)
      |> Map.new()

    # Clean old rate limit entries
    one_hour_ago = now - 60 * 60 * 1_000

    new_rate_limits =
      state.rate_limits
      |> Enum.map(fn {entity_id, timestamps} ->
        {entity_id, Enum.filter(timestamps, &(&1 > one_hour_ago))}
      end)
      |> Enum.filter(fn {_id, ts} -> ts != [] end)
      |> Map.new()

    %{state | seen_fingerprints: new_fingerprints, rate_limits: new_rate_limits}
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp count_pending(state) do
    state.pending
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp update_stats(state, key, increment \\ 1) do
    update_in(state, [:stats, key], &((&1 || 0) + increment))
  end
end
