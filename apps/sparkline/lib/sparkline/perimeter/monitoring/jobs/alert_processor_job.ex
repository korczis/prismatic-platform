defmodule Sparkline.Perimeter.Monitoring.Jobs.AlertProcessorJob do
  @moduledoc """
  Oban job for asynchronous alert processing and notification delivery.

  This job:
  - Processes queued alerts with retry logic
  - Aggregates related alerts to reduce noise
  - Manages notification delivery across channels
  - Handles escalation workflows
  """

  use Oban.Worker,
    queue: :alerts,
    priority: 1,
    max_attempts: 5,
    tags: ["alert", "notification"]

  require Logger

  alias Sparkline.Perimeter.Monitoring.AlertingEngine

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    alert_id = Map.fetch!(args, "alert_id")
    action = Map.get(args, "action", "process")

    Logger.info("Processing alert job: #{alert_id}, action: #{action}")

    case action do
      "process" -> process_alert(args)
      "retry" -> retry_alert_delivery(args)
      "escalate" -> escalate_alert(args)
      "aggregate" -> aggregate_alerts(args)
      _ -> {:error, :unknown_action}
    end
  end

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(5)

  # Private Functions - Alert Processing

  defp process_alert(args) do
    alert = build_alert_from_args(args)
    monitor_config = Map.get(args, "monitor_config", %{})

    with {:ok, enriched_alert} <- enrich_alert(alert),
         {:ok, _} <- check_alert_policies(enriched_alert),
         {:ok, delivery_result} <- deliver_alert(enriched_alert, monitor_config) do
      handle_delivery_result(enriched_alert, delivery_result)
    else
      {:error, :suppressed} ->
        Logger.info("Alert suppressed by policy: #{alert.id}")
        :ok

      {:error, reason} = error ->
        Logger.error("Alert processing failed: #{inspect(reason)}")
        maybe_schedule_retry(alert, args)
        error
    end
  end

  defp retry_alert_delivery(args) do
    alert = build_alert_from_args(args)
    monitor_config = Map.get(args, "monitor_config", %{})
    attempt = Map.get(args, "retry_attempt", 1)

    Logger.info("Retrying alert delivery: #{alert.id}, attempt #{attempt}")

    case deliver_alert(alert, monitor_config) do
      {:ok, result} ->
        handle_delivery_result(alert, result)

      {:error, reason} ->
        if attempt < 3 do
          schedule_retry(alert, args, attempt + 1)
        else
          escalate_failed_alert(alert, reason)
        end
    end
  end

  defp escalate_alert(args) do
    alert = build_alert_from_args(args)
    escalation_level = Map.get(args, "escalation_level", 1)

    Logger.warning("Escalating alert: #{alert.id}, level #{escalation_level}")

    with {:ok, contacts} <- get_escalation_contacts(escalation_level),
         {:ok, _} <- notify_escalation_contacts(alert, contacts) do
      if escalation_level < 3 do
        schedule_next_escalation(alert, args, escalation_level + 1)
      end

      :ok
    end
  end

  defp aggregate_alerts(args) do
    perimeter_id = Map.fetch!(args, "perimeter_id")
    time_window = Map.get(args, "time_window_minutes", 15)

    Logger.debug("Aggregating alerts for perimeter: #{perimeter_id}")

    with {:ok, recent_alerts} <- fetch_recent_alerts(perimeter_id, time_window),
         {:ok, aggregated} <- perform_aggregation(recent_alerts),
         {:ok, _} <- send_aggregated_notification(aggregated) do
      mark_alerts_as_aggregated(recent_alerts)
      :ok
    end
  end

  # Private Functions - Alert Building

  # Known alert types and severities to avoid unbounded String.to_atom
  @known_alert_types ~w(security performance availability compliance threshold anomaly)a
  @known_severities ~w(critical high medium low info)a

  defp build_alert_from_args(args) do
    %{
      id: Map.fetch!(args, "alert_id"),
      type: safe_to_existing_atom(Map.fetch!(args, "type"), @known_alert_types, :unknown),
      severity: safe_to_existing_atom(Map.fetch!(args, "severity"), @known_severities, :unknown),
      message: Map.fetch!(args, "message"),
      details: Map.get(args, "details", %{}),
      timestamp: parse_timestamp(Map.get(args, "timestamp")),
      perimeter_id: Map.get(args, "perimeter_id"),
      context: Map.get(args, "context", %{})
    }
  end

  # Safe conversion to existing atom with fallback
  defp safe_to_existing_atom(string, allowed_atoms, default) when is_binary(string) do
    atom = String.to_existing_atom(string)
    if atom in allowed_atoms, do: atom, else: default
  rescue
    ArgumentError -> default
  end

  defp parse_timestamp(nil), do: DateTime.utc_now()

  defp parse_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end

  defp parse_timestamp(timestamp), do: timestamp

  # Private Functions - Alert Enrichment

  defp enrich_alert(alert) do
    enriched =
      alert
      |> add_historical_context()
      |> add_business_impact()
      |> add_recommended_actions()
      |> add_related_alerts()

    {:ok, enriched}
  end

  defp add_historical_context(alert) do
    # Query historical data for similar alerts
    history = fetch_alert_history(alert.perimeter_id, alert.type)

    Map.put(alert, :historical_context, %{
      previous_occurrences: length(history),
      last_occurrence: List.first(history),
      frequency: calculate_frequency(history)
    })
  end

  defp add_business_impact(alert) do
    impact =
      case alert.severity do
        :critical ->
          %{
            level: :high,
            description: "Immediate business impact possible",
            estimated_cost: "$10,000+/hour"
          }

        :high ->
          %{
            level: :medium,
            description: "Potential business disruption",
            estimated_cost: "$1,000-$10,000/hour"
          }

        _ ->
          %{
            level: :low,
            description: "Minimal business impact",
            estimated_cost: "<$1,000/hour"
          }
      end

    Map.put(alert, :business_impact, impact)
  end

  defp add_recommended_actions(alert) do
    actions = generate_recommended_actions(alert.type, alert.severity, alert.details)
    Map.put(alert, :recommended_actions, actions)
  end

  defp add_related_alerts(alert) do
    related = find_related_alerts(alert)
    Map.put(alert, :related_alerts, related)
  end

  # Private Functions - Policy Checking

  defp check_alert_policies(alert) do
    policies = load_alert_policies(alert.perimeter_id)

    cond do
      should_suppress?(alert, policies) -> {:error, :suppressed}
      should_throttle?(alert, policies) -> {:error, :throttled}
      true -> {:ok, alert}
    end
  end

  defp should_suppress?(alert, policies) do
    Enum.any?(policies.suppression_rules, fn rule ->
      matches_rule?(alert, rule)
    end)
  end

  defp should_throttle?(alert, policies) do
    case policies.throttling do
      %{enabled: true, max_per_hour: max} ->
        recent_count = count_recent_alerts(alert.perimeter_id, 60)
        recent_count >= max

      _ ->
        false
    end
  end

  defp matches_rule?(alert, rule) do
    Enum.all?(rule.conditions, fn {field, value} ->
      Map.get(alert, field) == value
    end)
  end

  # Private Functions - Alert Delivery

  defp deliver_alert(alert, monitor_config) do
    channels = select_delivery_channels(alert, monitor_config)

    results =
      Enum.map(channels, fn channel ->
        {channel.name, deliver_to_channel(alert, channel)}
      end)

    failed =
      Enum.filter(results, fn {_, result} ->
        match?({:error, _}, result)
      end)

    if length(failed) == 0 do
      {:ok, %{delivered: length(results), results: results}}
    else
      {:error, %{partial_failure: true, failed: failed, results: results}}
    end
  end

  defp select_delivery_channels(alert, config) do
    base_channels = Map.get(config, :notification_channels, [])

    # Filter by severity
    Enum.filter(base_channels, fn channel ->
      alert.severity in Map.get(channel, :severities, [:critical, :high, :medium])
    end)
  end

  defp deliver_to_channel(alert, %{type: :webhook} = channel) do
    payload = format_webhook_payload(alert, channel)
    AlertingEngine.send_webhook_with_retry(channel.url, payload, 3)
  end

  defp deliver_to_channel(alert, %{type: :email} = channel) do
    # In production, use email service
    Logger.info("Email notification to #{channel.recipients}: #{alert.message}")
    {:ok, :delivered}
  end

  defp deliver_to_channel(alert, %{type: :slack} = channel) do
    payload = format_slack_payload(alert)
    AlertingEngine.send_webhook(channel.webhook_url, payload)
  end

  defp deliver_to_channel(_alert, channel) do
    Logger.warning("Unknown channel type: #{channel.type}")
    {:error, :unsupported_channel}
  end

  # Private Functions - Result Handling

  defp handle_delivery_result(alert, %{delivered: count} = result) do
    Logger.info("Alert #{alert.id} delivered to #{count} channels")

    # Store delivery record
    store_delivery_record(alert, result)

    # Check if acknowledgment required
    if alert.severity == :critical do
      schedule_acknowledgment_check(alert)
    end

    :ok
  end

  defp handle_delivery_result(alert, {:error, _} = error) do
    Logger.error("Alert delivery failed for #{alert.id}: #{inspect(error)}")
    error
  end

  # Private Functions - Retry Logic

  defp maybe_schedule_retry(alert, args) do
    attempt = Map.get(args, "retry_attempt", 0)

    if attempt < 3 do
      schedule_retry(alert, args, attempt + 1)
    else
      escalate_failed_alert(alert, :max_retries)
    end
  end

  defp schedule_retry(alert, args, attempt) do
    delay = calculate_retry_delay(attempt)

    args
    |> Map.put("action", "retry")
    |> Map.put("retry_attempt", attempt)
    |> Map.put("alert_id", alert.id)
    |> __MODULE__.new(schedule_in: delay)
    |> Oban.insert()

    Logger.info("Scheduled retry #{attempt} for alert #{alert.id} in #{delay} seconds")
  end

  defp calculate_retry_delay(attempt) do
    # Exponential backoff: 30s, 60s, 120s
    min(30 * :math.pow(2, attempt - 1), 120)
  end

  # Private Functions - Escalation

  defp escalate_failed_alert(alert, reason) do
    Logger.error("Alert #{alert.id} failed permanently: #{inspect(reason)}")

    %{
      alert_id: alert.id,
      action: "escalate",
      escalation_level: 1,
      reason: reason
    }
    |> __MODULE__.new(priority: 0)
    |> Oban.insert()
  end

  defp get_escalation_contacts(level) do
    # In production, fetch from configuration
    contacts =
      case level do
        1 -> [%{name: "On-call Engineer", channel: :slack}]
        2 -> [%{name: "Team Lead", channel: :email}]
        3 -> [%{name: "Director", channel: :phone}]
        _ -> []
      end

    {:ok, contacts}
  end

  defp notify_escalation_contacts(_alert, contacts) do
    Enum.each(contacts, fn contact ->
      Logger.warning("Escalating to #{contact.name} via #{contact.channel}")
      # Send notification
    end)

    {:ok, :escalated}
  end

  defp schedule_next_escalation(alert, args, next_level) do
    # 15 minutes
    delay = 15 * 60

    args
    |> Map.put("action", "escalate")
    |> Map.put("escalation_level", next_level)
    |> Map.put("alert_id", alert.id)
    |> __MODULE__.new(schedule_in: delay)
    |> Oban.insert()

    Logger.info("Scheduled escalation level #{next_level} for alert #{alert.id}")
  end

  # Private Functions - Aggregation

  defp fetch_recent_alerts(perimeter_id, time_window_minutes) do
    # In production, query from database
    cutoff = DateTime.add(DateTime.utc_now(), -time_window_minutes * 60, :second)

    # Simulated data
    alerts = [
      %{
        id: "alert_1",
        type: :vulnerability,
        severity: :high,
        timestamp: cutoff,
        perimeter_id: perimeter_id
      }
    ]

    {:ok, alerts}
  end

  defp perform_aggregation(alerts) do
    grouped = Enum.group_by(alerts, & &1.type)

    aggregated =
      Enum.map(grouped, fn {type, type_alerts} ->
        %{
          type: type,
          count: length(type_alerts),
          severities: Enum.frequencies_by(type_alerts, & &1.severity),
          time_range: get_time_range(type_alerts)
        }
      end)

    {:ok, aggregated}
  end

  defp get_time_range(alerts) do
    timestamps = Enum.map(alerts, & &1.timestamp)
    {Enum.min(timestamps), Enum.max(timestamps)}
  end

  defp send_aggregated_notification(aggregated) do
    Logger.info("Sending aggregated notification for #{length(aggregated)} alert types")
    {:ok, :sent}
  end

  defp mark_alerts_as_aggregated(alerts) do
    Enum.each(alerts, fn alert ->
      Logger.debug("Marking alert #{alert.id} as aggregated")
    end)
  end

  # Private Functions - Storage

  defp store_delivery_record(alert, _result) do
    # In production, store in database
    Logger.debug("Stored delivery record for alert #{alert.id}")
    :ok
  end

  defp schedule_acknowledgment_check(alert) do
    # Check if alert was acknowledged after 5 minutes
    %{
      alert_id: alert.id,
      action: "check_acknowledgment"
    }
    |> __MODULE__.new(schedule_in: 300)
    |> Oban.insert()
  end

  # Private Functions - History

  defp fetch_alert_history(_perimeter_id, _type) do
    # In production, query from database
    []
  end

  defp calculate_frequency(history) when length(history) < 2, do: :rare

  defp calculate_frequency(history) do
    recent = Enum.take(history, 10)
    # Calculate actual span in production
    days_span = 7

    rate = length(recent) / days_span

    cond do
      rate > 5 -> :very_frequent
      rate > 2 -> :frequent
      rate > 0.5 -> :occasional
      true -> :rare
    end
  end

  defp find_related_alerts(_alert) do
    # In production, use correlation engine
    []
  end

  defp load_alert_policies(_perimeter_id) do
    # In production, load from configuration
    %{
      suppression_rules: [],
      throttling: %{enabled: false}
    }
  end

  defp count_recent_alerts(_perimeter_id, _minutes) do
    # In production, query from database
    0
  end

  # Private Functions - Formatting

  defp format_webhook_payload(alert, _channel) do
    %{
      id: alert.id,
      type: alert.type,
      severity: alert.severity,
      message: alert.message,
      details: alert.details,
      timestamp: alert.timestamp,
      perimeter_id: alert.perimeter_id,
      business_impact: Map.get(alert, :business_impact),
      recommended_actions: Map.get(alert, :recommended_actions)
    }
  end

  defp format_slack_payload(alert) do
    %{
      text: "🚨 Alert: #{alert.message}",
      attachments: [
        %{
          color: severity_to_color(alert.severity),
          fields: [
            %{title: "Severity", value: alert.severity, short: true},
            %{title: "Type", value: alert.type, short: true},
            %{title: "Perimeter", value: alert.perimeter_id, short: true},
            %{title: "Time", value: DateTime.to_iso8601(alert.timestamp), short: true}
          ],
          actions: generate_slack_actions(alert)
        }
      ]
    }
  end

  defp severity_to_color(:critical), do: "#FF0000"
  defp severity_to_color(:high), do: "#FFA500"
  defp severity_to_color(:medium), do: "#FFFF00"
  defp severity_to_color(:low), do: "#0000FF"
  defp severity_to_color(_), do: "#808080"

  defp generate_slack_actions(alert) do
    [
      %{
        type: "button",
        text: "Acknowledge",
        value: "ack_#{alert.id}",
        style: "primary"
      },
      %{
        type: "button",
        text: "View Details",
        value: "view_#{alert.id}"
      },
      %{
        type: "button",
        text: "Suppress",
        value: "suppress_#{alert.id}",
        style: "danger"
      }
    ]
  end

  defp generate_recommended_actions(:vulnerability, :critical, _details) do
    [
      "Immediately patch affected systems",
      "Isolate vulnerable assets if patch unavailable",
      "Review logs for exploitation attempts",
      "Notify security team"
    ]
  end

  defp generate_recommended_actions(:exposure_change, :high, _details) do
    [
      "Review newly exposed assets",
      "Verify firewall configurations",
      "Check for unintended public access",
      "Update access control lists"
    ]
  end

  defp generate_recommended_actions(:network_change, _, _details) do
    [
      "Verify port changes are authorized",
      "Review network segmentation",
      "Update network documentation"
    ]
  end

  defp generate_recommended_actions(_, _, _) do
    ["Review alert details", "Take appropriate action"]
  end
end
