defmodule AppAiDriftWeb.EventController do
  @moduledoc """
  Event ingestion and management API controller
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  require Logger

  alias AppAiDriftWeb.Schemas.{EventApi, Common}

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
  # Handle single event (as per OpenAPI spec)
  def create(conn, params) when not is_map_key(params, "events") do
    # Wrap single event in array
    create(conn, %{"events" => [params]})
  end

  def create(conn, %{"events" => events}) do
    start_time = System.monotonic_time(:millisecond)

    try do
      alias AppAiDrift.Ingestion.EventProcessor
      alias AppAiDrift.Auth.RBAC
      alias AppAiDrift.Audit.Logger, as: AuditLogger

      # Check authorization
      user_context = get_user_context(conn)
      RBAC.enforce_resource!(user_context, "events", :write)

      # Extract tenant_id from the connection (could be from auth headers)
      tenant_id = get_tenant_id(conn)

      # Log the API call with timing START
      Logger.info(
        "[POST /api/v1/events] START - event_count=#{length(events)} tenant_id=#{tenant_id}"
      )

      AuditLogger.log_api_call(%{
        user: user_context.user,
        tenant_id: tenant_id,
        action: "create_events",
        resource: "events",
        request_id: Logger.metadata()[:request_id],
        ip_address: get_client_ip(conn),
        user_agent: get_req_header(conn, "user-agent") |> List.first(),
        metadata: %{event_count: length(events)}
      })

      # Prepare events with tenant_id and timestamps
      prepared_events = prepare_events(events, tenant_id)

      # Log ingestion acceptance with clear tag
      Logger.info(
        "[AI_DRIFT][INGEST] accepted count=#{length(prepared_events)} tenant=#{tenant_id} system=#{inspect(Enum.map(prepared_events, & &1["system_id"]) |> Enum.uniq())}"
      )

      # Check for duplicate events (idempotency check)
      {duplicate_ids, new_events} = check_duplicates(prepared_events, tenant_id)

      if Enum.empty?(new_events) and not Enum.empty?(duplicate_ids) do
        # All events are duplicates - return success without processing
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        Logger.info(
          "[POST /api/v1/events] END (duplicates) - duration=#{duration_ms}ms event_count=#{length(events)} duplicates=#{length(duplicate_ids)}"
        )

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          processed: length(duplicate_ids),
          failed: 0,
          event_ids: duplicate_ids,
          errors: [],
          duplicates: length(duplicate_ids)
        })
      else
        # Process new events asynchronously via Task.Supervisor
        task_ref =
          Task.Supervisor.start_child(
            AppAiDrift.TaskSupervisor,
            fn ->
              case EventProcessor.process_batch(new_events) do
                {:ok, stored_events} ->
                  Logger.info(
                    "[POST /api/v1/events] BACKGROUND - processed=#{length(stored_events)} tenant_id=#{tenant_id}"
                  )

                  {:ok, stored_events}

                {:error, reason} ->
                  Logger.error(
                    "[POST /api/v1/events] BACKGROUND ERROR - reason=#{inspect(reason)} tenant_id=#{tenant_id}"
                  )

                  {:error, reason}
              end
            end,
            restart: :temporary
          )

        # Return immediately with 202 Accepted
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        Logger.info(
          "[POST /api/v1/events] END (accepted) - duration=#{duration_ms}ms event_count=#{length(new_events)} duplicates=#{length(duplicate_ids)} task=#{inspect(elem(task_ref, 1))}"
        )

        conn
        |> put_status(:accepted)
        |> json(%{
          success: true,
          accepted: length(new_events),
          duplicates: length(duplicate_ids),
          event_ids: duplicate_ids,
          message: "Events accepted for processing",
          processing_time_ms: duration_ms
        })
      end
    rescue
      e ->
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        Logger.error(
          "[POST /api/v1/events] EXCEPTION - duration=#{duration_ms}ms error=#{Exception.message(e)}"
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          success: false,
          processed: 0,
          failed: length(events),
          event_ids: [],
          errors: [
            %{
              code: "internal_error",
              message: Exception.message(e)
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
      tenant_id: [in: :query, type: :string, description: "Filter by tenant ID"],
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
    alias AppAiDrift.Repo
    alias AppAiDrift.Core.Event
    import Ecto.Query

    # Extract pagination parameters
    page = Map.get(params, "page", "1") |> safe_to_integer(1) |> max(1)
    per_page = Map.get(params, "per_page", "50") |> safe_to_integer(50) |> min(100)
    offset = (page - 1) * per_page

    # Extract filtering parameters
    system_id = Map.get(params, "system_id")
    event_type = Map.get(params, "event_type")
    # Check for tenant_id in query params first, then fall back to header/default
    tenant_id = Map.get(params, "tenant_id") || get_tenant_id(conn)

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
    alias AppAiDrift.Repo
    alias AppAiDrift.Core.Event

    tenant_id = get_tenant_id(conn)

    # Validate UUID format before querying
    case validate_uuid(id) do
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_uuid",
            message: "Invalid UUID format: #{reason}"
          }
        })

      {:ok, valid_id} ->
        # Find event by id and tenant_id
        case Repo.get_by(Event, id: valid_id, tenant_id: tenant_id) do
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

  defp get_user_context(conn) do
    # Build user context from conn.assigns (set by APIAuth plug)
    alias AppAiDrift.Auth.RBAC

    user = Map.get(conn.assigns, :current_user, "anonymous")
    tenant_id = get_tenant_id(conn)

    # Determine role from API scopes
    role = determine_role_from_scopes(conn.assigns[:api_scopes] || [])

    RBAC.create_user_context(user, role, tenant_id)
  end

  defp determine_role_from_scopes(scopes) do
    cond do
      :admin in scopes -> :admin
      :write in scopes -> :operator
      :analyze in scopes -> :analyst
      :audit in scopes -> :auditor
      true -> :viewer
    end
  end

  defp get_client_ip(conn) do
    # Check X-Forwarded-For header first (for proxies)
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()

      [] ->
        # Fall back to remote_ip
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  defp prepare_events(events, tenant_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

    Enum.map(events, fn event ->
      event
      # FIXED: Use tenant_id from payload if present, otherwise use header value
      # This ensures payload is the primary source of truth
      |> Map.put_new("tenant_id", tenant_id)
      |> Map.put_new("timestamp", now)
      |> Map.update("timestamp", now, &ensure_datetime/1)

      # Keep all keys as strings for Ecto changeset compatibility
      # DO NOT atomize - causes mixed keys error
    end)
  end

  defp ensure_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _} -> DateTime.truncate(datetime, :microsecond)
      _ -> DateTime.utc_now() |> DateTime.truncate(:microsecond)
    end
  end

  defp ensure_datetime(%DateTime{} = datetime), do: DateTime.truncate(datetime, :microsecond)
  defp ensure_datetime(_), do: DateTime.utc_now() |> DateTime.truncate(:microsecond)

  # Check for duplicate events based on payload hash.
  # Returns {duplicate_ids, new_events}
  defp check_duplicates(events, _tenant_id) do
    # For now, simple implementation: no duplicate check in dev mode
    # In production, would check payload hash against database
    # Since AI_DRIFT_REQUIRE_AUTH=false means no DB, skip duplicate check
    if System.get_env("AI_DRIFT_REQUIRE_AUTH") == "false" do
      {[], events}
    else
      # In production: query DB for existing events with same payload hash
      # For now, assume no duplicates
      {[], events}
    end
  end

  # Validate UUID format
  defp validate_uuid(id) when is_binary(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> {:ok, uuid}
      :error -> {:error, "must be a valid UUID"}
    end
  end

  defp validate_uuid(_), do: {:error, "must be a string"}

  defp safe_to_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> default
    end
  end

  defp safe_to_integer(value, _default) when is_integer(value), do: value
  defp safe_to_integer(_, default), do: default
end
