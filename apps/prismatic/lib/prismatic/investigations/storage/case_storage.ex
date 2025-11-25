defmodule Prismatic.Investigations.Storage.CaseStorage do
  @moduledoc """
  Storage operations for investigation Cases.

  Provides unified interface for Case CRUD operations across multiple storage
  backends (PostgreSQL for persistence, Meilisearch for search).
  """

  alias Prismatic.{Repo, Investigations.Case}
  alias PrismaticStorage

  @type case_id :: Ecto.UUID.t()
  @type identifier_type :: Case.identifier_type()

  @doc """
  Create new case.

  ## Examples

      iex> CaseStorage.create(%{
      ...>   identifier: "test@example.com",
      ...>   identifier_type: :email,
      ...>   title: "Email Investigation"
      ...> })
      {:ok, %Case{}}

      iex> CaseStorage.create(%{invalid: "data"})
      {:error, %Ecto.Changeset{}}
  """
  @spec create(map()) :: {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    result =
      %Case{}
      |> Case.changeset(attrs)
      |> Repo.insert()

    case result do
      {:ok, case} ->
        # Index in Meilisearch for full-text search (uses defensive stub if not configured)
        # TODO(PLAT-13009): Implement PrismaticMeilisearch.Indexer.index_document/2 [priority:medium]
        # _case_doc = %{
        #   id: case.id,
        #   identifier: case.identifier,
        #   identifier_type: to_string(case.identifier_type),
        #   status: to_string(case.status),
        #   priority: to_string(case.priority),
        #   tags: case.tags || [],
        #   metadata: case.metadata || %{},
        #   inserted_at: DateTime.to_iso8601(case.inserted_at)
        # }
        #
        # Safe call - stub returns :ok if adapter not configured
        # _search_result =
        #   PrismaticMeilisearch.Indexer.index_document("investigation_cases", _case_doc)

        {:ok, case}

      error ->
        error
    end
  end

  @doc """
  Get case by ID.

  ## Examples

      iex> CaseStorage.get("uuid")
      {:ok, %Case{}}

      iex> CaseStorage.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(case_id()) :: {:ok, Case.t()} | {:error, :not_found}
  def get(id) do
    case Repo.get(Case, id) do
      nil -> {:error, :not_found}
      case -> {:ok, case}
    end
  end

  @doc """
  Find case by identifier and type.

  ## Examples

      iex> CaseStorage.find_by_identifier("test@example.com", :email)
      {:ok, %Case{}}

      iex> CaseStorage.find_by_identifier("nonexistent", :email)
      {:error, :not_found}
  """
  @spec find_by_identifier(String.t(), identifier_type()) ::
          {:ok, Case.t()} | {:error, :not_found}
  @spec find_by_identifier(term(), term()) :: term() | nil
  def find_by_identifier(identifier, identifier_type) do
    case Repo.get_by(Case, identifier: identifier, identifier_type: identifier_type) do
      nil -> {:error, :not_found}
      case -> {:ok, case}
    end
  end

  @doc """
  Update case.

  ## Examples

      iex> CaseStorage.update(case, %{status: :running})
      {:ok, %Case{}}

      iex> CaseStorage.update(case, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update(Case.t(), map()) :: {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  def update(case, attrs) do
    result =
      case
      |> Case.changeset(attrs)
      |> Repo.update()

    case result do
      {:ok, updated_case} ->
        # Update search index
        :ok =
          PrismaticStorage.put(:search_index, updated_case.id, %{
            id: updated_case.id,
            identifier: updated_case.identifier,
            identifier_type: to_string(updated_case.identifier_type),
            title: updated_case.title,
            status: to_string(updated_case.status),
            updated_at: updated_case.updated_at
          })

        {:ok, updated_case}

      error ->
        error
    end
  end

  @doc """
  List cases with pagination.

  ## Examples

      iex> CaseStorage.list(limit: 10, offset: 0)
      [%Case{}, ...]

      iex> CaseStorage.list(status: :completed, limit: 5)
      [%Case{}, ...]
  """
  @spec list(keyword()) :: [Case.t()]
  def list(opts \\ []) do
    import Ecto.Query

    query = from(c in Case, order_by: [desc: c.inserted_at])

    query =
      if status = Keyword.get(opts, :status) do
        where(query, [c], c.status == ^status)
      else
        query
      end

    query =
      if limit = Keyword.get(opts, :limit) do
        limit(query, ^limit)
      else
        query
      end

    query =
      if offset = Keyword.get(opts, :offset) do
        offset(query, ^offset)
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Search cases by text query.

  ## Examples

      iex> CaseStorage.search("email investigation")
      [%Case{}, ...]

      iex> CaseStorage.search("nonexistent")
      []
  """
  @spec search(String.t(), keyword()) :: [Case.t()]
  def search(query, opts \\ []) do
    # Search via Meilisearch, then fetch from PostgreSQL
    case PrismaticStorage.query(:search_index, %{q: query, limit: Keyword.get(opts, :limit, 20)}) do
      {:ok, results} ->
        ids = Enum.map(results, & &1["id"])

        if ids == [] do
          []
        else
          import Ecto.Query
          from(c in Case, where: c.id in ^ids) |> Repo.all()
        end

      {:error, _} ->
        []
    end
  end

  @doc """
  Delete case.

  ## Examples

      iex> CaseStorage.delete(case)
      {:ok, %Case{}}

      iex> CaseStorage.delete(invalid_case)
      {:error, %Ecto.Changeset{}}
  """
  @spec delete(Case.t()) :: {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  def delete(case) do
    result = Repo.delete(case)

    case result do
      {:ok, deleted_case} ->
        # Remove from search index
        :ok = PrismaticStorage.delete(:search_index, deleted_case.id)
        {:ok, deleted_case}

      error ->
        error
    end
  end
end
