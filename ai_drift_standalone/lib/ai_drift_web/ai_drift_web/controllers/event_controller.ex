defmodule AiDriftWeb.EventController do
  @moduledoc """
  Event ingestion and management API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{EventApi, Common}

  tags(["Events"])

  operation(:create,
    summary: "Ingest events",
    request_body: {"Event request", "application/json", EventApi.EventRequest},
    responses: [
      ok: {"Event response", "application/json", EventApi.EventResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  POST /api/v1/events
  Ingest one or more AI decision events
  """
  def create(conn, %{"events" => events}) do
    alias AiDrift.Ingestion.{BatchProcessor, RateLimiter}

    # Extract tenant_id and user_id from the connection
    tenant_id = get_tenant_id(conn)
    user_id = get_user_id(conn)

    # Check rate limits first
    rate_limit_opts = if user_id, do: [user_id: user_id], else: []

    case RateLimiter.check_rate(tenant_id, rate_limit_opts) do
      {:ok, :allowed} ->
        # Prepare events with tenant_id and timestamps
        prepared_events = prepare_events(events, tenant_id)

        # Process events through the new BatchProcessor with detailed results
        case BatchProcessor.process_batch_with_details(prepared_events) do
          {:ok, %{processed: processed, failed: failed, errors: errors, event_ids: event_ids}} ->
            json(conn, %{
              success: true,
              processed: processed,
              failed: failed,
              event_ids: event_ids,
              errors: errors
            })

          {:error, {:all_failed, errors}} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              success: false,
              processed: 0,
              failed: length(events),
              event_ids: [],
              errors: errors
            })

          {:error, {:batch_too_large, max: max, actual: actual}} ->
            conn
            |> put_status(:payload_too_large)
            |> json(%{
              success: false,
              processed: 0,
              failed: actual,
              event_ids: [],
              errors: [
                %{
                  code: "batch_too_large",
                  message: "Batch size #{actual} exceeds maximum allowed size of #{max}"
                }
              ]
            })

          {:error, reason} ->
            conn
            |> put_status(:internal_server_error)
            |> json(%{
              success: false,
              processed: 0,
              failed: length(events),
              event_ids: [],
              errors: [
                %{
                  code: "processing_error",
                  message: format_error(reason)
                }
              ]
            })
        end

      {:error, {:rate_limited, retry_after: retry_after}} ->
        conn
        |> put_status(:too_many_requests)
        |> put_resp_header("retry-after", to_string(retry_after))
        |> json(%{
          success: false,
          processed: 0,
          failed: length(events),
          event_ids: [],
          errors: [
            %{
              code: "rate_limited",
              message: "Rate limit exceeded. Please retry after #{retry_after} seconds."
            }
          ]
        })
    end
  end

  operation(:index,
    summary: "List events",
    parameters: [
      page: [in: :query, type: :integer, description: "Page number"],
      per_page: [in: :query, type: :integer, description: "Items per page"],
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      event_type: [in: :query, type: :string, description: "Filter by event type"]
    ],
    responses: [
      ok: {"Event list", "application/json", EventApi.EventList},
      unauthorized: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/events
  List events with pagination and filtering
  """
  def index(conn, params) do
    alias AiDrift.Repo
    alias AiDrift.Core.Event
    import Ecto.Query

    # Extract pagination parameters
    page = Map.get(params, "page", "1") |> String.to_integer() |> max(1)
    per_page = Map.get(params, "per_page", "50") |> String.to_integer() |> min(100)
    offset = (page - 1) * per_page

    # Extract filtering parameters
    system_id = Map.get(params, "system_id")
    event_type = Map.get(params, "event_type")
    tenant_id = get_tenant_id(conn)

    # Build query
    query = from(e in Event, where: e.tenant_id == ^tenant_id)

    query =
      if system_id do
        from(e in query, where: e.system_id == ^system_id)
      else
        query
      end

    query =
      if event_type do
        from(e in query, where: e.event_type == ^event_type)
      else
        query
      end

    # Get total count for pagination
    total_count = Repo.aggregate(query, :count, :id)
    total_pages = ceil(total_count / per_page)

    # Apply pagination and ordering
    query =
      from(e in query,
        order_by: [desc: e.timestamp],
        limit: ^per_page,
        offset: ^offset
      )

    # Execute query
    events = Repo.all(query)

    # Format events for response
    formatted_events =
      Enum.map(events, fn event ->
        %{
          id: event.id,
          event_type: event.event_type,
          system_id: event.system_id,
          timestamp: event.timestamp,
          confidence: event.confidence,
          payload: event.payload,
          features: event.features,
          metadata: event.metadata
        }
      end)

    json(conn, %{
      events: formatted_events,
      meta: %{
        total: total_count,
        page: page,
        per_page: per_page,
        total_pages: total_pages
      }
    })
  rescue
    e ->
      conn
      |> put_status(:internal_server_error)
      |> json(%{
        error: %{
          code: "query_error",
          message: "Failed to retrieve events: #{Exception.message(e)}"
        }
      })
  end

  operation(:show,
    summary: "Get event details",
    parameters: [
      id: [in: :path, type: :string, description: "Event ID"]
    ],
    responses: [
      ok: {"Event", "application/json", EventApi.Event},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/events/:id
  Get specific event details
  """
  def show(conn, %{"id" => id}) do
    alias AiDrift.Repo
    alias AiDrift.Core.Event

    tenant_id = get_tenant_id(conn)

    # Find event by id and tenant_id
    case Repo.get_by(Event, id: id, tenant_id: tenant_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: %{
            code: "not_found",
            message: "Event not found"
          }
        })

      event ->
        json(conn, %{
          id: event.id,
          event_type: event.event_type,
          system_id: event.system_id,
          tenant_id: event.tenant_id,
          timestamp: event.timestamp,
          confidence: event.confidence,
          payload: event.payload,
          features: event.features,
          metadata: event.metadata,
          outcome: event.outcome,
          baseline_version: event.baseline_version,
          inserted_at: event.inserted_at
        })
    end
  rescue
    e ->
      conn
      |> put_status(:internal_server_error)
      |> json(%{
        error: %{
          code: "query_error",
          message: "Failed to retrieve event: #{Exception.message(e)}"
        }
      })
  end

  # Private helper functions

  defp get_tenant_id(conn) do
    # Extract tenant_id from authentication headers or assigns
    # For now, use a default tenant_id for development
    conn
    |> get_req_header("x-tenant-id")
    |> case do
      [tenant_id | _] -> tenant_id
      [] -> conn.assigns[:tenant_id] || "default-tenant"
    end
  end

  defp get_user_id(conn) do
    # Extract user_id from authentication context
    # Returns nil if no authenticated user
    case conn.assigns do
      %{current_user: user_id} when not is_nil(user_id) ->
        user_id
      _ ->
        # Check for user ID in headers (for API key auth with user context)
        conn
        |> get_req_header("x-user-id")
        |> case do
          [user_id | _] -> user_id
          [] -> nil
        end
    end
  end

  defp prepare_events(events, tenant_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.map(events, fn event ->
      event
      |> Map.put("tenant_id", tenant_id)
      |> Map.put_new("timestamp", now)
      |> Map.update("timestamp", now, &ensure_datetime/1)
      |> atomize_keys()
    end)
  end

  defp ensure_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _} -> DateTime.truncate(datetime, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp ensure_datetime(%DateTime{} = datetime), do: DateTime.truncate(datetime, :second)
  defp ensure_datetime(_), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp atomize_keys(map) do
    # Pre-register the atoms we expect
    expected_atoms =
      ~w(event_type system_id tenant_id timestamp payload features metadata confidence outcome baseline_version)a

    Map.new(map, fn
      {key, value} when is_binary(key) ->
        atom_key = try_to_atom(key, expected_atoms)
        {atom_key, value}

      {key, value} ->
        {key, value}
    end)
  end

  defp try_to_atom(string, expected_atoms) do
    atom = String.to_existing_atom(string)

    if atom in expected_atoms do
      atom
    else
      string
    end
  rescue
    ArgumentError -> string
  end

  defp format_validation_errors(errors) do
    Enum.map(errors, fn
      {:error, changeset} ->
        %{
          code: "validation_error",
          message: format_changeset_errors(changeset)
        }

      error ->
        %{
          code: "validation_error",
          message: inspect(error)
        }
    end)
  end

  defp format_changeset_errors(%Ecto.Changeset{} = changeset) do
    errors =
      Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
        Enum.reduce(opts, msg, fn {key, value}, acc ->
          String.replace(acc, "%{#{key}}", to_string(value))
        end)
      end)

    errors
    |> Enum.map(fn {field, field_errors} ->
      "#{field}: #{Enum.join(field_errors, ", ")}"
    end)
    |> Enum.join("; ")
  end

  defp format_changeset_errors(_), do: "Validation failed"

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)
end
