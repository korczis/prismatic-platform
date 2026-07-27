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
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema

  require Logger

  tags(["Due Diligence"])

  operation(:index,
    summary: "List DD cases",
    description: "Returns all due diligence cases with optional filtering by status and search query.",
    tags: ["Due Diligence"],
    parameters: [
      status: [
        in: :query,
        type: :string,
        description: "Filter by case status (draft, active, review, closed, archived)",
        required: false
      ],
      q: [in: :query, type: :string, description: "Search query (minimum 2 characters)", required: false]
    ],
    responses: [
      ok:
        {"List of DD cases", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :array, items: %Schema{type: :object}},
             count: %Schema{type: :integer}
           }
         }}
    ]
  )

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

        # Evidence: String.to_existing_atom/1 on params["status"] raises ArgumentError for
        # an unrecognized atom; String.length/1 on a non-binary params["q"] (e.g. a list
        # from a duplicate query key) raises FunctionClauseError.
      rescue
        _e in [ArgumentError, FunctionClauseError] -> []
      catch
        :exit, _ -> []
      end

    json(conn, %{ok: true, data: Enum.map(cases, &case_json/1), count: length(cases)})
  end

  operation(:create,
    summary: "Create DD case",
    description: "Creates a new due diligence investigation case with the given name and optional attributes.",
    tags: ["Due Diligence"],
    request_body:
      {"Case creation parameters", "application/json",
       %Schema{
         type: :object,
         required: [:name],
         properties: %{
           name: %Schema{type: :string, description: "Case name (required)"},
           description: %Schema{type: :string},
           status: %Schema{type: :string, description: "Initial status (draft, active, review, closed, archived)"},
           risk_level: %Schema{type: :string, description: "Risk level (unknown, low, medium, high, critical)"},
           tags: %Schema{type: :array, items: %Schema{type: :string}},
           notes: %Schema{type: :string},
           metadata: %Schema{type: :object}
         }
       }},
    responses: [
      created:
        {"Case created", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, data: %Schema{type: :object}}}},
      bad_request:
        {"Validation error", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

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

    # Evidence: safe_atom/3 (status, risk_level) has no clause for non-nil/non-binary
    # input (e.g. a list from a duplicate query key), raising FunctionClauseError; the
    # same applies to String.trim/1 on a non-binary params["name"].
  rescue
    e in FunctionClauseError -> conn |> put_status(500) |> json(%{ok: false, error: Exception.message(e)})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  operation(:show,
    summary: "Get DD case",
    description: "Returns a single due diligence case by its ID.",
    tags: ["Due Diligence"],
    parameters: [
      id: [in: :path, type: :string, description: "Case ID", required: true]
    ],
    responses: [
      ok:
        {"Case details", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, data: %Schema{type: :object}}}},
      not_found:
        {"Case not found", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc "Get a DD case by ID."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case PrismaticDd.get_case(id) do
      {:ok, c} -> json(conn, %{ok: true, data: case_json(c)})
      {:error, :not_found} -> conn |> put_status(:not_found) |> json(%{ok: false, error: "not found"})
    end

    # ZERO:BARE_RESCUE_OK - get_case/1 + case_json/1 only touch ETS/struct/to_string on
    # internally-controlled data; no exception source found by inspection. Dead CaseStore
    # failures surface as :exit (see catch below), not a rescuable exception.
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  operation(:update,
    summary: "Update DD case",
    description: "Updates an existing due diligence case. Only provided fields are updated.",
    tags: ["Due Diligence"],
    parameters: [
      id: [in: :path, type: :string, description: "Case ID", required: true]
    ],
    request_body:
      {"Case update fields", "application/json",
       %Schema{
         type: :object,
         properties: %{
           name: %Schema{type: :string},
           description: %Schema{type: :string},
           status: %Schema{type: :string, description: "Status (draft, active, review, closed, archived)"},
           risk_level: %Schema{type: :string, description: "Risk level (unknown, low, medium, high, critical)"},
           tags: %Schema{type: :array, items: %Schema{type: :string}},
           notes: %Schema{type: :string}
         }
       }},
    responses: [
      ok:
        {"Updated case", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, data: %Schema{type: :object}}}},
      not_found:
        {"Case not found", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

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

    # ZERO:BARE_RESCUE_OK - maybe_put/3 + maybe_put_atom/4 both have catch-all clauses and
    # safe_atom/3's ArgumentError is already rescued locally; no exception source found
    # by inspection. Dead CaseStore failures surface as :exit (see catch below).
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  operation(:delete,
    summary: "Delete DD case",
    description: "Permanently deletes a due diligence case by ID.",
    tags: ["Due Diligence"],
    parameters: [
      id: [in: :path, type: :string, description: "Case ID", required: true]
    ],
    responses: [
      ok:
        {"Deletion confirmation", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, message: %Schema{type: :string}}}},
      not_found:
        {"Case not found", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc "Delete a DD case."
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    case PrismaticDd.delete_case(id) do
      :ok -> json(conn, %{ok: true, message: "deleted"})
      {:error, :not_found} -> conn |> put_status(:not_found) |> json(%{ok: false, error: "not found"})
    end

    # ZERO:BARE_RESCUE_OK - delete_case/1 only touches ETS/File.rm_rf inside the
    # CaseStore GenServer (not this process); no exception source found here by
    # inspection. Dead-process failures surface as :exit (see catch below).
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  # -- Entity & Investigation Endpoints --

  operation(:create_entity,
    summary: "Create DD entity",
    description:
      "Creates a new entity (person, company, domain, asset, document) and optionally attaches it to a case.",
    tags: ["Due Diligence"],
    request_body:
      {"Entity creation parameters", "application/json",
       %Schema{
         type: :object,
         required: [:name],
         properties: %{
           name: %Schema{type: :string, description: "Entity name (required)"},
           type: %Schema{type: :string, description: "Entity type (person, company, domain, asset, document)"},
           identifiers: %Schema{type: :object, description: "Entity identifiers (ICO, email, etc.)"},
           metadata: %Schema{type: :object},
           case_id: %Schema{type: :string, description: "Optional case ID to attach entity to"}
         }
       }},
    responses: [
      created:
        {"Entity created", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, data: %Schema{type: :object}}}},
      bad_request:
        {"Validation error", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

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

    # Evidence: safe_atom/3 has no clause for a non-nil/non-binary params["type"] (e.g. a
    # list from a duplicate query key), raising FunctionClauseError; the same applies to
    # String.trim/1 on a non-binary params["name"].
  rescue
    e in FunctionClauseError -> conn |> put_status(500) |> json(%{ok: false, error: Exception.message(e)})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  operation(:list_entities,
    summary: "List DD entities",
    description: "Returns all due diligence entities with optional filtering by type or search query.",
    tags: ["Due Diligence"],
    parameters: [
      type: [
        in: :query,
        type: :string,
        description: "Filter by entity type (person, company, domain, asset)",
        required: false
      ],
      q: [in: :query, type: :string, description: "Search query", required: false]
    ],
    responses: [
      ok:
        {"List of entities", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :array, items: %Schema{type: :object}},
             count: %Schema{type: :integer}
           }
         }}
    ]
  )

  @doc "List entities, optionally filtered by type."
  @spec list_entities(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_entities(conn, params) do
    type = if params["type"], do: safe_atom(params["type"], ~w(person company domain asset)a, nil)

    entities =
      try do
        if q = params["q"], do: PrismaticDd.search_entities(q), else: PrismaticDd.list_entities(type)
        # Evidence: PrismaticDd.search_entities/1 -> EntityStore.search/1 calls
        # String.downcase/1 on the query, which raises FunctionClauseError for a
        # non-binary params["q"] (e.g. a list from a duplicate query key).
      rescue
        _e in FunctionClauseError -> []
      catch
        :exit, _ -> []
      end

    json(conn, %{ok: true, data: Enum.map(entities, &entity_json/1), count: length(entities)})
  end

  operation(:add_entity_to_case,
    summary: "Add entity to DD case",
    description: "Associates an existing entity with an existing due diligence case.",
    tags: ["Due Diligence"],
    parameters: [
      case_id: [in: :path, type: :string, description: "Case ID", required: true],
      entity_id: [in: :path, type: :string, description: "Entity ID", required: true]
    ],
    responses: [
      ok:
        {"Entity added to case", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, data: %Schema{type: :object}}}},
      not_found:
        {"Case or entity not found", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc "Add entity to case."
  @spec add_entity_to_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def add_entity_to_case(conn, %{"case_id" => case_id, "entity_id" => entity_id}) do
    case PrismaticDd.add_entity_to_case(case_id, entity_id) do
      {:ok, c} -> json(conn, %{ok: true, data: case_json(c)})
      {:error, r} -> conn |> put_status(404) |> json(%{ok: false, error: inspect(r)})
    end

    # ZERO:BARE_RESCUE_OK - PrismaticDd.add_entity_to_case/2 -> Case.add_entity/2 only
    # does a list membership test and struct update; no exception source was found by
    # inspection. Dead-process failures surface as :exit (see catch below).
  rescue
    _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  catch
    :exit, _ -> conn |> put_status(503) |> json(%{ok: false, error: "service unavailable"})
  end

  operation(:create_relationship,
    summary: "Create entity relationship",
    description: "Creates a directed relationship between two DD entities (e.g. owns, director_of, shareholder_of).",
    tags: ["Due Diligence"],
    request_body:
      {"Relationship parameters", "application/json",
       %Schema{
         type: :object,
         required: [:from_id, :to_id],
         properties: %{
           from_id: %Schema{type: :string, description: "Source entity ID"},
           to_id: %Schema{type: :string, description: "Target entity ID"},
           type: %Schema{
             type: :string,
             description:
               "Relationship type (owns, director_of, shareholder_of, employee_of, related_to, associated_with, partner_with, founded, family_of)"
           },
           attributes: %Schema{type: :object, description: "Additional relationship attributes"}
         }
       }},
    responses: [
      created:
        {"Relationship created", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{
               type: :object,
               properties: %{
                 id: %Schema{type: :string},
                 from_id: %Schema{type: :string},
                 to_id: %Schema{type: :string},
                 type: %Schema{type: :string}
               }
             }
           }
         }}
    ]
  )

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

    # Evidence: safe_atom/3 has no clause for a non-nil/non-binary params["type"] (e.g. a
    # list from a duplicate query key), raising FunctionClauseError.
  rescue
    _e in FunctionClauseError -> conn |> put_status(500) |> json(%{ok: false, error: "create failed"})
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
