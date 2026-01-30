defmodule Sparkline.Perimeter.Monitoring.Jobs.ConfigSyncJob do
  @moduledoc """
  Oban job for synchronizing monitoring configurations and maintaining schedules.

  This job:
  - Syncs monitoring configurations from external sources
  - Updates monitoring schedules based on config changes
  - Validates and applies monitoring policies
  - Manages multi-tenant monitoring configurations
  """

  use Oban.Worker,
    queue: :maintenance,
    priority: 3,
    max_attempts: 3,
    tags: ["config", "sync", "monitoring"]

  require Logger

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor
  alias Sparkline.Perimeter.Monitoring.Jobs.PerimeterScanJob

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    action = Map.get(args, "action", "sync_all")

    Logger.info("Executing config sync job: #{action}")

    case action do
      "sync_all" -> sync_all_configurations()
      "sync_perimeter" -> sync_perimeter_config(args)
      "validate_configs" -> validate_all_configs()
      "update_schedules" -> update_monitoring_schedules()
      "cleanup_stale" -> cleanup_stale_monitors()
      _ -> {:error, :unknown_action}
    end
  end

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(5)

  # Private Functions - Configuration Sync

  defp sync_all_configurations do
    with {:ok, configs} <- fetch_all_configurations(),
         {:ok, validated} <- validate_configurations(configs),
         {:ok, _} <- apply_configurations(validated) do
      Logger.info("Successfully synced #{length(validated)} configurations")

      # Schedule next sync
      schedule_next_sync()

      :ok
    else
      {:error, reason} = error ->
        Logger.error("Configuration sync failed: #{inspect(reason)}")
        error
    end
  end

  defp sync_perimeter_config(%{"perimeter_id" => perimeter_id} = _args) do
    with {:ok, config} <- fetch_perimeter_configuration(perimeter_id),
         {:ok, validated} <- validate_configuration(config),
         {:ok, _} <- apply_perimeter_configuration(perimeter_id, validated) do
      Logger.info("Successfully synced configuration for perimeter: #{perimeter_id}")
      :ok
    end
  end

  defp validate_all_configs do
    Logger.info("Validating all monitoring configurations")

    case get_all_monitor_configs() do
      {:ok, configs} ->
        results = Enum.map(configs, &validate_monitor_config/1)

        invalid =
          Enum.filter(results, fn
            {:error, _} -> true
            _ -> false
          end)

        if length(invalid) > 0 do
          Logger.error("Found #{length(invalid)} invalid configurations")
          notify_invalid_configs(invalid)
        end

        {:ok, %{total: length(configs), invalid: length(invalid)}}

      error ->
        error
    end
  end

  defp update_monitoring_schedules do
    Logger.info("Updating monitoring schedules")

    with {:ok, monitors} <- get_active_monitors(),
         {:ok, schedules} <- calculate_optimal_schedules(monitors),
         {:ok, _} <- apply_schedule_updates(schedules) do
      Logger.info("Updated schedules for #{length(monitors)} monitors")
      :ok
    end
  end

  defp cleanup_stale_monitors do
    Logger.info("Cleaning up stale monitors")

    with {:ok, stale} <- identify_stale_monitors(),
         {:ok, _} <- remove_stale_monitors(stale) do
      if length(stale) > 0 do
        Logger.info("Cleaned up #{length(stale)} stale monitors")
      end

      :ok
    end
  end

  # Private Functions - Configuration Fetching

  defp fetch_all_configurations do
    # In production, fetch from database or configuration service
    configs = [
      %{
        perimeter_id: "prod-main",
        name: "Production Main Perimeter",
        enabled: true,
        # 5 minutes
        scan_interval: 300,
        alert_thresholds: %{
          critical: %{new_vulnerabilities: 1},
          high: %{new_vulnerabilities: 3}
        },
        notification_channels: [
          %{
            type: :webhook,
            url: "https://hooks.example.com/alerts",
            severities: [:critical, :high]
          }
        ]
      },
      %{
        perimeter_id: "staging",
        name: "Staging Environment",
        enabled: true,
        # 15 minutes
        scan_interval: 900,
        alert_thresholds: %{
          high: %{new_vulnerabilities: 5}
        },
        notification_channels: []
      }
    ]

    {:ok, configs}
  end

  defp fetch_perimeter_configuration(perimeter_id) do
    # In production, fetch from database
    config = %{
      perimeter_id: perimeter_id,
      name: "Perimeter #{perimeter_id}",
      enabled: true,
      scan_interval: 600,
      alert_thresholds: default_alert_thresholds(),
      notification_channels: []
    }

    {:ok, config}
  end

  defp get_all_monitor_configs do
    # In production, query from database
    {:ok, []}
  end

  defp get_active_monitors do
    # Get list of active monitors from ContinuousMonitor
    _stats = ContinuousMonitor.get_stats()

    # In production, would query actual monitor states
    monitors = [
      %{
        perimeter_id: "prod-main",
        config: %{scan_interval: 300},
        last_scan: DateTime.utc_now(),
        status: :active
      }
    ]

    {:ok, monitors}
  end

  # Private Functions - Validation

  defp validate_configurations(configs) do
    validated =
      configs
      |> Enum.map(&validate_configuration/1)
      |> Enum.filter(fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, config} -> config end)

    {:ok, validated}
  end

  defp validate_configuration(config) do
    with :ok <- validate_required_fields(config),
         :ok <- validate_scan_interval(config),
         :ok <- validate_alert_thresholds(config),
         :ok <- validate_notification_channels(config) do
      {:ok, config}
    else
      {:error, reason} ->
        Logger.warning("Invalid configuration for #{config[:perimeter_id]}: #{inspect(reason)}")
        {:error, {config[:perimeter_id], reason}}
    end
  end

  defp validate_monitor_config({perimeter_id, config}) do
    validate_configuration(Map.put(config, :perimeter_id, perimeter_id))
  end

  defp validate_required_fields(config) do
    required = [:perimeter_id, :enabled, :scan_interval]

    missing =
      Enum.filter(required, fn field ->
        not Map.has_key?(config, field)
      end)

    if length(missing) > 0 do
      {:error, {:missing_fields, missing}}
    else
      :ok
    end
  end

  defp validate_scan_interval(%{scan_interval: interval}) when is_integer(interval) do
    cond do
      interval < 60 -> {:error, :scan_interval_too_short}
      interval > 86400 -> {:error, :scan_interval_too_long}
      true -> :ok
    end
  end

  defp validate_scan_interval(_), do: {:error, :invalid_scan_interval}

  defp validate_alert_thresholds(%{alert_thresholds: thresholds}) when is_map(thresholds) do
    :ok
  end

  defp validate_alert_thresholds(%{alert_thresholds: _}), do: {:error, :invalid_alert_thresholds}
  defp validate_alert_thresholds(_), do: :ok

  defp validate_notification_channels(%{notification_channels: channels})
       when is_list(channels) do
    invalid =
      Enum.filter(channels, fn channel ->
        not valid_channel?(channel)
      end)

    if length(invalid) > 0 do
      {:error, {:invalid_channels, invalid}}
    else
      :ok
    end
  end

  defp validate_notification_channels(_), do: :ok

  defp valid_channel?(%{type: type, url: url}) when type == :webhook do
    String.starts_with?(url, "http")
  end

  defp valid_channel?(%{type: type}) when type in [:email, :slack, :sms] do
    true
  end

  defp valid_channel?(_), do: false

  # Private Functions - Configuration Application

  defp apply_configurations(configs) do
    results =
      Enum.map(configs, fn config ->
        apply_single_configuration(config)
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))

    Logger.info("Applied #{successful}/#{length(configs)} configurations")

    {:ok, results}
  end

  defp apply_single_configuration(config) do
    perimeter_id = config.perimeter_id

    if config.enabled do
      # Start or update monitoring
      case ContinuousMonitor.get_status(perimeter_id) do
        {:error, :not_found} ->
          # Start new monitor
          ContinuousMonitor.start_monitoring(perimeter_id, config)
          schedule_initial_scan(perimeter_id, config)

        {:ok, _current} ->
          # Update existing monitor
          ContinuousMonitor.update_config(perimeter_id, config)
          update_scan_schedule(perimeter_id, config)
      end
    else
      # Stop monitoring if disabled
      ContinuousMonitor.stop_monitoring(perimeter_id)
      cancel_scheduled_scans(perimeter_id)
    end
  end

  defp apply_perimeter_configuration(perimeter_id, config) do
    apply_single_configuration(Map.put(config, :perimeter_id, perimeter_id))
  end

  # Private Functions - Schedule Management

  defp calculate_optimal_schedules(monitors) do
    # Distribute scans to avoid resource spikes
    total_monitors = length(monitors)

    schedules =
      monitors
      |> Enum.with_index()
      |> Enum.map(fn {monitor, index} ->
        interval = monitor.config.scan_interval
        offset = div(interval * index, max(total_monitors, 1))

        %{
          perimeter_id: monitor.perimeter_id,
          interval: interval,
          offset: offset,
          next_scan: calculate_next_scan_time(interval, offset)
        }
      end)

    {:ok, schedules}
  end

  defp apply_schedule_updates(schedules) do
    Enum.each(schedules, fn schedule ->
      update_scan_schedule(schedule.perimeter_id, schedule)
    end)

    {:ok, schedules}
  end

  defp schedule_initial_scan(perimeter_id, config) do
    %{
      perimeter_id: perimeter_id,
      scan_type: "full",
      recurring: true,
      interval_minutes: div(config.scan_interval, 60)
    }
    # Start in 10 seconds
    |> PerimeterScanJob.new(schedule_in: 10)
    |> Oban.insert()

    Logger.info("Scheduled initial scan for perimeter: #{perimeter_id}")
  end

  defp update_scan_schedule(perimeter_id, config) when is_map(config) do
    # Cancel existing scheduled jobs
    cancel_scheduled_scans(perimeter_id)

    # Schedule new scan with updated interval
    interval_minutes = div(Map.get(config, :scan_interval, 300), 60)

    %{
      perimeter_id: perimeter_id,
      scan_type: "scheduled",
      recurring: true,
      interval_minutes: interval_minutes
    }
    |> PerimeterScanJob.new(schedule_in: {5, :seconds})
    |> Oban.insert()

    Logger.debug("Updated scan schedule for #{perimeter_id}: every #{interval_minutes} minutes")
  end

  defp cancel_scheduled_scans(perimeter_id) do
    # In production, would cancel Oban jobs
    Logger.debug("Cancelling scheduled scans for: #{perimeter_id}")
    :ok
  end

  defp calculate_next_scan_time(_interval, offset) do
    DateTime.add(DateTime.utc_now(), offset, :second)
  end

  # Private Functions - Stale Monitor Cleanup

  defp identify_stale_monitors do
    # Monitors that haven't reported in over 24 hours
    _cutoff = DateTime.add(DateTime.utc_now(), -86400, :second)

    # In production, query from database
    stale = []

    {:ok, stale}
  end

  defp remove_stale_monitors(monitors) do
    Enum.each(monitors, fn monitor ->
      Logger.warning("Removing stale monitor: #{monitor.perimeter_id}")
      ContinuousMonitor.stop_monitoring(monitor.perimeter_id)
      cancel_scheduled_scans(monitor.perimeter_id)
    end)

    {:ok, monitors}
  end

  # Private Functions - Notifications

  defp notify_invalid_configs(invalid_configs) do
    Logger.error("Invalid configurations detected: #{inspect(invalid_configs)}")

    # In production, send notifications to admins
    :ok
  end

  # Private Functions - Scheduling

  defp schedule_next_sync do
    # Schedule next config sync in 1 hour
    %{action: "sync_all"}
    |> __MODULE__.new(schedule_in: {1, :hour})
    |> Oban.insert()

    Logger.debug("Scheduled next config sync in 1 hour")
  end

  # Private Functions - Defaults

  defp default_alert_thresholds do
    %{
      critical: %{
        new_vulnerabilities: 1,
        exposure_increase: 30,
        high_risk_ports: 1
      },
      high: %{
        new_vulnerabilities: 3,
        exposure_increase: 20,
        new_ports: 10
      },
      medium: %{
        new_vulnerabilities: 5,
        exposure_increase: 10,
        new_assets: 20
      }
    }
  end
end
