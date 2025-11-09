defmodule Prismatic.Investigations do
  @moduledoc """
  Context module for managing OSINT investigations.

  Provides high-level API for creating, querying, and updating investigations
  with comprehensive CRUD operations and query capabilities.
  """

  import Ecto.Query, warn: false

  alias Prismatic.Repo
  alias Prismatic.Investigations.Investigation

  require Logger

  @type id :: binary() | String.t()
  @type opts :: Keyword.t()

  # Public API

  @doc """
  List all investigations with optional filtering and ordering.

  ## Options
    * `:status` - Filter by status (`:active`, `:completed`, `:failed`, `:archived`)
    * `:priority` - Filter by priority (`:low`, `:normal`, `:high`, `:critical`)
    * `:target_type` - Filter by target type
    * `:limit` - Maximum number of results (default: 100)
    * `:offset` - Offset for pagination
    * `:order_by` - Order by field (default: `[desc: :inserted_at]`)

  ## Examples

      iex> list_investigations()
      {:ok, [%Investigation{}, ...]}

      iex> list_investigations(status: :active, limit: 10)
      {:ok, [%Investigation{}, ...]}
  """
  @spec list_investigations(opts) ::
          {:ok, list(Investigation.t())} | {:error, term()}
  def list_investigations(opts \\ []) do
    try do
      query = from(i in Investigation)

      query = apply_filters(query, opts)
      query = apply_ordering(query, opts)
      query = apply_pagination(query, opts)

      investigations = Repo.all(query)
      {:ok, investigations}
    rescue
      e ->
        Logger.error("Failed to list investigations: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Get investigation by ID.

  ## Examples

      iex> get_investigation("abc123")
      {:ok, %Investigation{}}

      iex> get_investigation("nonexistent")
      {:error, :not_found}
  """
  @spec get_investigation(id) ::
          {:ok, Investigation.t()} | {:error, :not_found | term()}
  def get_investigation(id) when is_binary(id) do
    try do
      case Repo.get(Investigation, id) do
        nil -> {:error, :not_found}
        investigation -> {:ok, investigation}
      end
    rescue
      e ->
        Logger.error("Failed to get investigation #{id}: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Get investigation by ID with detailed preloads.

  This function can be extended to preload associations when they exist.

  ## Examples

      iex> get_investigation_with_details("abc123")
      {:ok, %Investigation{}}
  """
  @spec get_investigation_with_details(id) ::
          {:ok, Investigation.t()} | {:error, :not_found | term()}
  def get_investigation_with_details(id) when is_binary(id) do
    # For now, same as get_investigation
    # Can be extended to preload associations:
    # Repo.get(Investigation, id) |> Repo.preload([:template, :data_sources])
    get_investigation(id)
  end

  @doc """
  Create a new investigation.

  ## Parameters
    * `attrs` - Map with investigation attributes
      * `:title` - Investigation title (required)
      * `:target_type` - Target type enum (required)
      * `:target_value` - Target value string (required)
      * `:description` - Investigation description (optional)
      * `:status` - Investigation status (default: `:active`)
      * `:priority` - Investigation priority (default: `:normal`)
      * `:template` - Template configuration map (optional)
      * `:metadata` - Additional metadata map (optional)

  ## Examples

      iex> create_investigation(%{
      ...>   title: "Company Investigation",
      ...>   target_type: :organization,
      ...>   target_value: "Company XYZ"
      ...> })
      {:ok, %Investigation{}}

      iex> create_investigation(%{title: ""})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_investigation(map) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t() | term()}
  def create_investigation(attrs) when is_map(attrs) do
    try do
      %Investigation{}
      |> Investigation.changeset(attrs)
      |> Repo.insert()
    rescue
      e ->
        Logger.error("Failed to create investigation: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Update an investigation.

  ## Examples

      iex> update_investigation(investigation, %{status: :completed})
      {:ok, %Investigation{}}

      iex> update_investigation(investigation, %{title: ""})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_investigation(Investigation.t(), map) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t() | term()}
  def update_investigation(%Investigation{} = investigation, attrs) when is_map(attrs) do
    try do
      investigation
      |> Investigation.changeset(attrs)
      |> Repo.update()
    rescue
      e ->
        Logger.error("Failed to update investigation #{investigation.id}: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Delete an investigation (soft delete by setting status to :archived).

  ## Examples

      iex> soft_delete_investigation(investigation)
      {:ok, %Investigation{status: :archived}}
  """
  @spec soft_delete_investigation(Investigation.t()) ::
          {:ok, Investigation.t()} | {:error, Ecto.Changeset.t() | term()}
  def soft_delete_investigation(%Investigation{} = investigation) do
    update_investigation(investigation, %{
      status: :archived,
      completed_at: DateTime.utc_now()
    })
  end

  @doc """
  List investigations with pagination support.

  ## Options
    * `:page` - Page number (default: 1)
    * `:page_size` - Items per page (default: 25, max: 100)
    * `:status` - Filter by status
    * `:priority` - Filter by priority
    * `:sort_by` - Sort field and direction (e.g., "created_at_desc")

  ## Returns
    Paginated result with:
    * `data` - List of investigations
    * `total_count` - Total number of matching records
    * `page` - Current page number
    * `page_size` - Items per page
    * `total_pages` - Total number of pages
    * `has_next` - Boolean indicating if there's a next page
    * `has_prev` - Boolean indicating if there's a previous page

  ## Examples

      iex> list_investigations_paginated(%{page: 1, page_size: 10})
      {:ok, %{data: [...], total_count: 42, page: 1, ...}}
  """
  @spec list_investigations_paginated(map) ::
          {:ok, map} | {:error, term()}
  def list_investigations_paginated(params) when is_map(params) do
    try do
      page = max(Map.get(params, :page, 1), 1)
      page_size = min(Map.get(params, :page_size, 25), 100)
      offset = (page - 1) * page_size

      query = from(i in Investigation)

      # Apply filters
      query = apply_filters(query, Map.to_list(params))

      # Get total count
      total_count = Repo.aggregate(query, :count)

      # Apply ordering and pagination
      query = apply_ordering(query, Map.to_list(params))
      query = from q in query, limit: ^page_size, offset: ^offset

      investigations = Repo.all(query)

      total_pages = ceil(total_count / page_size)

      result = %{
        data: investigations,
        total_count: total_count,
        page: page,
        page_size: page_size,
        total_pages: total_pages,
        has_next: page < total_pages,
        has_prev: page > 1
      }

      {:ok, result}
    rescue
      e ->
        Logger.error("Failed to list paginated investigations: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Execute an investigation workflow for the given investigation.

  This function initiates the investigation process by:
  1. Updating the investigation status to 'running'
  2. Starting a background process to execute the workflow
  3. Executing investigation steps based on the investigation type
  4. Updating progress and status as the workflow progresses

  ## Parameters
    * `investigation` - The investigation struct to execute

  ## Returns
    * `{:ok, investigation}` - Investigation started successfully
    * `{:error, reason}` - Error occurred during workflow initiation

  ## Examples

      iex> execute_workflow(investigation)
      {:ok, %Investigation{status: :running}}
  """
  @spec execute_workflow(Investigation.t()) ::
          {:ok, Investigation.t()} | {:error, term()}
  def execute_workflow(%Investigation{} = investigation) do
    Logger.info("Starting investigation workflow for #{investigation.id}")

    try do
      # Update investigation status to running
      {:ok, running_investigation} =
        update_investigation(investigation, %{
          status: :running,
          started_at: DateTime.utc_now(),
          progress: 0
        })

      # Start workflow execution in background
      Task.start(fn ->
        execute_investigation_workflow(running_investigation)
      end)

      {:ok, running_investigation}
    rescue
      e ->
        Logger.error("Failed to start investigation workflow: #{inspect(e)}")
        {:error, :workflow_start_failed}
    end
  end

  # Private helper functions

  # Execute the actual investigation workflow steps
  defp execute_investigation_workflow(%Investigation{} = investigation) do
    try do
      Logger.info("Executing workflow steps for investigation #{investigation.id}")

      # Step 1: Data Collection (25% progress)
      update_investigation(investigation, %{progress: 25})
      # Simulate processing time
      :timer.sleep(2000)

      # Step 2: Analysis & Processing (50% progress)
      update_investigation(investigation, %{progress: 50})
      # Simulate processing time
      :timer.sleep(3000)

      # Step 3: Report Generation (75% progress)
      update_investigation(investigation, %{progress: 75})
      # Simulate processing time
      :timer.sleep(2000)

      # Step 4: Completion (100% progress)
      {:ok, _completed_investigation} =
        update_investigation(investigation, %{
          status: :completed,
          progress: 100,
          completed_at: DateTime.utc_now()
        })

      Logger.info("Investigation workflow completed for #{investigation.id}")
    rescue
      e ->
        Logger.error("Investigation workflow failed for #{investigation.id}: #{inspect(e)}")

        # Update investigation status to failed
        update_investigation(investigation, %{
          status: :failed,
          failed_at: DateTime.utc_now()
        })
    end
  end

  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:status, status}, query when is_atom(status) ->
        from q in query, where: q.status == ^status

      {:priority, priority}, query when is_atom(priority) ->
        from q in query, where: q.priority == ^priority

      {:target_type, target_type}, query when is_atom(target_type) ->
        from q in query, where: q.target_type == ^target_type

      {:type, type}, query when is_binary(type) ->
        # Alias for target_type as string
        target_type = String.to_existing_atom(type)
        from q in query, where: q.target_type == ^target_type

      {:date_range, date_range}, query when is_binary(date_range) ->
        # Parse date range format: "2024-01-01..2024-12-31"
        case String.split(date_range, "..") do
          [start_date, end_date] ->
            with {:ok, start_dt} <- Date.from_iso8601(start_date),
                 {:ok, end_dt} <- Date.from_iso8601(end_date) do
              from q in query,
                where:
                  fragment("DATE(?)", q.inserted_at) >= ^start_dt and
                    fragment("DATE(?)", q.inserted_at) <= ^end_dt
            else
              _ -> query
            end

          _ ->
            query
        end

      _other, query ->
        query
    end)
  end

  defp apply_ordering(query, opts) do
    case Keyword.get(opts, :order_by) do
      nil ->
        from q in query, order_by: [desc: q.inserted_at]

      order_by when is_list(order_by) ->
        from q in query, order_by: ^order_by

      "created_at_desc" ->
        from q in query, order_by: [desc: q.inserted_at]

      "created_at_asc" ->
        from q in query, order_by: [asc: q.inserted_at]

      "title_asc" ->
        from q in query, order_by: [asc: q.title]

      "title_desc" ->
        from q in query, order_by: [desc: q.title]

      "priority_desc" ->
        from q in query, order_by: [desc: q.priority, desc: q.inserted_at]

      _other ->
        from q in query, order_by: [desc: q.inserted_at]
    end
  end

  defp apply_pagination(query, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    query
    |> limit(^limit)
    |> offset(^offset)
  end
end
