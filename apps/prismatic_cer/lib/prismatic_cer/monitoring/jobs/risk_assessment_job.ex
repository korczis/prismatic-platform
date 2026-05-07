defmodule PrismaticCer.Monitoring.Jobs.RiskAssessmentJob do
  @moduledoc """
  Oban job for triggered risk re-assessment.

  Runs when registry changes require immediate risk recalculation.
  This is a high-priority job triggered by critical registry changes.

  ## Trigger Conditions

  - New insolvency proceeding detected
  - Company status changed to inactive/liquidation
  - Critical facts added to commercial register
  - Multiple court cases filed

  ## Features

  - High priority execution (priority: 0)
  - Fresh vetting with force_refresh
  - Alert generation for risk level changes
  - Compliance status update
  """

  use Oban.Worker,
    queue: :monitoring,
    max_attempts: 3,
    priority: 0,
    unique: [period: 600, keys: [:entity_id]]

  require Logger

  alias PrismaticCer.Monitoring.AlertAggregator
  alias PrismaticCer.{Cache, Risk, Telemetry, Vetting}

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    entity_id = args["entity_id"]
    reason = args["reason"] || "triggered_assessment"

    Logger.info("Risk re-assessment triggered for #{entity_id}: #{reason}")

    # Get previous risk level for comparison
    previous_risk = get_previous_risk_level(entity_id)

    # Perform fresh vetting
    case Vetting.vet_supplier(entity_id, force_refresh: true) do
      {:ok, result} ->
        handle_assessment_result(entity_id, result, previous_risk, reason)

      {:error, reason} ->
        Logger.error("Risk re-assessment failed for #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp handle_assessment_result(entity_id, result, previous_risk, trigger_reason) do
    current_risk = result.risk_level
    risk_changed = previous_risk != nil and previous_risk != current_risk

    if risk_changed do
      Logger.warning("Risk level changed for #{entity_id}: #{previous_risk} -> #{current_risk}")

      # Get monitor config for webhook
      config = get_entity_monitor_config(entity_id)
      webhook_url = Map.get(config, :webhook_url)

      # Create risk change alert
      alert = %{
        type: :risk_level_change,
        entity_id: entity_id,
        severity: determine_severity(previous_risk, current_risk),
        details: %{
          previous_level: previous_risk,
          current_level: current_risk,
          current_score: result.risk_score,
          compliant: result.compliant,
          trigger_reason: trigger_reason,
          legal_issues: length(result.legal_issues)
        }
      }

      if webhook_url do
        priority = if alert.severity == :critical, do: :critical, else: :high
        AlertAggregator.submit_alert(entity_id, alert, webhook_url: webhook_url, priority: priority)
      end

      # Trigger risk alert
      Risk.trigger_alert(entity_id, current_risk, alert.details)

      # Emit telemetry
      Telemetry.emit_risk_assessment(result.risk_score, current_risk, %{
        entity_id: entity_id,
        previous_level: previous_risk,
        changed: true
      })
    end

    # Store current risk level for future comparison
    Cache.put(:cer_risk, "level:#{entity_id}", current_risk, ttl: 86_400)

    {:ok, %{
      entity_id: entity_id,
      risk_level: current_risk,
      risk_changed: risk_changed,
      previous_level: previous_risk,
      compliant: result.compliant
    }}
  end

  defp get_previous_risk_level(entity_id) do
    case Cache.get(:cer_risk, "level:#{entity_id}") do
      {:ok, level} -> level
      :miss -> nil
    end
  end

  defp get_entity_monitor_config(entity_id) do
    # Find monitor for this entity
    case Cache.get(:cer_monitoring, "entity:#{entity_id}") do
      {:ok, monitor_id} ->
        case Cache.get(:cer_monitoring, "config:#{monitor_id}") do
          {:ok, config} -> config
          :miss -> %{}
        end

      :miss ->
        %{}
    end
  end

  defp determine_severity(previous, current) do
    prev_score = risk_level_to_score(previous)
    curr_score = risk_level_to_score(current)

    cond do
      # Transition to critical is always critical
      current == :critical -> :critical
      # Significant increase (2+ levels) is critical
      curr_score - prev_score >= 0.4 -> :critical
      # Moderate increase is warning
      curr_score > prev_score -> :warning
      # Decrease or same is info
      true -> :info
    end
  end

  defp risk_level_to_score(:minimal), do: 0.0
  defp risk_level_to_score(:low), do: 0.2
  defp risk_level_to_score(:medium), do: 0.4
  defp risk_level_to_score(:high), do: 0.6
  defp risk_level_to_score(:critical), do: 0.85
  defp risk_level_to_score(_), do: 0.0
end
