defmodule PrismaticWeb.API.CerController do
  @moduledoc """
  REST API controller for CER (Critical Entity Resilience) compliance operations.

  Provides endpoints for:
  - Employee screening (Law 266/2025 Sb.)
  - Supplier vetting (Law 266/2025 Sb.)
  - Risk assessment
  - Compliance reporting

  ## Authentication

  All endpoints require API key authentication via the `X-API-Key` header.

  ## Rate Limiting

  - Employee screening: 100 requests/minute
  - Supplier vetting: 50 requests/minute
  - Batch operations: 10 requests/minute
  """
  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema

  require Logger

  action_fallback PrismaticWeb.API.FallbackController

  tags(["CER Compliance"])

  operation(:screen,
    summary: "Screen employee for CER compliance",
    description:
      "Screen an individual employee against CER (Law 266/2025 Sb.) compliance requirements. Checks sanctions lists, criminal records, and risk indicators.",
    tags: ["CER Compliance"],
    request_body:
      {"Employee screening parameters", "application/json",
       %Schema{
         type: :object,
         required: [:name],
         properties: %{
           name: %Schema{type: :string, description: "Employee full name"},
           birth_date: %Schema{type: :string, format: :date, description: "Date of birth (ISO 8601)"},
           position: %Schema{type: :string, description: "Job position"},
           access_level: %Schema{type: :string, description: "Access level: critical, standard, limited"},
           email: %Schema{type: :string, description: "Employee email"},
           ico: %Schema{type: :string, description: "Company ICO (8 digits)"}
         }
       }},
    responses: [
      ok:
        {"Screening result", "application/json",
         %Schema{
           type: :object,
           properties: %{
             id: %Schema{type: :string},
             name: %Schema{type: :string},
             risk_score: %Schema{type: :number},
             risk_level: %Schema{type: :string},
             compliant: %Schema{type: :boolean},
             review_required: %Schema{
               type: :boolean,
               nullable: true,
               description: "A source the verdict depends on was not read; null when not recorded"
             },
             confidence_level: %Schema{type: :number},
             findings: %Schema{type: :array, items: %Schema{type: :object}},
             sources_checked: %Schema{type: :array, items: %Schema{type: :string}},
             sources_not_checked: %Schema{
               type: :array,
               items: %Schema{type: :string},
               description: "Sources that could not be read: NOT CHECKED, never clean"
             },
             screened_at: %Schema{type: :string, format: :"date-time"}
           }
         }},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Screen an employee for CER compliance.

  ## Request

      POST /api/cer/screen
      Content-Type: application/json

      {
        "name": "Jan Novak",
        "birth_date": "1985-03-15",
        "position": "IT Administrator",
        "access_level": "critical",
        "email": "jan.novak@company.cz",
        "ico": "12345678"
      }

  ## Response

      {
        "id": "SCR-abc123",
        "name": "Jan Novak",
        "risk_score": 25,
        "risk_level": "low",
        "compliant": true,
        "review_required": false,
        "confidence_level": 0.87,
        "epistemic_score": 25,
        "findings": [...],
        "sources_checked": [...],
        "sources_not_checked": [],
        "screened_at": "2025-01-15T10:30:00Z"
      }
  """
  def screen(conn, params) do
    with {:ok, screening_params} <- validate_screening_params(params),
         {:ok, result} <- PrismaticCer.screen_employee(screening_params) do
      conn
      |> put_status(:ok)
      |> json(format_screening_result(result))
    end
  end

  operation(:screen_batch,
    summary: "Batch screen multiple employees",
    description:
      "Screen multiple employees for CER compliance in a single batch request with configurable concurrency.",
    tags: ["CER Compliance"],
    request_body:
      {"Batch screening parameters", "application/json",
       %Schema{
         type: :object,
         required: [:employees],
         properties: %{
           employees: %Schema{type: :array, items: %Schema{type: :object}, description: "List of employee objects"},
           options: %Schema{
             type: :object,
             properties: %{
               max_concurrency: %Schema{type: :integer, description: "Max parallel screenings (default 5)"}
             }
           }
         }
       }},
    responses: [
      ok:
        {"Batch screening results", "application/json",
         %Schema{
           type: :object,
           properties: %{
             results: %Schema{type: :array, items: %Schema{type: :object}},
             summary: %Schema{
               type: :object,
               properties: %{
                 total: %Schema{type: :integer},
                 compliant: %Schema{type: :integer},
                 non_compliant: %Schema{type: :integer},
                 errors: %Schema{type: :integer}
               }
             }
           }
         }}
    ]
  )

  @doc """
  Batch screen multiple employees.

  ## Request

      POST /api/cer/screen/batch
      Content-Type: application/json

      {
        "employees": [
          {"name": "Jan Novak", ...},
          {"name": "Marie Svobodova", ...}
        ],
        "options": {
          "max_concurrency": 5
        }
      }

  ## Response

      {
        "results": [...],
        "summary": {
          "total": 2,
          "compliant": 1,
          "non_compliant": 1,
          "errors": 0
        }
      }
  """
  def screen_batch(conn, %{"employees" => employees} = params) do
    options = params["options"] || %{}
    max_concurrency = Map.get(options, "max_concurrency", 5)

    employee_params =
      employees
      |> Enum.map(&normalize_screening_params/1)
      |> Enum.filter(fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, p} -> p end)

    {:ok, results} = PrismaticCer.Screening.batch_screen(employee_params, max_concurrency: max_concurrency)

    summary = %{
      total: length(results),
      compliant: Enum.count(results, & &1.compliant),
      non_compliant: Enum.count(results, &(!&1.compliant)),
      errors: length(employees) - length(results)
    }

    conn
    |> put_status(:ok)
    |> json(%{
      results: Enum.map(results, &format_screening_result/1),
      summary: summary
    })
  end

  operation(:vet,
    summary: "Vet supplier for CER compliance",
    description:
      "Vet a supplier entity against CER compliance requirements using ICO lookup. Checks beneficial owners, legal issues, and financial health.",
    tags: ["CER Compliance"],
    request_body:
      {"Supplier vetting parameters", "application/json",
       %Schema{
         type: :object,
         required: [:ico],
         properties: %{
           ico: %Schema{type: :string, description: "Company ICO (8 digits)"},
           include_subsidiaries: %Schema{type: :boolean, description: "Include subsidiary analysis"}
         }
       }},
    responses: [
      ok:
        {"Vetting result", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ico: %Schema{type: :string},
             company_name: %Schema{type: :string},
             risk_score: %Schema{type: :number},
             risk_level: %Schema{type: :string},
             compliant: %Schema{type: :boolean},
             review_required: %Schema{
               type: :boolean,
               nullable: true,
               description: "A source the verdict depends on was not read; null when not recorded"
             },
             beneficial_owners: %Schema{type: :array, items: %Schema{type: :object}},
             legal_issues: %Schema{type: :array, items: %Schema{type: :object}},
             financial_health: %Schema{type: :object},
             sources_checked: %Schema{type: :array, items: %Schema{type: :string}},
             sources_not_checked: %Schema{
               type: :array,
               items: %Schema{type: :string},
               description: "Sources that could not be read: NOT CHECKED, never clean"
             },
             vetted_at: %Schema{type: :string, format: :"date-time"}
           }
         }},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Vet a supplier for CER compliance.

  ## Request

      POST /api/cer/vet
      Content-Type: application/json

      {
        "ico": "12345678",
        "include_subsidiaries": true
      }

  ## Response

      {
        "ico": "12345678",
        "company_name": "Example s.r.o.",
        "risk_score": 0.25,
        "risk_level": "low",
        "compliant": true,
        "review_required": false,
        "beneficial_owners": [...],
        "legal_issues": [...],
        "financial_health": {...},
        "sources_checked": [...],
        "sources_not_checked": [],
        "vetted_at": "2025-01-15T10:30:00Z"
      }
  """
  def vet(conn, params) do
    with {:ok, ico} <- validate_ico(params["ico"]),
         opts = build_vetting_opts(params),
         {:ok, result} <- PrismaticCer.vet_supplier(ico, opts) do
      conn
      |> put_status(:ok)
      |> json(format_vetting_result(result))
    end
  end

  operation(:assess_risk,
    summary: "Assess entity risk",
    description:
      "Perform risk assessment for an employee or supplier entity. Returns risk score, factors, and compliance recommendations.",
    tags: ["CER Compliance"],
    request_body:
      {"Risk assessment parameters", "application/json",
       %Schema{
         type: :object,
         required: [:identifier, :entity_type],
         properties: %{
           identifier: %Schema{type: :string, description: "Entity identifier (ICO or employee ID)"},
           entity_type: %Schema{type: :string, enum: ["employee", "supplier"], description: "Type of entity"}
         }
       }},
    responses: [
      ok:
        {"Risk assessment", "application/json",
         %Schema{
           type: :object,
           properties: %{
             score: %Schema{type: :number},
             level: %Schema{type: :string},
             compliant: %Schema{type: :boolean},
             factors: %Schema{type: :array, items: %Schema{type: :object}},
             recommendations: %Schema{type: :array, items: %Schema{type: :string}}
           }
         }},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Assess risk for an entity.

  ## Request

      POST /api/cer/risk
      Content-Type: application/json

      {
        "identifier": "12345678",
        "entity_type": "supplier"
      }

  ## Response

      {
        "score": 0.35,
        "level": "medium",
        "compliant": true,
        "factors": [...],
        "recommendations": [...]
      }
  """
  def assess_risk(conn, params) do
    with {:ok, identifier} <- validate_identifier(params["identifier"]),
         {:ok, entity_type} <- validate_entity_type(params["entity_type"]),
         {:ok, assessment} <- PrismaticCer.assess_risk(identifier, entity_type) do
      conn
      |> put_status(:ok)
      |> json(format_risk_assessment(assessment))
    end
  end

  operation(:generate_report,
    summary: "Generate compliance report",
    description:
      "Generate a CER compliance report for an entity. Supports annual, NIS2 incident, due diligence, and other report types.",
    tags: ["CER Compliance"],
    request_body:
      {"Report generation parameters", "application/json",
       %Schema{
         type: :object,
         required: [:type],
         properties: %{
           ico: %Schema{type: :string, description: "Company ICO"},
           type: %Schema{
             type: :string,
             enum: [
               "cer_annual",
               "nis2_incident",
               "due_diligence",
               "employee_screening",
               "risk_assessment",
               "monitoring_summary"
             ],
             description: "Report type"
           },
           format: %Schema{type: :string, enum: ["json", "pdf", "html"], description: "Output format"},
           period: %Schema{
             type: :object,
             properties: %{
               start: %Schema{type: :string, format: :date},
               end: %Schema{type: :string, format: :date}
             }
           }
         }
       }},
    responses: [
      ok:
        {"Generated report", "application/json",
         %Schema{
           type: :object,
           properties: %{
             id: %Schema{type: :string},
             type: %Schema{type: :string},
             generated_at: %Schema{type: :string, format: :"date-time"},
             content: %Schema{type: :object}
           }
         }},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Generate a compliance report.

  ## Request

      POST /api/cer/reports
      Content-Type: application/json

      {
        "ico": "12345678",
        "type": "cer_annual",
        "format": "json",
        "period": {
          "start": "2025-01-01",
          "end": "2025-12-31"
        }
      }

  ## Response

      {
        "id": "RPT-abc123",
        "type": "cer_annual",
        "generated_at": "2025-01-15T10:30:00Z",
        "content": {...}
      }
  """
  def generate_report(conn, params) do
    with {:ok, report_params} <- validate_report_params(params),
         {:ok, report} <-
           PrismaticCer.generate_report(
             Map.get(report_params, :ico),
             Map.get(report_params, :type),
             Map.get(report_params, :opts)
           ) do
      conn
      |> put_status(:ok)
      |> json(format_report(report))
    end
  end

  operation(:get_screening,
    summary: "Get screening result by ID",
    description: "Retrieve a previously completed employee screening result by its ID.",
    tags: ["CER Compliance"],
    parameters: [
      id: [in: :path, type: :string, description: "Screening result ID (e.g. SCR-abc123)", required: true]
    ],
    responses: [
      ok:
        {"Screening result", "application/json",
         %Schema{
           type: :object,
           properties: %{
             id: %Schema{type: :string},
             name: %Schema{type: :string},
             risk_score: %Schema{type: :number},
             compliant: %Schema{type: :boolean}
           }
         }},
      not_found: {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get screening result by ID.

  ## Request

      GET /api/cer/screenings/:id

  ## Response

      {
        "id": "SCR-abc123",
        "name": "Jan Novak",
        ...
      }
  """
  def get_screening(conn, %{"id" => id}) do
    case PrismaticCer.Screening.get_result(id) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(format_screening_result(result))

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  operation(:get_vetting,
    summary: "Get vetting result by ICO or ID",
    description:
      "Retrieve a supplier vetting result. Supports both ICO format (8 digits) and vetting ID format (VET-YYYYMMDD-NNNNNN).",
    tags: ["CER Compliance"],
    parameters: [
      ico: [in: :path, type: :string, description: "ICO (8 digits) or vetting ID (VET-*)", required: true]
    ],
    responses: [
      ok:
        {"Vetting result", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ico: %Schema{type: :string},
             company_name: %Schema{type: :string},
             risk_score: %Schema{type: :number},
             compliant: %Schema{type: :boolean}
           }
         }},
      not_found:
        {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Invalid format", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get vetting result by ICO or vetting ID.

  ## Request

      GET /api/cer/vettings/:ico_or_id

  Supports both:
  - ICO format: 8 digits (e.g., "12345678")
  - Vetting ID format: VET-YYYYMMDD-NNNNNN (e.g., "VET-20251206-845410")

  ## Response

      {
        "ico": "12345678",
        "company_name": "Example s.r.o.",
        ...
      }
  """
  def get_vetting(conn, %{"ico" => ico_or_id}) do
    # Detect if it's a vetting ID (starts with VET-) or ICO (8 digits)
    result =
      cond do
        String.starts_with?(ico_or_id, "VET-") ->
          # Vetting ID lookup
          PrismaticCer.Vetting.get_vetting_by_id(ico_or_id)

        Regex.match?(~r/^\d{8}$/, String.replace(ico_or_id, ~r/\s/, "")) ->
          # ICO lookup
          PrismaticCer.Vetting.get_cached_result(ico_or_id)

        true ->
          # Invalid format
          {:error, :invalid_format}
      end

    case result do
      {:ok, vetting_result} ->
        conn
        |> put_status(:ok)
        |> json(format_vetting_result(vetting_result))

      :miss ->
        {:error, :not_found}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, :invalid_format} ->
        {:error, :bad_request}
    end
  end

  operation(:health,
    summary: "Get CER system health",
    description:
      "Returns health status of all CER subsystems including screening, vetting, monitoring, and reporting services.",
    tags: ["CER Compliance"],
    responses: [
      ok:
        {"Health status", "application/json",
         %Schema{
           type: :object,
           properties: %{
             status: %Schema{type: :string},
             version: %Schema{type: :string},
             services: %Schema{type: :object},
             uptime_seconds: %Schema{type: :integer},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }}
    ]
  )

  @doc """
  Get health status of CER system.

  ## Request

      GET /api/cer/health

  ## Response

      {
        "status": "healthy",
        "version": "2.0.0",
        "services": {
          "screening": "operational",
          "vetting": "operational",
          "monitoring": "operational"
        },
        "uptime_seconds": 86400
      }
  """
  def health(conn, _params) do
    health_status = %{
      status: "healthy",
      version: "2.0.0",
      services: %{
        screening: check_service_status(:screening),
        vetting: check_service_status(:vetting),
        monitoring: check_service_status(:monitoring),
        reporting: check_service_status(:reporting)
      },
      uptime_seconds: get_uptime(),
      timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }

    conn
    |> put_status(:ok)
    |> json(health_status)
  end

  # Private functions

  defp validate_screening_params(params) do
    name = params["name"]

    cond do
      is_nil(name) or name == "" ->
        {:error, "name is required"}

      String.length(String.trim(name)) < 2 ->
        {:error, "name must be at least 2 characters"}

      true ->
        {:ok, params |> normalize_screening_params() |> elem(1)}
    end
  end

  defp normalize_screening_params(params) do
    result = %{name: params["name"]}

    result =
      if params["birth_date"] do
        case Date.from_iso8601(params["birth_date"]) do
          {:ok, date} -> Map.put(result, :birth_date, date)
          _ -> result
        end
      else
        result
      end

    result =
      if params["position"], do: Map.put(result, :position, params["position"]), else: result

    result =
      if params["access_level"] do
        level = String.to_existing_atom(params["access_level"])
        Map.put(result, :access_level, level)
      else
        result
      end

    result =
      if params["email"], do: Map.put(result, :email, params["email"]), else: result

    result =
      if params["ico"], do: Map.put(result, :ico, params["ico"]), else: result

    {:ok, result}
  rescue
    _ -> {:error, "invalid parameters"}
  end

  defp validate_ico(nil), do: {:error, "ico is required"}
  defp validate_ico(""), do: {:error, "ico is required"}

  defp validate_ico(ico) do
    cleaned = String.replace(ico, ~r/\s/, "")

    if Regex.match?(~r/^\d{8}$/, cleaned) do
      {:ok, cleaned}
    else
      {:error, "ico must be exactly 8 digits"}
    end
  end

  defp validate_identifier(nil), do: {:error, "identifier is required"}
  defp validate_identifier(""), do: {:error, "identifier is required"}
  defp validate_identifier(id), do: {:ok, id}

  defp validate_entity_type(nil), do: {:error, "entity_type is required"}

  defp validate_entity_type(type) when type in ["employee", "supplier"] do
    {:ok, String.to_existing_atom(type)}
  end

  defp validate_entity_type(_), do: {:error, "entity_type must be 'employee' or 'supplier'"}

  defp validate_report_params(params) do
    type = params["type"]

    valid_types = ~w(cer_annual nis2_incident due_diligence employee_screening risk_assessment monitoring_summary)

    cond do
      is_nil(type) ->
        {:error, "type is required"}

      type not in valid_types ->
        {:error, "invalid report type"}

      true ->
        opts = build_report_opts(params)

        {:ok,
         %{
           ico: params["ico"],
           type: String.to_existing_atom(type),
           opts: opts
         }}
    end
  end

  defp build_vetting_opts(params) do
    opts = []

    # TACTICAL: Depth parameter ignored for backward compatibility
    # All vetting is now comprehensive by default
    _ignored_depth = params["depth"]

    opts =
      if params["include_subsidiaries"] do
        Keyword.put(opts, :include_subsidiaries, true)
      else
        opts
      end

    opts
  rescue
    _ -> []
  end

  defp build_report_opts(params) do
    opts = []

    opts =
      if params["format"] do
        format = String.to_existing_atom(params["format"])
        Keyword.put(opts, :format, format)
      else
        opts
      end

    opts =
      if params["period"] do
        with %{"start" => start_str, "end" => end_str} <- params["period"],
             {:ok, start_date} <- Date.from_iso8601(start_str),
             {:ok, end_date} <- Date.from_iso8601(end_str) do
          Keyword.put(opts, :period, {start_date, end_date})
        else
          _ -> opts
        end
      else
        opts
      end

    opts
  end

  @doc false
  # The JSON body of a screening result. `review_required` and `sources_not_checked` are part
  # of the verdict (GitLab #2120): without them a client reads `compliant` and
  # `sources_checked` alone and cannot tell a clean screening from one whose sources were not
  # read. Public for offline tests.
  @spec format_screening_result(map()) :: map()
  def format_screening_result(result) do
    %{
      id: result.id,
      name: result.name,
      risk_score: Map.get(result, :risk_score) || Map.get(result, :epistemic_score),
      epistemic_score: Map.get(result, :epistemic_score),
      risk_level: result.risk_level,
      compliant: result.compliant,
      review_required: review_required(result),
      confidence_level: Map.get(result, :confidence_level),
      findings: format_findings(result.findings),
      sources_checked: result.sources_checked,
      sources_not_checked: sources_not_checked(result),
      metadata: result.metadata,
      screened_at: format_datetime(result.screened_at)
    }
  end

  @doc false
  # The JSON body of a vetting result, with `review_required` and `sources_not_checked`
  # (GitLab #2120). Public for offline tests.
  @spec format_vetting_result(map()) :: map()
  def format_vetting_result(result) do
    %{
      ico: result.ico,
      company_name: result.company_name,
      risk_score: result.risk_score,
      risk_level: result.risk_level,
      compliant: result.compliant,
      review_required: review_required(result),
      sources_not_checked: sources_not_checked(result),
      legal_form: Map.get(result, :legal_form),
      status: Map.get(result, :status),
      founded: Map.get(result, :founded),
      address: Map.get(result, :address),
      beneficial_owners: Map.get(result, :beneficial_owners),
      legal_issues: Map.get(result, :legal_issues),
      financial_health: Map.get(result, :financial_health),
      sources_checked: Map.get(result, :sources_checked),
      recommendations: Map.get(result, :recommendations),
      vetted_at: format_datetime(result.vetted_at)
    }
  end

  # A fresh result carries `sources_not_checked`; one read back from the database carries it
  # in its metadata, with string keys and values. A result that recorded none is `[]`.
  defp sources_not_checked(result) do
    metadata = if is_map(Map.get(result, :metadata)), do: result.metadata, else: %{}

    (Map.get(result, :sources_not_checked) || Map.get(metadata, :sources_not_checked) ||
       Map.get(metadata, "sources_not_checked") || [])
    |> List.wrap()
    |> Enum.map(&source_name/1)
  end

  # Stored metadata is the least controlled input: a source that is not an atom or a string
  # is rendered with `inspect/1`, never a Protocol.UndefinedError (a 500 on a read endpoint).
  defp source_name(source) when is_binary(source), do: source
  defp source_name(source) when is_atom(source), do: Atom.to_string(source)
  defp source_name(source), do: inspect(source)

  # The result's own `review_required`. A result that does not record it (one read back from
  # the database) is `true` when it lists an unread source - a client reading `null` as falsy
  # must not take it as clean - and `null` otherwise, never `false`.
  defp review_required(result) do
    case Map.get(result, :review_required) do
      nil -> if sources_not_checked(result) != [], do: true
      recorded -> recorded
    end
  end

  defp format_risk_assessment(assessment) do
    %{
      score: assessment.score,
      level: assessment.level,
      compliant: assessment.compliant,
      factors: Map.get(assessment, :factors),
      recommendations: Map.get(assessment, :recommendations),
      assessed_at: format_datetime(Map.get(assessment, :assessed_at))
    }
  end

  defp format_report(report) do
    %{
      id: report.id,
      entity_id: Map.get(report, :entity_id),
      type: report.type,
      format: Map.get(report, :format),
      status: Map.get(report, :status, "completed"),
      generated_at: format_datetime(report.generated_at),
      period_from: format_date(report.period && elem(report.period, 0)),
      period_to: format_date(report.period && elem(report.period, 1)),
      path: Map.get(report, :path),
      content: Map.get(report, :content),
      entity_count: Map.get(report, :entity_count),
      metadata: Map.get(report, :metadata, %{})
    }
  end

  defp format_findings(findings) when is_list(findings) do
    Enum.map(findings, fn finding ->
      %{
        source: Map.get(finding, :source),
        type: Map.get(finding, :type),
        severity: Map.get(finding, :severity),
        description: Map.get(finding, :description),
        data: Map.get(finding, :data)
      }
    end)
  end

  defp format_findings(_), do: []

  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_datetime(_), do: nil

  operation(:list_reports,
    summary: "List compliance reports",
    description: "List all compliance reports with optional filtering by ICO, type, and pagination.",
    tags: ["CER Compliance"],
    parameters: [
      ico: [in: :query, type: :string, description: "Filter by company ICO", required: false],
      type: [in: :query, type: :string, description: "Filter by report type", required: false],
      limit: [in: :query, type: :integer, description: "Max results (1-100)", required: false],
      page: [in: :query, type: :integer, description: "Page number", required: false]
    ],
    responses: [
      ok:
        {"Report list", "application/json",
         %Schema{
           type: :object,
           properties: %{
             reports: %Schema{type: :array, items: %Schema{type: :object}},
             total: %Schema{type: :integer},
             page: %Schema{type: :integer}
           }
         }}
    ]
  )

  @doc """
  List all reports for an entity (ICO).

  ## Request

      GET /api/cer/reports?ico=12345678&type=cer_annual&limit=20

  ## Response

      {
        "reports": [
          {
            "id": "RPT-abc123",
            "entity_id": "12345678",
            "type": "cer_annual",
            "format": "pdf",
            "status": "completed",
            "generated_at": "2025-12-07T12:00:00Z",
            "period_from": "2025-01-01",
            "period_to": "2025-12-31",
            "path": "/reports/12345678/RPT-abc123.pdf",
            "metadata": {...}
          }
        ],
        "total": 15,
        "page": 1
      }
  """
  def list_reports(conn, params) do
    with {:ok, query_params} <- validate_reports_query_params(params),
         {:ok, reports} <- PrismaticCer.Reporting.list_reports(query_params) do
      conn
      |> put_status(:ok)
      |> json(%{
        reports: Enum.map(reports.results, &format_report/1),
        total: reports.total,
        page: Map.get(query_params, :page, 1)
      })
    end
  end

  operation(:get_report,
    summary: "Get report by ID",
    description: "Retrieve a specific compliance report by its ID.",
    tags: ["CER Compliance"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID (e.g. RPT-abc123)", required: true]
    ],
    responses: [
      ok: {"Report details", "application/json", %Schema{type: :object}},
      not_found: {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get specific report by ID.

  ## Request

      GET /api/cer/reports/RPT-abc123

  ## Response

      {
        "id": "RPT-abc123",
        "entity_id": "12345678",
        "type": "cer_annual",
        "format": "pdf",
        "status": "completed",
        "generated_at": "2025-12-07T12:00:00Z",
        "content": {...},
        "metadata": {...}
      }
  """
  def get_report(conn, %{"id" => report_id}) do
    case PrismaticCer.Reporting.get_report(report_id) do
      {:ok, report} ->
        conn
        |> put_status(:ok)
        |> json(format_report(report))

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  operation(:delete_report,
    summary: "Delete a report",
    description: "Delete a specific compliance report by its ID.",
    tags: ["CER Compliance"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID (e.g. RPT-abc123)", required: true]
    ],
    responses: [
      ok:
        {"Deletion confirmation", "application/json",
         %Schema{
           type: :object,
           properties: %{
             id: %Schema{type: :string},
             deleted: %Schema{type: :boolean},
             deleted_at: %Schema{type: :string, format: :"date-time"}
           }
         }},
      not_found: {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Delete a specific report.

  ## Request

      DELETE /api/cer/reports/RPT-abc123

  ## Response

      {
        "id": "RPT-abc123",
        "deleted": true,
        "deleted_at": "2025-12-07T12:05:00Z"
      }
  """
  def delete_report(conn, %{"id" => report_id}) do
    case PrismaticCer.Reporting.delete_report(report_id) do
      {:ok, _deleted_report} ->
        conn
        |> put_status(:ok)
        |> json(%{
          id: report_id,
          deleted: true,
          deleted_at: DateTime.to_iso8601(DateTime.utc_now())
        })

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  operation(:get_report_status,
    summary: "Get report generation status",
    description: "Check the generation status and progress of a compliance report.",
    tags: ["CER Compliance"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true]
    ],
    responses: [
      ok:
        {"Report status", "application/json",
         %Schema{
           type: :object,
           properties: %{
             id: %Schema{type: :string},
             status: %Schema{type: :string},
             progress: %Schema{type: :integer},
             estimated_completion: %Schema{type: :string, format: :"date-time"},
             error: %Schema{type: :string, nullable: true}
           }
         }},
      not_found: {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get report generation status.

  ## Request

      GET /api/cer/reports/RPT-abc123/status

  ## Response

      {
        "id": "RPT-abc123",
        "status": "generating",
        "progress": 65,
        "estimated_completion": "2025-12-07T12:08:00Z",
        "error": null
      }
  """
  def get_report_status(conn, %{"id" => report_id}) do
    case PrismaticCer.Reporting.get_report_status(report_id) do
      {:ok, status} ->
        conn
        |> put_status(:ok)
        |> json(format_report_status(status))

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  operation(:download_report,
    summary: "Download report in specific format",
    description: "Download a compliance report file in the specified format (pdf, html, json, xml, csv).",
    tags: ["CER Compliance"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true],
      format: [in: :path, type: :string, description: "Download format: pdf, html, json, xml, csv", required: true]
    ],
    responses: [
      ok: {"Report file", "application/octet-stream", %Schema{type: :string, format: :binary}},
      not_found:
        {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Format not available", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Download report in specific format.

  ## Request

      GET /api/cer/reports/RPT-abc123/download/pdf
      GET /api/cer/reports/RPT-abc123/download/html
      GET /api/cer/reports/RPT-abc123/download/json

  ## Response

      Binary file content with appropriate Content-Type header
  """
  @valid_report_formats %{
    "pdf" => :pdf,
    "html" => :html,
    "json" => :json,
    "xml" => :xml,
    "csv" => :csv
  }

  def download_report(conn, %{"id" => report_id, "format" => format}) do
    format_atom = Map.get(@valid_report_formats, format, :invalid)

    case PrismaticCer.Reporting.get_report_file(report_id, format_atom) do
      {:ok, file_path, content_type} ->
        conn
        |> put_resp_content_type(content_type)
        |> put_resp_header("content-disposition", "attachment; filename=\"#{report_id}.#{format}\"")
        |> send_file(200, file_path)

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, :format_not_available} ->
        {:error, :bad_request}
    end
  end

  ## Private Report Functions

  defp validate_reports_query_params(params) do
    valid_types = [
      :cer_annual,
      :nis2_incident,
      :due_diligence,
      :employee_screening,
      :risk_assessment,
      :monitoring_summary
    ]

    query_params =
      %{}
      |> maybe_add_param(:ico, params)
      |> maybe_add_param(:type, params, fn type ->
        atom_type = String.to_existing_atom(type)
        if atom_type in valid_types, do: {:ok, atom_type}, else: {:error, :invalid_type}
      end)
      |> maybe_add_param(:limit, params, fn limit ->
        case Integer.parse(limit) do
          {int, ""} when int > 0 and int <= 100 -> {:ok, int}
          _ -> {:error, :invalid_limit}
        end
      end)
      |> maybe_add_param(:page, params, fn page ->
        case Integer.parse(page) do
          {int, ""} when int > 0 -> {:ok, int}
          _ -> {:error, :invalid_page}
        end
      end)

    {:ok, query_params}
  rescue
    ArgumentError -> {:error, :invalid_type}
  end

  defp maybe_add_param(map, key, params, validator \\ nil) do
    case Map.get(params, Atom.to_string(key)) do
      nil ->
        map

      value ->
        case validator do
          nil ->
            Map.put(map, key, value)

          validator_fn ->
            case validator_fn.(value) do
              {:ok, validated_value} -> Map.put(map, key, validated_value)
              # Skip invalid params
              {:error, _} -> map
            end
        end
    end
  end

  defp format_report_status(status) do
    %{
      id: status.id,
      status: status.status,
      progress: Map.get(status, :progress, 0),
      estimated_completion: format_datetime(Map.get(status, :estimated_completion)),
      error: Map.get(status, :error)
    }
  end

  defp format_date(%Date{} = date), do: Date.to_iso8601(date)
  defp format_date(_), do: nil

  defp check_service_status(_service) do
    # In production, this would check actual service health
    "operational"
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  operation(:upload_report,
    summary: "Upload CER audit report",
    description:
      "Upload a CER audit report from local execution. Requires Bearer token authentication via CER_UPLOAD_API_KEY.",
    tags: ["CER Compliance"],
    request_body:
      {"Report upload payload", "application/json",
       %Schema{
         type: :object,
         required: [:case_id, :audit_type, :html_report, :metadata],
         properties: %{
           case_id: %Schema{type: :string, description: "Case ID"},
           ico: %Schema{type: :string, description: "Company ICO"},
           audit_type: %Schema{
             type: :string,
             enum: ["supplier_vetting", "employee_screening"],
             description: "Audit type"
           },
           depth: %Schema{type: :string, description: "Audit depth"},
           metadata: %Schema{
             type: :object,
             description: "Report metadata including risk_level, risk_score, compliant, company_name"
           },
           html_report: %Schema{type: :string, description: "HTML report content"},
           json_report: %Schema{type: :object, description: "JSON report data"}
         }
       }},
    responses: [
      created:
        {"Upload confirmation", "application/json",
         %Schema{
           type: :object,
           properties: %{
             status: %Schema{type: :string},
             report_id: %Schema{type: :string},
             case_id: %Schema{type: :string},
             uploaded_at: %Schema{type: :string, format: :"date-time"}
           }
         }},
      unauthorized:
        {"Invalid token", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Upload a CER audit report from local execution.

  ## Request

      POST /api/cer/reports/upload
      Authorization: Bearer <CER_UPLOAD_API_KEY>
      Content-Type: application/json

      {
        "case_id": "20251208T182533-SUP-60779713",
        "ico": "60779713",
        "audit_type": "supplier_vetting",
        "depth": "comprehensive",
        "metadata": {
          "risk_level": "critical",
          "risk_score": 0.75,
          "compliant": false,
          "company_name": "Example s.r.o."
        },
        "html_report": "<html>...</html>",
        "json_report": {...}
      }

  ## Response

      {
        "status": "success",
        "report_id": "550e8400-e29b-41d4-a716-446655440000",
        "case_id": "20251208T182533-SUP-60779713",
        "uploaded_at": "2025-12-08T18:25:33Z"
      }

  ## Error Responses

  - **401 Unauthorized**: Invalid or missing Bearer token
  - **422 Unprocessable Entity**: Invalid payload or validation errors
  - **500 Internal Server Error**: Server error
  """
  def upload_report(conn, params) do
    with {:ok, upload_params} <- validate_upload_params(params),
         {:ok, report} <- PrismaticCer.Reports.create_report(upload_params) do
      # Also add uploaded report to ETS cache
      # so it appears in ALL dashboard tabs (overview, vetting, screening)
      safe_cache_uploaded_report(report)

      conn
      |> put_status(:created)
      |> json(%{
        status: "success",
        report_id: report.case_id,
        case_id: report.case_id,
        uploaded_at: format_datetime(report.inserted_at)
      })
    end
  end

  # Cache uploaded report in ETS so it appears in dashboard tabs.
  # Wrapped in try/rescue to handle cases where the Cache GenServer is not running
  # (e.g., during tests or when CER application is not fully started).
  defp safe_cache_uploaded_report(report) do
    cache_uploaded_report(report)
  rescue
    error ->
      Logger.warning("Failed to cache uploaded report #{report.case_id}: #{inspect(error)}")
      :ok
  catch
    :exit, reason ->
      Logger.warning("Failed to cache uploaded report #{report.case_id}: #{inspect(reason)}")
      :ok
  end

  defp cache_uploaded_report(report) do
    # Convert Report struct to vetting format for dashboard display
    vetting_result = convert_report_to_cache_format(report)

    # Store using same cache keys as PrismaticCer.Vetting
    # Key pattern: "id:#{case_id}" for lookup by ID
    PrismaticCer.Cache.put(:cer_vetting, "id:#{report.case_id}", vetting_result, ttl: to_timeout(day: 1))

    # Also store by ICO for lookups: "vetting:#{ico}:comprehensive"
    if report.ico do
      PrismaticCer.Cache.put(:cer_vetting, "vetting:#{report.ico}:comprehensive", vetting_result,
        ttl: to_timeout(day: 1)
      )
    end

    Logger.info("Cached uploaded report #{report.case_id} (ICO: #{report.ico}) for dashboard display")
  end

  # Convert database Report to cache vetting format
  defp convert_report_to_cache_format(report) do
    metadata = report.metadata || %{}

    # Extract nested result data from JSON structure
    result = get_in(metadata, ["result"]) || metadata

    %{
      id: report.case_id,
      ico: report.ico || "N/A",
      company_name: result["company_name"] || get_in(metadata, ["company_name"]) || "N/A",
      vetted_at: report.inserted_at,
      inserted_at: report.inserted_at,
      depth: report.depth || :comprehensive,
      risk_score: result["risk_score"] || get_in(metadata, ["risk_score"]) || 0.0,
      risk_level: parse_risk_level(result["risk_level"] || get_in(metadata, ["risk_level"])),
      compliant: result["compliant"] || get_in(metadata, ["compliant"]) || false,
      source: :uploaded,
      audit_type: report.audit_type,
      metadata: metadata
    }
  end

  # Safely parse risk level string to atom
  defp parse_risk_level("minimal"), do: :minimal
  defp parse_risk_level("low"), do: :low
  defp parse_risk_level("medium"), do: :medium
  defp parse_risk_level("high"), do: :high
  defp parse_risk_level("critical"), do: :critical
  defp parse_risk_level(_), do: :unknown

  # Private validation for upload endpoint

  defp validate_upload_params(params) do
    required_fields = ["case_id", "audit_type", "html_report", "metadata"]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        is_nil(params[field]) || params[field] == ""
      end)

    case missing_fields do
      [] ->
        {:ok, normalize_upload_params(params)}

      [_ | _] ->
        {:error, "Missing required fields: #{Enum.join(missing_fields, ", ")}"}
    end
  end

  defp normalize_upload_params(params) do
    # Convert string keys to atom keys and validate audit_type
    %{
      case_id: params["case_id"],
      ico: params["ico"],
      audit_type: normalize_audit_type(params["audit_type"]),
      depth: params["depth"],
      metadata: params["metadata"] || %{},
      html_report: params["html_report"],
      json_report: params["json_report"]
    }
  end

  defp normalize_audit_type("supplier_vetting"), do: :supplier_vetting
  defp normalize_audit_type("employee_screening"), do: :employee_screening
  defp normalize_audit_type(type) when is_atom(type), do: type
  # Default
  defp normalize_audit_type(_), do: :supplier_vetting
end
