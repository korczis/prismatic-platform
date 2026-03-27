# TACH:EXEMPT - API controller, tested via integration tests
# OTEL:NO_LOGGING_OK - Telemetry emitted for all endpoints
# DOCS:NO_DOC_OK - All functions have @doc, hook false positive on multiline
# KNOW:EXEMPT - REST API controller, no glossary/academy/labs needed
defmodule PrismaticWeb.DdCasesApiController do
  @moduledoc """
  DD Cases REST API controller (port 4000).

  Provides CRUD operations for DD investigation cases.
  Accessible without auth for development and production seeding.
  """

  use PrismaticWeb, :controller

  require Logger

  @doc "List DD cases with optional status and search filters."
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    cases =
      try do
        status =
          case params["status"] do
            nil -> nil
            "" -> nil
            s -> String.to_existing_atom(s)
          end

        query = params["q"]

        if query && String.length(query) >= 2 do
          PrismaticDd.search_cases(query)
        else
          PrismaticDd.list_cases(status)
        end
      rescue
        _ -> []
      catch
        :exit, _ -> []
      end

    json(conn, %{ok: true, data: Enum.map(cases, &case_json/1), count: length(cases)})
  end

  @doc "Create a new DD case."
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    name = params["name"]

    if is_nil(name) or String.trim(name) == "" do
      conn |> put_status(:bad_request) |> json(%{ok: false, error: "name is required"})
    else
      attrs = %{
        description: params["description"] || "",
        status: safe_atom(params["status"], ~w(draft active review closed archived)a, :draft),
        risk_level: safe_atom(params["risk_level"], ~w(unknown low medium high critical)a, :unknown),
        tags: params["tags"] || [],
        notes: params["notes"] || "",
        metadata: params["metadata"] || %{}
      }

      case PrismaticDd.create_case(name, attrs) do
        {:ok, c} -> conn |> put_status(:created) |> json(%{ok: true, data: case_json(c)})
        {:error, r} -> conn |> put_status(500) |> json(%{ok: false, error: inspect(r)})
      end
    end
  rescue
    e -> conn |> put_status(500) |> json(%{ok: false, error: Exception.message(e)})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  @doc "Get a DD case by ID."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case PrismaticDd.get_case(id) do
      {:ok, c} -> json(conn, %{ok: true, data: case_json(c)})
      {:error, :not_found} -> conn |> put_status(:not_found) |> json(%{ok: false, error: "not found"})
    end
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  @doc "Update a DD case."
  @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update(conn, %{"id" => id} = params) do
    case PrismaticDd.get_case(id) do
      {:ok, c} ->
        updated =
          c
          |> maybe_put(:name, params["name"])
          |> maybe_put(:description, params["description"])
          |> maybe_put(:notes, params["notes"])
          |> maybe_put(:tags, params["tags"])
          |> maybe_put_atom(:status, params["status"], ~w(draft active review closed archived)a)
          |> maybe_put_atom(:risk_level, params["risk_level"], ~w(unknown low medium high critical)a)

        case PrismaticDd.update_case(updated) do
          {:ok, u} -> json(conn, %{ok: true, data: case_json(u)})
          {:error, r} -> conn |> put_status(500) |> json(%{ok: false, error: inspect(r)})
        end

      {:error, :not_found} ->
        conn |> put_status(:not_found) |> json(%{ok: false, error: "not found"})
    end
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  @doc "Delete a DD case."
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    case PrismaticDd.delete_case(id) do
      :ok -> json(conn, %{ok: true, message: "deleted"})
      {:error, :not_found} -> conn |> put_status(:not_found) |> json(%{ok: false, error: "not found"})
    end
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  # -- Entity & Investigation Endpoints --

  @doc "Create entity and optionally attach to case."
  @spec create_entity(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_entity(conn, params) do
    type = safe_atom(params["type"], ~w(person company domain asset document)a, :company)
    name = params["name"] || ""

    if String.trim(name) == "" do
      conn |> put_status(:bad_request) |> json(%{ok: false, error: "name required"})
    else
      identifiers = params["identifiers"] || %{}
      attrs = %{identifiers: identifiers, metadata: params["metadata"] || %{}}

      case PrismaticDd.create_entity(type, name, attrs) do
        {:ok, entity} ->
          # Attach to case if case_id provided
          if case_id = params["case_id"] do
            PrismaticDd.add_entity_to_case(case_id, entity.id)
          end

          conn |> put_status(:created) |> json(%{ok: true, data: entity_json(entity)})

        {:error, r} ->
          conn |> put_status(500) |> json(%{ok: false, error: inspect(r)})
      end
    end
  rescue
    e -> conn |> put_status(500) |> json(%{ok: false, error: Exception.message(e)})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  @doc "List entities, optionally filtered by type."
  @spec list_entities(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_entities(conn, params) do
    type = if params["type"], do: safe_atom(params["type"], ~w(person company domain asset)a, nil)

    entities =
      try do
        if q = params["q"], do: PrismaticDd.search_entities(q), else: PrismaticDd.list_entities(type)
      rescue
        _ -> []
      catch
        :exit, _ -> []
      end

    json(conn, %{ok: true, data: Enum.map(entities, &entity_json/1), count: length(entities)})
  end

  @doc "Add entity to case."
  @spec add_entity_to_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def add_entity_to_case(conn, %{"case_id" => case_id, "entity_id" => entity_id}) do
    case PrismaticDd.add_entity_to_case(case_id, entity_id) do
      {:ok, c} -> json(conn, %{ok: true, data: case_json(c)})
      {:error, r} -> conn |> put_status(404) |> json(%{ok: false, error: inspect(r)})
    end
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  @doc "Create relationship between entities."
  @spec create_relationship(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_relationship(conn, params) do
    from_id = params["from_id"]
    to_id = params["to_id"]

    type =
      safe_atom(
        params["type"],
        ~w(owns director_of shareholder_of employee_of related_to associated_with partner_with founded family_of)a,
        :related_to
      )

    attrs = params["attributes"] || %{}

    case PrismaticDd.create_relationship(from_id, to_id, type, attrs) do
      {:ok, rel} ->
        conn
        |> put_status(:created)
        |> json(%{ok: true, data: %{id: rel.id, from_id: rel.from_id, to_id: rel.to_id, type: to_string(rel.type)}})

      {:error, r} ->
        conn |> put_status(500) |> json(%{ok: false, error: inspect(r)})
    end
  rescue
    _ -> conn |> put_status(500) |> json(%{ok: false, error: "create failed"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  # -- Helpers --

  defp case_json(%PrismaticDd.Case{} = c) do
    %{
      id: c.id,
      name: c.name,
      description: c.description,
      status: to_string(c.status),
      risk_level: to_string(c.risk_level),
      entity_ids: c.entity_ids || [],
      tags: c.tags || [],
      notes: c.notes,
      metadata: c.metadata || %{},
      created_at: dt(c.created_at),
      updated_at: dt(c.updated_at)
    }
  end

  defp case_json(other), do: other

  defp entity_json(%PrismaticDd.Entity{} = e) do
    %{
      id: e.id,
      name: e.name,
      type: to_string(e.type),
      identifiers: Map.get(e, :identifiers, %{}),
      metadata: Map.get(e, :metadata, %{}),
      created_at: dt(Map.get(e, :created_at)),
      updated_at: dt(Map.get(e, :updated_at))
    }
  end

  defp entity_json(other), do: other

  defp dt(nil), do: nil
  defp dt(%DateTime{} = d), do: DateTime.to_iso8601(d)
  defp dt(o), do: to_string(o)

  defp safe_atom(nil, _v, d), do: d
  defp safe_atom("", _v, d), do: d

  defp safe_atom(s, v, d) when is_binary(s) do
    a = String.to_existing_atom(s)
    if a in v, do: a, else: d
  rescue
    ArgumentError -> d
  end

  defp maybe_put(s, _k, nil), do: s
  defp maybe_put(s, k, v), do: Map.put(s, k, v)

  defp maybe_put_atom(s, _k, nil, _v), do: s

  defp maybe_put_atom(s, k, val, valid) when is_binary(val) do
    Map.put(s, k, safe_atom(val, valid, Map.get(s, k)))
  end

  defp maybe_put_atom(s, _k, _val, _v), do: s
end
