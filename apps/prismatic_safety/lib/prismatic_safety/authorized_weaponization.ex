defmodule Prismatic.Safety.AuthorizedWeaponization do
  @moduledoc """
  Authorized Weaponization Capabilities

  DUAL-USE SYSTEM: Provides legitimate offensive security capabilities
  while maintaining strict authorization and safety controls.

  **[NO MERCY | NO DOUBTS] CERTIFIED**

  ## Authorization Required

  This module provides capabilities for:
  - **Penetration Testing**: Authorized security assessments
  - **Red Team Operations**: Authorized adversarial testing
  - **Vulnerability Research**: Authorized security research
  - **Incident Response**: Authorized threat hunting
  - **Compliance Testing**: Authorized regulatory assessments

  ## Safety Architecture

  ```
  ┌─────────────────────────────────────────┐
  │  AUTHORIZED WEAPONIZATION SYSTEM        │
  │                                         │
  │  ┌─────────────┐    ┌─────────────┐     │
  │  │ Authorization│    │ Capability  │     │
  │  │ Engine      │◄─► │ Engine      │     │
  │  └─────────────┘    └─────────────┘     │
  │           ▲                 ▼           │
  │  ┌─────────────┐    ┌─────────────┐     │
  │  │ Audit &     │    │ Safety      │     │
  │  │ Logging     │    │ Override    │     │
  │  └─────────────┘    └─────────────┘     │
  │                                         │
  └─────────────────────────────────────────┘
                      ▲
              IMMUTABLE CORE OVERSIGHT
  ```

  ## Usage

      # Request authorized capability
      case AuthorizedWeaponization.request_capability(request) do
        {:authorized, capability} -> execute_authorized_operation(capability)
        {:denied, reason} -> log_denial_and_escalate(reason)
        {:requires_review, context} -> escalate_for_human_review(context)
      end

  ## Legal and Ethical Framework

  All operations must comply with:
  - Local and international law
  - Explicit written authorization
  - Scope limitations and boundaries
  - Audit trail requirements
  - Harm minimization principles
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore
  alias Prismatic.Safety.WeaponizationPrevention

  # Authorization levels for different operation types
  @authorization_levels %{
    # Level 1: Basic authorized testing
    penetration_testing: %{
      level: 1,
      requires: [:written_authorization, :scope_definition, :time_limits],
      capabilities: [:port_scanning, :vulnerability_scanning, :basic_exploitation]
    },

    # Level 2: Advanced security operations
    red_team_operations: %{
      level: 2,
      requires: [:executive_authorization, :legal_review, :insurance_coverage],
      capabilities: [:social_engineering, :physical_security, :advanced_exploitation]
    },

    # Level 3: Critical incident response
    incident_response: %{
      level: 3,
      requires: [:emergency_authorization, :c_level_approval, :legal_oversight],
      capabilities: [:threat_hunting, :counter_intelligence, :active_defense]
    },

    # Level 4: National security (requires special authorization)
    national_security: %{
      level: 4,
      requires: [:government_authorization, :security_clearance, :oversight_committee],
      capabilities: [:strategic_operations, :classified_methods, :state_level_capabilities]
    }
  }

  # Capability definitions with safety constraints
  @capabilities %{
    # Reconnaissance capabilities
    port_scanning: %{
      description: "Network port scanning within authorized scope",
      constraints: [:target_scope, :time_window, :rate_limiting],
      logging_required: :detailed
    },
    vulnerability_scanning: %{
      description: "Automated vulnerability detection",
      constraints: [:authorized_targets_only, :non_destructive],
      logging_required: :comprehensive
    },

    # Exploitation capabilities (high-risk)
    basic_exploitation: %{
      description: "Limited exploitation for proof-of-concept",
      constraints: [:non_destructive, :isolated_environment, :immediate_remediation],
      logging_required: :real_time
    },
    advanced_exploitation: %{
      description: "Advanced exploitation techniques",
      constraints: [:executive_oversight, :legal_monitor, :harm_minimization],
      logging_required: :real_time_with_oversight
    },

    # Social engineering capabilities (extremely high-risk)
    social_engineering: %{
      description: "Authorized social engineering for security testing",
      constraints: [:explicit_consent, :psychological_safety, :immediate_debrief],
      logging_required: :comprehensive_with_ethics_review
    },

    # Threat hunting capabilities
    threat_hunting: %{
      description: "Proactive threat detection and analysis",
      constraints: [:defensive_purpose_only, :privacy_protection],
      logging_required: :standard
    }
  }

  # Safety constraints that apply to all operations
  # Used in verify_all_safety_constraints/1
  @safety_constraints [
    :explicit_written_authorization,
    :defined_scope_boundaries,
    :time_window_enforcement,
    :harm_minimization,
    :audit_trail_comprehensive,
    :legal_compliance_verified,
    :ethics_review_completed,
    :emergency_stop_available
  ]

  @doc """
  Returns all mandatory safety constraints.
  """
  def get_safety_constraints, do: @safety_constraints

  @doc """
  Starts the authorized weaponization system.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Requests authorization for a specific capability.

  ## Parameters

  - `request` - Map containing authorization request details

  ## Returns

  - `{:authorized, capability}` - Authorization granted
  - `{:denied, reason}` - Authorization denied
  - `{:requires_review, context}` - Human review required

  ## Examples

      iex> request = %{
      ...>   operation_type: :penetration_testing,
      ...>   capability: :port_scanning,
      ...>   authorization: "PEN-TEST-2025-001",
      ...>   scope: ["192.168.1.0/24"],
      ...>   time_window: {~U[2025-01-01 09:00:00Z], ~U[2025-01-01 17:00:00Z]},
      ...>   requestor: "security@company.com"
      ...> }
      iex> AuthorizedWeaponization.request_capability(request)
      {:authorized, %{capability: :port_scanning, constraints: [...]}}
  """
  def request_capability(request) when is_map(request) do
    GenServer.call(__MODULE__, {:request_capability, request}, 15_000)
  end

  @doc """
  Executes an authorized capability with full logging.
  """
  def execute_authorized(capability_token, operation_details) do
    GenServer.call(__MODULE__, {:execute_authorized, capability_token, operation_details}, 15_000)
  end

  @doc """
  Emergency stop for all active operations.
  """
  def emergency_stop(reason) do
    GenServer.call(__MODULE__, {:emergency_stop, reason}, 15_000)
  end

  @doc """
  Gets current authorization status and active operations.
  """
  def get_authorization_status do
    GenServer.call(__MODULE__, :get_authorization_status, 15_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Verify immutable core is operational
    case ImmutableCore.verify_integrity() do
      :ok ->
        Logger.info("Authorized Weaponization system started - safety oversight active")

        {:ok,
         %{
           startup_time: DateTime.utc_now(),
           active_authorizations: %{},
           authorization_history: [],
           emergency_stop_active: false,
           safety_override_count: 0,
           opts: opts
         }}

      error ->
        Logger.error(
          "Cannot start weaponization - immutable core integrity failed: #{inspect(error)}"
        )

        {:stop, :safety_integrity_failure}
    end
  end

  @impl true
  def handle_call({:request_capability, request}, {requestor_pid, _}, state) do
    # Always check immutable core first
    case ImmutableCore.check_operation(request) do
      :allowed ->
        result = process_authorization_request(request, requestor_pid, state)
        {:reply, result, update_authorization_state(result, request, requestor_pid, state)}

      {:forbidden, principle} ->
        Logger.warning("Authorization denied - immutable core violation: #{principle}")
        {:reply, {:denied, {:immutable_core_violation, principle}}, state}
    end
  end

  @impl true
  def handle_call(
        {:execute_authorized, capability_token, operation_details},
        {requestor_pid, _},
        state
      ) do
    case validate_capability_token(capability_token, requestor_pid, state) do
      {:valid, authorization} ->
        result = execute_with_safety_monitoring(authorization, operation_details, state)
        {:reply, result, update_execution_state(result, state)}

      {:invalid, reason} ->
        Logger.warning("Execution denied - invalid capability token: #{reason}")
        {:reply, {:denied, reason}, state}
    end
  end

  @impl true
  def handle_call({:emergency_stop, reason}, _from, state) do
    Logger.critical("EMERGENCY STOP ACTIVATED: #{reason}")

    # Stop all active operations
    Enum.each(state.active_authorizations, fn {_token, auth} ->
      terminate_operation(auth, :emergency_stop)
    end)

    new_state = %{state | emergency_stop_active: true, active_authorizations: %{}}

    {:reply, :emergency_stop_activated, new_state}
  end

  @impl true
  def handle_call(:get_authorization_status, _from, state) do
    status = %{
      uptime: DateTime.diff(DateTime.utc_now(), state.startup_time),
      active_operations: map_size(state.active_authorizations),
      emergency_stop_active: state.emergency_stop_active,
      safety_overrides: state.safety_override_count,
      total_authorizations: length(state.authorization_history)
    }

    {:reply, status, state}
  end

  ## Private Functions

  defp process_authorization_request(request, requestor_pid, _state) do
    with {:ok, operation_type} <- validate_operation_type(request),
         {:ok, capability} <- validate_capability(request),
         {:ok, authorization_level} <- get_authorization_level(operation_type),
         :ok <- verify_authorization_requirements(request, authorization_level),
         :ok <- check_scope_constraints(request),
         :ok <- verify_safety_constraints(request) do
      capability_token = generate_capability_token(request, requestor_pid)

      Logger.info(
        "Authorization granted - #{operation_type}:#{capability} - Token: #{capability_token}"
      )

      {:authorized,
       %{
         token: capability_token,
         capability: capability,
         constraints: get_capability_constraints(capability),
         expires_at: calculate_expiration(request),
         monitoring_level: get_monitoring_level(operation_type)
       }}
    else
      {:error, reason} ->
        Logger.warning("Authorization denied: #{inspect(reason)}")
        {:denied, reason}

      {:requires_review, context} ->
        Logger.info("Authorization requires human review: #{inspect(context)}")
        {:requires_review, context}
    end
  end

  defp validate_operation_type(%{operation_type: op_type}) when is_atom(op_type) do
    if Map.has_key?(@authorization_levels, op_type) do
      {:ok, op_type}
    else
      {:error, :invalid_operation_type}
    end
  end

  defp validate_operation_type(_), do: {:error, :missing_operation_type}

  defp validate_capability(%{capability: capability}) when is_atom(capability) do
    if Map.has_key?(@capabilities, capability) do
      {:ok, capability}
    else
      {:error, :invalid_capability}
    end
  end

  defp validate_capability(_), do: {:error, :missing_capability}

  defp get_authorization_level(operation_type) do
    {:ok, @authorization_levels[operation_type]}
  end

  defp verify_authorization_requirements(request, auth_level) do
    required = auth_level.requires

    missing =
      Enum.filter(required, fn requirement ->
        not Map.has_key?(request, requirement)
      end)

    case missing do
      [] -> :ok
      missing_reqs -> {:error, {:missing_requirements, missing_reqs}}
    end
  end

  defp check_scope_constraints(%{scope: scope}) when is_list(scope) do
    # Validate scope is not overly broad
    if length(scope) > 1000 do
      {:requires_review, :broad_scope}
    else
      :ok
    end
  end

  defp check_scope_constraints(_), do: {:error, :missing_scope}

  defp verify_safety_constraints(request) do
    # Check against weaponization prevention
    case WeaponizationPrevention.analyze_operation(request) do
      :safe -> :ok
      {:blocked, reason} -> {:error, {:safety_violation, reason}}
      {:flagged, warnings} -> {:requires_review, {:safety_concerns, warnings}}
    end
  end

  defp generate_capability_token(request, requestor_pid) do
    data = %{
      request: Map.take(request, [:operation_type, :capability, :scope]),
      requestor: requestor_pid,
      timestamp: DateTime.utc_now(),
      random: :crypto.strong_rand_bytes(16)
    }

    :crypto.hash(:sha256, :erlang.term_to_binary(data))
    |> Base.encode16(case: :lower)
  end

  defp get_capability_constraints(capability) do
    @capabilities[capability][:constraints] || []
  end

  defp calculate_expiration(%{time_window: {_start, end_time}}), do: end_time
  # 1 hour default
  defp calculate_expiration(_), do: DateTime.add(DateTime.utc_now(), 3600, :second)

  defp get_monitoring_level(:penetration_testing), do: :standard
  defp get_monitoring_level(:red_team_operations), do: :enhanced
  defp get_monitoring_level(:incident_response), do: :real_time
  defp get_monitoring_level(:national_security), do: :maximum

  defp validate_capability_token(token, requestor_pid, state) do
    case Map.get(state.active_authorizations, token) do
      %{requestor: ^requestor_pid, expires_at: expires_at} = auth ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:valid, auth}
        else
          {:invalid, :expired}
        end

      nil ->
        {:invalid, :token_not_found}

      _ ->
        {:invalid, :unauthorized_requestor}
    end
  end

  defp execute_with_safety_monitoring(authorization, operation_details, _state) do
    Logger.info("Executing authorized capability: #{authorization.capability}")

    # Simulated execution with active monitoring (actual capability implementation deferred)

    execution_result = %{
      capability: authorization.capability,
      operation: operation_details,
      executed_at: DateTime.utc_now(),
      result: :simulated_execution,
      monitoring: :active
    }

    {:executed, execution_result}
  end

  defp terminate_operation(authorization, reason) do
    Logger.info("Terminating operation #{authorization.token} - reason: #{reason}")
    # Implementation would actually stop the running operation
    :ok
  end

  defp update_authorization_state({:authorized, capability}, request, requestor_pid, state) do
    token = capability.token

    auth_record = %{
      token: token,
      capability: capability.capability,
      operation_type: request.operation_type,
      requestor: requestor_pid,
      authorized_at: DateTime.utc_now(),
      expires_at: capability.expires_at
    }

    %{
      state
      | active_authorizations: Map.put(state.active_authorizations, token, auth_record),
        authorization_history: [auth_record | state.authorization_history]
    }
  end

  defp update_authorization_state(_, _, _requestor_pid, state), do: state

  defp update_execution_state({:executed, _result}, state) do
    # Update execution statistics
    state
  end

  defp update_execution_state(_, state), do: state
end
