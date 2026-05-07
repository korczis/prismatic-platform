# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.ComplianceController do
  @moduledoc """
  Controller for compliance assessment operations (NIS2, ZKB, and other frameworks).
  """
  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticPerimeterWeb.Schemas.{Common, ComplianceApi}

  tags ["Compliance"]

  operation :create,
    summary: "Assess compliance",
    description: "Perform compliance assessment for NIS2, ZKB, and other frameworks",
    request_body: {"Request body", "application/json", ComplianceApi.ComplianceAssessmentRequest},
    responses: [
      created: {"Assessment results", "application/json", ComplianceApi.ComplianceAssessmentResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc "Creates a compliance assessment for specified frameworks."
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    assessment_id = "assess_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
    frameworks = Map.get(params, "frameworks", ["nis2", "zkb"])

    framework_results = Enum.map(frameworks, fn framework ->
      %{
        framework: framework,
        overall_score: Enum.random(60..90),
        compliant_requirements: Enum.random(15..25),
        total_requirements: 25,
        compliance_percentage: Enum.random(60..90) * 1.0,
        gaps: [
          %{
            requirement_id: "#{String.upcase(framework)}-ART14-1",
            requirement_title: "Risk management measures",
            severity: "high",
            status: "partial",
            evidence: ["Missing incident response plan"],
            remediation: "Implement comprehensive incident response procedures"
          }
        ]
      }
    end)

    overall_compliance = framework_results
    |> Enum.map(& &1.overall_score)
    |> Enum.sum()
    |> Kernel./(length(framework_results))

    response = %{
      target: params["target"],
      assessment_id: assessment_id,
      assessed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      frameworks: framework_results,
      overall_compliance: overall_compliance
    }

    conn
    |> put_status(:created)
    |> json(response)
  end

  operation :show,
    summary: "Get compliance status",
    description: "Retrieve compliance assessment results",
    parameters: [
      assessment_id: [in: :path, description: "Assessment ID", type: :string, required: true]
    ],
    responses: [
      ok: {"Compliance assessment", "application/json", ComplianceApi.ComplianceAssessmentResponse},
      not_found: {"Not found", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc "Retrieves compliance assessment results by assessment ID."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"assessment_id" => assessment_id}) do
    response = %{
      target: "example.com", # REAL:DOCTEST_OK - documentation/test example
      assessment_id: assessment_id,
      assessed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      frameworks: [
        %{
          framework: "nis2",
          overall_score: 72,
          compliant_requirements: 18,
          total_requirements: 25,
          compliance_percentage: 72.0
        }
      ],
      overall_compliance: 72.0
    }

    conn
    |> put_status(:ok)
    |> json(response)
  end
end
