defmodule PrismaticAuth do
  @moduledoc """
  Prismatic Authorization Engine - Native ACL/RBAC/ABAC authorization system.

  ## Absorption Origin

  Core patterns absorbed from `casbin-ex` (https://github.com/korczis/casbin-ex)
  following the ABSORB > ADAPT > WRAP doctrine.

  ## Absorbed Patterns

  - **Policy Model Parsing**: PERM meta-model (Policy, Effect, Request, Matcher)
  - **Enforcement Engine**: GenServer-based stateful authorization
  - **Adapter Pattern**: Pluggable storage backends (ETS, Ecto)
  - **Matcher Engine**: Boolean expression evaluation

  ## Usage

      # Check authorization
      PrismaticAuth.can?(user, :read, resource)
      PrismaticAuth.can?(user, :write, resource, context)

      # Batch authorization
      PrismaticAuth.can_all?(user, [:read, :write], resource)

      # Role management
      PrismaticAuth.has_role?(user, :admin)
      PrismaticAuth.add_role(user, :editor)

      # Policy management
      PrismaticAuth.add_policy(:p, ["alice", "data1", "read"])
      PrismaticAuth.remove_policy(:p, ["alice", "data1", "read"])

  ## Model Definition

  Authorization models are defined using the PERM meta-model:

      [request_definition]
      r = sub, obj, act

      [policy_definition]
      p = sub, obj, act

      [role_definition]
      g = _, _

      [policy_effect]
      e = some(where (p.eft == allow))

      [matchers]
      m = g(r.sub, p.sub) && r.obj == p.obj && r.act == p.act

  """

  alias PrismaticAuth.Enforcer.Server
  alias PrismaticAuth.Policy.Model

  @type user :: String.t() | atom() | map()
  @type action :: atom() | String.t()
  @type resource :: String.t() | atom() | map()
  @type context :: map()
  @type result :: boolean()

  # ============================================================================
  # Main Authorization API (Absorbed from Casbin)
  # ============================================================================

  @doc """
  Check if a user can perform an action on a resource.

  ## Examples

      iex> PrismaticAuth.can?("alice", :read, "data1")
      true

      iex> PrismaticAuth.can?(%{id: 1, role: :admin}, :delete, %{type: :document, id: 42})
      true

  """
  @spec can?(user(), action(), resource()) :: result()
  def can?(user, action, resource) do
    can?(user, action, resource, %{})
  end

  @spec can?(user(), action(), resource(), context()) :: result()
  def can?(user, action, resource, context) do
    Server.enforce(default_enforcer(), [user, resource, action], context)
  end

  @doc """
  Check if a user can perform all given actions on a resource.

  ## Examples

      iex> PrismaticAuth.can_all?("alice", [:read, :write], "data1")
      false

  """
  @spec can_all?(user(), [action()], resource()) :: result()
  def can_all?(user, actions, resource) when is_list(actions) do
    Enum.all?(actions, &can?(user, &1, resource))
  end

  @doc """
  Check if a user can perform any of the given actions on a resource.

  ## Examples

      iex> PrismaticAuth.can_any?("alice", [:read, :write], "data1")
      true

  """
  @spec can_any?(user(), [action()], resource()) :: result()
  def can_any?(user, actions, resource) when is_list(actions) do
    Enum.any?(actions, &can?(user, &1, resource))
  end

  # ============================================================================
  # Role Management (Absorbed from Casbin RBAC)
  # ============================================================================

  @doc """
  Check if a user has a specific role.

  ## Examples

      iex> PrismaticAuth.has_role?("alice", :admin)
      true

  """
  @spec has_role?(user(), atom() | String.t()) :: boolean()
  def has_role?(user, role) do
    Server.has_grouping(default_enforcer(), :g, [normalize_subject(user), to_string(role)])
  end

  @doc """
  Get all roles for a user.

  ## Examples

      iex> PrismaticAuth.get_roles("alice")
      [:admin, :editor]

  """
  @spec get_roles(user()) :: [atom()]
  def get_roles(user) do
    Server.get_groupings(default_enforcer(), :g, normalize_subject(user))
    |> Enum.map(&String.to_existing_atom/1)
  rescue
    ArgumentError -> []
  end

  @doc """
  Add a role to a user.

  ## Examples

      iex> PrismaticAuth.add_role("alice", :editor)
      :ok

  """
  @spec add_role(user(), atom() | String.t()) :: :ok | {:error, term()}
  def add_role(user, role) do
    Server.add_grouping(default_enforcer(), :g, [normalize_subject(user), to_string(role)])
  end

  @doc """
  Remove a role from a user.

  ## Examples

      iex> PrismaticAuth.remove_role("alice", :editor)
      :ok

  """
  @spec remove_role(user(), atom() | String.t()) :: :ok | {:error, term()}
  def remove_role(user, role) do
    Server.remove_grouping(default_enforcer(), :g, [normalize_subject(user), to_string(role)])
  end

  # ============================================================================
  # Policy Management (Absorbed from Casbin)
  # ============================================================================

  @doc """
  Add a policy rule.

  ## Examples

      iex> PrismaticAuth.add_policy(:p, ["alice", "data1", "read"])
      :ok

  """
  @spec add_policy(atom(), list()) :: :ok | {:error, term()}
  def add_policy(policy_type, rule) when is_atom(policy_type) and is_list(rule) do
    Server.add_policy(default_enforcer(), policy_type, rule)
  end

  @doc """
  Remove a policy rule.

  ## Examples

      iex> PrismaticAuth.remove_policy(:p, ["alice", "data1", "read"])
      :ok

  """
  @spec remove_policy(atom(), list()) :: :ok | {:error, term()}
  def remove_policy(policy_type, rule) when is_atom(policy_type) and is_list(rule) do
    Server.remove_policy(default_enforcer(), policy_type, rule)
  end

  @doc """
  List all policies of a given type.

  ## Examples

      iex> PrismaticAuth.list_policies(:p)
      [["alice", "data1", "read"], ["bob", "data2", "write"]]

  """
  @spec list_policies(atom()) :: [list()]
  def list_policies(policy_type) when is_atom(policy_type) do
    Server.get_policies(default_enforcer(), policy_type)
  end

  @doc """
  Clear all policies.
  """
  @spec clear_policies() :: :ok
  def clear_policies do
    Server.clear_policies(default_enforcer())
  end

  # ============================================================================
  # Model Management
  # ============================================================================

  @doc """
  Load a model from a configuration string.

  ## Examples

      model_conf = \"\"\"
      [request_definition]
      r = sub, obj, act

      [policy_definition]
      p = sub, obj, act

      [policy_effect]
      e = some(where (p.eft == allow))

      [matchers]
      m = r.sub == p.sub && r.obj == p.obj && r.act == p.act
      \"\"\"

      PrismaticAuth.load_model(model_conf)

  """
  @spec load_model(String.t()) :: :ok | {:error, term()}
  @doc """
  Loads model given model config.

iex> PrismaticAuth.load_model(%{})
    result

iex> PrismaticAuth.load_model(%{})
    result

iex> PrismaticAuth.load_model(%{})
    result
  """
  def load_model(model_config) when is_binary(model_config) do
    case Model.parse(model_config) do
      {:ok, model} -> Server.set_model(default_enforcer(), model)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Load a model from a file.
  """
  @spec load_model_file(Path.t()) :: :ok | {:error, term()}
  @doc """
  Loads model file given path.

iex> PrismaticAuth.load_model_file("/path/to/file_1")
    result

iex> PrismaticAuth.load_model_file("/path/to/file_2")
    result

iex> PrismaticAuth.load_model_file("/path/to/file_3")
    result
  """
  def load_model_file(path) do
    case File.read(path) do
      {:ok, content} -> load_model(content)
      {:error, reason} -> {:error, {:file_error, reason}}
    end
  end

  # ============================================================================
  # Custom Functions (Absorbed from Casbin)
  # ============================================================================

  @doc """
  Register a custom matcher function.

  ## Examples

      # Register regex matcher
      PrismaticAuth.add_function(:regex_match?, fn pattern, str ->
        Regex.match?(~r/\#{pattern}/, str)
      end)

      # Use in model matchers:
      # m = regex_match?(r.obj, p.obj) && r.act == p.act

  """
  @spec add_function(atom(), function()) :: :ok
  @doc """
  Adds function given name and given fun.

iex> PrismaticAuth.add_function("name_1", fn x -> x end)
    result

iex> PrismaticAuth.add_function("name_2", fn x -> x end)
    result

iex> PrismaticAuth.add_function("name_3", fn x -> x end)
    result
  """
  def add_function(name, fun) when is_atom(name) and is_function(fun) do
    Server.add_function(default_enforcer(), {name, fun})
  end

  # ============================================================================
  # Enforcer Management
  # ============================================================================

  @doc """
  Start a new enforcer with a model.
  """
  @spec start_enforcer(atom(), map()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts enforcer given name.

iex> PrismaticAuth.start_enforcer("name_1", arg_1)
    result

iex> PrismaticAuth.start_enforcer("name_2", arg_2)
    result

iex> PrismaticAuth.start_enforcer("name_3", arg_3)
    result
  """
  def start_enforcer(name, opts \\ %{}) do
    PrismaticAuth.Enforcer.Supervisor.start_enforcer(name, opts)
  end

  @doc """
  Stop an enforcer.
  """
  @spec stop_enforcer(atom()) :: :ok
  @doc """
  Stops enforcer given name.

iex> PrismaticAuth.stop_enforcer("name_1")
    result

iex> PrismaticAuth.stop_enforcer("name_2")
    result

iex> PrismaticAuth.stop_enforcer("name_3")
    result
  """
  def stop_enforcer(name) do
    PrismaticAuth.Enforcer.Supervisor.stop_enforcer(name)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp default_enforcer do
    Application.get_env(:prismatic_auth, :default_enforcer, :default)
  end

  defp normalize_subject(user) when is_binary(user), do: user
  defp normalize_subject(user) when is_atom(user), do: to_string(user)

  defp normalize_subject(%{id: id}) when is_integer(id), do: "user:#{id}"

  defp normalize_subject(%{id: id}) when is_binary(id), do: "user:#{id}"

  defp normalize_subject(user) when is_map(user) do
    case Map.get(user, :name) || Map.get(user, :email) || Map.get(user, :username) do
      nil -> inspect(user)
      identifier -> to_string(identifier)
    end
  end
end
