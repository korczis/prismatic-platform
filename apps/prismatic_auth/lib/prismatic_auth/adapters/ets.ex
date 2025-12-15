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
  def clear_all(state) do
    :ets.delete_all_objects(state.table)
    {:ok, state}
  end
end
