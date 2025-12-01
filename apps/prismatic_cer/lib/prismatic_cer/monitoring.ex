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
    # In production, this would iterate over the registry
    # For now, return empty list
    {:ok, []}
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
