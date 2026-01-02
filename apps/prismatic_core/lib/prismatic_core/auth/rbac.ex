defmodule PrismaticCore.Auth.RBAC do
  @moduledoc """
  Production-grade Role-Based Access Control (RBAC) system for MCP infrastructure.

  This GenServer-based system provides:
  - Hierarchical role management with inheritance
  - Fine-grained permission system
  - User role assignments with context
  - Resource-based access control
  - Hot-swap support via @vsn
  - ETS-backed fast lookups

  ## Role Hierarchy

      super_admin
      ├── mcp_admin
      │   ├── mcp_operator
      │   └── mcp_viewer
      ├── system_admin
      │   ├── system_operator
      │   └── system_viewer
      └── user
          └── guest

  ## Permission System

  Permissions follow the pattern: `resource:action`

  **MCP Permissions:**
  - `mcp:*` - Full MCP access (super_admin only)
  - `mcp:read` - Read MCP state and manifest
  - `mcp:write` - Modify MCP configuration
  - `mcp:exec` - Execute MCP tools
  - `mcp:events` - Subscribe to MCP events

  **System Permissions:**
  - `system:*` - Full system access
  - `system:read` - Read system state
  - `system:write` - Modify system configuration
  - `agents:*` - Agent management access
  - `blackboard:*` - Blackboard access

  ## Usage

      # Check permission
      RBAC.authorized?(user_id, "mcp:read")
      RBAC.authorized?(user_id, "mcp:exec", %{tool: "agent.list"})

      # Assign role
      RBAC.assign_role(user_id, :mcp_operator)

      # Create custom permission
      RBAC.grant_permission(user_id, "custom:action")

  ## Configuration

      # config/config.exs
      config :prismatic_core, :rbac,
        default_role: :guest,
        enable_context_permissions: true,
        cache_permissions: true
  """

  use GenServer
  require Logger

  alias PrismaticCore.FeatureFlags

  @vsn "1.0.0"

  @typedoc "Role identifier"
  @type role :: atom()

  @typedoc "Permission identifier"
  @type permission :: String.t()

  @typedoc "User identifier"
  @type user_id :: String.t()

  @typedoc "Authorization context"
  @type context :: map()

  @typedoc "Role configuration"
  @type role_config :: %{
          name: role(),
          permissions: [permission()],
          parent: role() | nil,
          description: String.t()
        }

  @doc """
  Starts the RBAC GenServer.

  ## Options

    * `:name` - The name to register the GenServer (default: `__MODULE__`)
    * `:ets_table` - The name for the ETS table (default: `:rbac_data`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticCore.Auth.RBAC.start_link(arg_1)
    result

    iex> PrismaticCore.Auth.RBAC.start_link(arg_2)
    result

    iex> PrismaticCore.Auth.RBAC.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  ## Client API

  @doc """
  Checks if a user is authorized for a specific permission.

  Permissions are checked hierarchically - if a user has a parent role,
  they inherit all child role permissions.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.authorized?("user-123", "mcp:read")
      true

      iex> PrismaticCore.Auth.RBAC.authorized?("user-123", "mcp:exec", %{tool: "agent.list"})
      true

      iex> PrismaticCore.Auth.RBAC.authorized?("guest-user", "mcp:write")
      false
  """
  @spec authorized?(user_id(), permission()) :: boolean()
  @spec authorized?(user_id(), permission(), context()) :: boolean()
  def authorized?(user_id, permission, context \\ %{})
      when is_binary(user_id) and is_binary(permission) do
    unless FeatureFlags.enabled?(:mcp) do
      false
    else
      GenServer.call(__MODULE__, {:authorized?, user_id, permission, context}, 5_000)
    end
  end

  @doc """
  Assigns a role to a user.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.assign_role("user-123", :mcp_operator)
      :ok

      iex> PrismaticCore.Auth.RBAC.assign_role("user-456", :invalid_role)
      {:error, :role_not_found}
  """
  @spec assign_role(user_id(), role()) :: :ok | {:error, atom()}
  def assign_role(user_id, role) when is_binary(user_id) and is_atom(role) do
    GenServer.call(__MODULE__, {:assign_role, user_id, role}, 5_000)
  end

  @doc """
  Removes a role from a user.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.revoke_role("user-123", :mcp_operator)
      :ok
  """
  @spec revoke_role(user_id(), role()) :: :ok
  def revoke_role(user_id, role) when is_binary(user_id) and is_atom(role) do
    GenServer.call(__MODULE__, {:revoke_role, user_id, role}, 5_000)
  end

  @doc """
  Grants a specific permission to a user.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.grant_permission("user-123", "custom:action")
      :ok
  """
  @spec grant_permission(user_id(), permission()) :: :ok
  def grant_permission(user_id, permission)
      when is_binary(user_id) and is_binary(permission) do
    GenServer.call(__MODULE__, {:grant_permission, user_id, permission}, 5_000)
  end

  @doc """
  Revokes a specific permission from a user.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.revoke_permission("user-123", "custom:action")
      :ok
  """
  @spec revoke_permission(user_id(), permission()) :: :ok
  def revoke_permission(user_id, permission)
      when is_binary(user_id) and is_binary(permission) do
    GenServer.call(__MODULE__, {:revoke_permission, user_id, permission}, 5_000)
  end

  @doc """
  Gets all roles assigned to a user.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.get_user_roles("user-123")
      [:mcp_operator, :user]
  """
  @spec get_user_roles(user_id()) :: [role()]
  def get_user_roles(user_id) when is_binary(user_id) do
    GenServer.call(__MODULE__, {:get_user_roles, user_id}, 5_000)
  end

  @doc """
  Gets all permissions for a user (including inherited from roles).

  ## Examples

      iex> PrismaticCore.Auth.RBAC.get_user_permissions("user-123")
      ["mcp:read", "mcp:write", "system:read"]
  """
  @spec get_user_permissions(user_id()) :: [permission()]
  def get_user_permissions(user_id) when is_binary(user_id) do
    GenServer.call(__MODULE__, {:get_user_permissions, user_id}, 5_000)
  end

  @doc """
  Gets the configuration for a specific role.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.get_role(:mcp_operator)
      {:ok, %{name: :mcp_operator, permissions: ["mcp:read", "mcp:write"], ...}}
  """
  @spec get_role(role()) :: {:ok, role_config()} | {:error, :not_found}
  def get_role(role) when is_atom(role) do
    GenServer.call(__MODULE__, {:get_role, role}, 5_000)
  end

  @doc """
  Lists all available roles.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.list_roles()
      [:super_admin, :mcp_admin, :mcp_operator, :mcp_viewer, :user, :guest]
  """
  @spec list_roles() :: [role()]
  def list_roles do
    GenServer.call(__MODULE__, :list_roles, 5_000)
  end

  @doc """
  Creates a new role with specified permissions.

  ## Examples

      iex> alias PrismaticCore.Auth.RBAC
      iex> PrismaticCore.Auth.RBAC.create_role(:custom_role, ["custom:read"], :user, "Custom role description")
      :ok

      iex> alias PrismaticCore.Auth.RBAC
      iex> PrismaticCore.Auth.RBAC.create_role(:existing_role, [], nil, "")
      {:error, :role_exists}
  """
  @spec create_role(role(), [permission()], role() | nil, String.t()) :: :ok | {:error, atom()}
  def create_role(role, permissions, parent_role, description)
      when is_atom(role) and is_list(permissions) and is_binary(description) do
    GenServer.call(__MODULE__, {:create_role, role, permissions, parent_role, description}, 5_000)
  end

  @doc """
  Deletes a role (only if no users are assigned to it).

  ## Examples

      iex> PrismaticCore.Auth.RBAC.delete_role(:custom_role)
      :ok

      iex> PrismaticCore.Auth.RBAC.delete_role(:mcp_admin)
      {:error, :role_in_use}
  """
  @spec delete_role(role()) :: :ok | {:error, atom()}
  def delete_role(role) when is_atom(role) do
    GenServer.call(__MODULE__, {:delete_role, role}, 5_000)
  end

  @doc """
  Resets RBAC to default configuration.

  ## Examples

      iex> PrismaticCore.Auth.RBAC.reset()
      :ok
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  ## Server Callbacks

  # Private helper to clean up existing ETS tables before creating new ones
  # This handles restart scenarios where tables might already exist
  defp cleanup_existing_table(table_name) do
    case :ets.whereis(table_name) do
      :undefined -> :ok
      _tid -> :ets.delete(table_name)
    end
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticCore.Auth.RBAC.init([])
    result

    iex> PrismaticCore.Auth.RBAC.init([])
    result

    iex> PrismaticCore.Auth.RBAC.init([])
    result
  """
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, :rbac_data)

    # Clean up existing tables if they exist (handles restart scenarios)
    cleanup_existing_table(ets_table)
    user_roles_table = :"#{ets_table}_user_roles"
    cleanup_existing_table(user_roles_table)
    user_permissions_table = :"#{ets_table}_user_permissions"
    cleanup_existing_table(user_permissions_table)

    # Create ETS tables for fast lookups
    ^ets_table = :ets.new(ets_table, [:named_table, :set, :protected, read_concurrency: true])
    ^user_roles_table = :ets.new(user_roles_table, [:named_table, :bag, :protected, read_concurrency: true])
    ^user_permissions_table = :ets.new(user_permissions_table, [:named_table, :bag, :protected, read_concurrency: true])

    state = %{
      ets_table: ets_table,
      user_roles_table: user_roles_table,
      user_permissions_table: user_permissions_table,
      config: get_rbac_config()
    }

    # Initialize with default roles and permissions
    initialize_default_roles(state)

    Logger.info("RBAC initialized with default roles and permissions")

    {:ok, state}
  end

  @impl true
  def handle_call({:authorized?, user_id, permission, context}, _from, state) do
    authorized = check_authorization(user_id, permission, context, state)
    {:reply, authorized, state}
  end

  @impl true
  def handle_call({:assign_role, user_id, role}, _from, state) do
    case validate_role(role, state) do
      :ok ->
        :ets.insert(state.user_roles_table, {user_id, role})
        Logger.info("Role assigned", user_id: user_id, role: role)
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:revoke_role, user_id, role}, _from, state) do
    :ets.delete_object(state.user_roles_table, {user_id, role})
    Logger.info("Role revoked", user_id: user_id, role: role)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:grant_permission, user_id, permission}, _from, state) do
    :ets.insert(state.user_permissions_table, {user_id, permission})
    Logger.info("Permission granted", user_id: user_id, permission: permission)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:revoke_permission, user_id, permission}, _from, state) do
    :ets.delete_object(state.user_permissions_table, {user_id, permission})
    Logger.info("Permission revoked", user_id: user_id, permission: permission)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_user_roles, user_id}, _from, state) do
    roles =
      :ets.lookup(state.user_roles_table, user_id)
      |> Enum.map(fn {_user_id, role} -> role end)
      |> Enum.uniq()

    # Add default role if no roles assigned
    roles = if roles == [], do: [state.config.default_role], else: roles

    {:reply, roles, state}
  end

  @impl true
  def handle_call({:get_user_permissions, user_id}, _from, state) do
    permissions = get_all_user_permissions(user_id, state)
    {:reply, permissions, state}
  end

  @impl true
  def handle_call({:get_role, role}, _from, state) do
    case :ets.lookup(state.ets_table, role) do
      [{^role, config}] -> {:reply, {:ok, config}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 4-element tuple and given  from and given state.

    iex> PrismaticCore.Auth.RBAC.handle_call({1, 1, 1, 1}, arg_1, %{})
    result

    iex> PrismaticCore.Auth.RBAC.handle_call({2, 2, 2, 2}, arg_2, %{})
    result

    iex> PrismaticCore.Auth.RBAC.handle_call({3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:list_roles, _from, state) do
    roles =
      :ets.tab2list(state.ets_table)
      |> Enum.map(fn {role, _config} -> role end)
      |> Enum.sort()

    {:reply, roles, state}
  end

  @impl true
  def handle_call({:create_role, role, permissions, parent_role, description}, _from, state) do
    case :ets.lookup(state.ets_table, role) do
      [] ->
        config = %{
          name: role,
          permissions: permissions,
          parent: parent_role,
          description: description
        }

        :ets.insert(state.ets_table, {role, config})
        Logger.info("Role created", role: role, permissions: length(permissions))
        {:reply, :ok, state}

      _ ->
        {:reply, {:error, :role_exists}, state}
    end
  end

  @impl true
  def handle_call({:delete_role, role}, _from, state) do
    # Check if role is in use
    case role_in_use?(role, state) do
      true ->
        {:reply, {:error, :role_in_use}, state}

      false ->
        :ets.delete(state.ets_table, role)
        Logger.info("Role deleted", role: role)
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call(:reset, _from, state) do
    # Clear all tables
    :ets.delete_all_objects(state.ets_table)
    :ets.delete_all_objects(state.user_roles_table)
    :ets.delete_all_objects(state.user_permissions_table)

    # Reinitialize
    initialize_default_roles(state)

    Logger.info("RBAC reset to default configuration")
    {:reply, :ok, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @doc """
  Executes code change.

    iex> PrismaticCore.Auth.RBAC.code_change(arg_1, %{}, arg_1)
    result

    iex> PrismaticCore.Auth.RBAC.code_change(arg_2, %{}, arg_2)
    result

    iex> PrismaticCore.Auth.RBAC.code_change(arg_3, %{}, arg_3)
    result
  """
  def code_change(_old_vsn, state, _extra) do
    Logger.info("RBAC code changed, reloading configuration")
    {:ok, state}
  end

  ## Private Functions

  # Gets RBAC configuration
  defp get_rbac_config do
    config = Application.get_env(:prismatic_core, :rbac, [])

    %{
      default_role: Keyword.get(config, :default_role, :guest),
      enable_context_permissions: Keyword.get(config, :enable_context_permissions, true),
      cache_permissions: Keyword.get(config, :cache_permissions, true)
    }
  end

  # Initializes default roles and permissions
  defp initialize_default_roles(state) do
    default_roles = [
      # Super admin - full access to everything
      {:super_admin, %{
        name: :super_admin,
        permissions: ["*"],
        parent: nil,
        description: "Super administrator with full system access"
      }},

      # MCP administrators
      {:mcp_admin, %{
        name: :mcp_admin,
        permissions: ["mcp:*", "agents:*", "blackboard:*"],
        parent: nil,
        description: "MCP infrastructure administrator"
      }},

      {:mcp_operator, %{
        name: :mcp_operator,
        permissions: ["mcp:read", "mcp:write", "mcp:exec", "agents:read", "blackboard:read"],
        parent: :mcp_admin,
        description: "MCP operator with execution privileges"
      }},

      {:mcp_viewer, %{
        name: :mcp_viewer,
        permissions: ["mcp:read", "agents:read"],
        parent: :mcp_operator,
        description: "MCP viewer with read-only access"
      }},

      # System administrators
      {:system_admin, %{
        name: :system_admin,
        permissions: ["system:*"],
        parent: nil,
        description: "System administrator"
      }},

      {:system_operator, %{
        name: :system_operator,
        permissions: ["system:read", "system:write"],
        parent: :system_admin,
        description: "System operator"
      }},

      {:system_viewer, %{
        name: :system_viewer,
        permissions: ["system:read"],
        parent: :system_operator,
        description: "System viewer with read-only access"
      }},

      # Regular users
      {:user, %{
        name: :user,
        permissions: ["mcp:read"],
        parent: nil,
        description: "Regular authenticated user"
      }},

      # Guests
      {:guest, %{
        name: :guest,
        permissions: [],
        parent: nil,
        description: "Guest user with minimal access"
      }}
    ]

    Enum.each(default_roles, fn {role, config} ->
      :ets.insert(state.ets_table, {role, config})
    end)
  end

  # Checks if user is authorized for a permission
  defp check_authorization(user_id, permission, context, state) do
    # Get all user permissions (including from roles)
    user_permissions = get_all_user_permissions(user_id, state)

    # Check permission with wildcard support
    permission_granted =
      Enum.any?(user_permissions, fn user_perm ->
        permission_matches?(user_perm, permission)
      end)

    # Apply context-based permissions if enabled
    if state.config.enable_context_permissions and not permission_granted do
      check_context_permission(user_id, permission, context, state)
    else
      permission_granted
    end
  end

  # Gets all permissions for a user (roles + direct permissions)
  defp get_all_user_permissions(user_id, state) do
    # Get direct permissions
    direct_permissions =
      :ets.lookup(state.user_permissions_table, user_id)
      |> Enum.map(fn {_user_id, permission} -> permission end)

    # Get role-based permissions
    role_permissions =
      :ets.lookup(state.user_roles_table, user_id)
      |> Enum.map(fn {_user_id, role} -> role end)
      |> Enum.flat_map(fn role -> get_role_permissions(role, state) end)

    # Add default role permissions if no roles assigned
    default_permissions =
      if role_permissions == [] do
        get_role_permissions(state.config.default_role, state)
      else
        []
      end

    (direct_permissions ++ role_permissions ++ default_permissions)
    |> Enum.uniq()
  end

  # Gets all permissions for a role (including inherited)
  defp get_role_permissions(role, state) do
    case :ets.lookup(state.ets_table, role) do
      [{^role, config}] ->
        role_permissions = config.permissions

        # Add parent permissions if exists
        parent_permissions =
          if config.parent do
            get_role_permissions(config.parent, state)
          else
            []
          end

        role_permissions ++ parent_permissions

      [] ->
        []
    end
  end

  # Checks if permission matches with wildcard support
  defp permission_matches?("*", _permission), do: true

  defp permission_matches?(user_perm, permission) do
    cond do
      user_perm == permission ->
        true

      String.ends_with?(user_perm, ":*") ->
        resource = String.slice(user_perm, 0..-3//1)
        String.starts_with?(permission, resource <> ":")

      true ->
        false
    end
  end

  # Checks context-based permissions
  defp check_context_permission(_user_id, _permission, context, _state) when context == %{} do
    false
  end

  defp check_context_permission(user_id, permission, context, _state) do
    # Context-based permission logic can be extended here
    # For now, just log the attempt
    Logger.debug("Context permission check",
      user_id: user_id,
      permission: permission,
      context: context
    )
    false
  end

  # Validates if a role exists
  defp validate_role(role, state) do
    case :ets.lookup(state.ets_table, role) do
      [{^role, _config}] -> :ok
      [] -> {:error, :role_not_found}
    end
  end

  # Checks if a role is currently in use by any users
  defp role_in_use?(role, state) do
    # Get all entries and check if any user has this role
    all_entries = :ets.tab2list(state.user_roles_table)

    # Log for debugging
    Logger.debug("Checking role_in_use for role: #{inspect(role)}")
    Logger.debug("All user_roles entries: #{inspect(all_entries)}")

    # Check if any entry has this role as the second element
    result = Enum.any?(all_entries, fn {_user_id, user_role} -> user_role == role end)

    Logger.debug("role_in_use? result: #{result}")
    result
  end

  @doc false
  @spec init_rbac_tables() :: term()
  def init_rbac_tables do
    try do
      :ets.new(:rbac_data, [:named_table, :set, :public, read_concurrency: true])
      :ets.new(:rbac_data_user_roles, [:named_table, :bag, :public, read_concurrency: true])
      :ets.new(:rbac_data_user_permissions, [:named_table, :bag, :public, read_concurrency: true])
    rescue
      ArgumentError ->
        # Tables already exist
        :rbac_data
    end
  end
end
