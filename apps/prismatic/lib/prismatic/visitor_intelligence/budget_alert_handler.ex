defmodule PrismaticVisitorIntelligence.BudgetAlertHandler do
  @moduledoc """
  Budget alert handler for cost tracking system.

  Handles budget alerts from CostTracker and implements
  various alert mechanisms:
  - Logging
  - Email notifications (future)
  - Slack notifications (future)
  - Circuit breaker triggering for cost-based throttling
  """

  require Logger
  alias PrismaticVisitorIntelligence.CostTracker

  @doc """
  Registers budget alert handlers with the CostTracker.
  """
  def register_handlers do
    # Register our alert handler function
    CostTracker.register_alert_handler(&handle_budget_alert/2)
    Logger.info("Budget alert handlers registered")
  end

  @doc """
  Handles budget alerts from the CostTracker.
  """
  def handle_budget_alert(alert_type, alert_data) do
    Logger.warning("Budget Alert: #{inspect(alert_type)} - #{inspect(alert_data)}")

    case alert_type do
      :daily_threshold -> handle_daily_threshold_alert(alert_data)
      :monthly_threshold -> handle_monthly_threshold_alert(alert_data)
      _ -> handle_unknown_alert(alert_type, alert_data)
    end
  end

  # Private handlers for different alert types

  defp handle_daily_threshold_alert(%{provider: provider, threshold: threshold, current_percentage: current_pct} = data) do
    message = """
    🚨 Daily Budget Alert - #{provider}

    Threshold: #{Float.round(threshold * 100, 1)}%
    Current Usage: #{Float.round(current_pct * 100, 1)}%
    Provider: #{provider}
    Timestamp: #{data.timestamp}
    """

    Logger.warning(message)

    # For critical thresholds (>90%), consider circuit breaker activation
    if current_pct >= 0.90 do
      trigger_emergency_throttling(provider, "Daily budget critical threshold exceeded")
    end

    # PLAT-20001: Email/Slack notifications - IMPLEMENTED
    send_email_alert(message)
    send_slack_alert(message)
  end

  defp handle_monthly_threshold_alert(%{provider: provider, threshold: threshold, current_percentage: current_pct} = data) do
    message = """
    📊 Monthly Budget Alert - #{provider}

    Threshold: #{Float.round(threshold * 100, 1)}%
    Current Usage: #{Float.round(current_pct * 100, 1)}%
    Provider: #{provider}
    Timestamp: #{data.timestamp}
    """

    Logger.warning(message)

    # For critical monthly thresholds, implement cost-based throttling
    if current_pct >= 0.95 do
      trigger_emergency_throttling(provider, "Monthly budget critical threshold exceeded")
    end

    # PLAT-20001: Email/Slack notifications - IMPLEMENTED
    send_email_alert(message)
    send_slack_alert(message)
  end

  defp handle_unknown_alert(alert_type, alert_data) do
    Logger.error("Unknown budget alert type: #{inspect(alert_type)} - #{inspect(alert_data)}")
  end

  # Emergency throttling via circuit breaker
  defp trigger_emergency_throttling(provider, reason) do
    Logger.critical("🚨 EMERGENCY THROTTLING: #{provider} - #{reason}")

    # Try to manually open circuit breaker for cost protection
    try do
      case Code.ensure_loaded(Prismatic.VisitorIntelligence.Broadway.CircuitBreakerServer) do
        {:module, circuit_breaker_module} ->
          # Force open the circuit breaker to stop API calls
          apply(circuit_breaker_module, :force_open, [provider, reason])
          Logger.warning("Circuit breaker manually opened for #{provider} due to budget exceeded")

        {:error, _} ->
          Logger.error("Circuit breaker module not available for emergency throttling")
      end
    rescue
      e ->
        Logger.error("Failed to trigger emergency throttling: #{inspect(e)}")
    end
  end

  # PLAT-20001: Budget Alert Notifications - Email and Slack integration

  @doc """
  Sends email notification for budget alerts.
  PLAT-20002: Email alert integration
  """
  def send_email_alert(message, opts \\ []) do
    email_config = Application.get_env(:prismatic, :budget_alerts, [])[:email]
    to_address = opts[:to] || (email_config && Map.get(email_config, :to))
    from_address = opts[:from] || (email_config && Map.get(email_config, :from)) || "alerts@prismatic.platform"

    if to_address do
      import Swoosh.Email

      email =
        new()
        |> to(to_address)
        |> from(from_address)
        |> subject("[BUDGET ALERT] Prismatic Platform Cost Threshold Exceeded")
        |> html_body("""
        <h2>Budget Alert</h2>
        <pre style="background: #f5f5f5; padding: 16px; border-radius: 4px;">#{message}</pre>
        <hr>
        <p><small>This is an automated alert from Prismatic Platform Cost Management</small></p>
        """)
        |> text_body(message)

      case Prismatic.Mailer.deliver(email) do
        {:ok, _metadata} ->
          Logger.debug("Budget email alert sent successfully to #{inspect(to_address)}")
          :ok

        {:error, reason} ->
          Logger.error("Budget email alert error: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.debug("Budget email alert skipped (no recipients configured)")
      :ok
    end
  end

  @doc """
  Sends Slack notification for budget alerts.
  PLAT-20003: Slack webhook integration
  """
  def send_slack_alert(message, opts \\ []) do
    slack_config = Application.get_env(:prismatic, :budget_alerts, [])[:slack]
    webhook_url = opts[:webhook_url] || (slack_config && Map.get(slack_config, :webhook_url))

    if webhook_url do
      payload = %{
        text: "💰 *Budget Alert*",
        attachments: [
          %{
            color: "warning",
            text: message,
            footer: "Prismatic Platform Cost Management",
            ts: DateTime.utc_now() |> DateTime.to_unix()
          }
        ]
      }

      case Req.post(webhook_url, json: payload) do
        {:ok, %{status: status}} when status in 200..299 ->
          Logger.debug("Budget Slack alert sent successfully")
          :ok

        {:ok, %{status: status}} ->
          Logger.warning("Budget Slack alert failed with status #{status}")
          {:error, {:http_error, status}}

        {:error, reason} ->
          Logger.error("Budget Slack alert error: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.debug("Budget Slack alert skipped (no webhook_url configured)")
      :ok
    end
  end

  @doc """
  Gets current budget status across all providers.
  """
  def get_budget_summary do
    case CostTracker.get_budget_status() do
      {:ok, status} ->
        summary = """
        💰 Budget Summary

        Daily Usage: #{Float.round(status.daily_usage_pct * 100, 1)}%
        Monthly Usage: #{Float.round(status.monthly_usage_pct * 100, 1)}%
        Remaining Budget: $#{Float.round(status.remaining_budget_usd, 2)}

        Active Alerts: #{length(status.alerts_triggered)}
        #{if length(status.alerts_triggered) > 0, do: "⚠️  #{Enum.join(status.alerts_triggered, ", ")}", else: "✅ No active alerts"}
        """

        {:ok, summary}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets detailed analytics for a specific timeframe.
  """
  def get_cost_analytics(timeframe \\ :today) do
    case CostTracker.get_analytics(%{timeframe: timeframe}) do
      {:ok, analytics} ->
        summary = """
        📈 Cost Analytics (#{timeframe})

        Total Calls: #{analytics.total_calls}
        Total Cost: $#{Float.round(analytics.total_cost_usd, 4)}
        Success Rate: #{Float.round(analytics.success_rate * 100, 1)}%
        Avg Response Time: #{Float.round(analytics.average_response_time, 1)}ms
        Cost per Call: $#{Float.round(analytics.cost_per_call_avg, 4)}

        Providers:
        #{format_provider_breakdown(analytics.providers)}
        """

        {:ok, summary}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_provider_breakdown(providers) do
    providers
    |> Enum.map(fn {provider, count} -> "  #{provider}: #{count} calls" end)
    |> Enum.join("\n")
  end
end