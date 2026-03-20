# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Schemas.ComplianceApi do
  @moduledoc """
  OpenAPI schemas for Compliance Assessment API endpoints
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule ComplianceAssessmentRequest do
    @moduledoc "Request schema for compliance assessment"

    OpenApiSpex.schema(%{
      title: "ComplianceAssessmentRequest",
      description: "Request to assess compliance for a target",
      type: :object,
      properties: %{
        target: %Schema{type: :string, description: "Target domain or organization"},
        frameworks: %Schema{
          type: :array,
          description: "Compliance frameworks to assess",
          items: %Schema{type: :string, enum: ["nis2", "zkb", "gdpr", "iso27001"]},
          default: ["nis2", "zkb"]
        },
        include_evidence: %Schema{
          type: :boolean,
          description: "Include evidence collection",
          default: true
        }
      },
      required: [:target],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "frameworks" => ["nis2", "zkb"],
        "include_evidence" => true
      }
    })
  end

  defmodule ComplianceGap do
    @moduledoc "Compliance gap details"

    OpenApiSpex.schema(%{
      title: "ComplianceGap",
      description: "Identified compliance gap",
      type: :object,
      properties: %{
        requirement_id: %Schema{type: :string, description: "Requirement identifier"},
        requirement_title: %Schema{type: :string, description: "Requirement title"},
        severity: %Schema{
          type: :string,
          description: "Gap severity",
          enum: ["critical", "high", "medium", "low"]
        },
        status: %Schema{
          type: :string,
          description: "Compliance status",
          enum: ["compliant", "partial", "non_compliant", "not_applicable"]
        },
        evidence: %Schema{type: :array, items: %Schema{type: :string}},
        remediation: %Schema{type: :string, description: "Remediation guidance"}
      },
      required: [:requirement_id, :requirement_title, :severity, :status],
      example: %{
        "requirement_id" => "NIS2-ART14-1",
        "requirement_title" => "Risk management measures",
        "severity" => "high",
        "status" => "partial",
        "evidence" => ["Missing incident response plan", "No security monitoring"],
        "remediation" => "Implement comprehensive incident response procedures"
      }
    })
  end

  defmodule ComplianceStatus do
    @moduledoc "Compliance status for a framework"

    OpenApiSpex.schema(%{
      title: "ComplianceStatus",
      description: "Overall compliance status",
      type: :object,
      properties: %{
        framework: %Schema{type: :string, description: "Framework name"},
        overall_score: %Schema{
          type: :integer,
          description: "Overall compliance score (0-100)",
          minimum: 0,
          maximum: 100
        },
        compliant_requirements: %Schema{type: :integer},
        total_requirements: %Schema{type: :integer},
        compliance_percentage: %Schema{type: :number, minimum: 0.0, maximum: 100.0},
        gaps: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComplianceGap"}
        }
      },
      required: [:framework, :overall_score, :compliant_requirements, :total_requirements],
      example: %{
        "framework" => "nis2",
        "overall_score" => 72,
        "compliant_requirements" => 18,
        "total_requirements" => 25,
        "compliance_percentage" => 72.0,
        "gaps" => [
          %{
            "requirement_id" => "NIS2-ART14-1",
            "requirement_title" => "Risk management measures",
            "severity" => "high",
            "status" => "partial"
          }
        ]
      }
    })
  end

  defmodule ComplianceAssessmentResponse do
    @moduledoc "Response schema for compliance assessment"

    OpenApiSpex.schema(%{
      title: "ComplianceAssessmentResponse",
      description: "Compliance assessment results",
      type: :object,
      properties: %{
        target: %Schema{type: :string, description: "Assessed target"},
        assessment_id: %Schema{type: :string, description: "Assessment identifier"},
        assessed_at: %Schema{type: :string, format: :datetime},
        frameworks: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComplianceStatus"}
        },
        overall_compliance: %Schema{
          type: :number,
          description: "Overall compliance across all frameworks",
          minimum: 0.0,
          maximum: 100.0
        }
      },
      required: [:target, :assessment_id, :assessed_at, :frameworks],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "assessment_id" => "assess_xyz789",
        "assessed_at" => "2026-01-30T10:30:00Z",
        "frameworks" => [
          %{
            "framework" => "nis2",
            "overall_score" => 72,
            "compliant_requirements" => 18,
            "total_requirements" => 25,
            "compliance_percentage" => 72.0
          },
          %{
            "framework" => "zkb",
            "overall_score" => 85,
            "compliant_requirements" => 22,
            "total_requirements" => 26,
            "compliance_percentage" => 84.6
          }
        ],
        "overall_compliance" => 78.3
      }
    })
  end
end
