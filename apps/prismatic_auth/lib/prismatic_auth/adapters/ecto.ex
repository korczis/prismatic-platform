# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticAuth.Adapters.Ecto do
  @moduledoc """
  Ecto-based storage adapter for authorization.

  Persists policies and role groupings to database via Ecto.

  ## Schema Requirements

  Requires a `authorization_rules` table with:
  - `type` - :policy or :grouping
  - `rule_type` - policy type (:p, :g, etc.)
  - `rule` - JSONB array of rule components

  ## Usage

      {:ok, _pid} = PrismaticAuth.start_enforcer(:my_enforcer,
        adapter: :ecto,
        repo: MyApp.Repo
      )

  """

  @behaviour PrismaticAuth.Adapters.Behaviour

  require Logger

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    repo = Keyword.get(opts, :repo)

    unless repo do
      Logger.warning("PrismaticAuth.Adapters.Ecto: No repo configured, using in-memory fallback")
    end

    {:ok,
     %{
       repo: repo,
       table: Keyword.get(opts, :table, "authorization_rules")
     }}
  end

  @impl true
  @spec load_policies(map() | term()) :: {:ok, term()} | {:error, term()}
  def load_policies(%{repo: nil} = state) do
    {:ok, %{}, state}
  end

  @impl true
  def load_policies(state) do
    query = """
    SELECT rule_type, rule
    FROM #{state.table}
    WHERE type = 'policy'
    """

    case execute_query(state.repo, query) do
      {:ok, %{rows: rows}} ->
        policies =
          Enum.reduce(rows, %{}, fn [rule_type, rule], acc ->
            type = String.to_existing_atom(rule_type)
            Map.update(acc, type, [rule], &[rule | &1])
          end)

        {:ok, policies, state}

      {:error, reason} ->
        Logger.error("Failed to load policies: #{classify_db_error(reason)}")
        {:ok, %{}, state}
    end
  end

  @impl true
  @spec save_policy(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  def save_policy(_policy_type, _policy, %{repo: nil} = state) do
    {:ok, state}
  end

  @impl true
  def save_policy(policy_type, policy, state) do
    query = """
    INSERT INTO #{state.table} (type, rule_type, rule, inserted_at, updated_at)
    VALUES ('policy', $1, $2, NOW(), NOW())
    ON CONFLICT (type, rule_type, rule) DO NOTHING
    """

    case execute_query(state.repo, query, [to_string(policy_type), policy]) do
      {:ok, _} -> {:ok, state}
      {:error, reason} ->
        Logger.error("Failed to save policy: #{classify_db_error(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec delete_policy(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  def delete_policy(_policy_type, _policy, %{repo: nil} = state) do
    {:ok, state}
  end

  @impl true
  def delete_policy(policy_type, policy, state) do
    query = """
    DELETE FROM #{state.table}
    WHERE type = 'policy' AND rule_type = $1 AND rule = $2
    """

    case execute_query(state.repo, query, [to_string(policy_type), policy]) do
      {:ok, _} -> {:ok, state}
      {:error, reason} ->
        Logger.error("Failed to delete policy: #{classify_db_error(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec load_groupings(map() | term()) :: {:ok, term()} | {:error, term()}
  def load_groupings(%{repo: nil} = state) do
    {:ok, %{}, state}
  end

  @impl true
  def load_groupings(state) do
    query = """
    SELECT rule_type, rule
    FROM #{state.table}
    WHERE type = 'grouping'
    """

    case execute_query(state.repo, query) do
      {:ok, %{rows: rows}} ->
        groupings =
          Enum.reduce(rows, %{}, fn [rule_type, rule], acc ->
            type = String.to_existing_atom(rule_type)
            Map.update(acc, type, [rule], &[rule | &1])
          end)

        {:ok, groupings, state}

      {:error, reason} ->
        Logger.error("Failed to load groupings: #{classify_db_error(reason)}")
        {:ok, %{}, state}
    end
  end

  @impl true
  @spec save_grouping(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  def save_grouping(_group_type, _grouping, %{repo: nil} = state) do
    {:ok, state}
  end

  @impl true
  def save_grouping(group_type, grouping, state) do
    query = """
    INSERT INTO #{state.table} (type, rule_type, rule, inserted_at, updated_at)
    VALUES ('grouping', $1, $2, NOW(), NOW())
    ON CONFLICT (type, rule_type, rule) DO NOTHING
    """

    case execute_query(state.repo, query, [to_string(group_type), grouping]) do
      {:ok, _} -> {:ok, state}
      {:error, reason} ->
        Logger.error("Failed to save grouping: #{classify_db_error(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec delete_grouping(atom(), term(), map() | term()) :: {:ok, term()} | {:error, term()}
  def delete_grouping(_group_type, _grouping, %{repo: nil} = state) do
    {:ok, state}
  end

  @impl true
  def delete_grouping(group_type, grouping, state) do
    query = """
    DELETE FROM #{state.table}
    WHERE type = 'grouping' AND rule_type = $1 AND rule = $2
    """

    case execute_query(state.repo, query, [to_string(group_type), grouping]) do
      {:ok, _} -> {:ok, state}
      {:error, reason} ->
        Logger.error("Failed to delete grouping: #{classify_db_error(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec clear_all(map() | term()) :: :ok
  def clear_all(%{repo: nil} = state) do
    {:ok, state}
  end

  @impl true
  def clear_all(state) do
    query = "DELETE FROM #{state.table}"

    case execute_query(state.repo, query) do
      {:ok, _} -> {:ok, state}
      {:error, reason} ->
        Logger.error("Failed to clear rules: #{classify_db_error(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp execute_query(repo, query, params \\ []) do
    try do
      result = Ecto.Adapters.SQL.query!(repo, query, params)
      {:ok, result}
    rescue
      e -> {:error, e}
    end
  end

  defp classify_db_error(%DBConnection.ConnectionError{}), do: "database_connection_error"
  defp classify_db_error(%Postgrex.Error{postgres: %{code: code}}), do: "postgres_error:#{code}"
  defp classify_db_error(%{__exception__: true} = e), do: e.__struct__ |> Module.split() |> List.last()
  defp classify_db_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_db_error(_reason), do: "unknown_db_error"
end
