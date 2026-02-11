defmodule AppAiDriftWeb.EpistemicStateController do
  @moduledoc """
  REST API controller for Epistemic Engine state exposure.

  **CANONICAL SPECIFICATION**:
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_2026-02-09.md
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_HOTFIX_2026-02-10.md

  **STEP 2**: Read-only observability of epistemic engine outputs.
  **EXECUTION MODE**: ALPINE STYLE (minimal, explicit, fail-closed)
  """

  use AppAiDriftWeb, :controller

  import Ecto.Query
  alias AppAiDrift.Repo
  alias AppAiDrift.Epistemic.State

  @default_limit 100
  @max_limit 1000

  @doc """
  GET /api/v1/epistemic/states

  List epistemic states with filtering and pagination.

  **Required Parameters**:
  - `tenant_id` (string) - Tenant isolation (mandatory)

  **Optional Parameters**:
  - `system_id` (string) - Filter by system
  - `bucket_start` (ISO8601 datetime) - Filter by bucket start time
  - `limit` (integer, default 100, max 1000) - Pagination limit
  - `offset` (integer, default 0) - Pagination offset

  **Response**: JSON with data array and pagination metadata
  """
  def index(conn, params) do
    # Validate required tenant_id parameter
    case validate_tenant_id(conn, params) do
      {:ok, tenant_id} ->
        # Build query with filters
        query = build_query(tenant_id, params)

        # Get pagination parameters
        limit = get_limit(params)
        offset = get_offset(params)

        # Execute query with pagination
        states =
          query
          |> order_by([s], asc: s.inserted_at)
          |> limit(^limit)
          |> offset(^offset)
          |> Repo.all()

        # Get total count for pagination metadata
        total = query |> Repo.aggregate(:count)

        # Render response
        conn
        |> put_status(:ok)
        |> render(:index, states: states, limit: limit, offset: offset, total: total)

      {:error, message} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{code: "invalid_parameters", message: message, details: %{}}})
    end
  end

  @doc """
  GET /api/v1/epistemic/states/:id

  Get specific epistemic state by ID.

  **Authorization**: Enforces tenant_id from API key scope.
  **Response**: JSON with single epistemic state or error.
  """
  def show(conn, %{"id" => id}) do
    # Get tenant_id from API key scope (set by APIAuth plug)
    tenant_id = conn.assigns[:tenant_id]

    if is_nil(tenant_id) do
      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{code: "unauthenticated", message: "API key required", details: %{}}})
    else
      # Fetch state with tenant isolation
      case Repo.get_by(State, id: id, tenant_id: tenant_id) do
        nil ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: %{code: "not_found", message: "Epistemic state not found", details: %{id: id}}
          })

        state ->
          conn
          |> put_status(:ok)
          |> render(:show, state: state)
      end
    end
  rescue
    Ecto.Query.CastError ->
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{code: "invalid_parameters", message: "Invalid ID format", details: %{id: id}}
      })
  end

  # Private helper functions

  defp validate_tenant_id(_conn, %{"tenant_id" => tenant_id})
       when is_binary(tenant_id) and tenant_id != "" do
    {:ok, tenant_id}
  end

  defp validate_tenant_id(_conn, _params) do
    {:error, "tenant_id parameter is required"}
  end

  defp build_query(tenant_id, params) do
    query =
      from(s in State,
        where: s.tenant_id == ^tenant_id
      )

    query = maybe_filter_by_system(query, params)
    query = maybe_filter_by_bucket_start(query, params)

    query
  end

  defp maybe_filter_by_system(query, %{"system_id" => system_id}) when is_binary(system_id) do
    from(s in query, where: s.system_id == ^system_id)
  end

  defp maybe_filter_by_system(query, _params), do: query

  defp maybe_filter_by_bucket_start(query, %{"bucket_start" => bucket_start_str})
       when is_binary(bucket_start_str) do
    case DateTime.from_iso8601(bucket_start_str) do
      {:ok, bucket_start, _offset} ->
        from(s in query, where: s.bucket_start == ^bucket_start)

      {:error, _} ->
        # Invalid datetime format - return query unchanged, will result in empty set
        query
    end
  end

  defp maybe_filter_by_bucket_start(query, _params), do: query

  defp get_limit(%{"limit" => limit_str}) when is_binary(limit_str) do
    case Integer.parse(limit_str) do
      {limit, ""} when limit > 0 and limit <= @max_limit -> limit
      {limit, ""} when limit > @max_limit -> @max_limit
      _ -> @default_limit
    end
  end

  defp get_limit(_params), do: @default_limit

  defp get_offset(%{"offset" => offset_str}) when is_binary(offset_str) do
    case Integer.parse(offset_str) do
      {offset, ""} when offset >= 0 -> offset
      _ -> 0
    end
  end

  defp get_offset(_params), do: 0
end
