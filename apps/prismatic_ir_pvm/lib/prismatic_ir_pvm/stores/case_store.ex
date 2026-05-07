defmodule PrismaticIrPvm.Stores.CaseStore do
  @moduledoc """
  Context module for managing IR cases (workflow definitions).

  Provides CRUD operations for IR cases with multi-tenancy support.
  """

  import Ecto.Query, warn: false
  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.IRCase

  @doc """
  Returns list of IR cases for a tenant.

  ## Options
    * `:status` - Filter by status (draft, active, deprecated, archived)
    * `:created_by` - Filter by creator user ID
    * `:preload` - List of associations to preload

  ## Examples

      iex> list_cases("tenant-uuid")
      [%IRCase{}, ...]

      iex> list_cases("tenant-uuid", status: "active")
      [%IRCase{status: "active"}, ...]
  """
  @spec list_cases(Ecto.UUID.t(), keyword()) :: [IRCase.t()]
  def list_cases(tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> apply_filters(opts)
    |> apply_preloads(Map.get(opts, :preload))
    |> limit(^Keyword.get(opts, :limit, 1000))
    |> Repo.all()
  end

  @doc """
  Gets a single IR case by ID.

  Raises `Ecto.NoResultsError` if the IR case does not exist.

  ## Examples

      iex> get_case!("case-uuid", "tenant-uuid")
      %IRCase{}

      iex> get_case!("invalid-uuid", "tenant-uuid")
      ** (Ecto.NoResultsError)
  """
  @spec get_case!(Ecto.UUID.t(), Ecto.UUID.t(), keyword()) :: IRCase.t()
  def get_case!(id, tenant_id, opts \\ []) do
    tenant_id
    |> base_query()
    |> where([c], c.id == ^id)
    |> apply_preloads(Map.get(opts, :preload))
    |> Repo.one!()
  end

  @doc """
  Gets an IR case by case_id (user-defined identifier).

  Returns `{:ok, case}` or `{:error, :not_found}`.

  ## Examples

      iex> get_case_by_case_id("my-workflow", "tenant-uuid")
      {:ok, %IRCase{}}

      iex> get_case_by_case_id("invalid", "tenant-uuid")
      {:error, :not_found}
  """
  @spec get_case_by_case_id(String.t(), Ecto.UUID.t(), keyword()) ::
          {:ok, IRCase.t()} | {:error, :not_found}
  def get_case_by_case_id(case_id, tenant_id, opts \\ []) do
    case tenant_id
         |> base_query()
         |> where([c], c.case_id == ^case_id)
         |> apply_preloads(Map.get(opts, :preload))
         |> Repo.one() do
      nil -> {:error, :not_found}
      ir_case -> {:ok, ir_case}
    end
  end

  @doc """
  Creates an IR case.

  ## Examples

      iex> create_case(%{case_id: "workflow-1", nodes: [], edges: [], outputs: []})
      {:ok, %IRCase{}}

      iex> create_case(%{case_id: nil})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_case(map()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def create_case(attrs) do
    %IRCase{}
    |> IRCase.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an IR case.

  ## Examples

      iex> update_case(ir_case, %{description: "Updated"})
      {:ok, %IRCase{}}

      iex> update_case(ir_case, %{status: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_case(IRCase.t(), map()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def update_case(%IRCase{} = ir_case, attrs) do
    ir_case
    |> IRCase.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes an IR case.

  ## Examples

      iex> delete_case(ir_case)
      {:ok, %IRCase{}}

      iex> delete_case(ir_case)
      {:error, %Ecto.Changeset{}}
  """
  @spec delete_case(IRCase.t()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def delete_case(%IRCase{} = ir_case) do
    Repo.delete(ir_case)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking IR case changes.

  ## Examples

      iex> change_case(ir_case)
      %Ecto.Changeset{data: %IRCase{}}
  """
  @spec change_case(IRCase.t(), map()) :: Ecto.Changeset.t()
  def change_case(%IRCase{} = ir_case, attrs \\ %{}) do
    IRCase.changeset(ir_case, attrs)
  end

  # LiveView-optimized queries

  @doc """
  Lists cases with pagination and preloading optimized for LiveView index.

  Returns a map with cases, pagination metadata, and total count.

  ## Options
    * `:page` - Page number (default: 1)
    * `:per_page` - Items per page (default: 20)
    * `:search` - Search term for description
    * `:status` - Filter by status
    * `:created_by` - Filter by creator

  ## Examples

      iex> list_cases_paginated("tenant-uuid", page: 1, per_page: 20)
      %{
        cases: [%IRCase{}, ...],
        total: 100,
        page: 1,
        per_page: 20,
        total_pages: 5
      }
  """
  @spec list_cases_paginated(Ecto.UUID.t(), keyword()) :: map()
  def list_cases_paginated(tenant_id, opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 20)

    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id,
        order_by: [desc: c.updated_at],
        limit: ^per_page,
        offset: ^((page - 1) * per_page),
        preload: [:created_by_user, pvm_programs: :executions]

    # Apply filters
    query = apply_search_filter(query, Keyword.get(opts, :search))
    query = apply_status_filter(query, Keyword.get(opts, :status))

    cases = Repo.all(query)
    total = count_cases(tenant_id, opts)

    %{
      cases: cases,
      total: total,
      page: page,
      per_page: per_page,
      total_pages: ceil(total / per_page)
    }
  end

  @doc """
  Gets case with full preloading for detail view.

  Includes all associations needed for the show page.

  ## Examples

      iex> get_case_detailed("tenant-uuid", "case-id")
      %IRCase{
        pvm_programs: [%PVMProgram{executions: [...]}],
        workflow_versions: [...]
      }
  """
  @spec get_case_detailed(Ecto.UUID.t(), String.t()) :: IRCase.t() | nil
  def get_case_detailed(tenant_id, case_id) do
    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id and c.case_id == ^case_id,
        preload: [
          :created_by_user,
          :workflow_versions,
          pvm_programs: [executions: [:started_by_user]]
        ]

    Repo.one(query)
  end

  @doc """
  Searches cases by description or metadata.

  Returns up to 50 matching cases ordered by relevance.

  ## Examples

      iex> search_cases("tenant-uuid", "workflow")
      [%IRCase{}, ...]
  """
  @spec search_cases(Ecto.UUID.t(), String.t()) :: [IRCase.t()]
  def search_cases(tenant_id, search_term) do
    search_pattern = "%#{search_term}%"

    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id,
        where:
          ilike(c.description, ^search_pattern) or
            ilike(c.case_id, ^search_pattern) or
            fragment("?::text ILIKE ?", c.metadata, ^search_pattern),
        order_by: [desc: c.updated_at],
        limit: 50

    Repo.all(query)
  end

  @doc """
  Gets case statistics for dashboard.

  Returns aggregated statistics including counts by status and recent activity.

  ## Examples

      iex> get_statistics("tenant-uuid")
      %{
        total: 100,
        by_status: %{"active" => 75, "draft" => 20, "archived" => 5},
        recent_count: 15
      }
  """
  @spec get_statistics(Ecto.UUID.t()) :: map()
  def get_statistics(tenant_id) do
    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id,
        group_by: c.status,
        select: {c.status, count(c.id)}

    stats = Repo.all(from q in query, limit: 100) |> Enum.into(%{})

    %{
      total: Enum.sum(Map.values(stats)),
      by_status: stats,
      recent_count: count_recent(tenant_id, days: 7)
    }
  end

  # Private functions

  @spec base_query(Ecto.UUID.t()) :: Ecto.Query.t()
  defp base_query(tenant_id) do
    from c in IRCase,
      where: c.tenant_id == ^tenant_id,
      order_by: [desc: c.inserted_at]
  end

  @spec apply_filters(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:status, status}, q -> where(q, [c], c.status == ^status)
      {:created_by, user_id}, q -> where(q, [c], c.created_by == ^user_id)
      _other, q -> q
    end)
  end

  @spec apply_preloads(Ecto.Query.t(), nil | [atom()]) :: Ecto.Query.t()
  defp apply_preloads(query, nil), do: query

  defp apply_preloads(query, preloads) when is_list(preloads) do
    preload(query, ^preloads)
  end

  @spec apply_search_filter(Ecto.Query.t(), nil | String.t()) :: Ecto.Query.t()
  defp apply_search_filter(query, nil), do: query

  defp apply_search_filter(query, term) do
    pattern = "%#{term}%"
    where(query, [c], ilike(c.description, ^pattern) or ilike(c.case_id, ^pattern))
  end

  @spec apply_status_filter(Ecto.Query.t(), nil | String.t()) :: Ecto.Query.t()
  defp apply_status_filter(query, nil), do: query
  defp apply_status_filter(query, status), do: where(query, [c], c.status == ^status)

  @spec count_cases(Ecto.UUID.t(), keyword()) :: integer()
  defp count_cases(tenant_id, opts) do
    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id,
        select: count(c.id)

    query = apply_search_filter(query, Keyword.get(opts, :search))
    query = apply_status_filter(query, Keyword.get(opts, :status))

    Repo.one(query) || 0
  end

  @spec count_recent(Ecto.UUID.t(), keyword()) :: integer()
  defp count_recent(tenant_id, days: days) do
    cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days * 86_400, :second)

    query =
      from c in IRCase,
        where: c.tenant_id == ^tenant_id and c.inserted_at >= ^cutoff,
        select: count(c.id)

    Repo.one(query) || 0
  end
end
