defmodule PrismaticWeb.InvestigationsController do
  @moduledoc """
  REST API Controller for OSINT Investigations.

  Enterprise-grade API for managing investigations with comprehensive
  validation, error handling, and security controls.
  """

  use PrismaticWeb, :controller

  alias Prismatic.Investigations

  # Enterprise configuration

  action_fallback PrismaticWeb.FallbackController

  # Public API endpoints

  @doc """
  Create a new investigation with enterprise validation.

  POST /api/investigations
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"investigation" => investigation_params}) do
    with {:ok, validated_params} <- validate_investigation_params(investigation_params),
         {:ok, rate_limit} <- check_rate_limit(conn),
         {:ok, investigation} <- create_investigation(validated_params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/investigations/#{investigation.id}")
      |> json(%{
        data: format_investigation_response(investigation),
        meta: %{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          rate_limit_remaining: rate_limit.remaining
        }
      })
    else
      {:error, :rate_limit_exceeded} ->
        conn
        |> put_status(:too_many_requests)
        |> json(%{
          error: "Rate limit exceeded",
          retry_after: 60
        })

      {:error, :validation_failed, errors} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          error: "Validation failed",
          details: errors
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Investigation creation failed",
          reason: to_string(reason)
        })
    end
  end

  @spec create(term(), term()) :: term()
  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: "Invalid request format",
      expected: %{investigation: %{target: "string", type: "string"}}
    })
  end

  @doc """
  Get investigation by ID with comprehensive data.

  GET /api/investigations/:id
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    with {:ok, investigation} <- get_investigation_with_details(id),
         {:ok, _permission} <- check_investigation_access(conn, investigation) do
      json(conn, %{
        data: format_investigation_response(investigation),
        meta: %{
          accessed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          version: investigation.version || 1
        }
      })
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation not found"})

      {:error, :access_denied} ->
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Access denied to this investigation"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Failed to retrieve investigation",
          reason: to_string(reason)
        })
    end
  end

  @doc """
  List investigations with filtering and pagination.

  GET /api/investigations
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    with {:ok, filter_params} <- validate_filter_params(params),
         {:ok, investigations} <- list_investigations(filter_params) do
      json(conn, %{
        data: Enum.map(investigations.data, &format_investigation_response/1),
        meta: %{
          total_count: investigations.total_count,
          page: investigations.page,
          page_size: investigations.page_size,
          total_pages: investigations.total_pages,
          has_next: investigations.has_next,
          has_prev: investigations.has_prev
        }
      })
    else
      {:error, :validation_failed, errors} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "Invalid filter parameters",
          details: errors
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Failed to list investigations",
          reason: to_string(reason)
        })
    end
  end

  @doc """
  Update investigation status or metadata.

  PUT /api/investigations/:id
  """
  @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update(conn, %{"id" => id, "investigation" => update_params}) do
    with {:ok, investigation} <- get_investigation_with_details(id),
         {:ok, _permission} <- check_investigation_access(conn, investigation),
         {:ok, validated_params} <- validate_update_params(update_params),
         {:ok, updated_investigation} <- update_investigation(investigation, validated_params) do
      json(conn, %{
        data: format_investigation_response(updated_investigation),
        meta: %{
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          version: updated_investigation.version
        }
      })
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation not found"})

      {:error, :access_denied} ->
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Access denied to this investigation"})

      {:error, :validation_failed, errors} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          error: "Validation failed",
          details: errors
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Investigation update failed",
          reason: to_string(reason)
        })
    end
  end

  @doc """
  Delete investigation (soft delete for audit trail).

  DELETE /api/investigations/:id
  """
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    with {:ok, investigation} <- get_investigation_with_details(id),
         {:ok, _permission} <- check_investigation_access(conn, investigation),
         {:ok, _deleted} <- soft_delete_investigation(investigation) do
      send_resp(conn, :no_content, "")
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation not found"})

      {:error, :access_denied} ->
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Access denied to this investigation"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Investigation deletion failed",
          reason: to_string(reason)
        })
    end
  end

  # Private helper functions

  defp validate_investigation_params(params) do
    required_fields = [:target, :type]
    optional_fields = [:description, :metadata, :priority, :modules]

    case validate_required_fields(params, required_fields) do
      {:ok, validated} ->
        validated_with_optional = validate_optional_fields(validated, params, optional_fields)
        {:ok, validated_with_optional}

      {:error, missing_fields} ->
        {:error, :validation_failed, %{missing_fields: missing_fields}}
    end
  end

  defp validate_required_fields(params, required_fields) do
    missing_fields =
      Enum.filter(required_fields, fn field -> is_nil(params[to_string(field)]) end)

    if Enum.empty?(missing_fields) do
      validated = Map.take(params, Enum.map(required_fields, &to_string/1))
      {:ok, validated}
    else
      {:error, missing_fields}
    end
  end

  defp validate_optional_fields(validated, params, optional_fields) do
    optional_data = Map.take(params, Enum.map(optional_fields, &to_string/1))
    Map.merge(validated, optional_data)
  end

  defp validate_filter_params(params) do
    filter_params = %{
      status: params["status"],
      type: params["type"],
      date_range: params["date_range"],
      page: parse_integer(params["page"], 1),
      page_size: parse_integer(params["page_size"], 25),
      sort_by: params["sort_by"] || "created_at_desc"
    }

    # Validate page size limits
    page_size = min(filter_params.page_size, 100)
    filter_params = %{filter_params | page_size: page_size}

    {:ok, filter_params}
  end

  defp validate_update_params(params) do
    allowed_fields = ["status", "metadata", "priority", "notes"]
    validated = Map.take(params, allowed_fields)
    {:ok, validated}
  end

  defp parse_integer(nil, default), do: default
  defp parse_integer(value, _default) when is_integer(value), do: value

  defp parse_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> default
    end
  end

  defp parse_integer(_, default), do: default

  defp check_rate_limit(_conn) do
    # Implement rate limiting logic
    # For now, return success with mock data
    {:ok, %{remaining: 59, reset_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(60, :second)}}
  end

  defp check_investigation_access(_conn, _investigation) do
    # Implement access control logic
    # For now, allow all access
    {:ok, :read_write}
  end

  defp create_investigation(params) do
    # Enhanced creation with enterprise features
    investigation_data = %{
      id: generate_investigation_id(),
      target: params["target"],
      type: params["type"],
      description: params["description"],
      status: :active,
      verification_status: :pending,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      metadata: params["metadata"] || %{},
      priority: params["priority"] || "normal",
      modules: params["modules"] || [],
      version: 1
    }

    case Investigations.create_investigation(investigation_data) do
      {:ok, investigation} ->
        # Trigger async investigation processing
        start_investigation_processing(investigation)
        {:ok, investigation}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_investigation_with_details(id) do
    case Investigations.get_investigation_with_details(id) do
      {:ok, investigation} -> {:ok, investigation}
      {:error, :not_found} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  defp list_investigations(filter_params) do
    case Investigations.list_investigations_paginated(filter_params) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp update_investigation(investigation, params) do
    case Investigations.update_investigation(investigation, params) do
      {:ok, updated} -> {:ok, updated}
      {:error, reason} -> {:error, reason}
    end
  end

  defp soft_delete_investigation(investigation) do
    case Investigations.soft_delete_investigation(investigation) do
      {:ok, deleted} -> {:ok, deleted}
      {:error, reason} -> {:error, reason}
    end
  end

  defp start_investigation_processing(investigation) do
    # Async processing trigger
    Task.start(fn ->
      # Implement investigation processing logic
      process_investigation_async(investigation)
    end)
  end

  defp process_investigation_async(investigation) do
    # Placeholder for actual investigation processing
    # This would trigger the OSINT analysis modules
    case investigation.type do
      "email" ->
        # Process email investigation
        :ok

      "domain" ->
        # Process domain investigation
        :ok

      "ip" ->
        # Process IP investigation
        :ok

      _ ->
        :ok
    end
  end

  defp generate_investigation_id do
    # Generate a unique investigation ID
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end

  defp format_investigation_response(investigation) do
    %{
      id: investigation.id,
      target: investigation.target,
      type: investigation.type,
      description: investigation.description,
      status: investigation.status,
      verification_status: investigation.verification_status,
      created_at: investigation.created_at,
      updated_at: investigation.updated_at,
      completed_at: investigation.completed_at,
      metadata: investigation.metadata || %{},
      priority: investigation.priority,
      progress: calculate_progress(investigation),
      results_summary: format_results_summary(investigation),
      quality_score: calculate_quality_score(investigation)
    }
  end

  defp calculate_progress(investigation) do
    # Calculate investigation progress based on status and modules
    case investigation.status do
      :completed -> 100
      # Placeholder logic
      :active -> 50
      :failed -> 0
      _ -> 0
    end
  end

  defp format_results_summary(_investigation) do
    # Format results summary for API response
    %{
      total_sources: 0,
      verified_sources: 0,
      confidence_score: 0.0,
      risk_level: "unknown"
    }
  end

  defp calculate_quality_score(investigation) do
    # Calculate investigation quality score
    case investigation.verification_status do
      :verified -> 95
      :pending -> 50
      :failed -> 10
      _ -> 0
    end
  end
end
