defmodule AiDrift.Enterprise.GovernanceWorkflow do
  @moduledoc """
  Enterprise governance workflow system for RBAC, approval workflows, and emergency procedures.

  Provides comprehensive governance controls for the AI Drift calibration system
  including role-based access control, multi-level approval workflows, emergency
  override procedures, and automated compliance enforcement.

  ## Features

  - **Role-Based Access Control**: Hierarchical roles with granular permissions
  - **Approval Workflows**: Multi-stage approval processes for policy changes
  - **Emergency Procedures**: Secure emergency override with full audit trail
  - **Compliance Integration**: Automatic compliance checking during workflows
  - **Audit Integration**: Complete audit logging of all governance actions

  ## Roles and Permissions

  ### System Roles
  - `:analyst` - View policies, run calibrations, basic analysis
  - `:engineer` - Create/modify policies, configure parameters
  - `:approver` - Approve policy changes, review risk assessments
  - `:administrator` - Full system access, emergency overrides
  - `:auditor` - Read-only access to all audit trails and compliance data

  ### Framework-Specific Roles
  - `:sox_controller` - SOX-specific approval authority
  - `:gdpr_officer` - GDPR data protection oversight
  - `:nis2_coordinator` - NIS2 operational resilience authority

  ## Workflow Types

  ### Standard Approval Workflow
  1. **Initiation**: Engineer creates policy change request
  2. **Review**: Automated compliance and risk assessment
  3. **Approval**: Framework-specific approver review
  4. **Implementation**: Controlled deployment with monitoring

  ### Emergency Override Workflow
  1. **Declaration**: Administrator declares emergency with justification
  2. **Immediate Action**: Policy changes applied immediately
  3. **Notification**: Automated notification to all stakeholders
  4. **Post-Emergency Review**: Mandatory review within 24 hours

  ## Usage

      # Check permissions
      {:ok, authorized} = GovernanceWorkflow.check_permission(user_id, :modify_policy)

      # Start approval workflow
      {:ok, workflow_id} = GovernanceWorkflow.start_approval_workflow(%{
        initiator: user_id,
        action: :policy_change,
        target: policy_id,
        frameworks: [:nis2, :sox],
        justification: "Updated threshold for operational requirements"
      })

      # Emergency override
      {:ok, override_id} = GovernanceWorkflow.emergency_override(%{
        administrator: user_id,
        justification: "Critical incident response",
        policy_changes: [policy_change],
        expected_duration: "4 hours"
      })
  """

  require Logger

  alias AiDrift.Enterprise.AuditTrail

  # Role hierarchy (higher number = more permissions)
  @role_hierarchy %{
    analyst: 1,
    engineer: 2,
    approver: 3,
    administrator: 4,
    auditor: 2,  # Special role with read-only but broad access
    sox_controller: 3,
    gdpr_officer: 3,
    nis2_coordinator: 3
  }

  @type role :: :analyst | :engineer | :approver | :administrator | :auditor |
                :sox_controller | :gdpr_officer | :nis2_coordinator

  @type permission :: :view_policy | :modify_policy | :approve_policy | :emergency_override |
                     :view_decisions | :audit_access | :compliance_override

  @type workflow_type :: :policy_approval | :emergency_override | :compliance_remediation |
                        :audit_review | :parameter_change

  @type workflow_status :: :pending | :in_review | :approved | :rejected | :implemented |
                          :emergency_active | :emergency_completed

  @type workflow_request :: %{
    id: binary(),
    type: workflow_type(),
    status: workflow_status(),
    initiator: binary(),
    target: binary(),
    frameworks: list(atom()),
    justification: String.t(),
    created_at: DateTime.t(),
    updated_at: DateTime.t(),
    approvals: list(map()),
    audit_trail: list(map())
  }

  @doc """
  Checks if a user has permission to perform a specific action.

  Validates user roles against required permissions, considering both
  general roles and framework-specific authorities.

  ## Examples

      # Check basic permission
      {:ok, authorized} = GovernanceWorkflow.check_permission("user_123", :modify_policy)

      # Check framework-specific permission
      {:ok, authorized} = GovernanceWorkflow.check_permission("user_123", :approve_policy,
        framework: :sox)

      # Check with context
      {:ok, authorized} = GovernanceWorkflow.check_permission("user_123", :emergency_override,
        context: %{incident_severity: :critical})
  """
  @spec check_permission(binary(), permission(), map()) :: {:ok, boolean()} | {:error, term()}
  def check_permission(user_id, permission, opts \\ %{}) do
    Logger.debug("Checking permission",
      user_id: user_id,
      permission: permission,
      opts: Map.keys(opts)
    )

    with {:ok, user_roles} <- get_user_roles(user_id),
         {:ok, required_roles} <- get_required_roles(permission, opts),
         {:ok, authorized} <- check_role_authorization(user_roles, required_roles, opts) do

      Logger.info("Permission check completed",
        user_id: user_id,
        permission: permission,
        authorized: authorized
      )

      {:ok, authorized}
    else
      {:error, reason} = error ->
        Logger.warning("Permission check failed",
          user_id: user_id,
          permission: permission,
          error: reason
        )
        error
    end
  end

  @doc """
  Starts an approval workflow for policy changes or system modifications.

  Creates a new workflow request with automated compliance assessment
  and routes to appropriate approvers based on regulatory frameworks.

  ## Examples

      # Standard policy change workflow
      {:ok, workflow_id} = GovernanceWorkflow.start_approval_workflow(%{
        initiator: "engineer_123",
        action: :policy_change,
        target: "policy_v2.0",
        frameworks: [:nis2, :sox],
        justification: "Updated thresholds for improved detection accuracy",
        policy_diff: %{
          threshold_change: {0.85, 0.90},
          confidence_change: {0.95, 0.99}
        }
      })

      # Framework-specific approval
      {:ok, workflow_id} = GovernanceWorkflow.start_approval_workflow(%{
        initiator: "engineer_456",
        action: :compliance_configuration,
        target: "nis2_config",
        frameworks: [:nis2],
        justification: "Updated incident detection parameters"
      })
  """
  @spec start_approval_workflow(map()) :: {:ok, binary()} | {:error, term()}
  def start_approval_workflow(request_params) do
    Logger.info("Starting approval workflow",
      initiator: Map.get(request_params, :initiator),
      action: Map.get(request_params, :action),
      frameworks: Map.get(request_params, :frameworks)
    )

    with {:ok, validated_request} <- validate_workflow_request(request_params),
         {:ok, compliance_assessment} <- assess_request_compliance(validated_request),
         {:ok, workflow_id} <- create_workflow_request(validated_request, compliance_assessment),
         {:ok, approvers} <- determine_required_approvers(validated_request),
         :ok <- notify_approvers(workflow_id, approvers) do

      Logger.info("Approval workflow started successfully",
        workflow_id: workflow_id,
        approvers: length(approvers)
      )

      # Record in audit trail
      :ok = AuditTrail.record_workflow_initiation(workflow_id, validated_request)

      {:ok, workflow_id}
    else
      {:error, reason} = error ->
        Logger.error("Failed to start approval workflow",
          initiator: Map.get(request_params, :initiator),
          error: reason
        )
        error
    end
  end

  @doc """
  Processes an approval or rejection decision for a pending workflow.

  Records the approval decision and automatically advances the workflow
  to the next stage or implements changes if all approvals are complete.

  ## Examples

      # Approve workflow
      :ok = GovernanceWorkflow.process_approval(workflow_id, %{
        approver: "approver_123",
        decision: :approved,
        comments: "Risk assessment acceptable, proceed with implementation"
      })

      # Reject with feedback
      :ok = GovernanceWorkflow.process_approval(workflow_id, %{
        approver: "sox_controller",
        decision: :rejected,
        comments: "Threshold too low for SOX compliance requirements",
        required_changes: ["Increase minimum threshold to 0.95"]
      })
  """
  @spec process_approval(binary(), map()) :: :ok | {:error, term()}
  def process_approval(workflow_id, approval_decision) do
    Logger.info("Processing approval decision",
      workflow_id: workflow_id,
      approver: Map.get(approval_decision, :approver),
      decision: Map.get(approval_decision, :decision)
    )

    with {:ok, workflow} <- get_workflow(workflow_id),
         {:ok, _authorized} <- verify_approver_authority(workflow, Map.get(approval_decision, :approver)),
         :ok <- record_approval_decision(workflow, approval_decision),
         {:ok, next_action} <- determine_workflow_next_action(workflow, approval_decision) do

      case next_action do
        :implement_changes ->
          :ok = implement_approved_changes(workflow)
          Logger.info("Workflow completed and changes implemented", workflow_id: workflow_id)

        :await_additional_approvals ->
          Logger.info("Workflow pending additional approvals", workflow_id: workflow_id)

        :workflow_rejected ->
          :ok = finalize_rejected_workflow(workflow)
          Logger.info("Workflow rejected", workflow_id: workflow_id)
      end

      # Record in audit trail
      :ok = AuditTrail.record_approval_decision(workflow_id, approval_decision)

      :ok
    else
      {:error, reason} = error ->
        Logger.error("Failed to process approval",
          workflow_id: workflow_id,
          error: reason
        )
        error
    end
  end

  @doc """
  Executes an emergency override procedure with immediate policy changes.

  Provides secure emergency override capability with mandatory justification,
  immediate notification, and scheduled post-emergency review.

  ## Examples

      # Critical incident override
      {:ok, override_id} = GovernanceWorkflow.emergency_override(%{
        administrator: "admin_123",
        incident_type: :security_breach,
        justification: "Critical security incident requires immediate threshold adjustment",
        policy_changes: [
          %{policy_id: "policy_v1.0", field: :derived_threshold, new_value: 0.99}
        ],
        expected_duration: "2 hours",
        incident_reference: "INC-2026-001"
      })

      # Operational emergency
      {:ok, override_id} = GovernanceWorkflow.emergency_override(%{
        administrator: "ops_lead",
        incident_type: :operational_disruption,
        justification: "System performance degradation requires calibration adjustment",
        policy_changes: [policy_adjustment],
        expected_duration: "4 hours"
      })
  """
  @spec emergency_override(map()) :: {:ok, binary()} | {:error, term()}
  def emergency_override(override_params) do
    Logger.warning("Emergency override initiated",
      administrator: Map.get(override_params, :administrator),
      incident_type: Map.get(override_params, :incident_type)
    )

    with {:ok, _authorized} <- verify_emergency_authority(Map.get(override_params, :administrator)),
         {:ok, validated_params} <- validate_emergency_override(override_params),
         {:ok, override_id} <- create_emergency_override(validated_params),
         :ok <- apply_emergency_changes(validated_params),
         :ok <- notify_emergency_stakeholders(override_id, validated_params),
         :ok <- schedule_post_emergency_review(override_id, validated_params) do

      Logger.critical("Emergency override completed",
        override_id: override_id,
        administrator: Map.get(override_params, :administrator),
        changes_count: length(Map.get(validated_params, :policy_changes, []))
      )

      # Record in audit trail with high priority
      :ok = AuditTrail.record_emergency_override(override_id, validated_params)

      {:ok, override_id}
    else
      {:error, reason} = error ->
        Logger.error("Emergency override failed",
          administrator: Map.get(override_params, :administrator),
          error: reason
        )
        error
    end
  end

  @doc """
  Retrieves the current status of a workflow or emergency override.

  Provides complete workflow status including approvals, pending actions,
  and timeline information.

  ## Examples

      {:ok, status} = GovernanceWorkflow.get_workflow_status(workflow_id)

      status.current_stage        # => :pending_approval
      status.required_approvers   # => ["sox_controller", "approver_123"]
      status.completed_approvals  # => [%{approver: "nis2_coordinator", ...}]
      status.estimated_completion # => ~U[2026-02-26 14:00:00Z]
  """
  @spec get_workflow_status(binary()) :: {:ok, map()} | {:error, term()}
  def get_workflow_status(workflow_id) do
    with {:ok, workflow} <- get_workflow(workflow_id) do
      status = %{
        workflow_id: workflow_id,
        type: workflow.type,
        current_stage: determine_current_stage(workflow),
        status: workflow.status,
        progress_percentage: calculate_workflow_progress(workflow),
        required_approvers: extract_required_approvers(workflow),
        completed_approvals: extract_completed_approvals(workflow),
        pending_approvers: calculate_pending_approvers(workflow),
        estimated_completion: estimate_completion_time(workflow),
        can_be_expedited: can_expedite_workflow(workflow),
        last_activity: get_last_activity_timestamp(workflow)
      }

      {:ok, status}
    end
  end

  @doc """
  Lists all active workflows for a user or system.

  Provides filtered view of workflows based on user role and permissions.

  ## Examples

      # Get workflows for a specific user
      {:ok, workflows} = GovernanceWorkflow.list_workflows(user_id: "user_123")

      # Get workflows by status
      {:ok, workflows} = GovernanceWorkflow.list_workflows(status: :pending)

      # Get workflows by framework
      {:ok, workflows} = GovernanceWorkflow.list_workflows(framework: :sox)
  """
  @spec list_workflows(map()) :: {:ok, list(map())} | {:error, term()}
  def list_workflows(filters \\ %{}) do
    with {:ok, all_workflows} <- fetch_all_workflows(),
         {:ok, filtered_workflows} <- apply_workflow_filters(all_workflows, filters),
         {:ok, accessible_workflows} <- filter_by_user_permissions(filtered_workflows, filters) do
      {:ok, accessible_workflows}
    end
  end

  # Private implementation functions

  defp get_user_roles(user_id) do
    # In a real implementation, this would fetch from user management system
    # For now, return mock roles based on user_id pattern
    roles = case user_id do
      "admin_" <> _ -> [:administrator]
      "approver_" <> _ -> [:approver]
      "engineer_" <> _ -> [:engineer]
      "sox_" <> _ -> [:sox_controller]
      "gdpr_" <> _ -> [:gdpr_officer]
      "nis2_" <> _ -> [:nis2_coordinator]
      "auditor_" <> _ -> [:auditor]
      _ -> [:analyst]
    end

    {:ok, roles}
  end

  defp get_required_roles(permission, opts) do
    base_requirements = %{
      view_policy: [:analyst, :engineer, :approver, :administrator, :auditor],
      modify_policy: [:engineer, :approver, :administrator],
      approve_policy: [:approver, :administrator],
      emergency_override: [:administrator],
      view_decisions: [:analyst, :engineer, :approver, :administrator, :auditor],
      audit_access: [:auditor, :administrator],
      compliance_override: [:administrator]
    }

    framework = Map.get(opts, :framework)

    required_roles = case {permission, framework} do
      {:approve_policy, :sox} -> [:sox_controller, :administrator]
      {:approve_policy, :gdpr} -> [:gdpr_officer, :administrator]
      {:approve_policy, :nis2} -> [:nis2_coordinator, :administrator]
      {perm, nil} -> Map.get(base_requirements, perm, [])
      {perm, _framework} -> Map.get(base_requirements, perm, [])
    end

    {:ok, required_roles}
  end

  defp check_role_authorization(user_roles, required_roles, _opts) do
    # Check if user has any of the required roles
    has_permission = Enum.any?(required_roles, fn required_role ->
      Enum.any?(user_roles, fn user_role ->
        role_hierarchy_level(user_role) >= role_hierarchy_level(required_role)
      end)
    end)

    {:ok, has_permission}
  end

  defp role_hierarchy_level(role) do
    Map.get(@role_hierarchy, role, 0)
  end

  defp validate_workflow_request(request_params) do
    required_fields = [:initiator, :action, :target, :frameworks, :justification]

    case Enum.find(required_fields, &(!Map.has_key?(request_params, &1))) do
      nil ->
        validated = Map.merge(%{
          id: generate_workflow_id(),
          type: :policy_approval,
          status: :pending,
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now(),
          approvals: [],
          audit_trail: []
        }, request_params)
        {:ok, validated}

      missing_field ->
        {:error, "Missing required field: #{missing_field}"}
    end
  end

  defp assess_request_compliance(request) do
    # Perform automated compliance assessment
    frameworks = Map.get(request, :frameworks, [])

    case frameworks do
      [] ->
        {:ok, %{compliant: true, violations: [], recommendations: []}}

      _ ->
        # Simulate compliance assessment
        assessment = %{
          compliant: true,
          violations: [],
          recommendations: ["Consider impact on detection sensitivity"],
          risk_score: 0.3,
          confidence: 0.85
        }
        {:ok, assessment}
    end
  end

  defp create_workflow_request(request, compliance_assessment) do
    workflow_id = request.id

    # Store workflow in process state (in real implementation, would use database/ETS)
    workflow = Map.put(request, :compliance_assessment, compliance_assessment)
    Process.put({:workflow, workflow_id}, workflow)

    {:ok, workflow_id}
  end

  defp determine_required_approvers(request) do
    frameworks = Map.get(request, :frameworks, [])

    approvers = Enum.flat_map(frameworks, fn framework ->
      case framework do
        :sox -> ["sox_controller"]
        :gdpr -> ["gdpr_officer"]
        :nis2 -> ["nis2_coordinator"]
        :basel_iii -> ["risk_officer"]
        :iso_27001 -> ["security_officer"]
        _ -> ["approver"]
      end
    end) |> Enum.uniq()

    # Add general approver if no framework-specific approvers
    final_approvers = if Enum.empty?(approvers), do: ["approver"], else: approvers

    {:ok, final_approvers}
  end

  defp notify_approvers(_workflow_id, approvers) do
    Logger.info("Notifying approvers", approvers: approvers)
    # In real implementation, would send notifications via email, Slack, etc.
    :ok
  end

  defp get_workflow(workflow_id) do
    case Process.get({:workflow, workflow_id}) do
      nil -> {:error, "Workflow not found"}
      workflow -> {:ok, workflow}
    end
  end

  defp verify_approver_authority(workflow, approver_id) do
    with {:ok, required_approvers} <- determine_required_approvers(workflow),
         {:ok, approver_roles} <- get_user_roles(approver_id) do

      # Check if approver has authority for this workflow
      has_authority = Enum.any?(required_approvers, fn required_approver ->
        case required_approver do
          ^approver_id -> true  # Direct match
          role when is_atom(role) -> role in approver_roles
          _ -> false
        end
      end) or :administrator in approver_roles

      {:ok, has_authority}
    end
  end

  defp record_approval_decision(workflow, approval_decision) do
    approval_record = Map.merge(approval_decision, %{
      timestamp: DateTime.utc_now(),
      approval_id: generate_approval_id()
    })

    updated_workflow = Map.update(workflow, :approvals, [], fn approvals ->
      [approval_record | approvals]
    end)

    # Update stored workflow
    Process.put({:workflow, workflow.id}, updated_workflow)
    :ok
  end

  defp determine_workflow_next_action(workflow, approval_decision) do
    case Map.get(approval_decision, :decision) do
      :rejected ->
        {:ok, :workflow_rejected}

      :approved ->
        with {:ok, required_approvers} <- determine_required_approvers(workflow) do
          completed_approvers = workflow.approvals
                               |> Enum.map(&Map.get(&1, :approver))
                               |> Enum.filter(&(&1 != nil))

          all_approved = Enum.all?(required_approvers, fn required ->
            required in completed_approvers or
            Enum.any?(completed_approvers, fn approver ->
              {:ok, roles} = get_user_roles(approver)
              required in roles or :administrator in roles
            end)
          end)

          if all_approved do
            {:ok, :implement_changes}
          else
            {:ok, :await_additional_approvals}
          end
        end
    end
  end

  defp implement_approved_changes(workflow) do
    Logger.info("Implementing approved changes", workflow_id: workflow.id)

    # Update workflow status
    updated_workflow = Map.merge(workflow, %{
      status: :implemented,
      updated_at: DateTime.utc_now(),
      implementation_timestamp: DateTime.utc_now()
    })

    Process.put({:workflow, workflow.id}, updated_workflow)
    :ok
  end

  defp finalize_rejected_workflow(workflow) do
    updated_workflow = Map.merge(workflow, %{
      status: :rejected,
      updated_at: DateTime.utc_now()
    })

    Process.put({:workflow, workflow.id}, updated_workflow)
    :ok
  end

  # Emergency override functions

  defp verify_emergency_authority(administrator_id) do
    with {:ok, roles} <- get_user_roles(administrator_id) do
      has_authority = :administrator in roles
      if has_authority do
        {:ok, true}
      else
        {:error, "Insufficient authority for emergency override"}
      end
    end
  end

  defp validate_emergency_override(params) do
    required_fields = [:administrator, :justification, :policy_changes]

    case Enum.find(required_fields, &(!Map.has_key?(params, &1))) do
      nil ->
        validated = Map.merge(%{
          id: generate_override_id(),
          type: :emergency_override,
          status: :emergency_active,
          created_at: DateTime.utc_now(),
          incident_type: :unspecified,
          expected_duration: "24 hours"
        }, params)
        {:ok, validated}

      missing_field ->
        {:error, "Missing required field: #{missing_field}"}
    end
  end

  defp create_emergency_override(params) do
    override_id = params.id
    Process.put({:emergency_override, override_id}, params)
    {:ok, override_id}
  end

  defp apply_emergency_changes(params) do
    Logger.critical("Applying emergency policy changes",
      override_id: params.id,
      changes: length(params.policy_changes)
    )

    # In real implementation, would apply actual policy changes
    :ok
  end

  defp notify_emergency_stakeholders(_override_id, _params) do
    Logger.critical("Notifying emergency stakeholders")
    # Send immediate notifications to all relevant parties
    :ok
  end

  defp schedule_post_emergency_review(override_id, _params) do
    review_time = DateTime.utc_now() |> DateTime.add(24, :hour)

    Logger.info("Post-emergency review scheduled",
      override_id: override_id,
      review_time: review_time
    )

    # In real implementation, would schedule automated review process
    :ok
  end

  # Workflow status functions

  defp determine_current_stage(workflow) do
    case workflow.status do
      :pending -> :initiation
      :in_review -> :approval_pending
      :approved -> :implementation_ready
      :implemented -> :completed
      :rejected -> :rejected
      :emergency_active -> :emergency_in_progress
      :emergency_completed -> :post_emergency_review
    end
  end

  defp calculate_workflow_progress(workflow) do
    total_approvals_needed = length(Map.get(workflow, :required_approvers, []))
    completed_approvals = length(Map.get(workflow, :approvals, []))

    if total_approvals_needed > 0 do
      (completed_approvals / total_approvals_needed * 100.0) |> min(100.0)
    else
      case workflow.status do
        :implemented -> 100.0
        :rejected -> 0.0
        _ -> 50.0
      end
    end
  end

  defp extract_required_approvers(workflow) do
    {:ok, required} = determine_required_approvers(workflow)
    required
  end

  defp extract_completed_approvals(workflow) do
    Map.get(workflow, :approvals, [])
  end

  defp calculate_pending_approvers(workflow) do
    required = extract_required_approvers(workflow)
    completed = extract_completed_approvals(workflow) |> Enum.map(&Map.get(&1, :approver))

    required -- completed
  end

  defp estimate_completion_time(workflow) do
    pending_approvers = calculate_pending_approvers(workflow)

    # Estimate 24 hours per pending approval
    hours_to_completion = length(pending_approvers) * 24

    DateTime.utc_now() |> DateTime.add(hours_to_completion, :hour)
  end

  defp can_expedite_workflow(workflow) do
    # Workflow can be expedited if it has high-priority justification
    # and involves critical systems
    workflow.status == :pending and
    String.contains?(Map.get(workflow, :justification, ""), ["critical", "urgent", "emergency"])
  end

  defp get_last_activity_timestamp(workflow) do
    timestamps = [
      workflow.created_at,
      workflow.updated_at,
      workflow.approvals |> Enum.map(&Map.get(&1, :timestamp)) |> Enum.max(DateTime, fn -> workflow.created_at end)
    ]

    Enum.max(timestamps, DateTime)
  end

  # Workflow listing functions

  defp fetch_all_workflows do
    workflows = Process.get()
                |> Enum.filter(fn {key, _value} -> match?({:workflow, _id}, key) end)
                |> Enum.map(fn {_key, workflow} -> workflow end)

    {:ok, workflows}
  end

  defp apply_workflow_filters(workflows, filters) do
    filtered = Enum.filter(workflows, fn workflow ->
      Enum.all?(filters, fn {filter_key, filter_value} ->
        case filter_key do
          :status -> workflow.status == filter_value
          :type -> workflow.type == filter_value
          :framework -> filter_value in Map.get(workflow, :frameworks, [])
          :user_id -> workflow.initiator == filter_value
          _ -> true  # Unknown filters are ignored
        end
      end)
    end)

    {:ok, filtered}
  end

  defp filter_by_user_permissions(workflows, filters) do
    user_id = Map.get(filters, :user_id)

    if user_id do
      with {:ok, user_roles} <- get_user_roles(user_id) do
        # Filter workflows based on user permissions
        accessible = if :auditor in user_roles or :administrator in user_roles do
          workflows  # Auditors and admins can see all workflows
        else
          Enum.filter(workflows, &(Map.get(&1, :initiator) == user_id))
        end

        {:ok, accessible}
      end
    else
      {:ok, workflows}
    end
  end

  # Utility functions

  defp generate_workflow_id do
    "wf_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_approval_id do
    "appr_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_override_id do
    "ovr_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
