defmodule Prismatic.Runtime.Alerting do
  @moduledoc """
  # Runtime Alerting - Intelligent Alert Management System

  Production-grade alerting for mycelial infrastructure with:
  - Threshold-based alerts
  - Alert suppression and deduplication
  - Multi-channel notifications (Slack, email, PagerDuty)
  - Alert escalation policies
  - Alert history and analytics

  ## Alert Types

  1. **Performance Alerts**
     - High latency (P95 > threshold)
     - Low throughput (ops/sec < threshold)
     - High error rate (failed/total > threshold)

  2. **Health Alerts**
     - System degraded
     - System critical
     - Health status changes

  3. **Capacity Alerts**
     - High memory usage (> 80%)
     - High CPU usage (> 85%)
     - High inflight operations (> threshold)

  4. **Agent Alerts**
     - Agent failures
     - Agent timeout patterns
     - Agent performance degradation

  ## Configuration

      config :prismatic, :alerting,
        enabled: true,
        channels: [:slack, :email],
        thresholds: %{
          p95_latency_ms: 5000,
          error_rate: 0.05,
          throughput_min: 1.0,
          memory_percent: 80,
          cpu_percent: 85
        },
        slack: %{
          webhook_url: "https://hooks.slack.com/...",
          channel: "#alerts"
        },
        email: %{
          from: "alerts@prismatic.com",
          to: ["oncall@prismatic.com"]
        }

  ## Usage

      # Start alerting system
      {:ok, pid} = Prismatic.Runtime.Alerting.start_link([])

      # Manually trigger alert
      Alerting.send_alert(:high_latency, %{
        current: 6500,
        threshold: 5000,
        severity: :warning
      })

      # Query alert history
      recent = Alerting.get_recent_alerts(limit: 20)

      # Get alert statistics
      stats = Alerting.get_alert_stats()
  """

  use GenServer
  require Logger

  alias Prismatic.Runtime.Topics

  @alert_history_limit 1000
  @suppression_window_seconds 300

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Send an alert with given type and context"
  @spec send_alert(term(), term()) :: term()
  def send_alert(alert_type, context) do
    GenServer.cast(__MODULE__, {:send_alert, alert_type, context})
  end

  @doc "Get recent alerts"
  @spec get_recent_alerts(term()) :: {:ok, term()} | {:error, term()}
  def get_recent_alerts(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    GenServer.call(__MODULE__, {:get_recent_alerts, limit}, 30_000)
  end

  @doc "Get alert statistics"
  @spec get_alert_stats() :: {:ok, term()} | {:error, term()}
  def get_alert_stats do
    GenServer.call(__MODULE__, :get_alert_stats, 30_000)
  end

  @doc "Acknowledge alert (stops suppression)"
  @spec acknowledge_alert(term()) :: term()
  def acknowledge_alert(alert_id) do
    GenServer.cast(__MODULE__, {:acknowledge_alert, alert_id})
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Load configuration
    config = load_config()

    # Subscribe to runtime events if enabled
    if config.enabled do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())
      Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.commands())

      # Subscribe to health changes
      case :telemetry.attach(
             "alerting-health-changed",
             [:prismatic, :runtime, :coordinator, :health_changed],
             &__MODULE__.handle_health_changed/4,
             nil
           ) do
        :ok -> :ok
        # Handler already attached
        {:error, :already_exists} -> :ok
        error -> error
      end
    end

    state = %{
      config: config,
      alert_history: [],
      alert_counts: %{},
      suppressed_alerts: %{},
      last_heartbeat_data: nil
    }

    Logger.info("🔔 Runtime Alerting system started (enabled: #{config.enabled})")
    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info({:prismatic, topic, payload}, state) when topic == "prismatic:heartbeat" do
    data = payload["data"]

    # Check thresholds and trigger alerts if needed
    new_state = check_all_thresholds(data, state)

    {:noreply, %{new_state | last_heartbeat_data: data}}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, state}

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:send_alert, alert_type, context}, state) do
    alert = build_alert(alert_type, context)

    # Check if alert should be suppressed
    if should_send_alert?(alert, state) do
      # Send to all configured channels
      send_to_channels(alert, state.config)

      # Add to history
      new_history = add_to_history(alert, state.alert_history)

      # Update counts
      new_counts = increment_alert_count(alert_type, state.alert_counts)

      # Add to suppressed list
      new_suppressed = add_suppression(alert, state.suppressed_alerts)

      {:noreply,
       %{
         state
         | alert_history: new_history,
           alert_counts: new_counts,
           suppressed_alerts: new_suppressed
       }}
    else
      Logger.debug("Alert suppressed: #{alert_type}")
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:acknowledge_alert, alert_id}, state) do
    # Remove from suppressed list
    new_suppressed = Map.delete(state.suppressed_alerts, alert_id)
    Logger.info("Alert acknowledged: #{alert_id}")
    {:noreply, %{state | suppressed_alerts: new_suppressed}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:get_recent_alerts, limit}, _from, state) do
    recent = Enum.take(state.alert_history, limit)
    {:reply, recent, state}
  end

  @impl true
  def handle_call(:get_alert_stats, _from, state) do
    stats = %{
      total_alerts: length(state.alert_history),
      alert_counts_by_type: state.alert_counts,
      currently_suppressed: map_size(state.suppressed_alerts)
    }

    {:reply, stats, state}
  end

  ## Threshold Checking

  defp check_all_thresholds(data, state) do
    thresholds = state.config.thresholds

    # Check performance thresholds
    check_performance_thresholds(data, thresholds, state)

    # Check system resource thresholds
    check_system_thresholds(data, thresholds, state)

    # Check error rate
    check_error_rate(data, thresholds, state)

    state
  end

  defp check_performance_thresholds(data, thresholds, _state) do
    case data["performance"] do
      %{"p95_latency_ms" => p95, "ops_per_sec" => ops} ->
        # High latency alert
        if p95 > thresholds.p95_latency_ms do
          send_alert(:high_latency, %{
            current: p95,
            threshold: thresholds.p95_latency_ms,
            severity: :warning
          })
        end

        # Low throughput alert
        if ops < thresholds.throughput_min do
          send_alert(:low_throughput, %{
            current: ops,
            threshold: thresholds.throughput_min,
            severity: :warning
          })
        end

      _ ->
        :ok
    end
  end

  defp check_system_thresholds(data, thresholds, _state) do
    case data["system"] do
      %{"memory_mb" => _memory, "cpu_percent" => cpu} ->
        # High memory alert (if we know total memory)
        # For now, just check CPU
        if cpu > thresholds.cpu_percent do
          send_alert(:high_cpu, %{
            current: cpu,
            threshold: thresholds.cpu_percent,
            severity: :critical
          })
        end

      _ ->
        :ok
    end
  end

  defp check_error_rate(data, thresholds, _state) do
    ok = Map.get(data, "ok") || 0
    failed = Map.get(data, "failed") || 0
    total = ok + failed

    if total > 0 do
      error_rate = failed / total

      if error_rate > thresholds.error_rate do
        send_alert(:high_error_rate, %{
          current: Float.round(error_rate * 100, 2),
          threshold: Float.round(thresholds.error_rate * 100, 2),
          severity: :critical,
          total_operations: total,
          failed_operations: failed
        })
      end
    end
  end

  ## Alert Management

  defp build_alert(alert_type, context) do
    %{
      id: generate_alert_id(),
      type: alert_type,
      severity: Map.get(context, :severity, :warning),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      context: context,
      component: Map.get(context, :component, "Prismatic.Runtime"),
      message: generate_alert_message(alert_type, context)
    }
  end

  defp generate_alert_id do
    "alert-#{System.unique_integer([:positive, :monotonic])}"
  end

  defp generate_alert_message(:high_latency, context) do
    "High latency detected: P95 is #{context.current}ms (threshold: #{context.threshold}ms)"
  end

  defp generate_alert_message(:low_throughput, context) do
    "Low throughput detected: #{context.current} ops/s (threshold: #{context.threshold} ops/s)"
  end

  defp generate_alert_message(:high_cpu, context) do
    "High CPU usage: #{context.current}% (threshold: #{context.threshold}%)"
  end

  defp generate_alert_message(:high_error_rate, context) do
    "High error rate: #{context.current}% (threshold: #{context.threshold}%)"
  end

  defp generate_alert_message(:health_degraded, context) do
    "System health degraded: #{context.old_health} → #{context.new_health}"
  end

  defp generate_alert_message(:health_critical, context) do
    "System health CRITICAL: #{context.old_health} → #{context.new_health}"
  end

  defp generate_alert_message(type, _context) do
    "Alert: #{type}"
  end

  defp should_send_alert?(alert, state) do
    # Check if this alert type is currently suppressed
    case Map.get(state.suppressed_alerts, alert.type) do
      nil ->
        true

      suppressed_at ->
        # Check if suppression window has expired
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        diff = DateTime.diff(now, suppressed_at)
        diff > @suppression_window_seconds
    end
  end

  defp add_to_history(alert, history) do
    # Add to front, keep limited size
    [alert | Enum.take(history, @alert_history_limit - 1)]
  end

  defp increment_alert_count(alert_type, counts) do
    Map.update(counts, alert_type, 1, &(&1 + 1))
  end

  defp add_suppression(alert, suppressed) do
    Map.put(suppressed, alert.type, alert.timestamp)
  end

  ## Channel Notifications

  defp send_to_channels(alert, config) do
    Enum.each(config.channels, fn channel ->
      send_to_channel(channel, alert, config)
    end)
  end

  defp send_to_channel(:slack, alert, config) do
    if config.slack do
      send_slack_notification(alert, config.slack)
    end
  end

  defp send_to_channel(:email, alert, config) do
    if config.email do
      send_email_notification(alert, config.email)
    end
  end

  defp send_to_channel(:pagerduty, alert, config) do
    if config.pagerduty do
      send_pagerduty_notification(alert, config.pagerduty)
    end
  end

  defp send_to_channel(:log, alert, _config) do
    Logger.warning("[ALERT] #{alert.message}", alert: alert)
  end

  defp send_to_channel(_, _, _), do: :ok

  defp send_slack_notification(alert, slack_config) do
    # PLAT-3019: Implement Slack webhook call
    webhook_url = Map.get(slack_config, :webhook_url)

    if webhook_url do
      payload = %{
        text: alert.message,
        attachments: [
          %{
            color: severity_color(alert.severity),
            fields: [
              %{title: "Severity", value: to_string(alert.severity), short: true},
              %{title: "Component", value: alert.component, short: true},
              %{title: "Timestamp", value: DateTime.to_iso8601(alert.timestamp), short: false}
            ]
          }
        ]
      }

      case Req.post(webhook_url, json: payload) do
        {:ok, %{status: status}} when status in 200..299 ->
          Logger.debug("Slack notification sent successfully")
          :ok

        {:ok, %{status: status}} ->
          Logger.warning("Slack notification failed with status #{status}")
          :ok

        {:error, reason} ->
          Logger.error("Slack notification error: #{inspect(reason)}")
          :ok
      end
    else
      Logger.info("Slack notification: #{alert.message} (webhook_url not configured)")
      :ok
    end
  end

  defp severity_color(:critical), do: "danger"
  defp severity_color(:warning), do: "warning"
  defp severity_color(:info), do: "good"
  defp severity_color(_), do: "#808080"

  defp send_email_notification(alert, email_config) do
    # PLAT-3020: Implement email sending using Swoosh
    to_address = Map.get(email_config, :to) || Map.get(email_config, :recipients)
    from_address = Map.get(email_config, :from) || "alerts@prismatic.platform"

    if to_address do
      import Swoosh.Email

      email =
        new()
        |> to(to_address)
        |> from(from_address)
        |> subject(
          "[#{String.upcase(to_string(alert.severity))}] #{alert.component}: #{alert.message}"
        )
        |> html_body("""
        <h2>#{alert.component} Alert</h2>
        <p><strong>Severity:</strong> #{alert.severity}</p>
        <p><strong>Message:</strong> #{alert.message}</p>
        <p><strong>Timestamp:</strong> #{DateTime.to_iso8601(alert.timestamp)}</p>
        <hr>
        <p><small>This is an automated alert from Prismatic Platform</small></p>
        """)
        |> text_body("""
        #{alert.component} Alert

        Severity: #{alert.severity}
        Message: #{alert.message}
        Timestamp: #{DateTime.to_iso8601(alert.timestamp)}

        ---
        This is an automated alert from Prismatic Platform
        """)

      case Prismatic.Mailer.deliver(email) do
        {:ok, _metadata} ->
          Logger.debug("Email notification sent successfully to #{to_address}")
          :ok

        {:error, reason} ->
          Logger.error("Email notification error: #{inspect(reason)}")
          :ok
      end
    else
      Logger.info("Email notification: #{alert.message} (recipients not configured)")
      :ok
    end
  end

  defp send_pagerduty_notification(alert, pagerduty_config) do
    # PLAT-3021: Implement PagerDuty API call for incident management
    routing_key =
      Map.get(pagerduty_config, :routing_key) || Map.get(pagerduty_config, :integration_key)

    if routing_key do
      # PagerDuty Events API v2
      api_url = "https://events.pagerduty.com/v2/enqueue"

      payload = %{
        routing_key: routing_key,
        event_action: "trigger",
        dedup_key: "#{alert.component}_#{DateTime.to_unix(alert.timestamp)}",
        payload: %{
          summary: "[#{alert.component}] #{alert.message}",
          severity: pagerduty_severity(alert.severity),
          source: alert.component,
          timestamp: DateTime.to_iso8601(alert.timestamp),
          component: alert.component,
          custom_details: %{
            severity: to_string(alert.severity),
            message: alert.message,
            platform: "Prismatic"
          }
        }
      }

      case Req.post(api_url, json: payload) do
        {:ok, %{status: status, body: body}} when status in 200..299 ->
          Logger.debug("PagerDuty incident created: #{inspect(body)}")
          :ok

        {:ok, %{status: status, body: body}} ->
          Logger.warning("PagerDuty API error (#{status}): #{inspect(body)}")
          :ok

        {:error, reason} ->
          Logger.error("PagerDuty notification error: #{inspect(reason)}")
          :ok
      end
    else
      Logger.info("PagerDuty notification: #{alert.message} (routing_key not configured)")
      :ok
    end
  end

  # Map Prismatic severities to PagerDuty severities
  defp pagerduty_severity(:critical), do: "critical"
  defp pagerduty_severity(:warning), do: "warning"
  defp pagerduty_severity(:info), do: "info"
  defp pagerduty_severity(_), do: "error"

  ## Telemetry Handler

  @doc false
  def handle_health_changed(
        [:prismatic, :runtime, :coordinator, :health_changed],
        _measurements,
        metadata,
        _config
      ) do
    old_health = metadata.old_health
    new_health = metadata.new_health

    alert_type =
      case new_health do
        :critical -> :health_critical
        :degraded -> :health_degraded
        _ -> nil
      end

    if alert_type do
      send_alert(alert_type, %{
        old_health: old_health,
        new_health: new_health,
        severity: if(new_health == :critical, do: :critical, else: :warning)
      })
    end
  end

  ## Configuration

  defp load_config do
    app_config = Application.get_env(:prismatic, :alerting, [])

    %{
      enabled: Keyword.get(app_config, :enabled, true),
      channels: Keyword.get(app_config, :channels, [:log]),
      thresholds: %{
        p95_latency_ms: get_threshold(app_config, :p95_latency_ms, 5000),
        error_rate: get_threshold(app_config, :error_rate, 0.05),
        throughput_min: get_threshold(app_config, :throughput_min, 1.0),
        memory_percent: get_threshold(app_config, :memory_percent, 80),
        cpu_percent: get_threshold(app_config, :cpu_percent, 85)
      },
      slack: Keyword.get(app_config, :slack),
      email: Keyword.get(app_config, :email),
      pagerduty: Keyword.get(app_config, :pagerduty)
    }
  end

  defp get_threshold(config, key, default) do
    config
    |> Keyword.get(:thresholds, [])
    |> Keyword.get(key, default)
  end
end
