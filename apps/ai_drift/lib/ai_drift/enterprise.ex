defmodule AiDrift.Enterprise do
  @moduledoc """
  Enterprise Policy Management System for AI Drift Calibration Laboratory.

  Provides versioned policy storage, audit trails, compliance tracking, and
  deployment/rollback mechanisms for enterprise AI drift policies.

  ## Features

  - Policy versioning with semantic versioning
  - Full audit trail for all policy changes
  - Automated rollback capabilities
  - Compliance tracking and reporting
  - Integration with governance frameworks
  - Real-time policy validation

  ## Usage

      # Create new policy
      {:ok, policy} = AiDrift.Enterprise.create_policy(%{
        version: "1.0.0",
        cost_fp: 10.0,
        cost_fn: 100.0,
        profile: :balanced,
        tests: [:ks, :psi],
        calibration_method: :platt,
        metadata: %{department: "risk_management", approver: "jane.doe@company.com"}
      })

      # Deploy to production
      {:ok, deployment} = AiDrift.Enterprise.deploy_policy(policy.id, %{
        environment: :production,
        rollout_strategy: :canary,
        canary_percentage: 5
      })

      # Monitor deployment
      {:ok, status} = AiDrift.Enterprise.deployment_status(deployment.id)

      # Emergency rollback
      {:ok, rollback} = AiDrift.Enterprise.rollback_policy(policy.id, "1.0.0")
  """

  import Ecto.Query

  alias AiDrift.Enterprise.Policy
  alias AiDrift.Enterprise.PolicyVersion
  alias AiDrift.Enterprise.Deployment
  alias AiDrift.Enterprise.AuditLog
  alias AiDrift.Repo

  @type policy_params :: %{
    version: String.t(),
    cost_fp: float(),
    cost_fn: float(),
    profile: atom(),
    tests: [atom()],
    calibration_method: atom(),
    metadata: map()
  }

  @type deployment_params :: %{
    environment: atom(),
    rollout_strategy: atom(),
    canary_percentage: integer()
  }

  # Policy Management

  @doc """
  Create a new versioned policy with full audit trail.
  """
  @spec create_policy(policy_params(), keyword()) :: {:ok, Policy.t()} | {:error, term()}
  def create_policy(params, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)

    result = Repo.transaction(fn ->
      # Create policy record
      policy = %Policy{}
      |> Policy.changeset(params)
      |> Repo.insert!()

      # Create initial version
      version_params = Map.put(params, :policy_id, policy.id)
      version = %PolicyVersion{}
      |> PolicyVersion.changeset(version_params)
      |> Repo.insert!()

      # Audit trail
      audit_params = %{
        policy_id: policy.id,
        action: :policy_created,
        actor: user_id || "system",
        changes: params,
        metadata: %{version: params.version}
      }
      %AuditLog{}
      |> AuditLog.changeset(audit_params)
      |> Repo.insert!()

      {policy, version}
    end)

    case result do
      {:ok, {policy, _version}} -> {:ok, policy}
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Update an existing policy, creating a new version.
  """
  @spec update_policy(String.t(), policy_params(), keyword()) :: {:ok, Policy.t()} | {:error, term()}
  def update_policy(policy_id, params, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)

    with {:ok, policy} <- fetch_policy(policy_id),
         {:ok, changes} <- validate_policy_changes(policy, params) do

      result = Repo.transaction(fn ->
        # Update policy
        updated_policy = policy
        |> Policy.changeset(params)
        |> Repo.update!()

        # Create new version
        version_params = Map.put(params, :policy_id, policy_id)
        version = %PolicyVersion{}
        |> PolicyVersion.changeset(version_params)
        |> Repo.insert!()

        # Audit trail
        audit_params = %{
          policy_id: policy_id,
          action: :policy_updated,
          actor: user_id || "system",
          changes: changes,
          metadata: %{
            old_version: policy.version,
            new_version: params.version
          }
        }
        %AuditLog{}
        |> AuditLog.changeset(audit_params)
        |> Repo.insert!()

        {updated_policy, version}
      end)

      case result do
        {:ok, {policy, _version}} -> {:ok, policy}
        {:error, error} -> {:error, error}
      end
    end
  end

  @doc """
  Fetch a policy by ID with latest version information.
  """
  @spec fetch_policy(String.t()) :: {:ok, Policy.t()} | {:error, :not_found}
  def fetch_policy(policy_id) do
    query = from p in Policy,
            where: p.id == ^policy_id,
            preload: [:versions, :deployments, :audit_logs]

    case Repo.one(query) do
      nil -> {:error, :not_found}
      policy -> {:ok, policy}
    end
  end

  @doc """
  List all active policies with pagination.
  """
  @spec list_policies(keyword()) :: {:ok, [Policy.t()], map()}
  def list_policies(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    active_only = Keyword.get(opts, :active_only, true)

    query = from p in Policy,
            preload: [:versions],
            limit: ^limit,
            offset: ^offset,
            order_by: [desc: p.updated_at]

    query = if active_only do
      where(query, [p], p.active == true)
    else
      query
    end

    policies = Repo.all(query)
    total = count_policies(active_only)

    pagination = %{
      limit: limit,
      offset: offset,
      total: total,
      has_next: (offset + limit) < total
    }

    {:ok, policies, pagination}
  end

  # Deployment Management

  @doc """
  Deploy a policy to specified environment with rollout strategy.
  """
  @spec deploy_policy(String.t(), deployment_params(), keyword()) :: {:ok, Deployment.t()} | {:error, term()}
  def deploy_policy(policy_id, params, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)

    with {:ok, policy} <- fetch_policy(policy_id),
         :ok <- validate_deployment_params(params),
         :ok <- check_deployment_permissions(policy, params, user_id) do

      result = Repo.transaction(fn ->
        # Create deployment record
        deployment_params = Map.put(params, :policy_id, policy_id)
        deployment = %Deployment{}
        |> Deployment.changeset(deployment_params)
        |> Repo.insert!()

        # Execute deployment strategy
        case params.rollout_strategy do
          :immediate -> execute_immediate_deployment(deployment)
          :canary -> execute_canary_deployment(deployment)
          :blue_green -> execute_blue_green_deployment(deployment)
          strategy -> {:error, {:unsupported_strategy, strategy}}
        end

        # Audit trail
        audit_params = %{
          policy_id: policy_id,
          action: :deployment_started,
          actor: user_id || "system",
          changes: params,
          metadata: %{
            deployment_id: deployment.id,
            environment: params.environment
          }
        }
        %AuditLog{}
        |> AuditLog.changeset(audit_params)
        |> Repo.insert!()

        deployment
      end)

      case result do
        {:ok, deployment} -> {:ok, deployment}
        {:error, error} -> {:error, error}
      end
    end
  end

  @doc """
  Check deployment status and health metrics.
  """
  @spec deployment_status(String.t()) :: {:ok, map()} | {:error, term()}
  def deployment_status(deployment_id) do
    with {:ok, deployment} <- fetch_deployment(deployment_id) do
      status = %{
        id: deployment.id,
        status: deployment.status,
        progress: deployment.progress,
        health_metrics: deployment.health_metrics,
        rollout_strategy: deployment.rollout_strategy,
        started_at: deployment.started_at,
        completed_at: deployment.completed_at,
        error_message: deployment.error_message
      }

      {:ok, status}
    end
  end

  @doc """
  Rollback a policy to a previous version.
  """
  @spec rollback_policy(String.t(), String.t(), keyword()) :: {:ok, Deployment.t()} | {:error, term()}
  def rollback_policy(policy_id, target_version, opts \\ []) do
    user_id = Keyword.get(opts, :user_id)
    reason = Keyword.get(opts, :reason, "Manual rollback")

    with {:ok, policy} <- fetch_policy(policy_id),
         {:ok, target_policy_version} <- fetch_policy_version(policy_id, target_version),
         :ok <- validate_rollback_permissions(policy, user_id) do

      result = Repo.transaction(fn ->
        # Create rollback deployment
        rollback_params = %{
          policy_id: policy_id,
          environment: :production, # Default to production
          rollout_strategy: :immediate,
          is_rollback: true,
          rollback_target_version: target_version,
          rollback_reason: reason
        }

        deployment = %Deployment{}
        |> Deployment.changeset(rollback_params)
        |> Repo.insert!()

        # Execute rollback
        execute_rollback_deployment(deployment, target_policy_version)

        # Audit trail
        audit_params = %{
          policy_id: policy_id,
          action: :rollback_initiated,
          actor: user_id || "system",
          changes: %{target_version: target_version},
          metadata: %{
            deployment_id: deployment.id,
            reason: reason
          }
        }
        %AuditLog{}
        |> AuditLog.changeset(audit_params)
        |> Repo.insert!()

        deployment
      end)

      case result do
        {:ok, deployment} -> {:ok, deployment}
        {:error, error} -> {:error, error}
      end
    end
  end

  # Compliance & Audit

  @doc """
  Generate comprehensive audit report for policy changes and deployments.
  """
  @spec audit_report(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def audit_report(policy_id, opts \\ []) do
    start_date = Keyword.get(opts, :start_date, DateTime.utc_now() |> DateTime.add(-30, :day))
    end_date = Keyword.get(opts, :end_date, DateTime.utc_now())

    with {:ok, policy} <- fetch_policy(policy_id) do
      audit_logs =
        from a in AuditLog,
          where: a.policy_id == ^policy_id and
                 a.inserted_at >= ^start_date and
                 a.inserted_at <= ^end_date,
          order_by: [desc: a.inserted_at]

      audit_logs = Repo.all(from q in audit_logs, limit: 10_000)

      deployments =
        from d in Deployment,
          where: d.policy_id == ^policy_id and
                 d.started_at >= ^start_date and
                 d.started_at <= ^end_date,
          order_by: [desc: d.started_at],
          limit: 1000

      deployments = Repo.all(deployments)

      versions =
        from v in PolicyVersion,
          where: v.policy_id == ^policy_id and
                 v.inserted_at >= ^start_date and
                 v.inserted_at <= ^end_date,
          order_by: [desc: v.inserted_at],
          limit: 1000

      versions = Repo.all(versions)

      report = %{
        policy: policy,
        period: %{start: start_date, end: end_date},
        audit_logs: audit_logs,
        deployments: deployments,
        versions: versions,
        statistics: %{
          total_changes: length(audit_logs),
          total_deployments: length(deployments),
          total_versions: length(versions),
          rollback_count: Enum.count(deployments, & &1.is_rollback),
          success_rate: calculate_deployment_success_rate(deployments)
        }
      }

      {:ok, report}
    end
  end

  @doc """
  Validate policy compliance against governance framework.
  """
  @spec compliance_check(String.t()) :: {:ok, map()} | {:error, term()}
  def compliance_check(policy_id) do
    with {:ok, policy} <- fetch_policy(policy_id) do
      checks = %{
        version_format: validate_semantic_version(policy.version),
        cost_model_valid: validate_cost_model(policy.cost_fp, policy.cost_fn),
        approval_required: check_approval_requirement(policy),
        test_coverage: check_policy_test_coverage(policy),
        documentation: check_policy_documentation(policy),
        deployment_approval: check_deployment_approval(policy)
      }

      overall_compliance = Enum.all?(checks, fn {_check, result} -> result.status == :pass end)

      result = %{
        policy_id: policy_id,
        overall_compliant: overall_compliance,
        checks: checks,
        recommendations: generate_compliance_recommendations(checks),
        last_checked: DateTime.utc_now()
      }

      {:ok, result}
    end
  end

  # Private functions

  defp validate_policy_changes(current_policy, new_params) do
    changes = Map.new(new_params, fn {key, value} ->
      current_value = Map.get(current_policy, key)
      if current_value != value do
        {key, %{from: current_value, to: value}}
      else
        {key, :unchanged}
      end
    end)
    |> Enum.reject(fn {_key, change} -> change == :unchanged end)
    |> Map.new()

    {:ok, changes}
  end

  defp validate_deployment_params(params) do
    required_fields = [:environment, :rollout_strategy]

    missing_fields = Enum.reject(required_fields, &Map.has_key?(params, &1))

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:missing_fields, missing_fields}}
    end
  end

  defp check_deployment_permissions(_policy, _params, nil), do: {:error, :user_required}
  defp check_deployment_permissions(_policy, _params, _user_id), do: :ok

  defp execute_immediate_deployment(deployment) do
    # Implementation for immediate deployment
    deployment
    |> Deployment.changeset(%{
      status: :completed,
      progress: 100,
      completed_at: DateTime.utc_now()
    })
    |> Repo.update!()
  end

  defp execute_canary_deployment(deployment) do
    # Implementation for canary deployment
    deployment
    |> Deployment.changeset(%{
      status: :in_progress,
      progress: deployment.canary_percentage || 5
    })
    |> Repo.update!()
  end

  defp execute_blue_green_deployment(deployment) do
    # Implementation for blue-green deployment
    deployment
    |> Deployment.changeset(%{
      status: :in_progress,
      progress: 50
    })
    |> Repo.update!()
  end

  defp execute_rollback_deployment(deployment, _target_version) do
    deployment
    |> Deployment.changeset(%{
      status: :completed,
      progress: 100,
      completed_at: DateTime.utc_now()
    })
    |> Repo.update!()
  end

  defp fetch_deployment(deployment_id) do
    case Repo.get(Deployment, deployment_id) do
      nil -> {:error, :not_found}
      deployment -> {:ok, deployment}
    end
  end

  defp fetch_policy_version(policy_id, version) do
    query = from v in PolicyVersion,
            where: v.policy_id == ^policy_id and v.version == ^version

    case Repo.one(query) do
      nil -> {:error, :version_not_found}
      version -> {:ok, version}
    end
  end

  defp validate_rollback_permissions(_policy, nil), do: {:error, :user_required}
  defp validate_rollback_permissions(_policy, _user_id), do: :ok

  defp count_policies(active_only) do
    query = from p in Policy, select: count(p.id)

    query = if active_only do
      where(query, [p], p.active == true)
    else
      query
    end

    Repo.one(query)
  end

  defp calculate_deployment_success_rate(deployments) do
    if Enum.empty?(deployments) do
      0.0
    else
      successful = Enum.count(deployments, &(&1.status == :completed))
      successful / length(deployments)
    end
  end

  # Compliance validation functions

  defp validate_semantic_version(version) do
    case Regex.match?(~r/^\d+\.\d+\.\d+$/, version) do
      true -> %{status: :pass, message: "Valid semantic version"}
      false -> %{status: :fail, message: "Invalid semantic version format"}
    end
  end

  defp validate_cost_model(cost_fp, cost_fn) do
    cond do
      cost_fp <= 0 or cost_fn <= 0 ->
        %{status: :fail, message: "Costs must be positive"}
      cost_fp == cost_fn ->
        %{status: :warning, message: "Equal costs may not reflect business reality"}
      true ->
        %{status: :pass, message: "Valid cost model"}
    end
  end

  defp check_approval_requirement(policy) do
    case policy.metadata do
      %{"approver" => approver} when is_binary(approver) and byte_size(approver) > 0 ->
        %{status: :pass, message: "Approved by #{approver}"}

      _ ->
        %{status: :fail, message: "Policy requires an approver in metadata"}
    end
  end

  defp check_policy_test_coverage(policy) do
    test_count = length(policy.tests || [])

    cond do
      test_count >= 2 ->
        %{status: :pass, message: "#{test_count} statistical tests configured"}

      test_count == 1 ->
        %{status: :warning, message: "Only 1 test configured; minimum 2 recommended for ensemble"}

      true ->
        %{status: :fail, message: "No statistical tests configured"}
    end
  end

  defp check_policy_documentation(policy) do
    metadata = policy.metadata || %{}

    required_docs = ["department", "business_justification"]
    missing = Enum.reject(required_docs, &Map.has_key?(metadata, &1))

    if Enum.empty?(missing) do
      %{status: :pass, message: "Required documentation present"}
    else
      %{status: :fail, message: "Missing documentation: #{Enum.join(missing, ", ")}"}
    end
  end

  defp check_deployment_approval(policy) do
    metadata = policy.metadata || %{}

    has_approver = Map.has_key?(metadata, "approver")
    has_justification = Map.has_key?(metadata, "business_justification")

    cond do
      has_approver and has_justification ->
        %{status: :pass, message: "Deployment approved with justification"}

      has_approver ->
        %{status: :warning, message: "Approved but missing business justification"}

      true ->
        %{status: :fail, message: "No deployment approval on record"}
    end
  end

  defp generate_compliance_recommendations(checks) do
    checks
    |> Enum.filter(fn {_check, result} -> result.status != :pass end)
    |> Enum.map(fn {check, result} -> "#{check}: #{result.message}" end)
  end
end
