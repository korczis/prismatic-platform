defmodule PrismaticWeb.Security.SecurityMonitoring do
  @moduledoc """
  Real-time security event monitoring and alerting system.

  This GenServer monitors security events across the platform and provides:
  - Real-time threat detection
  - Automated incident response
  - Security metrics collection
  - Alert escalation
  - Attack pattern analysis

  ## Security Events

  The system monitors these event types:
  - `:failed_login` - Failed authentication attempts
  - `:injection_attempt` - SQL/XSS/Command injection attempts
  - `:privilege_escalation_attempt` - Unauthorized privilege escalation
  - `:unusual_access_pattern` - Abnormal user behavior
  - `:data_exfiltration_attempt` - Suspicious data access
  - `:rate_limit_exceeded` - Rate limiting violations
  - `:suspicious_ip_activity` - Malicious IP behavior
  - `:brute_force_attack` - Coordinated attack attempts
  - `:new_device_access` - Access from unrecognized devices

  ## Usage

      # Log a security event
      SecurityMonitoring.log_security_event(:failed_login, %{
        user_id: "user123",
        ip: "192.168.1.100",
        user_agent: "Mozilla/5.0...",
        timestamp: System.system_time(:millisecond)
      })

      # Get security metrics
      metrics = SecurityMonitoring.get_security_metrics()

      # Get recent events
      events = SecurityMonitoring.get_recent_events(limit: 50)

  ## Configuration

      config :prismatic_web, :security_monitoring,
        enable_real_time_alerts: true,
        alert_thresholds: %{
          failed_login: 5,
          injection_attempt: 1,
          brute_force_attack: 3
        },
        retention_hours: 72
  """

  use GenServer

  alias PrismaticWeb.Security.IncidentResponse

  require Logger

  @security_events [
    :failed_login,
    :injection_attempt,
    :privilege_escalation_attempt,
    :unusual_access_pattern,
    :data_exfiltration_attempt,
    :rate_limit_exceeded,
    :suspicious_ip_activity,
    :brute_force_attack,
    :new_device_access,
    :configuration_change,
    :unauthorized_api_access,
    :malware_detected
  ]

  @event_severities %{
    failed_login: :low,
    injection_attempt: :high,
    privilege_escalation_attempt: :critical,
    unusual_access_pattern: :medium,
    data_exfiltration_attempt: :critical,
    rate_limit_exceeded: :medium,
    suspicious_ip_activity: :high,
    brute_force_attack: :high,
    new_device_access: :medium,
    configuration_change: :medium,
    unauthorized_api_access: :high,
    malware_detected: :critical
  }

  @alert_thresholds %{
    # 10 failures in window
    failed_login: 10,
    # Any injection attempt
    injection_attempt: 1,
    # Any privilege escalation
    privilege_escalation_attempt: 1,
    # 3 coordinated attacks
    brute_force_attack: 3,
    # 5 suspicious actions
    suspicious_ip_activity: 5
  }

  # State structure
  defstruct events: [],
            metrics: %{},
            blocked_ips: MapSet.new(),
            threat_patterns: %{},
            alert_cache: %{},
            last_cleanup: nil,
            config: %{}

  ## Client API

  @doc """
  Starts the security monitoring GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs a security event for monitoring and analysis.

  ## Examples

      SecurityMonitoring.log_security_event(:failed_login, %{
        user_id: "user123",
        ip: "10.0.1.100",
        timestamp: System.system_time(:millisecond)
      })
  """
  @spec log_security_event(atom(), map()) :: :ok
  def log_security_event(event_type, metadata \\ %{}) when event_type in @security_events do
    GenServer.cast(__MODULE__, {:log_event, event_type, metadata, System.system_time(:millisecond)})
  end

  @doc """
  Gets current security metrics.
  """
  @spec get_security_metrics() :: map()
  def get_security_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Gets recent security events.
  """
  @spec get_recent_events(keyword()) :: [map()]
  def get_recent_events(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    # 1 hour
    since = Keyword.get(opts, :since, System.system_time(:millisecond) - 3600 * 1000)
    GenServer.call(__MODULE__, {:get_events, limit, since}, 5_000)
  end

  @doc """
  Gets list of currently blocked IPs.
  """
  @spec get_blocked_ips() :: [String.t()]
  def get_blocked_ips do
    GenServer.call(__MODULE__, :get_blocked_ips, 5_000)
  end

  @doc """
  Manually blocks an IP address.
  """
  @spec block_ip(String.t(), keyword()) :: :ok | {:error, term()}
  def block_ip(ip_address, opts \\ []) when is_binary(ip_address) do
    duration = Keyword.get(opts, :duration_minutes, 60)
    reason = Keyword.get(opts, :reason, "manual_block")
    GenServer.call(__MODULE__, {:block_ip, ip_address, duration, reason}, 5_000)
  end

  @doc """
  Unblocks an IP address.
  """
  @spec unblock_ip(String.t()) :: :ok
  def unblock_ip(ip_address) when is_binary(ip_address) do
    GenServer.call(__MODULE__, {:unblock_ip, ip_address}, 5_000)
  end

  @doc """
  Gets security dashboard data for LiveView.
  """
  @spec get_dashboard_data() :: map()
  def get_dashboard_data do
    GenServer.call(__MODULE__, :get_dashboard_data, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Schedule periodic cleanup
    # Every minute
    Process.send_after(self(), :cleanup_old_events, 60_000)

    # Subscribe to telemetry events
    :telemetry.attach_many(
      "security-monitoring",
      [
        [:phoenix, :endpoint, :stop],
        [:prismatic_web, :auth, :failed_login],
        [:prismatic_web, :security, :threat_detected]
      ],
      &__MODULE__.handle_telemetry_event/4,
      %{monitoring_pid: self()}
    )

    state = %__MODULE__{
      config: get_config(),
      last_cleanup: System.system_time(:millisecond)
    }

    Logger.info("Security monitoring started with config: #{inspect(state.config)}")
    {:ok, state}
  end

  @impl true
  def handle_cast({:log_event, event_type, metadata, timestamp}, state) do
    event = %{
      id: Ecto.UUID.generate(),
      type: event_type,
      severity: Map.get(@event_severities, event_type, :medium),
      metadata: metadata,
      timestamp: timestamp
    }

    # Add to events list
    # Keep last 1000 events
    updated_events = Enum.take([event | state.events], 1000)

    # Update metrics
    updated_metrics = update_metrics(state.metrics, event)

    # Check for threats
    new_state =
      %{state | events: updated_events, metrics: updated_metrics}
      |> check_for_threats(event)
      |> maybe_trigger_alerts(event)

    # Log the event
    Logger.warning("Security event: #{event_type}",
      event_id: event.id,
      severity: event.severity,
      metadata: event.metadata,
      timestamp: event.timestamp
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl true
  def handle_call({:get_events, limit, since}, _from, state) do
    filtered_events =
      state.events
      |> Enum.filter(&(&1.timestamp >= since))
      |> Enum.take(limit)

    {:reply, filtered_events, state}
  end

  @impl true
  def handle_call(:get_blocked_ips, _from, state) do
    blocked_list = MapSet.to_list(state.blocked_ips)
    {:reply, blocked_list, state}
  end

  @impl true
  def handle_call({:block_ip, ip_address, duration_minutes, reason}, _from, state) do
    # Add to blocked IPs
    updated_blocked = MapSet.put(state.blocked_ips, ip_address)

    # Schedule unblocking
    unblock_time = duration_minutes * 60 * 1000
    Process.send_after(self(), {:auto_unblock, ip_address}, unblock_time)

    # Log the block
    Logger.warning("IP address blocked",
      ip: ip_address,
      duration_minutes: duration_minutes,
      reason: reason,
      timestamp: System.system_time(:millisecond)
    )

    {:reply, :ok, %{state | blocked_ips: updated_blocked}}
  end

  @impl true
  def handle_call({:unblock_ip, ip_address}, _from, state) do
    updated_blocked = MapSet.delete(state.blocked_ips, ip_address)

    Logger.info("IP address unblocked",
      ip: ip_address,
      timestamp: System.system_time(:millisecond)
    )

    {:reply, :ok, %{state | blocked_ips: updated_blocked}}
  end

  @impl true
  def handle_call(:get_dashboard_data, _from, state) do
    now = System.system_time(:millisecond)
    last_hour = now - 3600 * 1000
    last_24h = now - 24 * 3600 * 1000

    recent_events = Enum.filter(state.events, &(&1.timestamp >= last_hour))
    daily_events = Enum.filter(state.events, &(&1.timestamp >= last_24h))

    dashboard_data = %{
      total_events_last_hour: length(recent_events),
      total_events_last_24h: length(daily_events),
      blocked_ips_count: MapSet.size(state.blocked_ips),
      critical_events_last_hour: count_by_severity(recent_events, :critical),
      high_events_last_hour: count_by_severity(recent_events, :high),
      top_threat_types: get_top_threat_types(recent_events, 5),
      threat_timeline: get_threat_timeline(daily_events),
      security_score: calculate_security_score(state),
      active_threats: get_active_threats(state),
      last_updated: now
    }

    {:reply, dashboard_data, state}
  end

  @impl true
  def handle_info(:cleanup_old_events, state) do
    now = System.system_time(:millisecond)
    retention_ms = state.config.retention_hours * 3600 * 1000
    cutoff_time = now - retention_ms

    # Remove old events
    fresh_events = Enum.filter(state.events, &(&1.timestamp >= cutoff_time))

    # Update metrics to reflect cleanup
    updated_metrics = recalculate_metrics(fresh_events)

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_events, 60_000)

    Logger.debug("Cleaned up old security events",
      removed_count: length(state.events) - length(fresh_events),
      remaining_count: length(fresh_events)
    )

    {:noreply, %{state | events: fresh_events, metrics: updated_metrics, last_cleanup: now}}
  end

  @impl true
  def handle_info({:auto_unblock, ip_address}, state) do
    updated_blocked = MapSet.delete(state.blocked_ips, ip_address)

    Logger.info("IP address auto-unblocked",
      ip: ip_address,
      timestamp: System.system_time(:millisecond)
    )

    {:noreply, %{state | blocked_ips: updated_blocked}}
  end

  @impl true
  def handle_info({:direct_brute_force_event, event}, state) do
    # Handle brute force event without recursive call
    updated_events = Enum.take([event | state.events], 1000)
    updated_metrics = update_metrics(state.metrics, event)

    # Log the brute force attack
    Logger.error("BRUTE FORCE ATTACK DETECTED",
      event_id: event.id,
      severity: event.severity,
      metadata: event.metadata,
      timestamp: event.timestamp
    )

    # Trigger incident response directly
    IncidentResponse.trigger_immediate_response(:brute_force_attack, event.metadata)

    {:noreply, %{state | events: updated_events, metrics: updated_metrics}}
  end

  # Telemetry event handler
  @doc false
  def handle_telemetry_event([:phoenix, :endpoint, :stop], measurements, metadata, %{monitoring_pid: pid}) do
    # Check for suspicious response patterns
    # > 10 seconds
    if measurements.duration > 10_000_000 do
      send(pid, {:suspicious_response_time, measurements, metadata})
    end
  end

  def handle_telemetry_event([:prismatic_web, :auth, :failed_login], _measurements, metadata, %{monitoring_pid: pid}) do
    GenServer.cast(pid, {:log_event, :failed_login, metadata, System.system_time(:millisecond)})
  end

  def handle_telemetry_event([:prismatic_web, :security, :threat_detected], _measurements, metadata, %{
         monitoring_pid: pid
       }) do
    threat_type = Map.get(metadata, :threat_type, :unknown_threat)
    GenServer.cast(pid, {:log_event, threat_type, metadata, System.system_time(:millisecond)})
  end

  # Private helper functions

  defp get_config do
    config = Application.get_env(:prismatic_web, :security_monitoring, [])

    %{
      enable_real_time_alerts: Keyword.get(config, :enable_real_time_alerts, true),
      alert_thresholds: Keyword.get(config, :alert_thresholds, @alert_thresholds),
      retention_hours: Keyword.get(config, :retention_hours, 72),
      auto_block_enabled: Keyword.get(config, :auto_block_enabled, true),
      notification_channels: Keyword.get(config, :notification_channels, [:log])
    }
  end

  defp update_metrics(metrics, event) do
    event_type_key = "#{event.type}_count"
    severity_key = "#{event.severity}_count"

    metrics
    |> Map.update(event_type_key, 1, &(&1 + 1))
    |> Map.update(severity_key, 1, &(&1 + 1))
    |> Map.update(:total_events, 1, &(&1 + 1))
    |> Map.put(:last_event_timestamp, event.timestamp)
  end

  defp check_for_threats(state, event) do
    # Check for brute force patterns
    if event.type == :failed_login and event.metadata[:ip] do
      ip = event.metadata.ip
      # 5 minutes
      recent_failures = count_recent_events_for_ip(state.events, ip, :failed_login, 300_000)

      if recent_failures >= 10 do
        # Create brute force event directly instead of recursive call
        brute_force_event = %{
          id: Ecto.UUID.generate(),
          type: :brute_force_attack,
          severity: Map.get(@event_severities, :brute_force_attack, :medium),
          metadata: %{
            ip: ip,
            failure_count: recent_failures,
            pattern: :repeated_login_failures
          },
          timestamp: System.system_time(:millisecond)
        }

        # Add to events list and trigger immediate response
        send(self(), {:direct_brute_force_event, brute_force_event})

        if state.config.auto_block_enabled do
          GenServer.cast(self(), {:block_ip, ip, 30, "brute_force_auto_block"})
        end
      end
    end

    # Check for privilege escalation patterns
    if event.type == :privilege_escalation_attempt do
      IncidentResponse.trigger_immediate_response(:privilege_escalation, event.metadata)
    end

    state
  end

  defp maybe_trigger_alerts(state, event) do
    if state.config.enable_real_time_alerts do
      threshold = Map.get(state.config.alert_thresholds, event.type)

      if threshold and should_alert?(state, event, threshold) do
        trigger_alert(event)
      end
    end

    state
  end

  defp should_alert?(state, event, threshold) do
    case event.severity do
      :critical ->
        true

      :high when threshold <= 1 ->
        true

      _ ->
        # 1 hour
        recent_count = count_recent_events(state.events, event.type, 3_600_000)
        recent_count >= threshold
    end
  end

  defp trigger_alert(event) do
    Logger.error("SECURITY ALERT: #{event.type}",
      event_id: event.id,
      severity: event.severity,
      metadata: event.metadata,
      alert_timestamp: System.system_time(:millisecond)
    )

    # Send to notification channels
    send_notifications(event)
  end

  defp send_notifications(event) do
    # This could be extended to send to Slack, email, PagerDuty, etc.
    # For now, just emit a telemetry event
    :telemetry.execute(
      [:prismatic_web, :security, :alert],
      %{severity_score: severity_to_score(event.severity)},
      %{event: event}
    )
  end

  defp count_recent_events(events, event_type, window_ms) do
    cutoff = System.system_time(:millisecond) - window_ms
    Enum.count(events, &(&1.type == event_type and &1.timestamp >= cutoff))
  end

  defp count_recent_events_for_ip(events, ip, event_type, window_ms) do
    cutoff = System.system_time(:millisecond) - window_ms

    Enum.count(events, fn event ->
      event.type == event_type and
        event.timestamp >= cutoff and
        get_in(event.metadata, [:ip]) == ip
    end)
  end

  defp count_by_severity(events, severity) do
    Enum.count(events, &(&1.severity == severity))
  end

  defp get_top_threat_types(events, limit) do
    events
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, events} -> {type, length(events)} end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(limit)
  end

  defp get_threat_timeline(events) do
    # Group events by hour for the last 24 hours
    events
    |> Enum.group_by(fn event ->
      # Round timestamp to hour
      div(event.timestamp, 3_600_000) * 3_600_000
    end)
    |> Enum.map(fn {hour, hour_events} ->
      %{
        timestamp: hour,
        count: length(hour_events),
        critical_count: count_by_severity(hour_events, :critical),
        high_count: count_by_severity(hour_events, :high)
      }
    end)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp calculate_security_score(state) do
    base_score = 100
    recent_events = Enum.filter(state.events, &(&1.timestamp >= System.system_time(:millisecond) - 3_600_000))

    deductions =
      Enum.reduce(recent_events, 0, fn event, acc ->
        case event.severity do
          :critical -> acc + 20
          :high -> acc + 10
          :medium -> acc + 3
          :low -> acc + 1
        end
      end)

    max(0, base_score - deductions)
  end

  defp get_active_threats(state) do
    now = System.system_time(:millisecond)
    # 5 minutes
    recent_window = now - 300_000

    state.events
    |> Enum.filter(&(&1.timestamp >= recent_window))
    |> Enum.filter(&(&1.severity in [:critical, :high]))
    |> Enum.map(fn event ->
      %{
        type: event.type,
        severity: event.severity,
        source_ip: get_in(event.metadata, [:ip]),
        timestamp: event.timestamp
      }
    end)
  end

  defp recalculate_metrics(events) do
    Enum.reduce(events, %{}, &update_metrics(&2, &1))
  end

  defp severity_to_score(:critical), do: 100
  defp severity_to_score(:high), do: 75
  defp severity_to_score(:medium), do: 50
  defp severity_to_score(:low), do: 25
end
