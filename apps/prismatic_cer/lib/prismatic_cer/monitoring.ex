defmodule PrismaticCer.Monitoring do
  @moduledoc """
  Continuous monitoring module for CER compliance.

  Implements real-time monitoring as required by Law 264/2025 Sb. section 14:
  - ISIR (insolvency register) change detection
  - Commercial register change detection
  - Court case filing monitoring
  - Execution proceeding monitoring
  - Media mention monitoring

  ## Monitoring Architecture

  ```
  Entity Registration
         |
         v
  +------------------+
  | MonitorRegistry  |  <- Registry of monitored entities
  +------------------+
         |
         v
  +------------------+
  | Monitor.Worker   |  <- Per-entity GenServer
  +------------------+
         |
    +----|----+
    |         |
    v         v
  Scheduler   Checker
    |           |
    v           v
  Oban Jobs   Direct API calls
  ```

  ## Alert Thresholds

  Alerts are triggered when:
  - New insolvency proceeding filed
  - Company status changes (active -> inactive)
  - New court case filed
  - New execution proceeding
  - Risk level increases above threshold

  ## Example

      # Start monitoring
      {:ok, monitor_id} = Monitoring.start("12345678",
        alert_threshold: :medium,
        check_interval: 60,
        webhook_url: "https://example.com/webhooks/cer"
      )

      # Check status
      {:ok, status} = Monitoring.get_status(monitor_id)

      # Stop monitoring
      :ok = Monitoring.stop(monitor_id)
  """

  require Logger

  alias PrismaticCer.{Cache, Risk}

  @type entity_id :: String.t()
  @type monitor_id :: String.t()

  @type monitor_config :: %{
          entity_id: entity_id(),
          alert_threshold: Risk.level(),
          check_interval: pos_integer(),
          webhook_url: String.t() | nil,
          sources: [atom()],
          created_at: DateTime.t()
        }

  @type monitor_status :: %{
          monitor_id: monitor_id(),
          entity_id: entity_id(),
          status: :active | :paused | :stopped,
          last_check: DateTime.t() | nil,
          next_check: DateTime.t() | nil,
          alerts_count: non_neg_integer(),
          recent_alerts: [map()]
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts continuous monitoring for an entity.

  ## Options

  - `:alert_threshold` - Risk level to trigger alerts (default: `:medium`)
  - `:check_interval` - Check frequency in minutes (default: 60)
  - `:webhook_url` - URL for alert notifications (optional)
  - `:sources` - Sources to monitor (default: all)

  ## Returns

  - `{:ok, monitor_id}` - Unique monitor identifier
  - `{:error, reason}` - Error with reason
  """
  @spec start(entity_id(), keyword()) :: {:ok, monitor_id()} | {:error, term()}
  def start(entity_id, opts \\ []) do
    monitor_id = generate_monitor_id()

    config = %{
      entity_id: entity_id,
      alert_threshold: Keyword.get(opts, :alert_threshold, :medium),
      check_interval: Keyword.get(opts, :check_interval, 60),
      webhook_url: Keyword.get(opts, :webhook_url),
      sources: Keyword.get(opts, :sources, [:isir, :commercial_register, :court_cases, :executors]),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store config in cache
    Cache.put(:cer_monitoring, "config:#{monitor_id}", config, ttl: :infinity)

    # Store entity -> monitor mapping
    Cache.put(:cer_monitoring, "entity:#{entity_id}", monitor_id, ttl: :infinity)

    # Start monitor worker
    case PrismaticCer.Monitoring.Supervisor.start_monitor(monitor_id, config) do
      {:ok, _pid} ->
        Logger.info("Started monitoring for entity #{entity_id}: monitor_id=#{monitor_id}")
        {:ok, monitor_id}

      {:error, reason} ->
        Logger.error("Failed to start monitoring for #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Stops monitoring for an entity.
  """
  @spec stop(monitor_id()) :: :ok | {:error, term()}
  def stop(monitor_id) do
    case PrismaticCer.Monitoring.Supervisor.stop_monitor(monitor_id) do
      :ok ->
        # Clean up cache
        case Cache.get(:cer_monitoring, "config:#{monitor_id}") do
          {:ok, config} ->
            Cache.delete(:cer_monitoring, "entity:#{config.entity_id}")

          :miss ->
            :ok
        end

        Cache.delete(:cer_monitoring, "config:#{monitor_id}")
        Logger.info("Stopped monitoring: monitor_id=#{monitor_id}")
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets monitoring status and recent alerts.
  """
  @spec get_status(monitor_id()) :: {:ok, monitor_status()} | {:error, term()}
  def get_status(monitor_id) do
    case Cache.get(:cer_monitoring, "config:#{monitor_id}") do
      {:ok, config} ->
        state = get_worker_state(monitor_id)

        status = %{
          monitor_id: monitor_id,
          entity_id: config.entity_id,
          status: Map.get(state, :status, :active),
          last_check: Map.get(state, :last_check),
          next_check: calculate_next_check(Map.get(state, :last_check), config.check_interval),
          alerts_count: Map.get(state, :alerts_count, 0),
          recent_alerts: Map.get(state, :recent_alerts, [])
        }

        {:ok, status}

      :miss ->
        {:error, :monitor_not_found}
    end
  end

  @doc """
  Pauses monitoring temporarily.
  """
  @spec pause(monitor_id()) :: :ok | {:error, term()}
  def pause(monitor_id) do
    case get_worker_pid(monitor_id) do
      {:ok, pid} ->
        GenServer.cast(pid, :pause)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Resumes paused monitoring.
  """
  @spec resume(monitor_id()) :: :ok | {:error, term()}
  def resume(monitor_id) do
    case get_worker_pid(monitor_id) do
      {:ok, pid} ->
        GenServer.cast(pid, :resume)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Triggers an immediate check for a monitored entity.
  """
  @spec check_now(monitor_id()) :: {:ok, map()} | {:error, term()}
  def check_now(monitor_id) do
    case get_worker_pid(monitor_id) do
      {:ok, pid} ->
        GenServer.call(pid, :check_now, 60_000)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all active monitors.
  """
  @spec list_monitors() :: {:ok, [monitor_status()]}
  def list_monitors do
    monitor_ids = PrismaticCer.Monitoring.Supervisor.list_monitors()

    monitors =
      monitor_ids
      |> Enum.map(fn monitor_id ->
        case get_status(monitor_id) do
          {:ok, status} -> status
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, monitors}
  end

  @doc """
  Gets the health status of the monitoring system.

  Returns comprehensive health information about all monitoring components:
  - Registry connectivity (ARES, ISIR, Commercial Register)
  - Worker process health
  - Alert delivery status
  - Cache availability
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    try do
      report = PrismaticCer.Monitoring.Health.get_health_report()
      {:ok, report}
    rescue
      e ->
        {:error, {:health_check_failed, e}}
    end
  end

  @doc """
  Forces an immediate health check of all monitoring components.
  """
  @spec check_health_now() :: {:ok, map()}
  def check_health_now do
    try do
      report = PrismaticCer.Monitoring.Health.check_now()
      {:ok, report}
    rescue
      e ->
        {:error, {:health_check_failed, e}}
    end
  end

  @doc """
  Gets statistics from the alert aggregator.

  Returns:
  - Total alerts submitted
  - Alerts delivered
  - Alerts deduplicated
  - Alerts rate limited
  - Pending alert count
  """
  @spec alert_stats() :: map()
  def alert_stats do
    try do
      PrismaticCer.Monitoring.AlertAggregator.stats()
    rescue
      _ ->
        %{error: :aggregator_unavailable}
    end
  end

  @doc """
  Flushes all pending alerts immediately.

  Use this for testing or when shutting down gracefully.
  """
  @spec flush_alerts() :: :ok
  def flush_alerts do
    try do
      PrismaticCer.Monitoring.AlertAggregator.flush()
    rescue
      _ ->
        :ok
    end
  end

  @doc """
  Lists all failed webhook deliveries in the dead letter queue.

  These deliveries can be retried using `retry_failed_delivery/1`.
  """
  @spec list_failed_deliveries() :: [map()]
  def list_failed_deliveries do
    PrismaticCer.Monitoring.WebhookDelivery.list_dead_letters()
  end

  @doc """
  Retries a failed webhook delivery from the dead letter queue.
  """
  @spec retry_failed_delivery(String.t()) :: {:ok, String.t()} | {:error, term()}
  def retry_failed_delivery(delivery_id) do
    PrismaticCer.Monitoring.WebhookDelivery.retry_dead_letter(delivery_id)
  end

  @doc """
  Gets the delivery status of a webhook notification.
  """
  @spec get_delivery_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_delivery_status(delivery_id) do
    PrismaticCer.Monitoring.WebhookDelivery.get_delivery_status(delivery_id)
  end

  @doc """
  Polls registries directly for an entity without using the monitoring worker.

  Useful for one-off checks or testing.

  ## Options

  - `:sources` - List of sources to poll (default: all)
  - `:timeout` - Timeout per source in ms (default: 15000)
  """
  @spec poll_registries(entity_id(), keyword()) :: {:ok, map()} | {:error, term()}
  def poll_registries(entity_id, opts \\ []) do
    sources = Keyword.get(opts, :sources, [:ares, :isir, :commercial_register])
    PrismaticCer.Monitoring.RegistryPoller.poll_all(entity_id, sources, opts)
  end

  @doc """
  Clears the cached registry state for an entity.

  This forces a fresh poll on the next check.
  """
  @spec clear_registry_cache(entity_id()) :: :ok
  def clear_registry_cache(entity_id) do
    PrismaticCer.Monitoring.RegistryPoller.clear_cached_state(entity_id)
  end

  @doc """
  Gets monitor ID for an entity if it exists.
  """
  @spec get_monitor_for_entity(entity_id()) :: {:ok, monitor_id()} | :not_found
  def get_monitor_for_entity(entity_id) do
    case Cache.get(:cer_monitoring, "entity:#{entity_id}") do
      {:ok, monitor_id} -> {:ok, monitor_id}
      :miss -> :not_found
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp generate_monitor_id do
    "MON-#{:rand.uniform(999_999_999) |> Integer.to_string() |> String.pad_leading(9, "0")}"
  end

  defp get_worker_pid(monitor_id) do
    case Registry.lookup(PrismaticCer.MonitorRegistry, monitor_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :worker_not_found}
    end
  end

  defp get_worker_state(monitor_id) do
    case get_worker_pid(monitor_id) do
      {:ok, pid} ->
        try do
          GenServer.call(pid, :get_state, 5_000)
        catch
          :exit, _ -> %{}
        end

      {:error, _} ->
        %{}
    end
  end

  defp calculate_next_check(nil, interval_minutes) do
    DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), interval_minutes * 60, :second)
  end

  defp calculate_next_check(last_check, interval_minutes) do
    DateTime.add(last_check, interval_minutes * 60, :second)
  end
end
