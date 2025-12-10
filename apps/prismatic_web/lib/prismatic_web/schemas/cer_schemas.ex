defmodule PrismaticWeb.Schemas.CerSchemas do
  @moduledoc """
  OpenAPI schemas for CER (Critical Entity Resilience) API endpoints.

  Defines comprehensive request/response schemas for Czech CER compliance operations
  under Law 266/2025 Sb. and Law 264/2025 Sb. (NIS2 transposition).

  ## API Categories

  1. **Employee Screening**: Identity verification, criminal checks, OSINT profiling
  2. **Supplier Vetting**: Beneficial owner analysis, financial health, legal status
  3. **Risk Assessment**: Real-time compliance tracking with configurable thresholds
  4. **Compliance Reports**: CER/NIS2 compliant reports with PDF export
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  # =============================================================================
  # Employee Screening Schemas
  # =============================================================================

  defmodule ScreeningRequest do
    @moduledoc "Employee screening request payload"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Employee Screening Request",
      description: """
      Request to screen an employee for CER compliance under Law 266/2025 Sb.
      Performs identity verification, criminal record checks, and OSINT profiling.
      """,
      type: :object,
      properties: %{
        name: %Schema{
          type: :string,
          description: "Full name of the employee to screen",
          minLength: 2,
          maxLength: 255,
          example: "Jan Novak"
        },
        birth_date: %Schema{
          type: :string,
          format: :date,
          description: "Date of birth in ISO 8601 format (YYYY-MM-DD)",
          example: "1985-03-15"
        },
        position: %Schema{
          type: :string,
          description: "Job position or role within the organization",
          example: "IT Administrator"
        },
        access_level: %Schema{
          type: :string,
          enum: ["public", "internal", "confidential", "critical"],
          description: "Security access level for the position",
          example: "critical"
        },
        email: %Schema{
          type: :string,
          format: :email,
          description: "Work email address for OSINT correlation",
          example: "jan.novak@company.cz"
        },
        ico: %Schema{
          type: :string,
          pattern: "^\\d{8}$",
          description: "Employer's Czech company registration number (ICO)",
          example: "12345678"
        }
      },
      required: [:name],
      example: %{
        "name" => "Jan Novak",
        "birth_date" => "1985-03-15",
        "position" => "IT Administrator",
        "access_level" => "critical",
        "email" => "jan.novak@company.cz",
        "ico" => "12345678"
      }
    })
  end

  defmodule ScreeningResponse do
    @moduledoc "Employee screening result"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Employee Screening Response",
      description: """
      Complete employee screening result including risk assessment, findings,
      and compliance determination under CER regulations.
      """,
      type: :object,
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique screening identifier",
          example: "SCR-20251208-123456"
        },
        name: %Schema{
          type: :string,
          description: "Screened employee's name"
        },
        risk_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 100,
          description: "Risk score (0-100, lower is better)",
          example: 25.0
        },
        epistemic_score: %Schema{
          type: :integer,
          minimum: 0,
          maximum: 100,
          description: "Epistemic confidence score (0-100)",
          example: 25
        },
        risk_level: %Schema{
          type: :string,
          enum: ["minimal", "low", "medium", "high", "critical"],
          description: "Categorical risk assessment",
          example: "low"
        },
        compliant: %Schema{
          type: :boolean,
          description: "Whether the employee meets CER compliance requirements",
          example: true
        },
        confidence_level: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Confidence level in the assessment (0.0-1.0)",
          example: 0.87
        },
        findings: %Schema{
          type: :array,
          description: "Detailed findings from various sources",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerFinding"}
        },
        sources_checked: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Data sources consulted during screening",
          example: ["ares", "isir", "court_cases", "executors"]
        },
        metadata: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional metadata from the screening process"
        },
        screened_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Timestamp when screening was performed"
        }
      },
      required: [:id, :name, :risk_score, :risk_level, :compliant, :screened_at],
      example: %{
        "id" => "SCR-20251208-123456",
        "name" => "Jan Novak",
        "risk_score" => 25.0,
        "epistemic_score" => 25,
        "risk_level" => "low",
        "compliant" => true,
        "confidence_level" => 0.87,
        "findings" => [],
        "sources_checked" => ["ares", "isir", "court_cases"],
        "screened_at" => "2025-12-08T10:30:00Z"
      }
    })
  end

  defmodule BatchScreeningRequest do
    @moduledoc "Batch employee screening request"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Batch Screening Request",
      description: "Request to screen multiple employees in a single batch operation",
      type: :object,
      properties: %{
        employees: %Schema{
          type: :array,
          minItems: 1,
          maxItems: 100,
          description: "Array of employees to screen",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerScreeningRequest"}
        },
        options: %Schema{
          type: :object,
          properties: %{
            max_concurrency: %Schema{
              type: :integer,
              minimum: 1,
              maximum: 10,
              default: 5,
              description: "Maximum concurrent screening operations"
            }
          }
        }
      },
      required: [:employees],
      example: %{
        "employees" => [
          %{"name" => "Jan Novak", "position" => "IT Administrator"},
          %{"name" => "Marie Svobodova", "position" => "HR Manager"}
        ],
        "options" => %{"max_concurrency" => 5}
      }
    })
  end

  defmodule BatchScreeningResponse do
    @moduledoc "Batch screening result"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Batch Screening Response",
      description: "Results from batch employee screening operation",
      type: :object,
      properties: %{
        results: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerScreeningResponse"}
        },
        summary: %Schema{
          type: :object,
          properties: %{
            total: %Schema{type: :integer, example: 10},
            compliant: %Schema{type: :integer, example: 8},
            non_compliant: %Schema{type: :integer, example: 1},
            errors: %Schema{type: :integer, example: 1}
          }
        }
      },
      required: [:results, :summary]
    })
  end

  # =============================================================================
  # Supplier Vetting Schemas
  # =============================================================================

  defmodule VettingRequest do
    @moduledoc "Supplier vetting request payload"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Supplier Vetting Request",
      description: """
      Request to vet a supplier for CER compliance under Law 266/2025 Sb.
      Performs beneficial ownership analysis, financial health check, and legal status verification.
      """,
      type: :object,
      properties: %{
        ico: %Schema{
          type: :string,
          pattern: "^\\d{8}$",
          description: "Czech company registration number (ICO) - exactly 8 digits",
          example: "12345678"
        },
        include_subsidiaries: %Schema{
          type: :boolean,
          default: false,
          description: "Include analysis of subsidiary companies"
        }
      },
      required: [:ico],
      example: %{
        "ico" => "12345678",
        "include_subsidiaries" => true
      }
    })
  end

  defmodule VettingResponse do
    @moduledoc "Supplier vetting result"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Supplier Vetting Response",
      description: """
      Complete supplier vetting result including beneficial ownership,
      legal issues, financial health, and CER compliance determination.
      """,
      type: :object,
      properties: %{
        ico: %Schema{
          type: :string,
          description: "Company registration number"
        },
        company_name: %Schema{
          type: :string,
          description: "Official company name from business registry",
          example: "Example s.r.o."
        },
        risk_score: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Risk score (0.0-1.0, lower is better)",
          example: 0.25
        },
        risk_level: %Schema{
          type: :string,
          enum: ["minimal", "low", "medium", "high", "critical"],
          description: "Categorical risk assessment",
          example: "low"
        },
        compliant: %Schema{
          type: :boolean,
          description: "Whether supplier meets CER compliance requirements"
        },
        legal_form: %Schema{
          type: :string,
          description: "Legal form of the company (s.r.o., a.s., etc.)",
          example: "s.r.o."
        },
        status: %Schema{
          type: :string,
          description: "Current company status",
          example: "active"
        },
        founded: %Schema{
          type: :string,
          format: :date,
          description: "Company foundation date"
        },
        address: %Schema{
          type: :string,
          description: "Registered address",
          example: "Karlova 123, Praha 1, 110 00"
        },
        beneficial_owners: %Schema{
          type: :array,
          description: "List of beneficial owners (25%+ ownership)",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerBeneficialOwner"}
        },
        legal_issues: %Schema{
          type: :array,
          description: "Identified legal issues (insolvency, court cases, etc.)",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerLegalIssue"}
        },
        financial_health: %Schema{
          type: :object,
          description: "Financial health indicators",
          properties: %{
            credit_score: %Schema{type: :integer, example: 75},
            debt_ratio: %Schema{type: :number, format: :float, example: 0.35},
            revenue_trend: %Schema{type: :string, enum: ["growing", "stable", "declining"]}
          }
        },
        sources_checked: %Schema{
          type: :array,
          items: %Schema{type: :string},
          example: ["ares", "justice", "isir", "court_cases"]
        },
        recommendations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Recommended actions based on assessment"
        },
        vetted_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Timestamp when vetting was performed"
        }
      },
      required: [:ico, :risk_score, :risk_level, :compliant, :vetted_at],
      example: %{
        "ico" => "12345678",
        "company_name" => "Example s.r.o.",
        "risk_score" => 0.25,
        "risk_level" => "low",
        "compliant" => true,
        "legal_form" => "s.r.o.",
        "status" => "active",
        "beneficial_owners" => [],
        "legal_issues" => [],
        "sources_checked" => ["ares", "justice", "isir"],
        "vetted_at" => "2025-12-08T10:30:00Z"
      }
    })
  end

  # =============================================================================
  # Risk Assessment Schemas
  # =============================================================================

  defmodule RiskAssessmentRequest do
    @moduledoc "Risk assessment request payload"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Risk Assessment Request",
      description: "Request to assess risk for an entity (employee or supplier)",
      type: :object,
      properties: %{
        identifier: %Schema{
          type: :string,
          description: "Entity identifier (ICO for suppliers, name/ID for employees)",
          example: "12345678"
        },
        entity_type: %Schema{
          type: :string,
          enum: ["employee", "supplier"],
          description: "Type of entity to assess"
        }
      },
      required: [:identifier, :entity_type],
      example: %{
        "identifier" => "12345678",
        "entity_type" => "supplier"
      }
    })
  end

  defmodule RiskAssessmentResponse do
    @moduledoc "Risk assessment result"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Risk Assessment Response",
      description: "Complete risk assessment result with factors and recommendations",
      type: :object,
      properties: %{
        score: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Risk score (0.0-1.0)",
          example: 0.35
        },
        level: %Schema{
          type: :string,
          enum: ["minimal", "low", "medium", "high", "critical"],
          description: "Categorical risk level"
        },
        compliant: %Schema{
          type: :boolean,
          description: "Whether entity meets CER compliance threshold"
        },
        factors: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              name: %Schema{type: :string},
              weight: %Schema{type: :number, format: :float},
              value: %Schema{type: :number, format: :float},
              impact: %Schema{type: :string, enum: ["positive", "neutral", "negative"]}
            }
          },
          description: "Individual risk factors and their contributions"
        },
        recommendations: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Recommended actions to improve compliance"
        },
        assessed_at: %Schema{
          type: :string,
          format: :"date-time"
        }
      },
      required: [:score, :level, :compliant],
      example: %{
        "score" => 0.35,
        "level" => "medium",
        "compliant" => true,
        "factors" => [
          %{"name" => "financial_stability", "weight" => 0.3, "value" => 0.8, "impact" => "positive"}
        ],
        "recommendations" => ["Continue regular monitoring", "Review subsidiary relationships"]
      }
    })
  end

  # =============================================================================
  # Report Schemas
  # =============================================================================

  defmodule ReportRequest do
    @moduledoc "Compliance report generation request"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Report Generation Request",
      description: "Request to generate a CER compliance report",
      type: :object,
      properties: %{
        ico: %Schema{
          type: :string,
          pattern: "^\\d{8}$",
          description: "Company ICO for the report"
        },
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
          description: "Type of report to generate"
        },
        format: %Schema{
          type: :string,
          enum: ["html", "pdf", "json", "xml", "csv"],
          default: "json",
          description: "Output format for the report"
        },
        period: %Schema{
          type: :object,
          properties: %{
            start: %Schema{type: :string, format: :date, example: "2025-01-01"},
            end_date: %Schema{type: :string, format: :date, example: "2025-12-31"}
          },
          description: "Reporting period (required for annual/summary reports)"
        }
      },
      required: [:type],
      example: %{
        "ico" => "12345678",
        "type" => "cer_annual",
        "format" => "pdf",
        "period" => %{"start" => "2025-01-01", "end_date" => "2025-12-31"}
      }
    })
  end

  defmodule ReportResponse do
    @moduledoc "Generated compliance report"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Report Response",
      description: "Generated CER compliance report with content or file reference",
      type: :object,
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique report identifier",
          example: "RPT-20251208-123456"
        },
        entity_id: %Schema{
          type: :string,
          description: "ICO or entity identifier for the report"
        },
        type: %Schema{
          type: :string,
          description: "Report type"
        },
        format: %Schema{
          type: :string,
          description: "Output format"
        },
        status: %Schema{
          type: :string,
          enum: ["pending", "generating", "completed", "failed"],
          description: "Report generation status"
        },
        generated_at: %Schema{
          type: :string,
          format: :"date-time"
        },
        period_from: %Schema{
          type: :string,
          format: :date,
          description: "Report period start date"
        },
        period_to: %Schema{
          type: :string,
          format: :date,
          description: "Report period end date"
        },
        path: %Schema{
          type: :string,
          description: "File path for downloadable reports"
        },
        content: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Report content (for JSON format)"
        },
        entity_count: %Schema{
          type: :integer,
          description: "Number of entities included in the report"
        },
        metadata: %Schema{
          type: :object,
          additionalProperties: true
        }
      },
      required: [:id, :type, :status, :generated_at],
      example: %{
        "id" => "RPT-20251208-123456",
        "entity_id" => "12345678",
        "type" => "cer_annual",
        "format" => "pdf",
        "status" => "completed",
        "generated_at" => "2025-12-08T10:30:00Z",
        "period_from" => "2025-01-01",
        "period_to" => "2025-12-31",
        "path" => "/reports/12345678/RPT-20251208-123456.pdf"
      }
    })
  end

  defmodule ReportListResponse do
    @moduledoc "List of reports response"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Report List Response",
      description: "Paginated list of generated reports",
      type: :object,
      properties: %{
        reports: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/CerReportResponse"}
        },
        total: %Schema{
          type: :integer,
          description: "Total number of reports matching query"
        },
        page: %Schema{
          type: :integer,
          description: "Current page number"
        }
      },
      required: [:reports, :total, :page]
    })
  end

  defmodule ReportStatusResponse do
    @moduledoc "Report generation status"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Report Status Response",
      description: "Current status of report generation",
      type: :object,
      properties: %{
        id: %Schema{type: :string},
        status: %Schema{
          type: :string,
          enum: ["pending", "generating", "completed", "failed"]
        },
        progress: %Schema{
          type: :integer,
          minimum: 0,
          maximum: 100,
          description: "Generation progress percentage"
        },
        estimated_completion: %Schema{
          type: :string,
          format: :"date-time"
        },
        error: %Schema{
          type: :string,
          description: "Error message if status is 'failed'"
        }
      },
      required: [:id, :status]
    })
  end

  # =============================================================================
  # Supporting Schemas
  # =============================================================================

  defmodule Finding do
    @moduledoc "Individual finding from screening/vetting"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Finding",
      description: "Individual finding from a screening or vetting operation",
      type: :object,
      properties: %{
        source: %Schema{
          type: :string,
          description: "Data source that produced this finding",
          example: "isir"
        },
        type: %Schema{
          type: :string,
          description: "Type of finding",
          example: "insolvency"
        },
        severity: %Schema{
          type: :string,
          enum: ["info", "warning", "critical"],
          description: "Severity level"
        },
        description: %Schema{
          type: :string,
          description: "Human-readable description"
        },
        data: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional structured data"
        }
      },
      required: [:source, :type]
    })
  end

  defmodule BeneficialOwner do
    @moduledoc "Beneficial owner information"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Beneficial Owner",
      description: "Beneficial owner of a company (25%+ ownership stake)",
      type: :object,
      properties: %{
        name: %Schema{
          type: :string,
          description: "Owner's name"
        },
        nationality: %Schema{
          type: :string,
          description: "ISO 3166-1 alpha-2 country code",
          example: "CZ"
        },
        ownership_percentage: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 100,
          description: "Ownership stake percentage"
        },
        control_type: %Schema{
          type: :string,
          enum: ["direct", "indirect", "both"],
          description: "Type of ownership control"
        },
        pep_status: %Schema{
          type: :boolean,
          description: "Politically Exposed Person status"
        },
        sanctions_status: %Schema{
          type: :boolean,
          description: "Whether owner appears on sanctions lists"
        }
      },
      required: [:name, :ownership_percentage]
    })
  end

  defmodule LegalIssue do
    @moduledoc "Legal issue information"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Legal Issue",
      description: "Legal issue identified during vetting (insolvency, court cases, etc.)",
      type: :object,
      properties: %{
        type: %Schema{
          type: :string,
          enum: ["insolvency", "court_case", "enforcement", "bankruptcy", "liquidation"],
          description: "Type of legal issue"
        },
        status: %Schema{
          type: :string,
          description: "Current status of the issue"
        },
        case_number: %Schema{
          type: :string,
          description: "Official case reference number"
        },
        court: %Schema{
          type: :string,
          description: "Court handling the case"
        },
        filed_date: %Schema{
          type: :string,
          format: :date,
          description: "Date when case was filed"
        },
        amount: %Schema{
          type: :number,
          format: :float,
          description: "Amount in dispute (if applicable)"
        },
        currency: %Schema{
          type: :string,
          default: "CZK"
        },
        description: %Schema{
          type: :string
        }
      },
      required: [:type]
    })
  end

  defmodule HealthResponse do
    @moduledoc "CER system health status"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Health Response",
      description: "Health status of the CER compliance system",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["healthy", "degraded", "unhealthy"],
          description: "Overall system health status"
        },
        version: %Schema{
          type: :string,
          description: "CER API version",
          example: "2.0.0"
        },
        services: %Schema{
          type: :object,
          properties: %{
            screening: %Schema{type: :string, enum: ["operational", "degraded", "down"]},
            vetting: %Schema{type: :string, enum: ["operational", "degraded", "down"]},
            monitoring: %Schema{type: :string, enum: ["operational", "degraded", "down"]},
            reporting: %Schema{type: :string, enum: ["operational", "degraded", "down"]}
          }
        },
        uptime_seconds: %Schema{
          type: :integer,
          description: "System uptime in seconds"
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time"
        }
      },
      required: [:status, :version, :services, :timestamp],
      example: %{
        "status" => "healthy",
        "version" => "2.0.0",
        "services" => %{
          "screening" => "operational",
          "vetting" => "operational",
          "monitoring" => "operational",
          "reporting" => "operational"
        },
        "uptime_seconds" => 86_400,
        "timestamp" => "2025-12-08T10:30:00Z"
      }
    })
  end

  defmodule CerError do
    @moduledoc "CER API error response"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Error Response",
      description: "Standard error response for CER API",
      type: :object,
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error type",
          example: "Unauthorized"
        },
        message: %Schema{
          type: :string,
          description: "Human-readable error message"
        },
        code: %Schema{
          type: :string,
          description: "Machine-readable error code for programmatic handling",
          example: "CER_AUTH_001"
        }
      },
      required: [:error, :message, :code],
      example: %{
        "error" => "Unauthorized",
        "message" => "Invalid API key",
        "code" => "CER_AUTH_001"
      }
    })
  end

  defmodule RateLimitError do
    @moduledoc "Rate limit exceeded error"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "CER Rate Limit Error",
      description: "Error response when rate limit is exceeded",
      type: :object,
      properties: %{
        error: %Schema{type: :string, example: "Too Many Requests"},
        message: %Schema{type: :string},
        code: %Schema{type: :string, example: "CER_RATE_001"},
        retry_after: %Schema{
          type: :integer,
          description: "Seconds to wait before retrying"
        }
      },
      required: [:error, :message, :code, :retry_after]
    })
  end
end
