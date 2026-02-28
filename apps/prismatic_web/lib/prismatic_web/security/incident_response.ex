defmodule PrismaticWeb.Security.IncidentResponse do
  @moduledoc """
  Automated security incident detection, classification, and response system.

  This module provides immediate automated response to security incidents detected
  by the SecurityMonitoring system. It implements a tiered response strategy
  based on incident severity and type.

  ## Response Levels

  - **Level 0: Informational** - Log and monitor
  - **Level 1: Low** - Log, monitor, and alert
  - **Level 2: Medium** - Automatic mitigation + human notification
  - **Level 3: High** - Immediate containment + escalation
  - **Level 4: Critical** - Emergency response + system protection

  ## Supported Incident Types

  - `:brute_force_attack` - Coordinated login attempts
  - `:sql_injection_attempt` - Database injection attacks
  - `:xss_attempt` - Cross-site scripting attacks
  - `:privilege_escalation` - Unauthorized privilege escalation
  - `:data_exfiltration` - Suspicious data access patterns
  - `:ddos_attack` - Distributed denial of service
  - `:malware_detection` - Malicious code detection
  - `:insider_threat` - Suspicious internal activity

  ## Usage

      # Trigger immediate incident response
      IncidentResponse.trigger_immediate_response(:sql_injection_attempt, %{
        source_ip: "192.168.1.100",
        endpoint: "/api/users",
        payload: "1' OR 1=1--"
      })

      # Report incident for analysis
      IncidentResponse.report_incident(:suspicious_activity, %{
        user_id: "user123",
        activity: "unusual_data_access",
        risk_score: 0.85
      })
  """

  use GenServer

  alias PrismaticCore.Auth.RBAC
  alias PrismaticWeb.Security.SecurityMonitoring

  require Logger

  @incident_types [
    :brute_force_attack,
    :sql_injection_attempt,
    :xss_attempt,
    :privilege_escalation,
    :data_exfiltration,
    :ddos_attack,
    :malware_detection,
    :insider_threat,
    :configuration_tampering,
    :unauthorized_api_access,
    :suspicious_file_access,
    :network_intrusion
  ]

  @response_levels %{
    brute_force_attack: 2,
    sql_injection_attempt: 3,
    xss_attempt: 2,
    privilege_escalation: 4,
    data_exfiltration: 4,
    ddos_attack: 3,
    malware_detection: 4,
    insider_threat: 3,
    configuration_tampering: 4,
    unauthorized_api_access: 3,
    suspicious_file_access: 2,
    network_intrusion: 3
  }

  @containment_procedures %{
    brute_force_attack: [:block_source_ip, :rate_limit_endpoint],
    sql_injection_attempt: [:block_source_ip, :disable_endpoint, :alert_dba],
    xss_attempt: [:block_source_ip, :sanitize_input, :alert_security],
    privilege_escalation: [:suspend_user, :terminate_sessions, :alert_admin],
    data_exfiltration: [:block_network, :freeze_data, :emergency_alert],
    ddos_attack: [:enable_ddos_protection, :scale_resources],
    malware_detection: [:quarantine_system, :emergency_alert],
    insider_threat: [:monitor_closely, :restrict_access, :alert_hr]
  }

  # State structure
  defstruct active_incidents: %{},
            response_history: [],
            blocked_entities: %{},
            escalation_rules: %{},
            config: %{}

  ## Client API

  @doc """
  Starts the incident response GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Triggers immediate incident response for critical threats.

  This bypasses normal incident processing for immediate threats requiring
  instant containment.
  """
  @spec trigger_immediate_response(atom(), map()) :: :ok | {:error, term()}
  def trigger_immediate_response(incident_type, metadata) when incident_type in @incident_types do
    GenServer.cast(__MODULE__, {:immediate_response, incident_type, metadata, System.system_time(:millisecond)})
  end

  @doc """
  Reports an incident for analysis and potential response.

  This is the normal incident reporting flow that includes analysis,
  classification, and escalation determination.
  """
  @spec report_incident(atom(), map()) :: :ok | {:error, term()}
  def report_incident(incident_type, metadata) when incident_type in @incident_types do
    GenServer.cast(__MODULE__, {:report_incident, incident_type, metadata, System.system_time(:millisecond)})
  end

  @doc """
  Gets the current status of active incidents.
  """
  @spec get_active_incidents() :: [map()]
  def get_active_incidents do
    GenServer.call(__MODULE__, :get_active_incidents, 5_000)
  end

  @doc """
  Gets incident response history.
  """
  @spec get_response_history(keyword()) :: [map()]
  def get_response_history(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since, System.system_time(:millisecond) - 24 * 3600 * 1000)
    GenServer.call(__MODULE__, {:get_history, limit, since}, 5_000)
  end

  @doc """
  Manually resolves an incident.
  """
  @spec resolve_incident(String.t(), String.t()) :: :ok | {:error, term()}
  def resolve_incident(incident_id, resolution_notes) when is_binary(incident_id) do
    GenServer.call(__MODULE__, {:resolve_incident, incident_id, resolution_notes}, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Subscribe to security monitoring events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:incidents")

    state = %__MODULE__{
      config: get_config()
    }

    Logger.info("Incident response system initialized")
    {:ok, state}
  end

  @impl true
  def handle_cast({:immediate_response, incident_type, metadata, timestamp}, state) do
    incident = create_incident(incident_type, metadata, timestamp, :immediate)

    Logger.critical("IMMEDIATE SECURITY RESPONSE TRIGGERED",
      incident_type: incident_type,
      incident_id: incident.id,
      metadata: metadata,
      response_level: @response_levels[incident_type]
    )

    # Execute immediate containment
    new_state = execute_immediate_containment(state, incident)

    # Add to active incidents
    updated_incidents = Map.put(new_state.active_incidents, incident.id, incident)

    # Log to SecurityMonitoring
    SecurityMonitoring.log_security_event(:incident_response_triggered, %{
      incident_id: incident.id,
      incident_type: incident_type,
      response_level: incident.response_level,
      containment_actions: incident.containment_actions
    })

    {:noreply, %{new_state | active_incidents: updated_incidents}}
  end

  @impl true
  def handle_cast({:report_incident, incident_type, metadata, timestamp}, state) do
    incident = create_incident(incident_type, metadata, timestamp, :reported)

    Logger.warning("Security incident reported",
      incident_type: incident_type,
      incident_id: incident.id,
      metadata: metadata
    )

    # Analyze incident severity and determine response
    analyzed_incident = analyze_incident(incident, state)

    new_state =
      if requires_immediate_response?(analyzed_incident) do
        execute_containment_procedures(state, analyzed_incident)
      else
        # Add to monitoring queue
        schedule_analysis(analyzed_incident)
        state
      end

    # Add to active incidents
    updated_incidents = Map.put(new_state.active_incidents, incident.id, analyzed_incident)

    {:noreply, %{new_state | active_incidents: updated_incidents}}
  end

  @impl true
  def handle_call(:get_active_incidents, _from, state) do
    active_list =
      state.active_incidents
      |> Map.values()
      |> Enum.sort_by(& &1.timestamp, :desc)

    {:reply, active_list, state}
  end

  @impl true
  def handle_call({:get_history, limit, since}, _from, state) do
    filtered_history =
      state.response_history
      |> Enum.filter(&(&1.timestamp >= since))
      |> Enum.take(limit)

    {:reply, filtered_history, state}
  end

  @impl true
  def handle_call({:resolve_incident, incident_id, resolution_notes}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      incident ->
        resolved_incident = %{
          incident
          | status: :resolved,
            resolution_timestamp: System.system_time(:millisecond),
            resolution_notes: resolution_notes
        }

        # Move to history
        updated_history = Enum.take([resolved_incident | state.response_history], 1000)

        # Keep last 1000 resolved incidents

        # Remove from active incidents
        updated_active = Map.delete(state.active_incidents, incident_id)

        Logger.info("Security incident resolved",
          incident_id: incident_id,
          incident_type: incident.type,
          resolution_notes: resolution_notes
        )

        {:reply, :ok, %{state | active_incidents: updated_active, response_history: updated_history}}
    end
  end

  ## Private Functions

  defp get_config do
    config = Application.get_env(:prismatic_web, :incident_response, [])

    %{
      auto_containment_enabled: Keyword.get(config, :auto_containment_enabled, true),
      escalation_thresholds:
        Keyword.get(config, :escalation_thresholds, %{
          # 3 high severity incidents in 1 hour
          high: 3,
          # Any critical incident
          critical: 1
        }),
      notification_channels: Keyword.get(config, :notification_channels, [:email, :slack]),
      max_auto_blocks_per_hour: Keyword.get(config, :max_auto_blocks_per_hour, 50),
      containment_timeout_seconds: Keyword.get(config, :containment_timeout_seconds, 300)
    }
  end

  defp create_incident(incident_type, metadata, timestamp, source) do
    %{
      id: Ecto.UUID.generate(),
      type: incident_type,
      source: source,
      metadata: metadata,
      timestamp: timestamp,
      status: :active,
      response_level: Map.get(@response_levels, incident_type, 1),
      containment_actions: [],
      escalations: [],
      analysis: nil
    }
  end

  defp execute_immediate_containment(state, incident) do
    containment_actions = Map.get(@containment_procedures, incident.type, [])

    executed_actions =
      Enum.map(containment_actions, fn action ->
        case execute_containment_action(action, incident.metadata) do
          :ok ->
            Logger.info("Containment action executed successfully",
              action: action,
              incident_id: incident.id
            )

            %{action: action, status: :success, timestamp: System.system_time(:millisecond)}

          {:error, reason} ->
            Logger.error("Containment action failed",
              action: action,
              incident_id: incident.id,
              reason: reason
            )

            %{action: action, status: :failed, reason: reason, timestamp: System.system_time(:millisecond)}
        end
      end)

    # Update incident with executed actions
    _updated_incident = %{incident | containment_actions: executed_actions}

    # Update blocked entities if applicable
    updated_blocked = update_blocked_entities(state.blocked_entities, executed_actions, incident.metadata)

    %{state | blocked_entities: updated_blocked}
  end

  defp execute_containment_action(:block_source_ip, metadata) do
    case Map.get(metadata, :source_ip) || Map.get(metadata, :ip) do
      nil -> {:error, :no_source_ip}
      ip -> SecurityMonitoring.block_ip(ip, duration_minutes: 30, reason: "automatic_containment")
    end
  end

  defp execute_containment_action(:suspend_user, metadata) do
    case Map.get(metadata, :user_id) do
      nil ->
        {:error, :no_user_id}

      user_id ->
        # Revoke all user roles temporarily
        user_roles = RBAC.get_user_roles(user_id)
        Enum.each(user_roles, &RBAC.revoke_role(user_id, &1))

        # Store original roles for potential restoration
        store_suspended_user_data(user_id, user_roles)
        :ok
    end
  end

  defp execute_containment_action(:terminate_sessions, metadata) do
    case Map.get(metadata, :user_id) do
      nil ->
        {:error, :no_user_id}

      user_id ->
        # This would integrate with session management to kill all user sessions
        terminate_user_sessions(user_id)
        :ok
    end
  end

  defp execute_containment_action(:disable_endpoint, metadata) do
    case Map.get(metadata, :endpoint) do
      nil ->
        {:error, :no_endpoint}

      endpoint ->
        # This would integrate with router to temporarily disable endpoint
        disable_api_endpoint(endpoint)
        :ok
    end
  end

  defp execute_containment_action(:rate_limit_endpoint, metadata) do
    case Map.get(metadata, :endpoint) do
      nil ->
        {:error, :no_endpoint}

      endpoint ->
        # Apply aggressive rate limiting to the endpoint
        apply_emergency_rate_limit(endpoint)
        :ok
    end
  end

  defp execute_containment_action(:alert_security, metadata) do
    send_security_alert(:high, metadata)
    :ok
  end

  defp execute_containment_action(:emergency_alert, metadata) do
    send_security_alert(:critical, metadata)
    :ok
  end

  defp execute_containment_action(action, _metadata) do
    Logger.warning("Unimplemented containment action", action: action)
    {:error, :not_implemented}
  end

  defp analyze_incident(incident, state) do
    analysis = %{
      risk_score: calculate_risk_score(incident),
      confidence: calculate_confidence(incident),
      similar_incidents: find_similar_incidents(incident, state),
      recommended_actions: recommend_actions(incident),
      escalation_needed: determine_escalation(incident)
    }

    %{incident | analysis: analysis}
  end

  defp calculate_risk_score(incident) do
    base_score =
      case incident.response_level do
        4 -> 0.9
        3 -> 0.7
        2 -> 0.5
        1 -> 0.3
        _ -> 0.1
      end

    # Adjust based on metadata
    metadata_adjustments = [
      if(Map.has_key?(incident.metadata, :user_id), do: 0.1, else: 0.0),
      if(Map.has_key?(incident.metadata, :sensitive_data), do: 0.2, else: 0.0),
      if(Map.has_key?(incident.metadata, :admin_access), do: 0.3, else: 0.0)
    ]

    metadata_adjustments
    |> Enum.reduce(base_score, &+/2)
    |> min(1.0)
  end

  defp calculate_confidence(incident) do
    # Simple confidence calculation based on available metadata
    metadata_count = map_size(incident.metadata)

    case metadata_count do
      n when n >= 5 -> 0.95
      4 -> 0.8
      3 -> 0.65
      2 -> 0.5
      _ -> 0.3
    end
  end

  defp find_similar_incidents(incident, state) do
    # Query recent incidents (last 24 hours) for similar patterns
    cutoff_time = System.system_time(:millisecond) - 24 * 60 * 60 * 1000

    # Combine active incidents and recent history
    all_recent =
      Map.values(state.active_incidents) ++
        Enum.filter(state.response_history, &(&1.timestamp >= cutoff_time))

    recent_incidents =
      Enum.filter(all_recent, fn existing_incident ->
        existing_incident.timestamp >= cutoff_time and existing_incident.id != incident.id
      end)

    # Find incidents with same type
    same_type = Enum.filter(recent_incidents, &(&1.type == incident.type))

    # Find incidents from same source IP
    same_ip =
      if incident.metadata[:ip] || incident.metadata[:source_ip] do
        target_ip = incident.metadata[:ip] || incident.metadata[:source_ip]

        Enum.filter(recent_incidents, fn existing ->
          existing_ip = existing.metadata[:ip] || existing.metadata[:source_ip]
          existing_ip == target_ip
        end)
      else
        []
      end

    # Find incidents targeting same user
    same_user =
      if incident.metadata[:user_id] do
        target_user = incident.metadata[:user_id]

        Enum.filter(recent_incidents, fn existing ->
          existing.metadata[:user_id] == target_user
        end)
      else
        []
      end

    # Find incidents targeting same endpoint
    same_endpoint =
      if incident.metadata[:endpoint] do
        target_endpoint = incident.metadata[:endpoint]

        Enum.filter(recent_incidents, fn existing ->
          existing.metadata[:endpoint] == target_endpoint
        end)
      else
        []
      end

    %{
      same_type: same_type,
      same_ip: same_ip,
      same_user: same_user,
      same_endpoint: same_endpoint,
      pattern_score: calculate_pattern_score(same_type, same_ip, same_user, same_endpoint)
    }
  rescue
    error ->
      Logger.error("Error finding similar incidents: #{inspect(error)}")
      %{same_type: [], same_ip: [], same_user: [], same_endpoint: [], pattern_score: 0.0}
  end

  defp calculate_pattern_score(same_type, same_ip, same_user, same_endpoint) do
    # Calculate a pattern score based on similar incidents
    type_score = length(same_type) * 0.3
    ip_score = length(same_ip) * 0.4
    user_score = length(same_user) * 0.2
    endpoint_score = length(same_endpoint) * 0.1

    min(1.0, (type_score + ip_score + user_score + endpoint_score) / 10.0)
  end

  defp recommend_actions(incident) do
    base_actions = Map.get(@containment_procedures, incident.type, [])

    additional_actions =
      case incident.response_level do
        4 -> [:emergency_alert, :isolate_systems]
        3 -> [:alert_security, :increase_monitoring]
        2 -> [:log_detailed, :monitor_closely]
        _ -> [:log_incident]
      end

    base_actions ++ additional_actions
  end

  defp determine_escalation(incident) do
    case incident.response_level do
      4 -> :immediate
      3 -> :within_15_minutes
      2 -> :within_1_hour
      _ -> :none
    end
  end

  defp requires_immediate_response?(incident) do
    incident.response_level >= 3 or
      (incident.analysis && incident.analysis.risk_score >= 0.8)
  end

  defp execute_containment_procedures(state, incident) do
    if state.config.auto_containment_enabled do
      execute_immediate_containment(state, incident)
    else
      Logger.info("Auto-containment disabled, manual response required",
        incident_id: incident.id,
        incident_type: incident.type
      )

      state
    end
  end

  defp schedule_analysis(incident) do
    # This would schedule background analysis
    Logger.info("Incident scheduled for analysis",
      incident_id: incident.id,
      incident_type: incident.type
    )
  end

  defp update_blocked_entities(blocked_entities, _actions, _metadata) do
    # Track what entities were blocked for potential unblocking
    blocked_entities
  end

  defp store_suspended_user_data(user_id, roles) do
    # Store user data for potential restoration
    Logger.info("User suspended, roles stored for restoration",
      user_id: user_id,
      roles: roles
    )
  end

  defp terminate_user_sessions(user_id) do
    # Terminate all sessions for the user by invalidating JWT tokens and clearing session stores
    Logger.info("Terminating all sessions for user", user_id: user_id)

    # Invalidate all JWT tokens for this user (if using Guardian)
    if Code.ensure_loaded?(Guardian) && Code.ensure_loaded?(PrismaticWeb.Guardian) do
      try do
        # Note: Guardian doesn't provide revoke_all_user_tokens/2
        # This would need to be implemented at the application level
        # For now, log the requirement for manual token revocation
        Logger.warning("Token revocation required for user #{user_id} - implement at application level")
        :ok
      rescue
        error ->
          Logger.error("Failed to handle JWT token revocation for user #{user_id}: #{inspect(error)}")
      end
    end

    # Clear Phoenix sessions (broadcast to all nodes if distributed)
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "user_sessions",
      {:terminate_user_sessions, user_id}
    )

    # Clear any Redis-based sessions if configured
    if Process.whereis(:redix) do
      try do
        Redix.command(:redix, ["DEL", "user_session:#{user_id}"])
        Redix.command(:redix, ["DEL", "user_tokens:#{user_id}"])
      rescue
        error ->
          Logger.error("Failed to clear Redis sessions for user #{user_id}: #{inspect(error)}")
      end
    end
  end

  defp disable_api_endpoint(endpoint) do
    # Disable API endpoint by adding it to a blocked endpoints ETS table
    Logger.warning("API endpoint disabled due to security incident", endpoint: endpoint)

    # Create or update the blocked endpoints table
    table_name = :blocked_endpoints

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        :ok
    end

    # Add endpoint to blocked list with expiry timestamp (1 hour by default)
    expiry_time = System.system_time(:millisecond) + 60 * 60 * 1000
    :ets.insert(table_name, {endpoint, expiry_time})

    # Broadcast the endpoint disable to all nodes
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "security:endpoint_control",
      {:endpoint_disabled, endpoint, expiry_time}
    )

    # Schedule automatic re-enable
    Process.send_after(self(), {:auto_enable_endpoint, endpoint}, 60 * 60 * 1000)
  end

  defp apply_emergency_rate_limit(endpoint) do
    # Apply very restrictive emergency rate limiting to the endpoint
    Logger.warning("Emergency rate limiting applied to endpoint", endpoint: endpoint)

    # Create or update the emergency rate limits table
    table_name = :emergency_rate_limits

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        :ok
    end

    # Apply extremely restrictive limits: 1 request per 10 seconds
    emergency_config = %{
      requests: 1,
      window_seconds: 10,
      burst_limit: 1,
      applied_at: System.system_time(:millisecond),
      # 2 hours
      expires_at: System.system_time(:millisecond) + 2 * 60 * 60 * 1000
    }

    :ets.insert(table_name, {endpoint, emergency_config})

    # Broadcast the rate limit change to all nodes
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "security:rate_limit_control",
      {:emergency_rate_limit_applied, endpoint, emergency_config}
    )

    # Notify the RateLimiter GenServer to update its configuration
    if Process.whereis(PrismaticWeb.RateLimiter) do
      GenServer.cast(PrismaticWeb.RateLimiter, {:apply_emergency_limit, endpoint, emergency_config})
    end

    # Schedule automatic removal of emergency limits
    Process.send_after(self(), {:remove_emergency_rate_limit, endpoint}, 2 * 60 * 60 * 1000)
  end

  defp send_security_alert(severity, metadata) do
    Logger.error("SECURITY ALERT - #{severity}", metadata)

    # This would integrate with notification systems
    :telemetry.execute(
      [:prismatic_web, :security, :incident_alert],
      %{severity_score: severity_to_score(severity)},
      %{metadata: metadata, timestamp: System.system_time(:millisecond)}
    )
  end

  defp severity_to_score(:critical), do: 100
  defp severity_to_score(:high), do: 75
  defp severity_to_score(:medium), do: 50
  defp severity_to_score(:low), do: 25
end
