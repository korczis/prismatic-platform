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

  action_fallback PrismaticWeb.API.FallbackController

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
        "confidence_level": 0.87,
        "epistemic_score": 25,
        "findings": [...],
        "sources_checked": [...],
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

  @doc """
  Vet a supplier for CER compliance.

  ## Request

      POST /api/cer/vet
      Content-Type: application/json

      {
        "ico": "12345678",
        "depth": "comprehensive",
        "include_subsidiaries": true
      }

  ## Response

      {
        "ico": "12345678",
        "company_name": "Example s.r.o.",
        "risk_score": 0.25,
        "risk_level": "low",
        "compliant": true,
        "beneficial_owners": [...],
        "legal_issues": [...],
        "financial_health": {...},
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

    opts =
      if params["depth"] do
        depth_str = params["depth"]

        case depth_str do
          "standard" -> Keyword.put(opts, :depth, :standard)
          "comprehensive" -> Keyword.put(opts, :depth, :comprehensive)
          # Invalid depth, use default
          _ -> opts
        end
      else
        opts
      end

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

  defp format_screening_result(result) do
    %{
      id: result.id,
      name: result.name,
      risk_score: Map.get(result, :risk_score) || Map.get(result, :epistemic_score),
      epistemic_score: Map.get(result, :epistemic_score),
      risk_level: result.risk_level,
      compliant: result.compliant,
      confidence_level: Map.get(result, :confidence_level),
      findings: format_findings(result.findings),
      sources_checked: result.sources_checked,
      metadata: result.metadata,
      screened_at: format_datetime(result.screened_at)
    }
  end

  defp format_vetting_result(result) do
    %{
      ico: result.ico,
      company_name: result.company_name,
      risk_score: result.risk_score,
      risk_level: result.risk_level,
      compliant: result.compliant,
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
      type: report.type,
      generated_at: format_datetime(report.generated_at),
      entity_count: Map.get(report, :entity_count),
      content: Map.get(report, :content)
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

  defp check_service_status(_service) do
    # In production, this would check actual service health
    "operational"
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end
end
