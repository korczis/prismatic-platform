defmodule PrismaticCer.Monitoring.Jobs.RegistryCheckJob do
  @moduledoc """
  Oban job for periodic registry change detection.

  Implements scheduled monitoring of Czech registries for each monitored entity.
  This job is the primary mechanism for continuous monitoring as required by
  Law 264/2025 Sb. section 14.

  ## Features

  - Scheduled registry polling via Oban
  - Intelligent retry with exponential backoff
  - Alert generation for detected changes
  - Telemetry and logging integration
  - Error recovery and notification

  ## Job Configuration

  - Queue: `monitoring`
  - Max attempts: 5
  - Priority: 1 (high)
  - Uniqueness: Per entity + source

  ## Usage

  ```elixir
  # Schedule a one-time check
  %{entity_id: "12345678", sources: [:ares, :isir]}
  |> RegistryCheckJob.new()
  |> Oban.insert()

  # Schedule recurring checks (via MonitoringScheduler)
  MonitoringScheduler.schedule_recurring(monitor_id, interval_minutes: 60)
  ```
  """

  use Oban.Worker,
    queue: :monitoring,
    max_attempts: 5,
    priority: 1,
    unique: [period: 300, keys: [:entity_id]]

  require Logger

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticCer.Monitoring.{RegistryPoller, AlertAggregator}
  alias PrismaticCer.Risk

  @impl Oban.Worker
  def perform(%Oban.Job{args: args, attempt: attempt}) do
    entity_id = args["entity_id"]
    sources = parse_sources(args["sources"])
    monitor_id = args["monitor_id"]

    Logger.info("Registry check job started: entity=#{entity_id}, attempt=#{attempt}")

    # Get monitor config
    config = get_monitor_config(monitor_id)

    # Perform registry polling
    case RegistryPoller.poll_all(entity_id, sources) do
      {:ok, %{state: state, changes: changes}} ->
        process_changes(entity_id, monitor_id, config, state, changes)
        {:ok, %{changes_detected: length(changes), entity_id: entity_id}}

      {:error, reason} ->
        Logger.error("Registry check failed for #{entity_id}: #{inspect(reason)}")
        handle_check_failure(entity_id, monitor_id, config, reason, attempt)
    end
  end

  # ============================================================================
  # Private Functions - Change Processing
  # ============================================================================

  defp process_changes(entity_id, monitor_id, config, state, changes) do
    if length(changes) > 0 do
      Logger.info("Detected #{length(changes)} changes for #{entity_id}")

      # Filter changes by severity threshold
      threshold = Map.get(config, :alert_threshold, :medium)
      significant_changes = filter_by_threshold(changes, threshold)

      if length(significant_changes) > 0 do
        # Create alerts for significant changes
        create_alerts(entity_id, monitor_id, config, significant_changes)

        # Check if any change requires immediate risk re-assessment
        if requires_risk_reassessment?(significant_changes) do
          trigger_risk_reassessment(entity_id, significant_changes)
        end
      end

      # Update monitoring state
      update_monitor_state(monitor_id, %{
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        changes_detected: length(changes),
        current_state: summarize_state(state)
      })

      # Emit telemetry
      Telemetry.emit_monitoring_check(entity_id, :all, %{
        changes: length(changes),
        significant_changes: length(significant_changes),
        status: :success
      })
    else
      # No changes - just update check timestamp
      update_monitor_state(monitor_id, %{
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        changes_detected: 0
      })
    end
  end

  defp filter_by_threshold(changes, threshold) do
    threshold_score = severity_to_score(threshold)

    Enum.filter(changes, fn change ->
      severity_to_score(change.severity) >= threshold_score
    end)
  end

  defp severity_to_score(:critical), do: 1.0
  defp severity_to_score(:warning), do: 0.5
  defp severity_to_score(:info), do: 0.0
  defp severity_to_score(:minimal), do: 0.0
  defp severity_to_score(:low), do: 0.2
  defp severity_to_score(:medium), do: 0.5
  defp severity_to_score(:high), do: 0.8
  defp severity_to_score(_), do: 0.0

  defp create_alerts(entity_id, _monitor_id, config, changes) do
    webhook_url = Map.get(config, :webhook_url)

    Enum.each(changes, fn change ->
      alert = %{
        id: generate_alert_id(),
        entity_id: entity_id,
        type: change.type,
        source: change.source,
        severity: change.severity,
        details: change,
        triggered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Submit to alert aggregator
      if webhook_url do
        AlertAggregator.submit_alert(entity_id, alert,
          webhook_url: webhook_url,
          priority: if(change.severity == :critical, do: :critical, else: :normal)
        )
      end

      # Emit alert telemetry
      Telemetry.emit_monitoring_alert(entity_id, change.type, change)

      # For critical alerts, also trigger risk alert
      if change.severity == :critical do
        Risk.trigger_alert(entity_id, :critical, change)
      end

      Logger.info("Alert created: #{alert.id} for #{entity_id} (#{change.type})")
    end)
  end

  defp requires_risk_reassessment?(changes) do
    critical_types = [
      :status_change,
      :new_insolvency_proceeding,
      :active_proceedings_increased,
      :critical_facts_change
    ]

    Enum.any?(changes, fn change ->
      change.severity == :critical or change.type in critical_types
    end)
  end

  defp trigger_risk_reassessment(entity_id, changes) do
    Logger.info("Triggering risk re-assessment for #{entity_id} due to critical changes")

    # Schedule immediate risk assessment job
    %{entity_id: entity_id, reason: :registry_change, changes: length(changes)}
    |> PrismaticCer.Monitoring.Jobs.RiskAssessmentJob.new(priority: 0)
    |> Oban.insert()
  end

  # ============================================================================
  # Private Functions - Error Handling
  # ============================================================================

  defp handle_check_failure(entity_id, monitor_id, config, reason, attempt) do
    # Update monitor state with error
    update_monitor_state(monitor_id, %{
      last_error: DateTime.utc_now() |> DateTime.truncate(:second),
      error_reason: inspect(reason),
      consecutive_failures: (get_consecutive_failures(monitor_id) || 0) + 1
    })

    # Check if we should alert about monitoring failure
    if attempt >= 3 do
      webhook_url = Map.get(config, :webhook_url)

      if webhook_url do
        failure_alert = %{
          type: :monitoring_failure,
          entity_id: entity_id,
          severity: :warning,
          details: %{
            reason: inspect(reason),
            attempts: attempt,
            last_successful_check: get_last_successful_check(monitor_id)
          }
        }

        AlertAggregator.submit_alert(entity_id, failure_alert,
          webhook_url: webhook_url,
          priority: :high
        )
      end
    end

    # Return error for Oban retry
    {:error, reason}
  end

  # ============================================================================
  # Private Functions - State Management
  # ============================================================================

  defp get_monitor_config(nil), do: %{}

  defp get_monitor_config(monitor_id) do
    case Cache.get(:cer_monitoring, "config:#{monitor_id}") do
      {:ok, config} -> config
      :miss -> %{}
    end
  end

  defp update_monitor_state(nil, _updates), do: :ok

  defp update_monitor_state(monitor_id, updates) do
    current_state =
      case Cache.get(:cer_monitoring, "state:#{monitor_id}") do
        {:ok, state} -> state
        :miss -> %{}
      end

    new_state = Map.merge(current_state, updates)
    Cache.put(:cer_monitoring, "state:#{monitor_id}", new_state, ttl: :infinity)
  end

  defp get_consecutive_failures(nil), do: 0

  defp get_consecutive_failures(monitor_id) do
    case Cache.get(:cer_monitoring, "state:#{monitor_id}") do
      {:ok, state} -> Map.get(state, :consecutive_failures, 0)
      :miss -> 0
    end
  end

  defp get_last_successful_check(nil), do: nil

  defp get_last_successful_check(monitor_id) do
    case Cache.get(:cer_monitoring, "state:#{monitor_id}") do
      {:ok, state} -> Map.get(state, :last_check)
      :miss -> nil
    end
  end

  defp summarize_state(state) do
    %{
      ares: summarize_source_state(Map.get(state, :ares, %{})),
      isir: summarize_source_state(Map.get(state, :isir, %{})),
      commercial_register: summarize_source_state(Map.get(state, :commercial_register, %{}))
    }
  end

  defp summarize_source_state(source_state) when map_size(source_state) == 0, do: :unavailable

  defp summarize_source_state(source_state) do
    %{
      status: Map.get(source_state, :status, :unknown),
      polled_at: Map.get(source_state, :polled_at)
    }
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp parse_sources(nil), do: [:ares, :isir, :commercial_register]
  defp parse_sources(sources) when is_list(sources), do: Enum.map(sources, &String.to_existing_atom/1)
  defp parse_sources(_), do: [:ares, :isir, :commercial_register]

  defp generate_alert_id do
    "ALT-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}-#{:rand.uniform(999_999)}"
  end
end
