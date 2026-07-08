defmodule PrismaticApi.Security.RBACEnforcer do
  @moduledoc """
  Role-Based Access Control (RBAC) enforcement for API endpoints.

  Provides fine-grained access control with support for roles, permissions,
  and endpoint-level authorization rules.

  ## Features

  - **Role Hierarchy**: Roles can inherit permissions from parent roles
  - **Endpoint-Level Control**: Define permissions per endpoint
  - **Action-Based Permissions**: Read, write, admin for each resource
  - **Dynamic Rules**: Support for context-aware authorization
  - **Audit Logging**: All authorization decisions are logged

  ## Permission Model

  ```
  Permission = Resource + Action
  Role = Set of Permissions
  User = Set of Roles
  ```

  ## Built-in Roles

  - `admin` - Full access to all resources
  - `developer` - Read/write access to most resources
  - `analyst` - Read-only access to data resources
  - `viewer` - Read-only access to public resources

  ## Usage

      # Check if user has permission
      RBACEnforcer.authorized?(user, :storage, :read)

      # Enforce permission (raises on failure)
      RBACEnforcer.enforce!(conn, :storage, :write)
  """

  use GenServer

  require Logger

  @type role :: atom()
  @type resource :: atom()
  @type action :: :read | :write | :delete | :admin | :execute
  @type permission :: {resource(), action()}

  @type authorization_context :: %{
          user_id: String.t() | nil,
          roles: [role()],
          scopes: [String.t()],
          ip_address: String.t() | nil,
          request_path: String.t() | nil
        }

  @type authorization_result :: :allow | {:deny, String.t()}

  # ETS tables
  @roles_table :rbac_roles
  @permissions_table :rbac_permissions
  @rules_table :rbac_rules

  # Built-in role definitions
  @builtin_roles %{
    admin: %{
      description: "Full administrative access",
      permissions: :all,
      parent: nil
    },
    developer: %{
      description: "Developer access with read/write permissions",
      permissions: [
        {:storage, :read},
        {:storage, :write},
        {:api, :read},
        {:api, :write},
        {:api, :execute},
        {:perimeter, :read},
        {:perimeter, :write},
        {:labs, :read},
        {:labs, :write},
        {:labs, :execute}
      ],
      parent: nil
    },
    analyst: %{
      description: "Read-only access to data resources",
      permissions: [
        {:storage, :read},
        {:api, :read},
        {:perimeter, :read},
        {:labs, :read}
      ],
      parent: nil
    },
    viewer: %{
      description: "Read-only access to public resources",
      permissions: [
        {:api, :read}
      ],
      parent: nil
    },
    service_account: %{
      description: "Machine-to-machine access",
      permissions: [
        {:api, :read},
        {:api, :execute}
      ],
      parent: nil
    }
  }

  # Client API

  @doc """
  Starts the RBAC enforcer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a context (user with roles) is authorized for a permission.
  """
  @spec authorized?(authorization_context(), resource(), action()) :: boolean()
  def authorized?(context, resource, action) do
    case check_authorization(context, resource, action) do
      :allow -> true
      {:deny, _} -> false
    end
  end

  @doc """
  Checks authorization and returns the result with reason.
  """
  @spec check_authorization(authorization_context(), resource(), action()) ::
          authorization_result()
  def check_authorization(context, resource, action) do
    # Check if any role grants the permission
    permission = {resource, action}

    result =
      Enum.reduce_while(context.roles, {:deny, "No role grants this permission"}, fn role, _acc ->
        case role_has_permission?(role, permission) do
          true -> {:halt, :allow}
          false -> {:cont, {:deny, "No role grants this permission"}}
        end
      end)

    # Apply custom rules if basic check passes
    result =
      case result do
        :allow -> apply_custom_rules(context, resource, action)
        deny -> deny
      end

    # Log the decision
    log_authorization_decision(context, resource, action, result)

    result
  end

  @doc """
  Enforces authorization, raising an exception on failure.
  """
  @spec enforce!(Plug.Conn.t() | authorization_context(), resource(), action()) ::
          :ok | no_return()
  def enforce!(%Plug.Conn{} = conn, resource, action) do
    context = build_context_from_conn(conn)
    enforce!(context, resource, action)
  end

  def enforce!(context, resource, action) do
    case check_authorization(context, resource, action) do
      :allow ->
        :ok

      {:deny, reason} ->
        raise PrismaticApi.Security.AuthorizationError,
          message: "Access denied: #{reason}",
          resource: resource,
          action: action
    end
  end

  @doc """
  Returns the permissions for a role.
  """
  @spec get_role_permissions(role()) :: [permission()] | :all | nil
  def get_role_permissions(role) do
    case :ets.lookup(@roles_table, role) do
      [{^role, role_def}] -> role_def.permissions
      [] -> nil
    end
  rescue
    _e in [RuntimeError] -> nil
  end

  @doc """
  Adds a custom role.
  """
  @spec add_role(role(), map()) :: :ok | {:error, term()}
  def add_role(role_name, role_def) do
    GenServer.call(__MODULE__, {:add_role, role_name, role_def}, 15_000)
  end

  @doc """
  Adds a permission to a role.
  """
  @spec add_permission_to_role(role(), permission()) :: :ok | {:error, term()}
  def add_permission_to_role(role_name, permission) do
    GenServer.call(__MODULE__, {:add_permission, role_name, permission}, 15_000)
  end

  @doc """
  Removes a permission from a role.
  """
  @spec remove_permission_from_role(role(), permission()) :: :ok | {:error, term()}
  def remove_permission_from_role(role_name, permission) do
    GenServer.call(__MODULE__, {:remove_permission, role_name, permission}, 15_000)
  end

  @doc """
  Adds a custom authorization rule.
  """
  @spec add_rule(atom(), (authorization_context(), resource(), action() -> authorization_result())) ::
          :ok
  def add_rule(rule_name, rule_fn) do
    GenServer.call(__MODULE__, {:add_rule, rule_name, rule_fn}, 15_000)
  end

  @doc """
  Lists all defined roles.
  """
  @spec list_roles() :: [role()]
  def list_roles do
    :ets.foldl(fn {role, _}, acc -> [role | acc] end, [], @roles_table)
  rescue
    _e in [RuntimeError] -> []
  end

  @doc """
  Returns the endpoint permission mapping.
  """
  @spec endpoint_permissions() :: map()
  def endpoint_permissions do
    GenServer.call(__MODULE__, :endpoint_permissions, 15_000)
  end

  @doc """
  Maps an endpoint to required permission.
  """
  @spec permission_for_endpoint(String.t(), String.t()) :: permission() | nil
  def permission_for_endpoint(app_name, action_name) do
    case safe_resource_atom(app_name) do
      nil -> nil
      resource -> {resource, infer_action(action_name)}
    end
  end

  # An unknown app_name string used to crash callers with ArgumentError. The
  # @spec already advertises `permission() | nil`, so returning nil for an
  # unregistered app preserves the contract without leaking a 500 (#1425).
  defp safe_resource_atom(app_name) do
    String.to_existing_atom(app_name)
  rescue
    ArgumentError -> nil
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@roles_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@permissions_table, [:bag, :named_table, :public, read_concurrency: true])
    :ets.new(@rules_table, [:set, :named_table, :protected])

    # Load built-in roles
    for {role_name, role_def} <- @builtin_roles do
      :ets.insert(@roles_table, {role_name, role_def})
    end

    state = %{
      endpoint_permissions: build_endpoint_permissions(),
      custom_rules: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:add_role, role_name, role_def}, _from, state) do
    :ets.insert(@roles_table, {role_name, role_def})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:add_permission, role_name, permission}, _from, state) do
    case :ets.lookup(@roles_table, role_name) do
      [{^role_name, role_def}] ->
        new_permissions =
          case role_def.permissions do
            :all -> :all
            perms -> [permission | perms] |> Enum.uniq()
          end

        new_role_def = %{role_def | permissions: new_permissions}
        :ets.insert(@roles_table, {role_name, new_role_def})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :role_not_found}, state}
    end
  end

  @impl true
  def handle_call({:remove_permission, role_name, permission}, _from, state) do
    case :ets.lookup(@roles_table, role_name) do
      [{^role_name, role_def}] ->
        new_permissions =
          case role_def.permissions do
            :all -> :all
            perms -> Enum.reject(perms, &(&1 == permission))
          end

        new_role_def = %{role_def | permissions: new_permissions}
        :ets.insert(@roles_table, {role_name, new_role_def})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :role_not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_rule, rule_name, rule_fn}, _from, state) do
    :ets.insert(@rules_table, {rule_name, rule_fn})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:endpoint_permissions, _from, state) do
    {:reply, state.endpoint_permissions, state}
  end

  # Private Functions

  defp role_has_permission?(role, permission) do
    case :ets.lookup(@roles_table, role) do
      [{^role, %{permissions: :all}}] ->
        true

      [{^role, %{permissions: permissions, parent: parent}}] ->
        permission in permissions or
          (parent != nil and role_has_permission?(parent, permission))

      [] ->
        false
    end
  rescue
    _e in [RuntimeError] -> false
  end

  defp apply_custom_rules(context, resource, action) do
    rules = :ets.tab2list(@rules_table)

    Enum.reduce_while(rules, :allow, fn {_name, rule_fn}, _acc ->
      case rule_fn.(context, resource, action) do
        :allow -> {:cont, :allow}
        {:deny, _} = deny -> {:halt, deny}
      end
    end)
  rescue
    _e in [RuntimeError] -> :allow
  end

  defp build_context_from_conn(conn) do
    %{
      user_id: Map.get(conn.assigns, :current_user_id),
      roles: Map.get(conn.assigns, :user_roles, [:viewer]),
      scopes: Map.get(conn.assigns, :token_scopes, []),
      ip_address: get_client_ip(conn),
      request_path: conn.request_path
    }
  end

  defp get_client_ip(conn) do
    case Plug.Conn.get_req_header(conn, "x-forwarded-for") do
      [ip | _] -> ip |> String.split(",") |> List.first() |> String.trim()
      [] -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  rescue
    _e in [RuntimeError] -> "unknown"
  end

  defp infer_action(action_name) do
    cond do
      String.starts_with?(action_name, "get_") -> :read
      String.starts_with?(action_name, "list_") -> :read
      String.starts_with?(action_name, "find_") -> :read
      String.starts_with?(action_name, "search_") -> :read
      String.starts_with?(action_name, "count_") -> :read
      String.starts_with?(action_name, "create_") -> :write
      String.starts_with?(action_name, "add_") -> :write
      String.starts_with?(action_name, "update_") -> :write
      String.starts_with?(action_name, "set_") -> :write
      String.starts_with?(action_name, "delete_") -> :delete
      String.starts_with?(action_name, "remove_") -> :delete
      String.starts_with?(action_name, "execute_") -> :execute
      String.starts_with?(action_name, "run_") -> :execute
      String.starts_with?(action_name, "admin_") -> :admin
      true -> :read
    end
  end

  defp build_endpoint_permissions do
    # Build from discovered endpoints
    PrismaticApi.Discovery.Registry.all_endpoints()
    |> Enum.map(fn endpoint ->
      key = "#{endpoint.app_name}/#{endpoint.action_name}"
      permission = permission_for_endpoint(endpoint.app_name, endpoint.action_name)
      {key, permission}
    end)
    |> Map.new()
  rescue
    _e in [ArgumentError, RuntimeError] -> %{}
  end

  defp log_authorization_decision(context, resource, action, result) do
    level = if result == :allow, do: :debug, else: :warning

    Logger.log(level, fn ->
      "RBAC decision: user=#{context.user_id || "anonymous"} " <>
        "roles=#{inspect(context.roles)} resource=#{resource} action=#{action} " <>
        "result=#{inspect(result)}"
    end)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_api, :rbac, :authorization],
      %{count: 1},
      %{
        user_id: context.user_id,
        roles: context.roles,
        resource: resource,
        action: action,
        result: result == :allow
      }
    )
  end
end

# AuthorizationError module is defined in authorization_error.ex
