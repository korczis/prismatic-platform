defmodule PrismaticAuth.Adapters.Ets do
  @moduledoc """
  ETS-based storage adapter for authorization.

  In-memory storage for development and testing.
  Policies are stored in ETS tables with fast lookup.

  ## Usage

      {:ok, _pid} = PrismaticAuth.start_enforcer(:my_enforcer, adapter: :ets)

  """

  @behaviour PrismaticAuth.Adapters.Behaviour

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticAuth.Adapters.Ets.init([])
    result

iex> PrismaticAuth.Adapters.Ets.init([])
    result

iex> PrismaticAuth.Adapters.Ets.init([])
    result
  """
  def init(opts) do
    table_name = Keyword.get(opts, :table_name, :prismatic_auth_ets)

    table =
      case :ets.whereis(table_name) do
        :undefined ->
          :ets.new(table_name, [
            :set,
            :public,
            :named_table,
            read_concurrency: true,
            write_concurrency: true
          ])

        existing ->
          existing
      end

    {:ok, %{table: table, table_name: table_name}}
  end

  @impl true
  @spec load_policies(map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Loads policies given state.

iex> PrismaticAuth.Adapters.Ets.load_policies(%{})
    result

iex> PrismaticAuth.Adapters.Ets.load_policies(%{})
    result

iex> PrismaticAuth.Adapters.Ets.load_policies(%{})
    result
  """
  def load_policies(state) do
    policies =
      state.table
      |> :ets.match({{:policy, :"$1"}, :"$2"})
      |> Enum.reduce(%{}, fn [type, rules], acc ->
        Map.update(acc, type, rules, &(&1 ++ rules))
      end)

    {:ok, policies, state}
  end

  @impl true
  @spec save_policy(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Saves policy given policy type and given policy and given state.

iex> PrismaticAuth.Adapters.Ets.save_policy(arg_1, arg_1, %{})
    result

iex> PrismaticAuth.Adapters.Ets.save_policy(arg_2, arg_2, %{})
    result

iex> PrismaticAuth.Adapters.Ets.save_policy(arg_3, arg_3, %{})
    result
  """
  def save_policy(policy_type, policy, state) do
    key = {:policy, policy_type}

    existing =
      case :ets.lookup(state.table, key) do
        [{^key, rules}] -> rules
        [] -> []
      end

    if policy not in existing do
      :ets.insert(state.table, {key, [policy | existing]})
    end

    {:ok, state}
  end

  @impl true
  @spec delete_policy(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Deletes policy given policy type and given policy and given state.

iex> PrismaticAuth.Adapters.Ets.delete_policy(arg_1, arg_1, %{})
    :ok

iex> PrismaticAuth.Adapters.Ets.delete_policy(arg_2, arg_2, %{})
    :ok

iex> PrismaticAuth.Adapters.Ets.delete_policy(arg_3, arg_3, %{})
    :ok
  """
  def delete_policy(policy_type, policy, state) do
    key = {:policy, policy_type}

    case :ets.lookup(state.table, key) do
      [{^key, rules}] ->
        new_rules = List.delete(rules, policy)
        :ets.insert(state.table, {key, new_rules})

      [] ->
        :ok
    end

    {:ok, state}
  end

  @impl true
  @spec load_groupings(map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Loads groupings given state.

iex> PrismaticAuth.Adapters.Ets.load_groupings(%{})
    result

iex> PrismaticAuth.Adapters.Ets.load_groupings(%{})
    result

iex> PrismaticAuth.Adapters.Ets.load_groupings(%{})
    result
  """
  def load_groupings(state) do
    groupings =
      state.table
      |> :ets.match({{:grouping, :"$1"}, :"$2"})
      |> Enum.reduce(%{}, fn [type, members], acc ->
        Map.update(acc, type, members, &(&1 ++ members))
      end)

    {:ok, groupings, state}
  end

  @impl true
  @spec save_grouping(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Saves grouping given group type and given grouping and given state.

iex> PrismaticAuth.Adapters.Ets.save_grouping(arg_1, arg_1, %{})
    result

iex> PrismaticAuth.Adapters.Ets.save_grouping(arg_2, arg_2, %{})
    result

iex> PrismaticAuth.Adapters.Ets.save_grouping(arg_3, arg_3, %{})
    result
  """
  def save_grouping(group_type, grouping, state) do
    key = {:grouping, group_type}

    existing =
      case :ets.lookup(state.table, key) do
        [{^key, members}] -> members
        [] -> []
      end

    if grouping not in existing do
      :ets.insert(state.table, {key, [grouping | existing]})
    end

    {:ok, state}
  end

  @impl true
  @spec delete_grouping(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Deletes grouping given group type and given grouping and given state.

iex> PrismaticAuth.Adapters.Ets.delete_grouping(arg_1, arg_1, %{})
    :ok

iex> PrismaticAuth.Adapters.Ets.delete_grouping(arg_2, arg_2, %{})
    :ok

iex> PrismaticAuth.Adapters.Ets.delete_grouping(arg_3, arg_3, %{})
    :ok
  """
  def delete_grouping(group_type, grouping, state) do
    key = {:grouping, group_type}

    case :ets.lookup(state.table, key) do
      [{^key, members}] ->
        new_members = List.delete(members, grouping)
        :ets.insert(state.table, {key, new_members})

      [] ->
        :ok
    end

    {:ok, state}
  end

  @impl true
  @spec clear_all(map() | term()) :: :ok
  @doc """
  Executes clear all.

iex> PrismaticAuth.Adapters.Ets.clear_all(%{})
    result

iex> PrismaticAuth.Adapters.Ets.clear_all(%{})
    result

iex> PrismaticAuth.Adapters.Ets.clear_all(%{})
    result
  """
  def clear_all(state) do
    :ets.delete_all_objects(state.table)
    {:ok, state}
  end
end
