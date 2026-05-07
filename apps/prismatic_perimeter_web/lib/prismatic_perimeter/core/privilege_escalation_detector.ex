defmodule PrismaticPerimeterWeb.Core.PrivilegeEscalationDetector do
  @moduledoc """
  Advanced privilege escalation detection and prevention system.

  ## Features
  - Real-time privilege escalation detection
  - Access pattern anomaly detection
  - Privilege creep monitoring
  - Role boundary enforcement
  - Lateral movement detection
  - Break-glass emergency access audit

  ## Detection Strategies
  1. **Vertical Escalation** - Attempting higher privilege levels
  2. **Horizontal Escalation** - Accessing peer resources without authorization
  3. **Privilege Accumulation** - Gradual collection of unnecessary privileges
  4. **Time-based Anomalies** - Unusual access patterns outside normal hours
  5. **Behavioral Analysis** - Deviation from established user patterns
  """

  use GenServer
  require Logger
  alias PrismaticPerimeterWeb.Telemetry

  @type user_id :: String.t()
  @type role :: String.t()
  @type resource :: String.t()
  @type action :: atom()

  @type escalation_type ::
          :vertical
          | :horizontal
          | :accumulation
          | :temporal_anomaly
          | :behavioral_anomaly
          | :break_glass_abuse

  @type escalation_event :: %{
          id: String.t(),
          type: escalation_type(),
          user_id: user_id(),
          source_role: role(),
          target_role: role() | nil,
          resource: resource(),
          action: action(),
          risk_score: float(),
          detected_at: DateTime.t(),
          evidence: map()
        }

  @type user_profile :: %{
          user_id: user_id(),
          roles: list(role()),
          normal_hours: {integer(), integer()},
          typical_resources: list(resource()),
          access_velocity: float(),
          last_activity: DateTime.t()
        }

  # Risk thresholds
  @high_risk_threshold 0.8
  @medium_risk_threshold 0.5
  @velocity_threshold 10 # Max operations per minute

  # Role hierarchy (higher = more privileged)
  @role_hierarchy %{
    "user" => 1,
    "viewer" => 1,
    "editor" => 2,
    "contributor" => 2,
    "moderator" => 3,
    "admin" => 4,
    "super_admin" => 5,
    "system" => 6
  }

  # Client API

  @doc """
  Starts the Privilege Escalation Detector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if an access attempt represents privilege escalation.
  """
  @spec check_access(user_id(), role(), resource(), action(), map()) ::
          {:ok, :allowed} | {:error, escalation_event()}
  def check_access(user_id, role, resource, action, context \\ %{}) do
    GenServer.call(__MODULE__, {:check_access, user_id, role, resource, action, context}, 5_000)
  end

  @doc """
  Reports a successful access for pattern learning.
  """
  @spec record_access(user_id(), role(), resource(), action()) :: :ok
  def record_access(user_id, role, resource, action) do
    GenServer.cast(__MODULE__, {:record_access, user_id, role, resource, action})
  end

  @doc """
  Activates break-glass emergency access with audit.
  """
  @spec break_glass(user_id(), String.t()) :: {:ok, String.t()} | {:error, :unauthorized}
  def break_glass(user_id, reason) do
    GenServer.call(__MODULE__, {:break_glass, user_id, reason}, 5_000)
  end

  @doc """
  Gets escalation attempts for a user.
  """
  @spec get_escalations(user_id(), keyword()) :: list(escalation_event())
  def get_escalations(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_escalations, user_id, opts}, 5_000)
  end

  @doc """
  Updates user profile for behavioral analysis.
  """
  @spec update_profile(user_id(), map()) :: :ok
  def update_profile(user_id, updates) do
    GenServer.cast(__MODULE__, {:update_profile, user_id, updates})
  end

  @doc """
  Gets risk score for a user based on recent activity.
  """
  @spec get_risk_score(user_id()) :: float()
  def get_risk_score(user_id) do
    GenServer.call(__MODULE__, {:get_risk_score, user_id}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %{
      profiles: %{},
      escalations: [],
      access_history: %{},
      break_glass_sessions: %{},
      config: build_config(opts)
    }

    # Schedule periodic analysis
    schedule_analysis()

    {:ok, state}
  end

  @impl true
  def handle_call({:check_access, user_id, role, resource, action, context}, _from, state) do
    Telemetry.start(:privilege_check, %{user_id: user_id, resource: resource})

    # Get or create user profile
    profile = Map.get(state.profiles, user_id, create_default_profile(user_id))

    # Check for various types of escalation
    escalation = detect_escalation(user_id, role, resource, action, context, profile, state)

    {reply, new_state} = case escalation do
      nil ->
        # No escalation detected
        {{:ok, :allowed}, state}

      event ->
        # Escalation detected
        new_escalations = [event | state.escalations] |> Enum.take(1000)
        new_state = %{state | escalations: new_escalations}

        # Log and alert
        log_escalation(event)

        {{:error, event}, new_state}
    end

    Telemetry.stop(:privilege_check, %{
      user_id: user_id,
      resource: resource,
      allowed: elem(reply, 0) == :ok
    })

    {:reply, reply, new_state}
  end

  @impl true
  def handle_call({:break_glass, user_id, reason}, _from, state) do
    session_id = generate_session_id()
    session = %{
      id: session_id,
      user_id: user_id,
      reason: reason,
      started_at: DateTime.utc_now(),
      expires_at: DateTime.add(DateTime.utc_now(), 3600, :second) # 1 hour
    }

    # Record break-glass session
    new_sessions = Map.put(state.break_glass_sessions, session_id, session)
    new_state = %{state | break_glass_sessions: new_sessions}

    # Audit event
    Logger.warning("[BREAK GLASS] User #{user_id} activated emergency access: #{reason}")

    Telemetry.emit(:break_glass_activated, %{
      user_id: user_id,
      session_id: session_id
    })

    {:reply, {:ok, session_id}, new_state}
  end

  @impl true
  def handle_call({:get_escalations, user_id, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    escalations = state.escalations
                  |> Enum.filter(fn e -> e.user_id == user_id end)
                  |> maybe_filter_since(since)
                  |> Enum.take(limit)

    {:reply, escalations, state}
  end

  @impl true
  def handle_call({:get_risk_score, user_id}, _from, state) do
    score = calculate_user_risk(user_id, state)
    {:reply, score, state}
  end

  @impl true
  def handle_cast({:record_access, user_id, role, resource, action}, state) do
    # Update access history
    access = %{
      role: role,
      resource: resource,
      action: action,
      timestamp: DateTime.utc_now()
    }

    history = Map.get(state.access_history, user_id, [])
    new_history = [access | history] |> Enum.take(100) # Keep last 100

    new_access_history = Map.put(state.access_history, user_id, new_history)

    # Update profile
    profile = Map.get(state.profiles, user_id, create_default_profile(user_id))
    updated_profile = update_profile_with_access(profile, resource)
    new_profiles = Map.put(state.profiles, user_id, updated_profile)

    {:noreply, %{state | access_history: new_access_history, profiles: new_profiles}}
  end

  @impl true
  def handle_cast({:update_profile, user_id, updates}, state) do
    profile = Map.get(state.profiles, user_id, create_default_profile(user_id))
    updated_profile = Map.merge(profile, updates)
    new_profiles = Map.put(state.profiles, user_id, updated_profile)

    {:noreply, %{state | profiles: new_profiles}}
  end

  @impl true
  def handle_info(:analyze_patterns, state) do
    # Analyze access patterns for anomalies
    new_state = analyze_all_users(state)

    schedule_analysis()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:expire_break_glass, session_id}, state) do
    new_sessions = Map.delete(state.break_glass_sessions, session_id)
    {:noreply, %{state | break_glass_sessions: new_sessions}}
  end

  # Private Functions

  defp detect_escalation(user_id, role, resource, action, _context, profile, state) do
    escalations = []

    # Check vertical escalation
    escalations = case check_vertical_escalation(role, profile.roles) do
      nil -> escalations
      event -> [event | escalations]
    end

    # Check horizontal escalation
    escalations = case check_horizontal_escalation(resource, profile.typical_resources, role) do
      nil -> escalations
      event -> [event | escalations]
    end

    # Check temporal anomaly
    escalations = case check_temporal_anomaly(profile.normal_hours) do
      nil -> escalations
      event -> [event | escalations]
    end

    # Check velocity anomaly
    escalations = case check_velocity_anomaly(user_id, state.access_history) do
      nil -> escalations
      event -> [event | escalations]
    end

    # Check break-glass abuse
    escalations = case check_break_glass_abuse(user_id, state.break_glass_sessions) do
      nil -> escalations
      event -> [event | escalations]
    end

    # Return highest risk escalation
    escalations
    |> Enum.max_by(& &1.risk_score, fn -> nil end)
    |> case do
      nil -> nil
      event -> build_escalation_event(event, user_id, role, resource, action)
    end
  end

  defp check_vertical_escalation(attempted_role, user_roles) do
    attempted_level = Map.get(@role_hierarchy, attempted_role, 0)
    max_user_level = user_roles
                     |> Enum.map(&Map.get(@role_hierarchy, &1, 0))
                     |> Enum.max(fn -> 0 end)

    if attempted_level > max_user_level do
      %{
        type: :vertical,
        risk_score: calculate_escalation_risk(attempted_level - max_user_level),
        evidence: %{
          attempted_level: attempted_level,
          authorized_level: max_user_level
        }
      }
    else
      nil
    end
  end

  defp check_horizontal_escalation(resource, typical_resources, role) do
    # Check if accessing unusual resource for their role
    if resource not in typical_resources and role != "admin" do
      %{
        type: :horizontal,
        risk_score: 0.6,
        evidence: %{
          unusual_resource: resource,
          typical_resources: typical_resources
        }
      }
    else
      nil
    end
  end

  defp check_temporal_anomaly({start_hour, end_hour}) do
    current_hour = DateTime.utc_now() |> DateTime.to_time() |> Map.get(:hour)

    in_normal_hours = if start_hour < end_hour do
      current_hour >= start_hour and current_hour <= end_hour
    else
      # Handles overnight shifts
      current_hour >= start_hour or current_hour <= end_hour
    end

    if not in_normal_hours do
      %{
        type: :temporal_anomaly,
        risk_score: 0.7,
        evidence: %{
          access_time: current_hour,
          normal_hours: {start_hour, end_hour}
        }
      }
    else
      nil
    end
  end

  defp check_velocity_anomaly(user_id, access_history) do
    # Check access velocity in last minute
    one_minute_ago = DateTime.add(DateTime.utc_now(), -60, :second)

    recent_count = access_history
                   |> Map.get(user_id, [])
                   |> Enum.count(fn a ->
                     DateTime.compare(a.timestamp, one_minute_ago) == :gt
                   end)

    if recent_count > @velocity_threshold do
      %{
        type: :behavioral_anomaly,
        risk_score: min(recent_count / @velocity_threshold, 1.0),
        evidence: %{
          access_count: recent_count,
          threshold: @velocity_threshold
        }
      }
    else
      nil
    end
  end

  defp check_break_glass_abuse(user_id, sessions) do
    # Check for multiple break-glass sessions
    user_sessions = sessions
                    |> Map.values()
                    |> Enum.filter(fn s -> s.user_id == user_id end)
                    |> Enum.filter(fn s ->
                      DateTime.compare(s.expires_at, DateTime.utc_now()) == :gt
                    end)

    if length(user_sessions) > 1 do
      %{
        type: :break_glass_abuse,
        risk_score: 0.9,
        evidence: %{
          active_sessions: length(user_sessions)
        }
      }
    else
      nil
    end
  end

  defp build_escalation_event(base_event, user_id, role, resource, action) do
    Map.merge(base_event, %{
      id: generate_event_id(),
      user_id: user_id,
      source_role: role,
      resource: resource,
      action: action,
      detected_at: DateTime.utc_now()
    })
  end

  defp calculate_escalation_risk(level_difference) do
    # Higher level difference = higher risk
    min(level_difference * 0.25, 1.0)
  end

  defp calculate_user_risk(user_id, state) do
    # Calculate risk based on recent escalations
    recent_escalations = state.escalations
                         |> Enum.filter(fn e -> e.user_id == user_id end)
                         |> Enum.take(10)

    if Enum.empty?(recent_escalations) do
      0.0
    else
      # Average risk score of recent escalations
      Enum.sum(Enum.map(recent_escalations, & &1.risk_score)) / length(recent_escalations)
    end
  end

  defp analyze_all_users(state) do
    # Analyze patterns for privilege accumulation
    Enum.reduce(state.profiles, state, fn {user_id, profile}, acc_state ->
      if detect_privilege_accumulation(user_id, profile, acc_state.access_history) do
        event = %{
          id: generate_event_id(),
          type: :accumulation,
          user_id: user_id,
          source_role: hd(profile.roles || ["unknown"]),
          target_role: nil,
          resource: "multiple",
          action: :accumulation,
          risk_score: 0.65,
          detected_at: DateTime.utc_now(),
          evidence: %{
            roles_count: length(profile.roles),
            resources_accessed: length(profile.typical_resources)
          }
        }

        log_escalation(event)
        new_escalations = [event | acc_state.escalations] |> Enum.take(1000)
        %{acc_state | escalations: new_escalations}
      else
        acc_state
      end
    end)
  end

  defp detect_privilege_accumulation(_user_id, profile, _history) do
    # Detect if user is accumulating too many privileges
    length(profile.roles) > 3 or length(profile.typical_resources) > 20
  end

  defp update_profile_with_access(profile, resource) do
    typical = profile.typical_resources || []

    if resource not in typical do
      %{profile |
        typical_resources: [resource | typical] |> Enum.take(50),
        last_activity: DateTime.utc_now()
      }
    else
      %{profile | last_activity: DateTime.utc_now()}
    end
  end

  defp create_default_profile(user_id) do
    %{
      user_id: user_id,
      roles: ["user"],
      normal_hours: {9, 17}, # 9 AM to 5 PM
      typical_resources: [],
      access_velocity: 0.0,
      last_activity: DateTime.utc_now()
    }
  end

  defp log_escalation(event) do
    severity = cond do
      event.risk_score >= @high_risk_threshold -> "CRITICAL"
      event.risk_score >= @medium_risk_threshold -> "WARNING"
      true -> "INFO"
    end

    Logger.warning("[#{severity}] Privilege escalation detected: #{event.type} for user #{event.user_id}")

    Telemetry.emit(:escalation_detected, Map.from_struct(event))
  end

  defp maybe_filter_since(escalations, nil), do: escalations
  defp maybe_filter_since(escalations, since) do
    Enum.filter(escalations, fn e ->
      DateTime.compare(e.detected_at, since) == :gt
    end)
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16()
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16()
  end

  defp schedule_analysis do
    Process.send_after(self(), :analyze_patterns, 60_000) # Every minute
  end

  defp build_config(opts) do
    %{
      high_risk_threshold: Keyword.get(opts, :high_risk_threshold, @high_risk_threshold),
      medium_risk_threshold: Keyword.get(opts, :medium_risk_threshold, @medium_risk_threshold),
      velocity_threshold: Keyword.get(opts, :velocity_threshold, @velocity_threshold)
    }
  end
end
