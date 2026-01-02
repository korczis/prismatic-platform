defmodule PrismaticIrPvm.Stores.ExecutionStore do
  @moduledoc """
  Context module for managing execution history and audit trails.

  Provides CRUD operations for executions with multi-tenancy support.
  """

  import Ecto.Query, warn: false
  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.Execution

  @doc """
  Returns list of executions for a tenant.

  ## Options
    * `:program_id` - Filter by program ID
    * `:status` - Filter by status
    * `:started_by` - Filter by user ID
    * `:limit` - Limit number of results
    * `:preload` - List of associations to preload

  ## Examples

      iex> list_executions("tenant-uuid")
      [%Execution{}, ...]

      iex> list_executions("tenant-uuid", status: "completed", limit: 10)
      [%Execution{}, ...]
  """
  @spec list_executions(Ecto.UUID.t(), keyword()) :: [Execution.t()]
  def list_executions(tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> apply_filters(opts)
    |> apply_limit(Map.get(opts, :limit))
    |> apply_preloads(Map.get(opts, :preload))
    |> Repo.all()
  end

  @doc """
  Gets a single execution by ID.

  Raises `Ecto.NoResultsError` if the execution does not exist.
  """
  @spec get_execution!(Ecto.UUID.t(), Ecto.UUID.t(), keyword()) :: Execution.t()
  def get_execution!(id, tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> where([e], e.id == ^id)
    |> apply_preloads(Map.get(opts, :preload))
    |> Repo.one!()
  end

  @doc """
  Gets an execution by execution_id.

  Returns `{:ok, execution}` or `{:error, :not_found}`.
  """
  @spec get_execution_by_execution_id(String.t(), Ecto.UUID.t(), keyword()) ::
          {:ok, Execution.t()} | {:error, :not_found}
  def get_execution_by_execution_id(execution_id, tenant_id, opts \\ []) do
    case tenant_id
         |> base_query()
         |> where([e], e.execution_id == ^execution_id)
         |> apply_preloads(Map.get(opts, :preload))
         |> Repo.one() do
      nil -> {:error, :not_found}
      execution -> {:ok, execution}
    end
  end

  @doc """
  Creates an execution.
  """
  @spec create_execution(map()) :: {:ok, Execution.t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Creates execution given attrs.

    iex> PrismaticIrPvm.Stores.ExecutionStore.create_execution(%{})
    {:ok, struct}

    iex> PrismaticIrPvm.Stores.ExecutionStore.create_execution(%{})
    {:ok, struct}

    iex> PrismaticIrPvm.Stores.ExecutionStore.create_execution(%{})
    {:ok, struct}
  """
  def create_execution(attrs) do
    %Execution{}
    |> Execution.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an execution.
  """
  @spec update_execution(Execution.t(), map()) ::
          {:ok, Execution.t()} | {:error, Ecto.Changeset.t()}
  def update_execution(%Execution{} = execution, attrs) do
    execution
    |> Execution.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes an execution.
  """
  @spec delete_execution(Execution.t()) :: {:ok, Execution.t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Deletes execution.

    iex> PrismaticIrPvm.Stores.ExecutionStore.delete_execution(match_1)
    :ok

    iex> PrismaticIrPvm.Stores.ExecutionStore.delete_execution(match_2)
    :ok

    iex> PrismaticIrPvm.Stores.ExecutionStore.delete_execution(match_3)
    :ok
  """
  def delete_execution(%Execution{} = execution) do
    Repo.delete(execution)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking execution changes.
  """
  @spec change_execution(Execution.t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes change execution.

    iex> PrismaticIrPvm.Stores.ExecutionStore.change_execution(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Stores.ExecutionStore.change_execution(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Stores.ExecutionStore.change_execution(match_3, arg_3)
    result
  """
  def change_execution(%Execution{} = execution, attrs \\ %{}) do
    Execution.changeset(execution, attrs)
  end

  @doc """
  Returns execution statistics for a tenant.

  ## Examples

      iex> get_execution_stats("tenant-uuid")
      %{
        total: 100,
        completed: 85,
        failed: 10,
        running: 5,
        avg_duration_ms: 1500
      }
  """
  @spec get_execution_stats(Ecto.UUID.t()) :: map()
  def get_execution_stats(tenant_id) do
    from(e in Execution,
      where: e.tenant_id == ^tenant_id,
      select: %{
        total: count(e.id),
        completed: filter(count(e.id), e.status == "completed"),
        failed: filter(count(e.id), e.status == "failed"),
        running: filter(count(e.id), e.status == "running"),
        avg_duration_ms: avg(e.duration_ms)
      }
    )
    |> Repo.one()
    |> case do
      nil -> %{total: 0, completed: 0, failed: 0, running: 0, avg_duration_ms: 0}
      stats -> stats
    end
  end

  # LiveView-optimized queries

  @doc """
  Lists executions with pagination and real-time status for LiveView.

  Returns paginated executions with program and case preloading for efficient rendering.

  ## Options
    * `:page` - Page number (default: 1)
    * `:per_page` - Items per page (default: 20)
    * `:status` - Filter by status
    * `:program_id` - Filter by program

  ## Examples

      iex> list_executions_live("tenant-uuid", page: 1, status: "running")
      %{
        executions: [%Execution{}, ...],
        total: 50,
        page: 1,
        per_page: 20,
        total_pages: 3
      }
  """
  @spec list_executions_live(Ecto.UUID.t(), keyword()) :: map()
  def list_executions_live(tenant_id, opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 20)

    query =
      from e in Execution,
        join: p in assoc(e, :program),
        join: c in assoc(p, :ir_case),
        where: c.tenant_id == ^tenant_id,
        order_by: [desc: e.started_at],
        limit: ^per_page,
        offset: ^((page - 1) * per_page),
        preload: [program: :ir_case, started_by_user: []],
        select: e

    query = apply_status_filter_live(query, Keyword.get(opts, :status))
    query = apply_program_filter(query, Keyword.get(opts, :program_id))

    executions = Repo.all(query)
    total = count_executions(tenant_id, opts)

    %{
      executions: executions,
      total: total,
      page: page,
      per_page: per_page,
      total_pages: ceil(total / per_page)
    }
  end

  @doc """
  Gets execution with audit trail for detail view.

  Includes program, case, and user associations for complete execution context.

  ## Examples

      iex> get_execution_detailed("execution-uuid")
      %Execution{
        program: %PVMProgram{ir_case: %IRCase{}},
        started_by_user: %User{}
      }
  """
  @spec get_execution_detailed(Ecto.UUID.t()) :: Execution.t() | nil
  def get_execution_detailed(execution_id) do
    query =
      from e in Execution,
        where: e.id == ^execution_id,
        preload: [program: :ir_case, started_by_user: []]

    Repo.one(query)
  end

  @doc """
  Lists active executions for real-time monitoring.

  Returns all pending or running executions for a tenant, ordered by start time.

  ## Examples

      iex> list_active_executions("tenant-uuid")
      [%Execution{status: "running"}, %Execution{status: "pending"}]
  """
  @spec list_active_executions(Ecto.UUID.t()) :: [Execution.t()]
  def list_active_executions(tenant_id) do
    query =
      from e in Execution,
        join: p in assoc(e, :program),
        join: c in assoc(p, :ir_case),
        where: c.tenant_id == ^tenant_id,
        where: e.status in ["pending", "running"],
        order_by: [desc: e.started_at],
        preload: [program: :ir_case, started_by_user: []]

    Repo.all(query)
  end

  @doc """
  Gets recent executions for a specific case.

  Returns the most recent executions for a case, useful for execution history views.

  ## Examples

      iex> list_recent_for_case("case-id", "tenant-uuid", limit: 10)
      [%Execution{}, ...]
  """
  @spec list_recent_for_case(String.t(), Ecto.UUID.t(), keyword()) :: [Execution.t()]
  def list_recent_for_case(case_id, tenant_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)

    query =
      from e in Execution,
        join: p in assoc(e, :program),
        join: c in assoc(p, :ir_case),
        where: c.tenant_id == ^tenant_id and c.case_id == ^case_id,
        order_by: [desc: e.started_at],
        limit: ^limit,
        preload: [program: [], started_by_user: []]

    Repo.all(query)
  end

  # Private functions

  @spec base_query(Ecto.UUID.t()) :: Ecto.Query.t()
  defp base_query(tenant_id) do
    from e in Execution,
      where: e.tenant_id == ^tenant_id,
      order_by: [desc: e.started_at]
  end

  @spec apply_filters(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:program_id, program_id}, q -> where(q, [e], e.program_id == ^program_id)
      {:status, status}, q -> where(q, [e], e.status == ^status)
      {:started_by, user_id}, q -> where(q, [e], e.started_by == ^user_id)
      _other, q -> q
    end)
  end

  @spec apply_limit(Ecto.Query.t(), nil | integer()) :: Ecto.Query.t()
  defp apply_limit(query, nil), do: query
  defp apply_limit(query, limit) when is_integer(limit), do: limit(query, ^limit)

  @spec apply_preloads(Ecto.Query.t(), nil | [atom()]) :: Ecto.Query.t()
  defp apply_preloads(query, nil), do: query

  defp apply_preloads(query, preloads) when is_list(preloads) do
    preload(query, ^preloads)
  end

  @spec apply_status_filter_live(Ecto.Query.t(), nil | String.t()) :: Ecto.Query.t()
  defp apply_status_filter_live(query, nil), do: query
  defp apply_status_filter_live(query, status), do: where(query, [e], e.status == ^status)

  @spec apply_program_filter(Ecto.Query.t(), nil | Ecto.UUID.t()) :: Ecto.Query.t()
  defp apply_program_filter(query, nil), do: query
  defp apply_program_filter(query, program_id), do: where(query, [e], e.program_id == ^program_id)

  @spec count_executions(Ecto.UUID.t(), keyword()) :: integer()
  defp count_executions(tenant_id, opts) do
    query =
      from e in Execution,
        join: p in assoc(e, :program),
        join: c in assoc(p, :ir_case),
        where: c.tenant_id == ^tenant_id,
        select: count(e.id)

    query = apply_status_filter_live(query, Keyword.get(opts, :status))
    query = apply_program_filter(query, Keyword.get(opts, :program_id))

    Repo.one(query) || 0
  end
end
