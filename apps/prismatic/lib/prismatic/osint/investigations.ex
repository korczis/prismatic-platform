defmodule Prismatic.OSINT.Investigations do
  @moduledoc """
  Context for managing OSINT investigations.

  Provides functions for creating, updating, and querying OSINT investigations
  with preloaded associations and comprehensive error handling.
  """

  import Ecto.Query
  alias Prismatic.OSINT.Investigation
  alias Prismatic.Repo

  @doc """
  Create a new OSINT investigation.

  Accepts investigation parameters and creates a new investigation record.
  The investigation_id is required and must be unique.

  ## Parameters

    - `attrs` - Map of investigation attributes including:
      - `:investigation_id` (required) - Unique investigation identifier
      - `:target_name` (required) - Name of investigation target
      - `:investigation_type` (required) - Type: "czech_legal", "corporate", "financial", "comprehensive"
      - `:target_location` - Location of target
      - `:status` - Status: "pending", "running", "completed", "failed", "cancelled" (default: "pending")
      - `:started_at` - When investigation started
      - `:metadata` - Additional metadata as map

  ## Returns

    - `{:ok, investigation}` - Successfully created investigation
    - `{:error, changeset}` - Validation errors or database constraints violated

  ## Examples

      iex> create_investigation(%{
      ...>   investigation_id: "inv-123",
      ...>   target_name: "ACME Corp",
      ...>   investigation_type: "czech_legal",
      ...>   started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> })
      {:ok, %Investigation{investigation_id: "inv-123"}}

      iex> create_investigation(%{target_name: "Missing ID"})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_investigation(map()) :: {:ok, Investigation.t()} | {:error, Ecto.Changeset.t()}
  def create_investigation(attrs) do
    %Investigation{}
    |> Investigation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Update an existing OSINT investigation.

  Updates investigation fields including status, completion time, and error messages.
  Uses the appropriate changeset based on the fields being updated.

  ## Parameters

    - `investigation` - Investigation struct to update
    - `attrs` - Map of attributes to update:
      - `:status` - New status: "pending", "running", "completed", "failed", "cancelled"
      - `:completed_at` - Completion timestamp
      - `:error_message` - Error message for failed investigations
      - `:metadata` - Updated metadata

  ## Returns

    - `{:ok, investigation}` - Successfully updated investigation
    - `{:error, changeset}` - Validation errors

  ## Examples

      iex> update_investigation(investigation, %{
      ...>   status: "completed",
      ...>   completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> })
      {:ok, %Investigation{status: "completed"}}

      iex> update_investigation(investigation, %{
      ...>   status: "failed",
      ...>   error_message: "Network timeout",
      ...>   completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> })
      {:ok, %Investigation{status: "failed"}}

      iex> update_investigation(investigation, %{status: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_investigation(Investigation.t(), map()) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t()}
  @spec update_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation(%Investigation{} = investigation, attrs) do
    investigation
    |> Investigation.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Get investigation by ID with all results preloaded.

  ## Examples

      iex> get_investigation_with_results("inv-123")
      {:ok, %Investigation{enforcement_proceedings: [...], court_cases: [...]}}

      iex> get_investigation_with_results("nonexistent")
      {:error, :not_found}
  """
  @spec get_investigation_with_results(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_with_results(investigation_id) do
    case Repo.get(Investigation, investigation_id) do
      nil ->
        {:error, :not_found}

      investigation ->
        # Legacy schema - no associations to preload yet
        {:ok, investigation}
    end
  end

  @doc """
  Get recent investigations for an entity.

  ## Examples

      iex> get_recent_investigations("12345678", 10)
      [%Investigation{}, ...]
  """
  @spec get_recent_investigations(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_recent_investigations(entity_id, limit \\ 10) do
    Investigation
    |> where([i], fragment("? ->> 'entity_id' = ?", i.metadata, ^entity_id))
    |> order_by([i], desc: i.inserted_at)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Check if entity has investigation in progress.

  ## Examples

      iex> investigation_in_progress?("12345678")
      {:ok, "existing-investigation-id"}

      iex> investigation_in_progress?("12345678")
      {:error, :none}
  """
  def investigation_in_progress?(entity_id) do
    query =
      from i in Investigation,
        where: fragment("? ->> 'entity_id' = ?", i.metadata, ^entity_id),
        where: i.status == "running",
        select: i.investigation_id

    case Repo.one(query) do
      nil -> {:error, :none}
      id -> {:ok, id}
    end
  end

  @doc """
  Get investigation by ID.

  ## Parameters

    - `id` - Investigation UUID

  ## Returns

    - `{:ok, investigation}` - Investigation found
    - `{:error, :not_found}` - Investigation not found

  ## Examples

      iex> get_investigation("550e8400-e29b-41d4-a716-446655440000")
      {:ok, %Investigation{}}

      iex> get_investigation("invalid-id")
      {:error, :not_found}
  """
  @spec get_investigation(String.t()) :: {:ok, Investigation.t()} | {:error, :not_found}
  def get_investigation(id) do
    case Repo.get(Investigation, id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Get investigation by investigation_id field.

  ## Parameters

    - `investigation_id` - Investigation identifier (e.g., "INV-abc123")

  ## Returns

    - `{:ok, investigation}` - Investigation found
    - `{:error, :not_found}` - Investigation not found
  """
  @spec get_investigation_by_investigation_id(String.t()) ::
          {:ok, Investigation.t()} | {:error, :not_found}
  @spec get_investigation_by_investigation_id(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_by_investigation_id(investigation_id) do
    case Repo.get_by(Investigation, investigation_id: investigation_id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  List investigations with optional filters.

  ## Parameters

    - `opts` - Keyword list of options:
      - `:limit` - Maximum number of results (default: 10)
      - `:order_by` - Sort order (default: [desc: :inserted_at])
      - `:status` - Filter by status
      - `:target_type` - Filter by target type

  ## Returns

    - `{:ok, investigations}` - List of investigations
    - `{:error, reason}` - Error occurred

  ## Examples

      iex> list_investigations(limit: 5, status: "completed")
      {:ok, [%Investigation{}, ...]}
  """
  @spec list_investigations(keyword()) :: {:ok, [Investigation.t()]} | {:error, term()}
  def list_investigations(opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    order_by = Keyword.get(opts, :order_by, desc: :inserted_at)
    status = Keyword.get(opts, :status)
    target_type = Keyword.get(opts, :target_type)

    query =
      Investigation
      |> limit(^limit)
      |> order_by(^order_by)

    query =
      if status do
        where(query, [i], i.status == ^status)
      else
        query
      end

    query =
      if target_type do
        where(query, [i], i.target_type == ^target_type)
      else
        query
      end

    {:ok, Repo.all(query)}
  rescue
    e -> {:error, e}
  end
end
