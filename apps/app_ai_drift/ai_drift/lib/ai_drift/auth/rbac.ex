defmodule AppAiDrift.Auth.RBAC do
  @moduledoc """
  Role-Based Access Control (RBAC) system for AI Drift.

  Provides role and permission management for secure access control:
  - Predefined roles (Admin, Analyst, Viewer, Auditor)
  - Permission-based authorization
  - Resource-level access control
  - Audit trail integration
  """

  require Logger
  alias AppAiDrift.Audit.Logger, as: AuditLogger

  @type role :: :admin | :analyst | :viewer | :auditor | :operator
  @type permission :: atom()
  @type resource :: String.t()
  @type action :: :read | :write | :delete | :execute
  @type user_context :: map()

  # Role definitions with permissions
  @role_permissions %{
    admin: [
      # Full system access
      :all_permissions
    ],
    analyst: [
      # Read and analyze data
      :read_events,
      :read_detections,
      :read_baselines,
      :read_risks,
      :read_analytics,
      :read_alerts,
      :read_governance,
      :execute_analysis,
      :create_baselines,
      :create_alerts
    ],
    viewer: [
      # Read-only access
      :read_events,
      :read_detections,
      :read_baselines,
      :read_risks,
      :read_analytics,
      :read_alerts,
      :read_governance
    ],
    auditor: [
      # Audit and compliance access
      :read_audit_logs,
      :read_governance,
      :read_events,
      :read_detections,
      :read_alerts,
      :export_reports
    ],
    operator: [
      # Operational management
      :read_events,
      :write_events,
      :read_detections,
      :read_alerts,
      :update_alerts,
      :read_baselines,
      :update_baselines,
      :execute_analysis
    ]
  }

  # Resource-specific permissions
  @resource_permissions %{
    "events" => %{
      read: [:read_events],
      write: [:write_events],
      delete: [:delete_events]
    },
    "detections" => %{
      read: [:read_detections],
      write: [:write_detections]
    },
    "baselines" => %{
      read: [:read_baselines],
      write: [:create_baselines, :update_baselines],
      delete: [:delete_baselines]
    },
    "alerts" => %{
      read: [:read_alerts],
      write: [:create_alerts, :update_alerts],
      delete: [:delete_alerts]
    },
    "governance" => %{
      read: [:read_governance],
      write: [:write_governance],
      execute: [:execute_governance]
    },
    "audit_logs" => %{
      read: [:read_audit_logs],
      # Audit logs are write-only through system
      write: []
    },
    "analytics" => %{
      read: [:read_analytics],
      execute: [:execute_analysis]
    },
    "configuration" => %{
      read: [:read_configuration],
      write: [:write_configuration]
    }
  }

  @doc """
  Checks if a user has permission to perform an action.
  """
  @spec authorize(user_context(), permission()) :: boolean()
  def authorize(%{role: role} = user, permission) do
    authorized = has_permission?(role, permission)

    # Log authorization attempt
    AuditLogger.log_authorization(
      user.user,
      to_string(permission),
      "permission_check",
      authorized
    )

    authorized
  end

  def authorize(_, _), do: false

  @doc """
  Checks if a user can perform an action on a resource.
  """
  @spec authorize_resource(user_context(), resource(), action()) :: boolean()
  def authorize_resource(%{role: role} = user, resource, action) do
    authorized = can_access_resource?(role, resource, action)

    # Log authorization attempt
    AuditLogger.log_authorization(
      user.user,
      resource,
      to_string(action),
      authorized,
      %{role: role}
    )

    authorized
  end

  def authorize_resource(_, _, _), do: false

  @doc """
  Checks if a user has a specific role.
  """
  @spec has_role?(user_context(), role()) :: boolean()
  def has_role?(%{role: user_role}, required_role) do
    user_role == required_role or user_role == :admin
  end

  def has_role?(_, _), do: false

  @doc """
  Checks if a role has a specific permission.
  """
  @spec has_permission?(role(), permission()) :: boolean()
  def has_permission?(:admin, _permission), do: true

  def has_permission?(role, permission) do
    case Map.get(@role_permissions, role) do
      nil -> false
      permissions -> permission in permissions
    end
  end

  @doc """
  Checks if a role can access a resource with a specific action.
  """
  @spec can_access_resource?(role(), resource(), action()) :: boolean()
  def can_access_resource?(:admin, _resource, _action), do: true

  def can_access_resource?(role, resource, action) do
    with {:ok, resource_perms} <- get_resource_permissions(resource, action),
         role_perms when is_list(role_perms) <- Map.get(@role_permissions, role) do
      Enum.any?(resource_perms, fn perm -> perm in role_perms end)
    else
      _ -> false
    end
  end

  @doc """
  Gets all permissions for a role.
  """
  @spec get_role_permissions(role()) :: list(permission())
  def get_role_permissions(:admin), do: [:all_permissions]

  def get_role_permissions(role) do
    Map.get(@role_permissions, role, [])
  end

  @doc """
  Gets required permissions for a resource action.
  """
  @spec get_resource_permissions(resource(), action()) ::
          {:ok, list(permission())} | {:error, :not_found}
  def get_resource_permissions(resource, action) do
    case Map.get(@resource_permissions, resource) do
      nil ->
        {:error, :not_found}

      resource_map ->
        case Map.get(resource_map, action) do
          nil -> {:error, :not_found}
          perms -> {:ok, perms}
        end
    end
  end

  @doc """
  Lists all available roles.
  """
  @spec list_roles() :: list(role())
  def list_roles do
    Map.keys(@role_permissions)
  end

  @doc """
  Creates a user context with role and permissions.
  """
  @spec create_user_context(String.t(), role(), String.t()) :: user_context()
  def create_user_context(user_id, role, tenant_id) do
    %{
      user: user_id,
      role: role,
      tenant_id: tenant_id,
      permissions: get_role_permissions(role),
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Validates a user context.
  """
  @spec validate_context(user_context()) :: {:ok, user_context()} | {:error, String.t()}
  def validate_context(%{user: user, role: role, tenant_id: tenant} = context)
      when is_binary(user) and is_atom(role) and is_binary(tenant) do
    if role in list_roles() do
      {:ok, context}
    else
      {:error, "Invalid role: #{role}"}
    end
  end

  def validate_context(_), do: {:error, "Invalid user context"}

  @doc """
  Enforces permission check, raising on failure.
  """
  @spec enforce!(user_context(), permission()) :: :ok
  def enforce!(user_context, permission) do
    unless authorize(user_context, permission) do
      raise AppAiDrift.Auth.UnauthorizedError,
        message: "User lacks permission: #{permission}",
        user: user_context.user,
        permission: permission
    end

    :ok
  end

  @doc """
  Enforces resource access check, raising on failure.
  """
  @spec enforce_resource!(user_context(), resource(), action()) :: :ok
  def enforce_resource!(user_context, resource, action) do
    unless authorize_resource(user_context, resource, action) do
      raise AppAiDrift.Auth.UnauthorizedError,
        message: "User cannot #{action} resource: #{resource}",
        user: user_context.user,
        resource: resource,
        action: action
    end

    :ok
  end

  @doc """
  Gets effective permissions for a user in a specific context.
  """
  @spec effective_permissions(user_context()) :: list(permission())
  def effective_permissions(%{role: :admin}), do: [:all_permissions]

  def effective_permissions(%{role: role}) do
    get_role_permissions(role)
  end

  def effective_permissions(_), do: []

  @doc """
  Checks if a user can delegate a role to another user.
  """
  @spec can_delegate?(user_context(), role()) :: boolean()
  def can_delegate?(%{role: :admin}, _target_role), do: true

  def can_delegate?(%{role: delegator_role}, target_role) do
    # Can only delegate roles with equal or fewer permissions
    role_hierarchy = %{
      admin: 5,
      operator: 4,
      analyst: 3,
      auditor: 2,
      viewer: 1
    }

    delegator_level = Map.get(role_hierarchy, delegator_role, 0)
    target_level = Map.get(role_hierarchy, target_role, 0)

    delegator_level >= target_level
  end

  def can_delegate?(_, _), do: false
end

defmodule AppAiDrift.Auth.UnauthorizedError do
  @moduledoc """
  Exception raised when authorization fails.
  """
  defexception [:message, :user, :permission, :resource, :action]

  def exception(opts) do
    msg = Keyword.get(opts, :message, "Unauthorized access")

    %__MODULE__{
      message: msg,
      user: Keyword.get(opts, :user),
      permission: Keyword.get(opts, :permission),
      resource: Keyword.get(opts, :resource),
      action: Keyword.get(opts, :action)
    }
  end
end
