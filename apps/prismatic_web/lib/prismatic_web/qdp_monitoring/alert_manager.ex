defmodule PrismaticWeb.QdpMonitoring.AlertManager do
  @moduledoc """
  QDP Alert Management System

  ARCHER SUPREME Quality Debt Elimination Campaign
  Charlie Squad Implementation - Alert system for QDP monitoring

  Alert types:
  - QDP increase alerts
  - Trend alerts
  - Campaign target alerts
  - Prevention system alerts
  """

  require Logger

  @doc """
  Check for QDP alerts based on current and previous values
  """
  def check_qdp_alerts(previous_qdp, current_qdp, baseline) do
    alerts = []

    alerts
    |> check_qdp_increase_alert(previous_qdp, current_qdp)
    |> check_baseline_breach_alert(current_qdp, baseline)
    |> check_category_spike_alert(previous_qdp, current_qdp)
    |> check_prevention_failure_alert(previous_qdp, current_qdp)
  end

  @doc """
  Check for QDP increase alert
  """
  def check_qdp_increase_alert(alerts, previous_qdp, current_qdp) do
    increase = current_qdp.total - previous_qdp.total

    if increase > 0 do
      alert = %{
        id: generate_alert_id(),
        type: "qdp_increase",
        severity: determine_increase_severity(increase),
        message: "QDP increased by #{increase} points (#{previous_qdp.total} → #{current_qdp.total})",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          previous_qdp: previous_qdp.total,
          current_qdp: current_qdp.total,
          increase: increase
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  @doc """
  Check for baseline breach alert
  """
  def check_baseline_breach_alert(alerts, current_qdp, baseline) do
    if current_qdp.total > baseline do
      alert = %{
        id: generate_alert_id(),
        type: "baseline_breach",
        severity: "critical",
        message: "QDP exceeded campaign baseline (#{current_qdp.total} > #{baseline})",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          current_qdp: current_qdp.total,
          baseline: baseline,
          excess: current_qdp.total - baseline
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  @doc """
  Check for category-specific spike alerts
  """
  def check_category_spike_alert(alerts, previous_qdp, current_qdp) do
    alerts
    |> check_process_sleep_spike(previous_qdp, current_qdp)
    |> check_todo_spike(previous_qdp, current_qdp)
    |> check_credo_spike(previous_qdp, current_qdp)
  end

  @doc """
  Check for prevention system failure
  """
  def check_prevention_failure_alert(alerts, previous_qdp, current_qdp) do
    # Check if new violations were added despite prevention systems
    new_process_sleep = current_qdp.process_sleep_count - previous_qdp.process_sleep_count
    new_todos = current_qdp.todo_count - previous_qdp.todo_count

    alerts =
      if new_process_sleep > 0 do
        alert = %{
          id: generate_alert_id(),
          type: "prevention_failure",
          severity: "high",
          message: "Prevention failure: #{new_process_sleep} new Process.sleep violations added",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          data: %{
            new_violations: new_process_sleep,
            category: "process_sleep"
          }
        }

        [alert | alerts]
      else
        alerts
      end

    if new_todos > 0 do
      alert = %{
        id: generate_alert_id(),
        type: "prevention_failure",
        severity: "medium",
        message: "Prevention failure: #{new_todos} new TODO comments added",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          new_violations: new_todos,
          category: "todo"
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  # Private alert checking functions

  defp check_process_sleep_spike(alerts, previous_qdp, current_qdp) do
    increase = current_qdp.process_sleep - previous_qdp.process_sleep

    # Significant spike threshold
    if increase >= 10 do
      alert = %{
        id: generate_alert_id(),
        type: "category_spike",
        severity: "high",
        message: "Process.sleep QDP spike: +#{increase} QDP",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          category: "process_sleep",
          increase: increase,
          new_count: current_qdp.process_sleep_count - previous_qdp.process_sleep_count
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  defp check_todo_spike(alerts, previous_qdp, current_qdp) do
    increase = current_qdp.todo - previous_qdp.todo

    # Significant spike threshold
    if increase >= 10 do
      alert = %{
        id: generate_alert_id(),
        type: "category_spike",
        severity: "medium",
        message: "TODO QDP spike: +#{increase} QDP",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          category: "todo",
          increase: increase,
          new_count: current_qdp.todo_count - previous_qdp.todo_count
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  defp check_credo_spike(alerts, previous_qdp, current_qdp) do
    increase = current_qdp.credo - previous_qdp.credo

    # Significant spike threshold
    if increase >= 5 do
      alert = %{
        id: generate_alert_id(),
        type: "category_spike",
        severity: "medium",
        message: "Credo QDP spike: +#{increase} QDP",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        data: %{
          category: "credo",
          increase: increase,
          new_count: current_qdp.credo_count - previous_qdp.credo_count
        }
      }

      [alert | alerts]
    else
      alerts
    end
  end

  # Helper functions

  defp generate_alert_id do
    8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  defp determine_increase_severity(increase) do
    cond do
      increase >= 50 -> "critical"
      increase >= 20 -> "high"
      increase >= 5 -> "medium"
      true -> "low"
    end
  end

  @doc """
  Generate alert summary for dashboard
  """
  def get_alert_summary(alerts) do
    critical = Enum.count(alerts, &(&1.severity == "critical"))
    high = Enum.count(alerts, &(&1.severity == "high"))
    medium = Enum.count(alerts, &(&1.severity == "medium"))
    low = Enum.count(alerts, &(&1.severity == "low"))

    %{
      total: length(alerts),
      critical: critical,
      high: high,
      medium: medium,
      low: low,
      most_recent: List.first(Enum.sort_by(alerts, & &1.timestamp, {:desc, DateTime}))
    }
  end

  @doc """
  Filter alerts by severity
  """
  def filter_alerts_by_severity(alerts, severity) do
    Enum.filter(alerts, &(&1.severity == severity))
  end

  @doc """
  Filter alerts by type
  """
  def filter_alerts_by_type(alerts, type) do
    Enum.filter(alerts, &(&1.type == type))
  end

  @doc """
  Get recent alerts (last N)
  """
  def get_recent_alerts(alerts, count \\ 10) do
    alerts
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(count)
  end

  @doc """
  Check if alert should trigger notification
  """
  def should_notify?(alert) do
    case alert.severity do
      "critical" -> true
      "high" -> true
      # Only dashboard display
      "medium" -> false
      # Only dashboard display
      "low" -> false
    end
  end

  @doc """
  Format alert for logging
  """
  def format_alert_for_log(alert) do
    "🚨 QDP Alert [#{String.upcase(alert.severity)}]: #{alert.message}"
  end

  @doc """
  Create campaign milestone alert
  """
  def create_milestone_alert(milestone_type, data) do
    {message, severity} =
      case milestone_type do
        :phase_complete ->
          {"Campaign Phase #{data.phase} completed successfully", "info"}

        :target_achieved ->
          {"Campaign target achieved: 0 QDP reached!", "success"}

        :major_progress ->
          {"Major progress: #{data.reduction} QDP eliminated", "success"}

        :phase_delayed ->
          {"Campaign Phase #{data.phase} delayed due to #{data.reason}", "warning"}
      end

    %{
      id: generate_alert_id(),
      type: "campaign_milestone",
      severity: severity,
      message: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      data: data
    }
  end
end
