defmodule PrismaticWeb.Contexts.Investigations do
  @moduledoc """
  Context for managing OSINT investigations with Ecto persistence.

  Provides CRUD operations and business logic for investigations,
  replacing the ETS-based storage with PostgreSQL persistence.
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Investigation

  require Logger

  ## Investigation CRUD Operations

  @doc """
  Returns the list of investigations with optional filtering and pagination.

  ## Options
  - `:limit` - Maximum number of investigations to return
  - `:offset` - Number of investigations to skip
  - `:status` - Filter by investigation status
  - `:type` - Filter by investigation type
  - `:created_by` - Filter by creator
  - `:date_range` - Filter by date range
  - `:include_deleted` - Include soft-deleted investigations (default: false)
  """
  @spec list_investigations(term()) :: list()
  def list_investigations(opts \\ []) do
    Investigation
    |> apply_filters(opts)
    |> apply_sorting(Keyword.get(opts, :sort_by, :inserted_at))
    |> apply_pagination(Keyword.get(opts, :limit), Keyword.get(opts, :offset))
    |> Repo.all()
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to list investigations: #{Exception.message(e)}")
      []
  end

  @doc """
  Gets a single investigation by ID.
  Returns nil if the investigation is not found.
  """
  @spec get_investigation(term()) :: term()
  def get_investigation(id) when is_binary(id) do
    Investigation
    |> where([i], i.id == ^id and is_nil(i.deleted_at))
    |> Repo.one()
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to get investigation #{id}: #{Exception.message(e)}")
      nil
  end

  @doc """
  Gets a single investigation by investigation_id (external UUID).
  Returns nil if the investigation is not found.
  """
  @spec get_investigation_by_investigation_id(term()) :: term()
  def get_investigation_by_investigation_id(investigation_id) when is_binary(investigation_id) do
    Investigation
    |> where([i], i.investigation_id == ^investigation_id and is_nil(i.deleted_at))
    |> Repo.one()
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to get investigation by investigation_id #{investigation_id}: #{Exception.message(e)}")
      nil
  end

  @doc """
  Gets a single investigation by analysis_id (for email investigations compatibility).
  Returns nil if the investigation is not found.
  """
  @spec get_investigation_by_analysis_id(term()) :: term()
  def get_investigation_by_analysis_id(analysis_id) when is_binary(analysis_id) do
    Investigation
    |> where([i], i.analysis_id == ^analysis_id and is_nil(i.deleted_at))
    |> Repo.one()
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to get investigation by analysis_id #{analysis_id}: #{Exception.message(e)}")
      nil
  end

  @doc """
  Gets a single investigation by ID.
  Raises an exception if the investigation is not found.
  """
  def get_investigation!(id) do
    case get_investigation(id) do
      nil -> raise "Investigation not found: #{id}"
      investigation -> investigation
    end
  end

  @doc """
  Creates a new investigation.

  ## Examples

      iex> create_investigation(%{target: "example@email.com", type: "email"})
      {:ok, %Investigation{}}

      iex> create_investigation(%{bad_field: "bad_value"})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_investigation(term()) :: {:ok, term()} | {:error, term()}
  def create_investigation(attrs \\ %{}) do
    attrs
    |> Investigation.create_changeset()
    |> Repo.insert()
    |> case do
      {:ok, investigation} ->
        Logger.info("Created investigation: #{investigation.investigation_id}")
        {:ok, investigation}

      {:error, changeset} ->
        Logger.error("Failed to create investigation: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Updates an investigation.

  ## Examples

      iex> update_investigation(investigation, %{status: "completed"})
      {:ok, %Investigation{}}

      iex> update_investigation(investigation, %{bad_field: "bad_value"})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_investigation(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation(%Investigation{} = investigation, attrs, updated_by \\ "system") do
    attrs_with_modifier = Map.put(attrs, "modified_by", updated_by)

    investigation
    |> Investigation.changeset(attrs_with_modifier)
    |> Repo.update()
    |> case do
      {:ok, updated_investigation} ->
        Logger.info("Updated investigation: #{updated_investigation.investigation_id}")
        {:ok, updated_investigation}

      {:error, changeset} ->
        Logger.error("Failed to update investigation: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Updates investigation progress and status.
  """
  def update_investigation_progress(investigation_id, progress, data \\ %{})

  @spec update_investigation_progress(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation_progress(investigation_id, progress, data) when is_binary(investigation_id) do
    case get_investigation_by_investigation_id(investigation_id) do
      nil -> {:error, :not_found}
      investigation -> update_investigation_progress(investigation, progress, data)
    end
  end

  @spec update_investigation_progress(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation_progress(%Investigation{} = investigation, progress, data) do
    investigation
    |> Investigation.update_progress_changeset(progress, data)
    |> Repo.update()
  end

  @doc """
  Starts an investigation by updating status and timestamps.
  """
  def start_investigation(investigation_id, started_by \\ "system")

  @spec start_investigation(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation(investigation_id, started_by) when is_binary(investigation_id) do
    case get_investigation_by_investigation_id(investigation_id) do
      nil -> {:error, :not_found}
      investigation -> start_investigation(investigation, started_by)
    end
  end

  @spec start_investigation(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation(%Investigation{} = investigation, started_by) do
    investigation
    |> Investigation.start_investigation_changeset(started_by)
    |> Repo.update()
  end

  @doc """
  Completes an investigation with final results.
  """
  def complete_investigation(investigation_id, final_data, completed_by \\ "system")

  @spec complete_investigation(term(), term(), term()) :: term()
  def complete_investigation(investigation_id, final_data, completed_by) when is_binary(investigation_id) do
    case get_investigation_by_investigation_id(investigation_id) do
      nil -> {:error, :not_found}
      investigation -> complete_investigation(investigation, final_data, completed_by)
    end
  end

  @spec complete_investigation(term(), term(), term()) :: term()
  def complete_investigation(%Investigation{} = investigation, final_data, completed_by) do
    investigation
    |> Investigation.complete_investigation_changeset(final_data, completed_by)
    |> Repo.update()
  end

  @doc """
  Marks an investigation as failed with error information.
  """
  def fail_investigation(investigation_id, error_reason, failed_by \\ "system")

  @spec fail_investigation(term(), term(), term()) :: term()
  def fail_investigation(investigation_id, error_reason, failed_by) when is_binary(investigation_id) do
    case get_investigation_by_investigation_id(investigation_id) do
      nil -> {:error, :not_found}
      investigation -> fail_investigation(investigation, error_reason, failed_by)
    end
  end

  @spec fail_investigation(term(), term(), term()) :: term()
  def fail_investigation(%Investigation{} = investigation, error_reason, failed_by) do
    investigation
    |> Investigation.fail_investigation_changeset(error_reason, failed_by)
    |> Repo.update()
  end

  @doc """
  Archives an investigation (soft delete).
  """
  @spec archive_investigation(term(), term()) :: term()
  def archive_investigation(%Investigation{} = investigation, archived_by \\ "system") do
    investigation
    |> Investigation.archive_changeset(archived_by)
    |> Repo.update()
  end

  @doc """
  Soft deletes an investigation.
  """
  @spec soft_delete_investigation(term(), term()) :: term()
  def soft_delete_investigation(%Investigation{} = investigation, deleted_by \\ "system") do
    investigation
    |> Investigation.soft_delete_changeset(deleted_by)
    |> Repo.update()
  end

  @doc """
  Permanently deletes an investigation (hard delete).
  Use with caution - this cannot be undone.
  """
  @spec delete_investigation(term()) :: :ok | {:error, term()}
  def delete_investigation(%Investigation{} = investigation) do
    Repo.delete(investigation)
  end

  ## Query and Search Operations

  @doc """
  Lists investigations with filtering and pagination.
  """
  @spec list_investigations_paginated(term()) :: {:ok, term()} | {:error, term()}
  def list_investigations_paginated(filter_params) do
    page = Map.get(filter_params, :page, 1)
    page_size = Map.get(filter_params, :page_size, 25)

    query =
      Investigation
      |> apply_investigation_filters(filter_params)
      |> apply_investigation_sorting(Map.get(filter_params, :sort_by, "created_at_desc"))

    # Get total count
    total_count = Repo.aggregate(query, :count, :id)

    # Apply pagination
    offset = (page - 1) * page_size

    investigations =
      query
      |> limit(^page_size)
      |> offset(^offset)
      |> Repo.all()

    total_pages = div(total_count + page_size - 1, page_size)

    {:ok,
     %{
       data: investigations,
       total_count: total_count,
       page: page,
       page_size: page_size,
       total_pages: total_pages,
       has_next: page < total_pages,
       has_prev: page > 1
     }}
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to list paginated investigations: #{Exception.message(e)}")
      {:error, "Database query failed: #{Exception.message(e)}"}
  end

  @doc """
  Gets investigation with comprehensive details.
  """
  @spec get_investigation_with_details(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_with_details(id) do
    case get_investigation(id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Gets investigation metrics for dashboard.
  """
  @spec get_investigation_metrics() :: {:ok, term()} | {:error, term()}
  def get_investigation_metrics do
    base_query = from(i in Investigation, where: is_nil(i.deleted_at))

    total = Repo.aggregate(base_query, :count, :id)
    active = Repo.aggregate(from(i in base_query, where: i.status == "active"), :count, :id)
    completed = Repo.aggregate(from(i in base_query, where: i.status == "completed"), :count, :id)
    failed = Repo.aggregate(from(i in base_query, where: i.status == "failed"), :count, :id)

    success_rate = if total > 0, do: completed / total * 100, else: 0.0

    {:ok,
     %{
       total: total,
       active: active,
       completed: completed,
       failed: failed,
       success_rate: Float.round(success_rate, 1)
     }}
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to get investigation metrics: #{Exception.message(e)}")

      {:ok,
       %{
         total: 0,
         active: 0,
         completed: 0,
         failed: 0,
         success_rate: 0.0
       }}
  end

  @doc """
  Searches investigations by target, description, or notes.
  """
  @spec search_investigations(term(), term()) :: term()
  def search_investigations(query_text, opts \\ []) do
    search_term = "%#{query_text}%"

    Investigation
    |> where([i], is_nil(i.deleted_at))
    |> where(
      [i],
      ilike(i.target, ^search_term) or
        ilike(i.description, ^search_term) or
        ilike(i.notes, ^search_term)
    )
    |> apply_filters(opts)
    |> apply_sorting(Keyword.get(opts, :sort_by, :inserted_at))
    |> apply_pagination(Keyword.get(opts, :limit), Keyword.get(opts, :offset))
    |> Repo.all()
  rescue
    e in [Postgrex.Error, DBConnection.ConnectionError] ->
      Logger.warning("Failed to search investigations: #{Exception.message(e)}")
      []
  end

  ## Email Investigation Compatibility Functions
  ## (For backward compatibility with existing email investigation code)

  @doc """
  Saves a completed email investigation with full metadata.
  Compatible with existing OsintEmailStorage interface.
  """
  @spec save_investigation(term(), term(), term()) :: term()
  def save_investigation(analysis_id, results, metadata \\ %{}) do
    investigation_attrs = %{
      "analysis_id" => analysis_id,
      # Use analysis_id as investigation_id for compatibility
      "investigation_id" => analysis_id,
      "type" => "email",
      "target" => Map.get(metadata, :target_email) || Map.get(metadata, "target_email"),
      "results" => results,
      "metadata" => metadata,
      "status" => "completed",
      "progress" => 100,
      "completed_at" => DateTime.truncate(DateTime.utc_now(), :second)
    }

    case create_investigation(investigation_attrs) do
      {:ok, _investigation} -> {:ok, analysis_id}
      {:error, changeset} -> {:error, "Storage failed: #{inspect(changeset.errors)}"}
    end
  end

  ## Private Helper Functions

  defp apply_filters(query, opts) do
    query
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_type(Keyword.get(opts, :type))
    |> filter_by_created_by(Keyword.get(opts, :created_by))
    |> filter_by_date_range(Keyword.get(opts, :date_range))
    |> maybe_include_deleted(Keyword.get(opts, :include_deleted, false))
  end

  defp filter_by_status(query, nil), do: query
  defp filter_by_status(query, status), do: where(query, [i], i.status == ^status)

  defp filter_by_type(query, nil), do: query
  defp filter_by_type(query, type), do: where(query, [i], i.type == ^type)

  defp filter_by_created_by(query, nil), do: query
  defp filter_by_created_by(query, created_by), do: where(query, [i], i.created_by == ^created_by)

  defp filter_by_date_range(query, nil), do: query

  defp filter_by_date_range(query, {start_date, end_date}) do
    where(query, [i], i.inserted_at >= ^start_date and i.inserted_at <= ^end_date)
  end

  defp maybe_include_deleted(query, true), do: query
  defp maybe_include_deleted(query, false), do: where(query, [i], is_nil(i.deleted_at))

  defp apply_sorting(query, :inserted_at), do: order_by(query, [i], desc: i.inserted_at)
  defp apply_sorting(query, :updated_at), do: order_by(query, [i], desc: i.updated_at)
  defp apply_sorting(query, :target), do: order_by(query, [i], asc: i.target)
  defp apply_sorting(query, :status), do: order_by(query, [i], asc: i.status)
  defp apply_sorting(query, _), do: order_by(query, [i], desc: i.inserted_at)

  defp apply_pagination(query, nil, nil), do: limit(query, 1000)
  defp apply_pagination(query, limit, nil), do: limit(query, ^(limit || 50))
  defp apply_pagination(query, nil, offset), do: offset(query, ^(offset || 0))

  defp apply_pagination(query, limit, offset) do
    query
    |> limit(^(limit || 50))
    |> offset(^(offset || 0))
  end

  # Investigation-specific filter functions (for compatibility with existing code)
  defp apply_investigation_filters(query, filter_params) do
    query
    |> filter_by_investigation_status(Map.get(filter_params, :status))
    |> filter_by_investigation_type(Map.get(filter_params, :type))
    |> filter_by_investigation_date_range(Map.get(filter_params, :date_range))
    |> where([i], is_nil(i.deleted_at))
  end

  defp filter_by_investigation_status(query, nil), do: query
  defp filter_by_investigation_status(query, "all"), do: query

  defp filter_by_investigation_status(query, status) when is_binary(status) do
    where(query, [i], i.status == ^status)
  end

  defp filter_by_investigation_type(query, nil), do: query
  defp filter_by_investigation_type(query, "all"), do: query

  defp filter_by_investigation_type(query, type) when is_binary(type) do
    where(query, [i], i.type == ^type)
  end

  defp filter_by_investigation_date_range(query, nil), do: query
  defp filter_by_investigation_date_range(query, "all"), do: query

  defp filter_by_investigation_date_range(query, "today") do
    today = DateTime.new!(Date.utc_today(), ~T[00:00:00], "Etc/UTC")
    where(query, [i], i.inserted_at >= ^today)
  end

  defp apply_investigation_sorting(query, "created_at_desc") do
    order_by(query, [i], desc: i.inserted_at)
  end

  defp apply_investigation_sorting(query, "created_at_asc") do
    order_by(query, [i], asc: i.inserted_at)
  end

  defp apply_investigation_sorting(query, "status") do
    order_by(query, [i], asc: i.status)
  end

  defp apply_investigation_sorting(query, _), do: order_by(query, [i], desc: i.inserted_at)
end
