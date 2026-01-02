defmodule PrismaticAuth.Enforcer.Server do
  @moduledoc """
  GenServer enforcer for authorization decisions.

  ## Absorption Origin

  Absorbed from casbin-ex EnforcerServer patterns:
  - Stateful server handling authorization decisions
  - Policy storage with adapter pattern
  - Custom matcher function registration
  - Role grouping (RBAC) support

  ## State Structure

  - `:model` - Parsed PERM model
  - `:adapter` - Storage adapter module
  - `:adapter_state` - Adapter-specific state
  - `:functions` - Custom matcher functions
  - `:policies` - Policy rules by type
  - `:groupings` - Role groupings by type

  """
  use GenServer

  require Logger

  alias PrismaticAuth.Policy.Model
  alias PrismaticAuth.Enforcer.Matcher

  @type state :: %{
          model: Model.t() | nil,
          adapter: module(),
          adapter_state: term(),
          functions: %{atom() => function()},
          policies: %{atom() => [[String.t()]]},
          groupings: %{atom() => [[String.t()]]}
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start an enforcer process.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

iex> PrismaticAuth.Enforcer.Server.start_link([])
    result

iex> PrismaticAuth.Enforcer.Server.start_link([])
    result

iex> PrismaticAuth.Enforcer.Server.start_link([])
    result
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Enforce an authorization check.

  Returns `true` if the request is allowed, `false` otherwise.
  """
  @spec enforce(GenServer.server(), list(), map()) :: boolean()
  @doc """
  Executes enforce.

iex> PrismaticAuth.Enforcer.Server.enforce(arg_1, arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.enforce(arg_2, arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.enforce(arg_3, arg_3, arg_3)
    result
  """
  def enforce(server, request, context \\ %{}) do
    GenServer.call(server, {:enforce, request, context})
  end

  @doc """
  Add a policy rule.
  """
  @spec add_policy(GenServer.server(), atom(), list()) :: :ok | {:error, term()}
  @doc """
  Adds policy given server and given policy type and given rule.

iex> PrismaticAuth.Enforcer.Server.add_policy(arg_1, arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.add_policy(arg_2, arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.add_policy(arg_3, arg_3, arg_3)
    result
  """
  def add_policy(server, policy_type, rule) do
    GenServer.call(server, {:add_policy, policy_type, rule})
  end

  @doc """
  Remove a policy rule.
  """
  @spec remove_policy(GenServer.server(), atom(), list()) :: :ok | {:error, term()}
  @doc """
  Removes policy given server and given policy type and given rule.

iex> PrismaticAuth.Enforcer.Server.remove_policy(arg_1, arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.remove_policy(arg_2, arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.remove_policy(arg_3, arg_3, arg_3)
    result
  """
  def remove_policy(server, policy_type, rule) do
    GenServer.call(server, {:remove_policy, policy_type, rule})
  end

  @doc """
  Get all policies of a given type.
  """
  @spec get_policies(GenServer.server(), atom()) :: [[String.t()]]
  @doc """
  Gets policies given server and given policy type.

iex> PrismaticAuth.Enforcer.Server.get_policies(arg_1, arg_1)
    {:ok, result}

iex> PrismaticAuth.Enforcer.Server.get_policies(arg_2, arg_2)
    {:ok, result}

iex> PrismaticAuth.Enforcer.Server.get_policies(arg_3, arg_3)
    {:ok, result}
  """
  def get_policies(server, policy_type) do
    GenServer.call(server, {:get_policies, policy_type})
  end

  @doc """
  Clear all policies.
  """
  @spec clear_policies(GenServer.server()) :: :ok
  @doc """
  Executes clear policies.

iex> PrismaticAuth.Enforcer.Server.clear_policies(arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.clear_policies(arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.clear_policies(arg_3)
    result
  """
  def clear_policies(server) do
    GenServer.call(server, :clear_policies)
  end

  @doc """
  Add a role grouping (RBAC).
  """
  @spec add_grouping(GenServer.server(), atom(), list()) :: :ok | {:error, term()}
  @doc """
  Adds grouping given server and given group type and given members.

iex> PrismaticAuth.Enforcer.Server.add_grouping(arg_1, arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.add_grouping(arg_2, arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.add_grouping(arg_3, arg_3, arg_3)
    result
  """
  def add_grouping(server, group_type, members) do
    GenServer.call(server, {:add_grouping, group_type, members})
  end

  @doc """
  Remove a role grouping.
  """
  @spec remove_grouping(GenServer.server(), atom(), list()) :: :ok | {:error, term()}
  @doc """
  Removes grouping given server and given group type and given members.

iex> PrismaticAuth.Enforcer.Server.remove_grouping(arg_1, arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.remove_grouping(arg_2, arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.remove_grouping(arg_3, arg_3, arg_3)
    result
  """
  def remove_grouping(server, group_type, members) do
    GenServer.call(server, {:remove_grouping, group_type, members})
  end

  @doc """
  Check if a grouping exists.
  """
  @spec has_grouping(GenServer.server(), atom(), list()) :: boolean()
  @doc """
  Checks if has grouping given server and given group type and given members.

iex> PrismaticAuth.Enforcer.Server.has_grouping(arg_1, arg_1, arg_1)
    true

iex> PrismaticAuth.Enforcer.Server.has_grouping(arg_2, arg_2, arg_2)
    true

iex> PrismaticAuth.Enforcer.Server.has_grouping(arg_3, arg_3, arg_3)
    true
  """
  def has_grouping(server, group_type, members) do
    GenServer.call(server, {:has_grouping, group_type, members})
  end

  @doc """
  Get all groupings for a subject.
  """
  @spec get_groupings(GenServer.server(), atom(), String.t()) :: [String.t()]
  @doc """
  Gets groupings given server and given group type and given subject.

iex> PrismaticAuth.Enforcer.Server.get_groupings(arg_1, arg_1, arg_1)
    {:ok, result}

iex> PrismaticAuth.Enforcer.Server.get_groupings(arg_2, arg_2, arg_2)
    {:ok, result}

iex> PrismaticAuth.Enforcer.Server.get_groupings(arg_3, arg_3, arg_3)
    {:ok, result}
  """
  def get_groupings(server, group_type, subject) do
    GenServer.call(server, {:get_groupings, group_type, subject})
  end

  @doc """
  Set the model configuration.
  """
  @spec set_model(GenServer.server(), Model.t()) :: :ok
  @doc """
  Sets model given server and given model.

iex> PrismaticAuth.Enforcer.Server.set_model(arg_1, arg_1)
    result

iex> PrismaticAuth.Enforcer.Server.set_model(arg_2, arg_2)
    result

iex> PrismaticAuth.Enforcer.Server.set_model(arg_3, arg_3)
    result
  """
  def set_model(server, model) do
    GenServer.call(server, {:set_model, model})
  end

  @doc """
  Register a custom matcher function.
  """
  @spec add_function(GenServer.server(), {atom(), function()}) :: :ok
  def add_function(server, {name, fun}) do
    GenServer.call(server, {:add_function, name, fun})
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticAuth.Enforcer.Server.init([])
    result

iex> PrismaticAuth.Enforcer.Server.init([])
    result

iex> PrismaticAuth.Enforcer.Server.init([])
    result
  """
  def init(opts) do
    adapter = Keyword.get(opts, :adapter, :ets)
    adapter_module = get_adapter_module(adapter)

    {:ok, adapter_state} = adapter_module.init(opts)

    # Load default model if provided
    model =
      case Keyword.get(opts, :model) do
        nil -> nil
        config when is_binary(config) -> parse_model(config)
        %Model{} = m -> m
      end

    state = %{
      model: model || load_default_model(),
      adapter: adapter_module,
      adapter_state: adapter_state,
      functions: default_functions(),
      policies: %{},
      groupings: %{}
    }

    # Load initial policies if provided
    state =
      case Keyword.get(opts, :policies) do
        nil -> state
        policies when is_list(policies) -> load_initial_policies(state, policies)
      end

    {:ok, state}
  end

  @impl true
  def handle_call({:enforce, request, context}, _from, state) do
    result = do_enforce(request, context, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:add_policy, policy_type, rule}, _from, state) do
    normalized_rule = normalize_rule(rule)
    policies = Map.get(state.policies, policy_type, [])

    if normalized_rule in policies do
      {:reply, {:error, :already_exists}, state}
    else
      new_policies = Map.put(state.policies, policy_type, [normalized_rule | policies])
      {:reply, :ok, %{state | policies: new_policies}}
    end
  end

  @impl true
  def handle_call({:remove_policy, policy_type, rule}, _from, state) do
    normalized_rule = normalize_rule(rule)
    policies = Map.get(state.policies, policy_type, [])
    new_policies = Map.put(state.policies, policy_type, List.delete(policies, normalized_rule))
    {:reply, :ok, %{state | policies: new_policies}}
  end

  @impl true
  def handle_call({:get_policies, policy_type}, _from, state) do
    policies = Map.get(state.policies, policy_type, [])
    {:reply, policies, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

iex> PrismaticAuth.Enforcer.Server.handle_call({:ok, 1, []}, arg_1, %{})
    result

iex> PrismaticAuth.Enforcer.Server.handle_call({:ok, 2, []}, arg_2, %{})
    result

iex> PrismaticAuth.Enforcer.Server.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:clear_policies, _from, state) do
    {:reply, :ok, %{state | policies: %{}, groupings: %{}}}
  end

  @impl true
  def handle_call({:add_grouping, group_type, members}, _from, state) do
    normalized = normalize_rule(members)
    groupings = Map.get(state.groupings, group_type, [])

    if normalized in groupings do
      {:reply, {:error, :already_exists}, state}
    else
      new_groupings = Map.put(state.groupings, group_type, [normalized | groupings])
      {:reply, :ok, %{state | groupings: new_groupings}}
    end
  end

  @impl true
  def handle_call({:remove_grouping, group_type, members}, _from, state) do
    normalized = normalize_rule(members)
    groupings = Map.get(state.groupings, group_type, [])
    new_groupings = Map.put(state.groupings, group_type, List.delete(groupings, normalized))
    {:reply, :ok, %{state | groupings: new_groupings}}
  end

  @impl true
  def handle_call({:has_grouping, group_type, members}, _from, state) do
    normalized = normalize_rule(members)
    groupings = Map.get(state.groupings, group_type, [])
    {:reply, normalized in groupings, state}
  end

  @impl true
  def handle_call({:get_groupings, group_type, subject}, _from, state) do
    groupings = Map.get(state.groupings, group_type, [])

    roles =
      groupings
      |> Enum.filter(fn [s | _] -> s == subject end)
      |> Enum.map(fn [_ | rest] -> List.first(rest) end)
      |> Enum.reject(&is_nil/1)

    {:reply, roles, state}
  end

  @impl true
  def handle_call({:set_model, model}, _from, state) do
    {:reply, :ok, %{state | model: model}}
  end

  @impl true
  def handle_call({:add_function, name, fun}, _from, state) do
    functions = Map.put(state.functions, name, fun)
    {:reply, :ok, %{state | functions: functions}}
  end

  # ============================================================================
  # Enforcement Logic (Absorbed from Casbin)
  # ============================================================================

  defp do_enforce(request, context, state) do
    model = state.model

    if model == nil do
      Logger.warning("PrismaticAuth: No model configured, denying request")
      false
    else
      policies = Map.get(state.policies, :p, [])
      groupings = state.groupings

      Matcher.evaluate(
        model.matchers,
        request,
        policies,
        groupings,
        state.functions,
        context
      )
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_adapter_module(:ets), do: PrismaticAuth.Adapters.Ets
  defp get_adapter_module(:ecto), do: PrismaticAuth.Adapters.Ecto
  defp get_adapter_module(module) when is_atom(module), do: module

  defp parse_model(config) do
    case Model.parse(config) do
      {:ok, model} -> model
      {:error, reason} ->
        Logger.error("Failed to parse model: #{inspect(reason)}")
        nil
    end
  end

  defp load_default_model do
    case Model.parse(Model.acl_model()) do
      {:ok, model} -> model
      _ -> nil
    end
  end

  defp normalize_rule(rule) when is_list(rule) do
    Enum.map(rule, &to_string/1)
  end

  defp default_functions do
    %{
      # Key match for REST paths: /foo/bar matches /foo/*
      keyMatch: fn pattern, key ->
        pattern = to_string(pattern)
        key = to_string(key)

        case String.split(pattern, "*", parts: 2) do
          [prefix, _] -> String.starts_with?(key, prefix)
          [^key] -> pattern == key
        end
      end,

      # Regex match
      regexMatch: fn pattern, str ->
        case Regex.compile(pattern) do
          {:ok, re} -> Regex.match?(re, to_string(str))
          _ -> false
        end
      end,

      # IP match (CIDR)
      ipMatch: fn cidr, ip ->
        # Simplified IP matching
        to_string(cidr) == to_string(ip)
      end
    }
  end

  defp load_initial_policies(state, policies) do
    Enum.reduce(policies, state, fn {policy_type, rules}, acc ->
      existing = Map.get(acc.policies, policy_type, [])
      normalized = Enum.map(rules, &normalize_rule/1)
      %{acc | policies: Map.put(acc.policies, policy_type, existing ++ normalized)}
    end)
  end
end
