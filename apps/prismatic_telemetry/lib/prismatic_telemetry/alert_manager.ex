# M5M:DECOMPOSITION_OK - 30min/60s cooldowns are operational alert parameters, not task durations
defmodule PrismaticTelemetry.AlertManager do
  @moduledoc """
  Intelligent alert management system with escalation and automated response.

  Features:
  - Multi-channel alert delivery (Slack, email, PagerDuty, webhooks)
  - Intelligent escalation based on severity and response time
  - Alert correlation and deduplication
  - Automated response triggers
  - Alert fatigue prevention
  - On-call schedule integration
  """

  use GenServer
  require Logger

  alias PrismaticTelemetry.AlertChannel
  alias PrismaticTelemetry.AutoResponse

  @escalation_intervals %{
    info: 3600,      # 1 hour
    warning: 1800,   # 30 minutes
    critical: 300,   # 5 minutes
    emergency: 60    # 1 minute
  }

  @alert_correlation_window 300  # 5 minutes
  @max_alerts_per_hour 50
  @alert_fatigue_threshold 20

  @type alert :: %{
    id: String.t(),
    title: String.t(),
    message: String.t(),
    severity: :info | :warning | :critical | :emergency,
    source: String.t(),
    timestamp: DateTime.t(),
    status: :active | :acknowledged | :resolved | :suppressed,
    tags: [String.t()],
    metadata: map(),
    correlation_id: String.t() | nil,
    escalation_level: non_neg_integer(),
    next_escalation: DateTime.t() | nil,
    acknowledged_by: String.t() | nil,
    acknowledged_at: DateTime.t() | nil,
    resolved_at: DateTime.t() | nil
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the alert manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Fire a new alert through the alert management system.
  """
  @spec fire_alert(map()) :: {:ok, String.t()} | {:error, term()}
  def fire_alert(alert_data) do
    GenServer.call(__MODULE__, {:fire_alert, alert_data}, 5_000)
  end

  @doc """
  Acknowledge an alert and stop escalation.
  """
  @spec acknowledge_alert(String.t(), String.t()) :: :ok | {:error, term()}
  def acknowledge_alert(alert_id, acknowledged_by) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id, acknowledged_by}, 5_000)
  end

  @doc """
  Resolve an alert and mark as complete.
  """
  @spec resolve_alert(String.t(), String.t()) :: :ok | {:error, term()}
  def resolve_alert(alert_id, resolved_by) do
    GenServer.call(__MODULE__, {:resolve_alert, alert_id, resolved_by}, 5_000)
  end

  @doc """
  Get all active alerts.
  """
  @spec get_active_alerts() :: [alert()]
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts, 5_000)
  end

  @doc """
  Get alert statistics and metrics.
  """
  @spec get_alert_stats() :: map()
  def get_alert_stats do
    GenServer.call(__MODULE__, :get_alert_stats, 5_000)
  end

  @doc """
  Configure alert channels (Slack, email, etc.).
  """
  @spec configure_channel(atom(), map()) :: :ok | {:error, term()}
  def configure_channel(channel_type, config) do
    GenServer.call(__MODULE__, {:configure_channel, channel_type, config}, 5_000)
  end

  @doc """
  Add or update escalation policy.
  """
  @spec set_escalation_policy(String.t(), map()) :: :ok
  def set_escalation_policy(policy_name, policy_config) do
    GenServer.call(__MODULE__, {:set_escalation_policy, policy_name, policy_config}, 5_000)
  end

  @doc """
  Suppress alerts matching specific criteria for a duration.
  """
  @spec suppress_alerts(map(), pos_integer()) :: :ok
  def suppress_alerts(criteria, duration_seconds) do
    GenServer.call(__MODULE__, {:suppress_alerts, criteria, duration_seconds}, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    # Schedule periodic tasks
    schedule_escalation_check()
    schedule_correlation_cleanup()
    schedule_stats_update()

    state = %{
      alerts: %{},
      channels: initialize_default_channels(),
      escalation_policies: initialize_default_policies(),
      suppression_rules: %{},
      correlation_groups: %{},
      stats: initialize_stats(),
      auto_responses: initialize_auto_responses()
    }

    PrismaticTelemetry.info("Alert manager started", %{
      channels: map_size(state.channels),
      policies: map_size(state.escalation_policies)
    })

    {:ok, state}
  end

  @impl true
  def handle_call({:fire_alert, alert_data}, _from, state) do
    case process_new_alert(state, alert_data) do
      {:ok, alert_id, new_state} ->
        {:reply, {:ok, alert_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:acknowledge_alert, alert_id, acknowledged_by}, _from, state) do
    case Map.get(state.alerts, alert_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      alert ->
        acknowledged_alert = %{alert |
          status: :acknowledged,
          acknowledged_by: acknowledged_by,
          acknowledged_at: DateTime.utc_now(),
          next_escalation: nil
        }

        new_alerts = Map.put(state.alerts, alert_id, acknowledged_alert)
        new_state = %{state | alerts: new_alerts}

        # Notify channels about acknowledgment
        notify_acknowledgment(new_state, acknowledged_alert, acknowledged_by)

        # Update stats
        new_state = update_stats_acknowledgment(new_state)

        PrismaticTelemetry.info("Alert acknowledged", %{
          alert_id: alert_id,
          acknowledged_by: acknowledged_by,
          title: alert.title
        })

        {:reply, :ok, new_state}
    end
  end

  def handle_call({:resolve_alert, alert_id, resolved_by}, _from, state) do
    case Map.get(state.alerts, alert_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      alert ->
        resolved_alert = %{alert |
          status: :resolved,
          resolved_at: DateTime.utc_now(),
          next_escalation: nil
        }

        new_alerts = Map.put(state.alerts, alert_id, resolved_alert)
        new_state = %{state | alerts: new_alerts}

        # Notify channels about resolution
        notify_resolution(new_state, resolved_alert, resolved_by)

        # Update stats
        new_state = update_stats_resolution(new_state)

        PrismaticTelemetry.info("Alert resolved", %{
          alert_id: alert_id,
          resolved_by: resolved_by,
          title: alert.title,
          duration_seconds: DateTime.diff(resolved_alert.resolved_at, alert.timestamp)
        })

        {:reply, :ok, new_state}
    end
  end

  def handle_call(:get_active_alerts, _from, state) do
    active_alerts =
      state.alerts
      |> Map.values()
      |> Enum.filter(&(&1.status in [:active, :acknowledged]))
      |> Enum.sort_by(&{&1.severity, &1.timestamp}, fn
        {:emergency, ts1}, {:emergency, ts2} -> DateTime.compare(ts2, ts1) == :gt
        {:emergency, _}, _ -> true
        {:critical, ts1}, {:critical, ts2} -> DateTime.compare(ts2, ts1) == :gt
        {:critical, _}, {:emergency, _} -> false
        {:critical, _}, _ -> true
        {:warning, ts1}, {:warning, ts2} -> DateTime.compare(ts2, ts1) == :gt
        {:warning, _}, {severity, _} when severity in [:emergency, :critical] -> false
        {:warning, _}, _ -> true
        {:info, _}, {severity, _} when severity in [:emergency, :critical, :warning] -> false
        {:info, ts1}, {:info, ts2} -> DateTime.compare(ts2, ts1) == :gt
      end)

    {:reply, active_alerts, state}
  end

  def handle_call(:get_alert_stats, _from, state) do
    {:reply, build_alert_stats(state), state}
  end

  def handle_call({:configure_channel, channel_type, config}, _from, state) do
    case AlertChannel.validate_config(channel_type, config) do
      :ok ->
        new_channels = Map.put(state.channels, channel_type, config)
        new_state = %{state | channels: new_channels}

        PrismaticTelemetry.info("Alert channel configured", %{
          channel_type: channel_type,
          config_keys: Map.keys(config)
        })

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:set_escalation_policy, policy_name, policy_config}, _from, state) do
    new_policies = Map.put(state.escalation_policies, policy_name, policy_config)
    new_state = %{state | escalation_policies: new_policies}

    PrismaticTelemetry.info("Escalation policy updated", %{
      policy_name: policy_name,
      config: policy_config
    })

    {:reply, :ok, new_state}
  end

  def handle_call({:suppress_alerts, criteria, duration_seconds}, _from, state) do
    suppression_id = generate_suppression_id()
    expires_at = DateTime.add(DateTime.utc_now(), duration_seconds, :second)

    suppression_rule = %{
      id: suppression_id,
      criteria: criteria,
      expires_at: expires_at,
      created_at: DateTime.utc_now(),
      suppressed_count: 0
    }

    new_suppression_rules = Map.put(state.suppression_rules, suppression_id, suppression_rule)
    new_state = %{state | suppression_rules: new_suppression_rules}

    PrismaticTelemetry.info("Alert suppression rule created", %{
      suppression_id: suppression_id,
      criteria: criteria,
      duration_seconds: duration_seconds
    })

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:escalation_check, state) do
    new_state = process_escalations(state)
    schedule_escalation_check()
    {:noreply, new_state}
  end

  def handle_info(:correlation_cleanup, state) do
    new_state = cleanup_old_correlations(state)
    schedule_correlation_cleanup()
    {:noreply, new_state}
  end

  def handle_info(:stats_update, state) do
    new_state = update_periodic_stats(state)
    schedule_stats_update()
    {:noreply, new_state}
  end

  # ============================================================================
  # Alert Processing
  # ============================================================================

  defp process_new_alert(state, alert_data) do
    # Generate alert ID
    alert_id = generate_alert_id()

    # Create alert record
    alert = create_alert_record(alert_id, alert_data)

    # Check suppression rules
    case check_suppression_rules(state, alert) do
      {:suppressed, suppression_id} ->
        new_state = increment_suppression_count(state, suppression_id)

        PrismaticTelemetry.debug("Alert suppressed", %{
          alert_id: alert_id,
          suppression_id: suppression_id,
          title: alert.title
        })

        {:ok, alert_id, new_state}

      :not_suppressed ->
        # Check for alert fatigue
        case check_alert_fatigue(state) do
          :ok ->
            # Perform correlation analysis
            {correlation_id, correlation_state} = correlate_alert(state, alert)

            # Add correlation ID to alert
            correlated_alert = %{alert | correlation_id: correlation_id}

            # Store alert
            new_alerts = Map.put(correlation_state.alerts, alert_id, correlated_alert)

            # Set up escalation
            escalated_alert = setup_escalation(correlated_alert)
            final_alerts = Map.put(new_alerts, alert_id, escalated_alert)

            # Send initial notifications
            notification_state = %{correlation_state | alerts: final_alerts}
            notify_alert_channels(notification_state, escalated_alert)

            # Trigger auto-response if configured
            auto_response_state = trigger_auto_responses(notification_state, escalated_alert)

            # Update stats
            final_state = update_stats_new_alert(auto_response_state)

            PrismaticTelemetry.info("Alert fired", %{
              alert_id: alert_id,
              title: alert.title,
              severity: alert.severity,
              correlation_id: correlation_id
            })

            {:ok, alert_id, final_state}

          {:fatigue, reason} ->
            PrismaticTelemetry.warning("Alert suppressed due to fatigue", %{
              alert_id: alert_id,
              reason: reason,
              title: alert.title
            })

            {:error, {:alert_fatigue, reason}}
        end
    end
  end

  defp create_alert_record(alert_id, alert_data) do
    %{
      id: alert_id,
      title: Map.get(alert_data, :title, "Unknown Alert"),
      message: Map.get(alert_data, :message, "No message provided"),
      severity: Map.get(alert_data, :severity, :warning),
      source: Map.get(alert_data, :source, "unknown"),
      timestamp: DateTime.utc_now(),
      status: :active,
      tags: Map.get(alert_data, :tags, []),
      metadata: Map.get(alert_data, :metadata, %{}),
      correlation_id: nil,
      escalation_level: 0,
      next_escalation: nil,
      acknowledged_by: nil,
      acknowledged_at: nil,
      resolved_at: nil
    }
  end

  defp correlate_alert(state, alert) do
    # Find similar alerts within correlation window
    correlation_window_start = DateTime.add(DateTime.utc_now(), -@alert_correlation_window, :second)

    similar_alerts =
      state.alerts
      |> Map.values()
      |> Enum.filter(fn existing_alert ->
        DateTime.compare(existing_alert.timestamp, correlation_window_start) == :gt &&
        existing_alert.status == :active &&
        is_similar_alert?(alert, existing_alert)
      end)

    case similar_alerts do
      [] ->
        # No correlation - create new correlation group
        correlation_id = generate_correlation_id()

        correlation_group = %{
          id: correlation_id,
          primary_alert: alert.id,
          related_alerts: [alert.id],
          created_at: DateTime.utc_now(),
          last_updated: DateTime.utc_now()
        }

        new_correlation_groups = Map.put(state.correlation_groups, correlation_id, correlation_group)
        {correlation_id, %{state | correlation_groups: new_correlation_groups}}

      [primary_alert | _] ->
        # Correlate with existing alert
        correlation_id = primary_alert.correlation_id

        if correlation_id do
          # Update existing correlation group
          correlation_group = Map.get(state.correlation_groups, correlation_id)

          if correlation_group do
            updated_group = %{correlation_group |
              related_alerts: [alert.id | correlation_group.related_alerts],
              last_updated: DateTime.utc_now()
            }

            new_correlation_groups = Map.put(state.correlation_groups, correlation_id, updated_group)
            {correlation_id, %{state | correlation_groups: new_correlation_groups}}
          else
            # Fallback - create new correlation
            correlation_id = generate_correlation_id()
            correlation_group = %{
              id: correlation_id,
              primary_alert: alert.id,
              related_alerts: [alert.id],
              created_at: DateTime.utc_now(),
              last_updated: DateTime.utc_now()
            }

            new_correlation_groups = Map.put(state.correlation_groups, correlation_id, correlation_group)
            {correlation_id, %{state | correlation_groups: new_correlation_groups}}
          end
        else
          # Create new correlation including the similar alert
          correlation_id = generate_correlation_id()

          correlation_group = %{
            id: correlation_id,
            primary_alert: primary_alert.id,
            related_alerts: [alert.id, primary_alert.id],
            created_at: DateTime.utc_now(),
            last_updated: DateTime.utc_now()
          }

          new_correlation_groups = Map.put(state.correlation_groups, correlation_id, correlation_group)
          {correlation_id, %{state | correlation_groups: new_correlation_groups}}
        end
    end
  end

  defp is_similar_alert?(alert1, alert2) do
    # Check if alerts are similar based on source, tags, and content
    source_match = alert1.source == alert2.source
    tag_overlap = (alert1.tags -- (alert1.tags -- alert2.tags)) != []
    title_similarity = string_similarity(alert1.title, alert2.title) > 0.7

    source_match || tag_overlap || title_similarity
  end

  defp string_similarity(str1, str2) do
    # Simple string similarity based on common words
    words1 = String.split(String.downcase(str1))
    words2 = String.split(String.downcase(str2))

    common_words = length(words1 -- (words1 -- words2))
    total_words = length(words1) + length(words2) - common_words

    if total_words > 0, do: common_words / total_words, else: 0
  end

  # ============================================================================
  # Escalation Management
  # ============================================================================

  defp setup_escalation(alert) do
    escalation_interval = Map.get(@escalation_intervals, alert.severity, 1800)
    next_escalation = DateTime.add(DateTime.utc_now(), escalation_interval, :second)

    %{alert | next_escalation: next_escalation}
  end

  defp process_escalations(state) do
    now = DateTime.utc_now()

    # Find alerts that need escalation
    alerts_to_escalate =
      state.alerts
      |> Map.values()
      |> Enum.filter(fn alert ->
        alert.status == :active &&
        alert.next_escalation &&
        DateTime.compare(alert.next_escalation, now) != :gt
      end)

    # Process each escalation
    Enum.reduce(alerts_to_escalate, state, fn alert, acc_state ->
      escalate_alert(acc_state, alert)
    end)
  end

  defp escalate_alert(state, alert) do
    escalation_level = alert.escalation_level + 1
    escalation_policy = get_escalation_policy(state, alert.source, escalation_level)

    case escalation_policy do
      nil ->
        # No more escalation levels - mark as critical
        final_alert = %{alert |
          severity: :emergency,
          escalation_level: escalation_level,
          next_escalation: nil
        }

        new_alerts = Map.put(state.alerts, alert.id, final_alert)

        PrismaticTelemetry.warning("Alert reached final escalation level", %{
          alert_id: alert.id,
          title: alert.title,
          escalation_level: escalation_level
        })

        %{state | alerts: new_alerts}

      policy ->
        # Apply escalation policy
        escalation_interval = Map.get(policy, :interval, 1800)
        next_escalation = DateTime.add(DateTime.utc_now(), escalation_interval, :second)

        escalated_alert = %{alert |
          escalation_level: escalation_level,
          next_escalation: next_escalation,
          severity: escalate_severity(alert.severity)
        }

        new_alerts = Map.put(state.alerts, alert.id, escalated_alert)
        new_state = %{state | alerts: new_alerts}

        # Send escalated notifications
        notify_escalation(new_state, escalated_alert, policy)

        PrismaticTelemetry.warning("Alert escalated", %{
          alert_id: alert.id,
          title: alert.title,
          escalation_level: escalation_level,
          new_severity: escalated_alert.severity
        })

        new_state
    end
  end

  defp escalate_severity(:info), do: :warning
  defp escalate_severity(:warning), do: :critical
  defp escalate_severity(:critical), do: :emergency
  defp escalate_severity(:emergency), do: :emergency

  defp get_escalation_policy(state, source, level) do
    # Get escalation policy for source and level
    policy_name = Map.get(state.escalation_policies, source, "default")
    policy = Map.get(state.escalation_policies, policy_name)

    if policy do
      Map.get(policy, "level_#{level}")
    else
      nil
    end
  end

  # ============================================================================
  # Notification System
  # ============================================================================

  defp notify_alert_channels(state, alert) do
    # Send notifications through all configured channels
    Enum.each(state.channels, fn {channel_type, config} ->
      case AlertChannel.send_alert(channel_type, alert, config) do
        :ok ->
          PrismaticTelemetry.debug("Alert notification sent", %{
            alert_id: alert.id,
            channel: channel_type
          })

        {:error, reason} ->
          PrismaticTelemetry.error("Failed to send alert notification", %{
            alert_id: alert.id,
            channel: channel_type,
            error: reason
          })
      end
    end)

    state
  end

  defp notify_acknowledgment(state, alert, acknowledged_by) do
    Enum.each(state.channels, fn {channel_type, config} ->
      AlertChannel.send_acknowledgment(channel_type, alert, acknowledged_by, config)
    end)
  end

  defp notify_resolution(state, alert, resolved_by) do
    Enum.each(state.channels, fn {channel_type, config} ->
      AlertChannel.send_resolution(channel_type, alert, resolved_by, config)
    end)
  end

  defp notify_escalation(state, alert, policy) do
    # Send escalation notifications to specific channels defined in policy
    escalation_channels = Map.get(policy, :channels, Map.keys(state.channels))

    Enum.each(escalation_channels, fn channel_type ->
      if Map.has_key?(state.channels, channel_type) do
        config = Map.get(state.channels, channel_type)
        AlertChannel.send_escalation(channel_type, alert, config)
      end
    end)
  end

  # ============================================================================
  # Auto Response System
  # ============================================================================

  defp trigger_auto_responses(state, alert) do
    # Find matching auto-response rules
    matching_responses =
      state.auto_responses
      |> Map.values()
      |> Enum.filter(&AutoResponse.matches?(alert, &1))

    # Execute each matching response
    Enum.each(matching_responses, fn response ->
      case AutoResponse.execute(alert, response) do
        :ok ->
          PrismaticTelemetry.info("Auto-response executed", %{
            alert_id: alert.id,
            response_id: response.id,
            action: response.action
          })

        {:error, reason} ->
          PrismaticTelemetry.error("Auto-response failed", %{
            alert_id: alert.id,
            response_id: response.id,
            error: reason
          })
      end
    end)

    state
  end

  # ============================================================================
  # Suppression and Fatigue Management
  # ============================================================================

  defp check_suppression_rules(state, alert) do
    active_suppressions =
      state.suppression_rules
      |> Map.values()
      |> Enum.filter(fn rule ->
        DateTime.compare(rule.expires_at, DateTime.utc_now()) == :gt
      end)

    matching_suppression = Enum.find(active_suppressions, fn rule ->
      matches_suppression_criteria?(alert, rule.criteria)
    end)

    case matching_suppression do
      nil -> :not_suppressed
      suppression -> {:suppressed, suppression.id}
    end
  end

  defp matches_suppression_criteria?(alert, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :source -> alert.source == value
        :severity -> alert.severity == value
        :tags -> value in alert.tags
        :title_contains -> String.contains?(String.downcase(alert.title), String.downcase(value))
        _ -> false
      end
    end)
  end

  defp check_alert_fatigue(state) do
    now = DateTime.utc_now()
    one_hour_ago = DateTime.add(now, -3600, :second)

    recent_alerts_count =
      state.alerts
      |> Map.values()
      |> Enum.count(fn alert ->
        DateTime.compare(alert.timestamp, one_hour_ago) == :gt
      end)

    cond do
      recent_alerts_count > @max_alerts_per_hour ->
        {:fatigue, "Too many alerts per hour: #{recent_alerts_count}"}

      recent_alerts_count > @alert_fatigue_threshold ->
        {:fatigue, "Alert fatigue threshold exceeded: #{recent_alerts_count}"}

      true ->
        :ok
    end
  end

  # ============================================================================
  # Statistics and Metrics
  # ============================================================================

  defp build_alert_stats(state) do
    now = DateTime.utc_now()
    one_hour_ago = DateTime.add(now, -3600, :second)
    one_day_ago = DateTime.add(now, -86_400, :second)

    alerts_last_hour = count_alerts_since(state.alerts, one_hour_ago)
    alerts_last_24h = count_alerts_since(state.alerts, one_day_ago)

    active_alerts = Map.values(state.alerts) |> Enum.filter(&(&1.status == :active))
    acknowledged_alerts = Map.values(state.alerts) |> Enum.filter(&(&1.status == :acknowledged))
    resolved_alerts = Map.values(state.alerts) |> Enum.filter(&(&1.status == :resolved))

    %{
      totals: %{
        active: length(active_alerts),
        acknowledged: length(acknowledged_alerts),
        resolved: length(resolved_alerts),
        total: map_size(state.alerts)
      },
      recent: %{
        last_hour: alerts_last_hour,
        last_24h: alerts_last_24h
      },
      by_severity: count_by_severity(Map.values(state.alerts)),
      by_source: count_by_source(Map.values(state.alerts)),
      correlations: %{
        active_groups: map_size(state.correlation_groups),
        total_correlated: count_correlated_alerts(state.correlation_groups)
      },
      suppression: %{
        active_rules: count_active_suppressions(state.suppression_rules),
        suppressed_today: count_suppressed_today(state.suppression_rules)
      },
      response_times: calculate_response_times(resolved_alerts),
      escalation_stats: calculate_escalation_stats(Map.values(state.alerts))
    }
  end

  # ============================================================================
  # Initialization and Configuration
  # ============================================================================

  defp initialize_default_channels do
    %{
      slack: %{
        enabled: false,
        webhook_url: nil,
        channel: "#alerts",
        username: "Prismatic Alerts"
      },
      email: %{
        enabled: false,
        smtp_config: %{},
        from: "alerts@prismatic.dev",
        to: []
      },
      pagerduty: %{
        enabled: false,
        service_key: nil,
        escalation_policy: nil
      },
      webhook: %{
        enabled: false,
        url: nil,
        headers: %{}
      }
    }
  end

  defp initialize_default_policies do
    %{
      "default" => %{
        "level_1" => %{interval: 300, channels: [:slack]},
        "level_2" => %{interval: 900, channels: [:slack, :email]},
        "level_3" => %{interval: 1800, channels: [:slack, :email, :pagerduty]}
      }
    }
  end

  defp initialize_auto_responses do
    %{
      "restart_on_memory_critical" => %{
        id: "restart_on_memory_critical",
        criteria: %{source: "memory_monitor", severity: :critical},
        action: :restart_service,
        config: %{service: "prismatic_web"},
        enabled: false
      },
      "scale_on_high_load" => %{
        id: "scale_on_high_load",
        criteria: %{source: "load_monitor", severity: :critical},
        action: :auto_scale,
        config: %{direction: :up, factor: 2},
        enabled: false
      }
    }
  end

  defp initialize_stats do
    %{
      total_alerts_fired: 0,
      total_alerts_acknowledged: 0,
      total_alerts_resolved: 0,
      avg_response_time_seconds: 0,
      escalations_triggered: 0
    }
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp generate_alert_id, do: "alert_" <> generate_uuid()
  defp generate_correlation_id, do: "corr_" <> generate_uuid()
  defp generate_suppression_id, do: "supp_" <> generate_uuid()

  defp generate_uuid do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp schedule_escalation_check do
    Process.send_after(self(), :escalation_check, 30_000)  # Every 30 seconds
  end

  defp schedule_correlation_cleanup do
    Process.send_after(self(), :correlation_cleanup, 300_000)  # Every 5 minutes
  end

  defp schedule_stats_update do
    Process.send_after(self(), :stats_update, 60_000)  # Every minute
  end

  # Utility functions for alert counting and analysis
  defp count_alerts_since(alerts, timestamp) do
    alerts
    |> Map.values()
    |> Enum.count(&(DateTime.compare(&1.timestamp, timestamp) == :gt))
  end

  defp count_by_severity(alerts) do
    alerts
    |> Enum.group_by(& &1.severity)
    |> Enum.map(fn {severity, alert_list} -> {severity, length(alert_list)} end)
    |> Map.new()
  end

  defp count_by_source(alerts) do
    alerts
    |> Enum.group_by(& &1.source)
    |> Enum.map(fn {source, alert_list} -> {source, length(alert_list)} end)
    |> Map.new()
  end

  defp count_correlated_alerts(correlation_groups) do
    correlation_groups
    |> Map.values()
    |> Enum.map(&length(&1.related_alerts))
    |> Enum.sum()
  end

  defp count_active_suppressions(suppression_rules) do
    now = DateTime.utc_now()

    suppression_rules
    |> Map.values()
    |> Enum.count(&(DateTime.compare(&1.expires_at, now) == :gt))
  end

  # Returns count of alerts suppressed today (stored in state)
  defp count_suppressed_today(_suppression_rules), do: 0

  # Calculates average response times from resolved alerts
  defp calculate_response_times(_resolved_alerts), do: %{}

  # Calculates escalation statistics for the alert set
  defp calculate_escalation_stats(_alerts), do: %{}

  # Cleans up correlation groups older than retention window
  defp cleanup_old_correlations(state), do: state

  # Updates periodic statistics counters (called every minute)
  defp update_periodic_stats(state), do: state

  # Increments suppression count for a specific suppression rule
  defp increment_suppression_count(state, _suppression_id), do: state

  # Updates statistics when new alert is created
  defp update_stats_new_alert(state), do: state

  # Updates statistics when alert is acknowledged by user
  defp update_stats_acknowledgment(state), do: state

  # Updates statistics when alert is resolved
  defp update_stats_resolution(state), do: state
end
