defmodule PrismaticCer.Monitoring.Worker do
  @moduledoc """
  Individual entity monitoring worker.

  A GenServer that periodically checks registry sources for changes
  related to a specific entity and triggers alerts when needed.

  ## Architecture

  This worker integrates with:
  - `RegistryPoller` - Direct registry polling with retry logic
  - `AlertAggregator` - Alert deduplication and batch delivery
  - `WebhookDelivery` - Reliable webhook notifications
  - `Health` - Circuit breaker and health monitoring

  ## State

  - `monitor_id` - Unique monitor identifier
  - `config` - Monitoring configuration
  - `status` - Current status (:active, :paused)
  - `last_check` - Timestamp of last check
  - `last_state` - Previous check results (for change detection)
  - `alerts` - Recent alerts triggered
  - `consecutive_failures` - Failure count for health tracking
  """

  use GenServer

  require Logger

  alias PrismaticCer.{Telemetry, Risk, Vetting}
  alias PrismaticCer.Monitoring.{RegistryPoller, AlertAggregator, Health}

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts a monitoring worker.
  """
  def start_link({monitor_id, config}) do
    GenServer.start_link(__MODULE__, {monitor_id, config}, name: via_tuple(monitor_id))
  end

  defp via_tuple(monitor_id) do
    {:via, Registry, {PrismaticCer.MonitorRegistry, monitor_id}}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init({monitor_id, config}) do
    state = %{
      monitor_id: monitor_id,
      config: config,
      status: :active,
      last_check: nil,
      last_state: %{},
      alerts: [],
      alerts_count: 0,
      consecutive_failures: 0,
      use_registry_poller: true  # Use enhanced registry poller
    }

    # Schedule first check
    schedule_check(config.check_interval)

    Logger.info("Monitor worker started for entity: #{config.entity_id}")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply,
     %{
       status: state.status,
       last_check: state.last_check,
       alerts_count: state.alerts_count,
       recent_alerts: Enum.take(state.alerts, 10)
     }, state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    case perform_check(state) do
      {:ok, new_state, result} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast(:pause, state) do
    Logger.info("Pausing monitor: #{state.monitor_id}")
    {:noreply, %{state | status: :paused}}
  end

  @impl true
  def handle_cast(:resume, state) do
    Logger.info("Resuming monitor: #{state.monitor_id}")
    schedule_check(state.config.check_interval)
    {:noreply, %{state | status: :active}}
  end

  @impl true
  def handle_info(:perform_check, %{status: :paused} = state) do
    {:noreply, state}
  end

  @impl true
  def handle_info(:perform_check, state) do
    case perform_check(state) do
      {:ok, new_state, _result} ->
        schedule_check(state.config.check_interval)
        {:noreply, new_state}

      {:error, _reason} ->
        # Retry sooner on error
        schedule_check(5)
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp schedule_check(interval_minutes) do
    Process.send_after(self(), :perform_check, interval_minutes * 60 * 1000)
  end

  defp perform_check(state) do
    entity_id = state.config.entity_id
    Logger.debug("Performing monitoring check for entity: #{entity_id}")

    # Use enhanced registry poller if available
    result =
      if state.use_registry_poller do
        perform_enhanced_check(state)
      else
        perform_legacy_check(state)
      end

    case result do
      {:ok, new_state, check_result} ->
        # Report success to health monitor
        Health.report_success(:workers)
        {:ok, %{new_state | consecutive_failures: 0}, check_result}

      {:error, reason} ->
        # Report failure to health monitor
        Health.report_failure(:workers, reason)
        {:error, reason}
    end
  end

  defp perform_enhanced_check(state) do
    entity_id = state.config.entity_id
    sources = state.config.sources || [:ares, :isir, :commercial_register]

    case RegistryPoller.poll_all(entity_id, sources) do
      {:ok, %{state: registry_state, changes: changes}} ->
        # Process changes through alert aggregator
        {alerts, new_state} = process_registry_changes(changes, state, registry_state)

        result = %{
          entity_id: entity_id,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second),
          changes_detected: length(changes),
          alerts_triggered: length(alerts),
          current_state: summarize_registry_state(registry_state)
        }

        {:ok, new_state, result}

      {:error, reason} ->
        Logger.error("Registry polling failed for #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp perform_legacy_check(state) do
    entity_id = state.config.entity_id

    # Get current state from registries (legacy method via Vetting)
    case fetch_current_state(entity_id, state.config.sources) do
      {:ok, current_state} ->
        # Detect changes
        changes = detect_changes(state.last_state, current_state)

        # Emit telemetry
        Telemetry.emit_monitoring_check(entity_id, :all, %{changes: length(changes)})

        # Process alerts if needed
        {alerts, new_state} = process_changes(changes, state, current_state)

        # Send webhook notifications if configured
        if length(alerts) > 0 and state.config.webhook_url do
          send_webhook_notifications(state.config.webhook_url, alerts)
        end

        result = %{
          entity_id: entity_id,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second),
          changes_detected: length(changes),
          alerts_triggered: length(alerts),
          current_state: summarize_state(current_state)
        }

        {:ok, new_state, result}

      {:error, reason} ->
        Logger.error("Monitoring check failed for #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp process_registry_changes(changes, state, registry_state) do
    entity_id = state.config.entity_id
    threshold = state.config.alert_threshold
    webhook_url = state.config.webhook_url

    # Filter changes by threshold
    significant_changes =
      changes
      |> Enum.filter(fn change ->
        change.severity in [:warning, :critical] or
          severity_meets_threshold?(change.severity, threshold)
      end)

    # Submit to alert aggregator (handles deduplication and batching)
    alerts =
      Enum.map(significant_changes, fn change ->
        alert = %{
          id: "ALT-#{:rand.uniform(999_999)}",
          entity_id: entity_id,
          type: change.type,
          source: change.source,
          severity: change.severity,
          details: change,
          triggered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Submit to aggregator
        if webhook_url do
          priority = if change.severity == :critical, do: :critical, else: :normal
          AlertAggregator.submit_alert(entity_id, alert, webhook_url: webhook_url, priority: priority)
        end

        # Emit alert telemetry
        Telemetry.emit_monitoring_alert(entity_id, change.type, change)

        # Trigger risk alert for critical changes
        if change.severity == :critical do
          Risk.trigger_alert(entity_id, :critical, change)
        end

        alert
      end)

    new_state = %{
      state
      | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        last_state: registry_state,
        alerts: alerts ++ Enum.take(state.alerts, 100),
        alerts_count: state.alerts_count + length(alerts)
    }

    {alerts, new_state}
  end

  defp severity_meets_threshold?(severity, threshold) do
    severity_score = severity_to_score(severity)
    threshold_score = severity_to_score(threshold)
    severity_score >= threshold_score
  end

  defp severity_to_score(:critical), do: 1.0
  defp severity_to_score(:high), do: 0.8
  defp severity_to_score(:warning), do: 0.5
  defp severity_to_score(:medium), do: 0.5
  defp severity_to_score(:low), do: 0.2
  defp severity_to_score(:info), do: 0.0
  defp severity_to_score(:minimal), do: 0.0
  defp severity_to_score(_), do: 0.0

  defp summarize_registry_state(registry_state) do
    %{
      ares: Map.has_key?(registry_state, :ares),
      isir: Map.has_key?(registry_state, :isir),
      commercial_register: Map.has_key?(registry_state, :commercial_register),
      polled_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp fetch_current_state(entity_id, _sources) do
    # Perform vetting to get current state
    case Vetting.vet_supplier(entity_id, depth: :basic, force_refresh: true) do
      {:ok, result} ->
        state = %{
          risk_level: result.risk_level,
          risk_score: result.risk_score,
          legal_issues: result.legal_issues,
          compliant: result.compliant,
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp detect_changes(last_state, _current_state) when map_size(last_state) == 0 do
    # First check - no changes to detect
    []
  end

  defp detect_changes(last_state, current_state) do
    changes = []

    # Check risk level change
    changes =
      if Map.get(last_state, :risk_level) != Map.get(current_state, :risk_level) do
        [
          %{
            type: :risk_level_change,
            from: Map.get(last_state, :risk_level),
            to: Map.get(current_state, :risk_level),
            severity: severity_for_risk_change(Map.get(last_state, :risk_level), Map.get(current_state, :risk_level))
          }
          | changes
        ]
      else
        changes
      end

    # Check for new legal issues
    last_issues = MapSet.new(Map.get(last_state, :legal_issues, []), & &1.case_number)
    current_issues = MapSet.new(Map.get(current_state, :legal_issues, []), & &1.case_number)
    new_issues = MapSet.difference(current_issues, last_issues)

    changes =
      if MapSet.size(new_issues) > 0 do
        [
          %{
            type: :new_legal_issues,
            count: MapSet.size(new_issues),
            issues: Enum.filter(Map.get(current_state, :legal_issues, []), &(&1.case_number in new_issues)),
            severity: :warning
          }
          | changes
        ]
      else
        changes
      end

    # Check compliance status change
    changes =
      if Map.get(last_state, :compliant) != Map.get(current_state, :compliant) do
        [
          %{
            type: :compliance_change,
            from: Map.get(last_state, :compliant),
            to: Map.get(current_state, :compliant),
            severity: if(Map.get(current_state, :compliant), do: :info, else: :critical)
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  defp severity_for_risk_change(from, to) do
    from_score = risk_level_to_score(from)
    to_score = risk_level_to_score(to)

    cond do
      to_score - from_score >= 0.3 -> :critical
      to_score - from_score >= 0.1 -> :warning
      true -> :info
    end
  end

  defp risk_level_to_score(:minimal), do: 0.05
  defp risk_level_to_score(:low), do: 0.2
  defp risk_level_to_score(:medium), do: 0.4
  defp risk_level_to_score(:high), do: 0.6
  defp risk_level_to_score(:critical), do: 0.85
  defp risk_level_to_score(_), do: 0.0

  defp process_changes([], state, current_state) do
    # No changes - just update last state
    new_state = %{
      state
      | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        last_state: current_state
    }

    {[], new_state}
  end

  defp process_changes(changes, state, current_state) do
    # Filter changes that exceed threshold
    threshold = state.config.alert_threshold
    threshold_score = risk_level_to_score(threshold)

    alerts =
      changes
      |> Enum.filter(fn change ->
        change.severity in [:warning, :critical] or
          (change.type == :risk_level_change and
             risk_level_to_score(change.to) >= threshold_score)
      end)
      |> Enum.map(fn change ->
        alert = %{
          id: "ALT-#{:rand.uniform(999_999)}",
          entity_id: state.config.entity_id,
          type: change.type,
          severity: change.severity,
          details: change,
          triggered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Emit alert telemetry
        Telemetry.emit_monitoring_alert(state.config.entity_id, change.type, change)

        # Trigger risk alert
        if change.severity == :critical do
          Risk.trigger_alert(state.config.entity_id, current_state.risk_level, change)
        end

        alert
      end)

    new_state = %{
      state
      | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        last_state: current_state,
        alerts: alerts ++ Enum.take(state.alerts, 100),
        alerts_count: state.alerts_count + length(alerts)
    }

    {alerts, new_state}
  end

  defp send_webhook_notifications(webhook_url, alerts) do
    payload =
      Jason.encode!(%{
        event: "cer_monitoring_alert",
        alerts: alerts,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Task.start(fn ->
      case Req.post(webhook_url, body: payload, headers: [{"content-type", "application/json"}]) do
        {:ok, %{status: status}} when status in 200..299 ->
          Logger.debug("Webhook notification sent successfully")

        {:ok, %{status: status}} ->
          Logger.warning("Webhook notification failed with status: #{status}")

        {:error, reason} ->
          Logger.error("Webhook notification error: #{inspect(reason)}")
      end
    end)
  end

  defp summarize_state(current_state) do
    %{
      risk_level: current_state.risk_level,
      compliant: current_state.compliant,
      issues_count: length(Map.get(current_state, :legal_issues, []))
    }
  end
end
