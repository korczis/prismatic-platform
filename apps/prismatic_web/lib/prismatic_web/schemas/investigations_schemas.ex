defmodule PrismaticWeb.Schemas.InvestigationsSchemas do
  @moduledoc """
  OpenAPI schemas for the Investigations API.

  Provides complete schema definitions for due diligence and M&A investigations,
  including request/response schemas for all investigation endpoints.
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  # ===========================================================================
  # Request Schemas
  # ===========================================================================

  defmodule CreateInvestigationRequest do
    @moduledoc """
    Request schema for creating a new investigation.
    """

    OpenApiSpex.schema(%{
      title: "CreateInvestigationRequest",
      description: "Request to start a new due diligence investigation",
      type: :object,
      properties: %{
        subject: %Schema{
          oneOf: [
            %Schema{type: :string, description: "Subject name as string"},
            %Schema{
              type: :object,
              description: "Structured subject information",
              properties: %{
                name: %Schema{type: :string, description: "Entity name"},
                ico: %Schema{type: :string, description: "Czech ICO (8 digits)", pattern: "^\\d{8}$"},
                country: %Schema{type: :string, description: "ISO 3166-1 alpha-2 country code"}
              },
              required: [:name]
            }
          ],
          description: "Investigation subject - can be a string or structured object"
        }
      },
      required: [:subject],
      example: %{
        "subject" => %{
          "name" => "REDACTED s.r.o.",
          "ico" => "24138819",
          "country" => "CZ"
        }
      }
    })
  end

  # ===========================================================================
  # Response Schemas
  # ===========================================================================

  defmodule InvestigationCreatedResponse do
    @moduledoc """
    Response schema for a newly created investigation.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationCreatedResponse",
      description: "Response when a new investigation is started",
      type: :object,
      properties: %{
        investigation_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Unique investigation identifier"
        },
        status: %Schema{
          type: :string,
          enum: ["running", "queued"],
          description: "Initial investigation status"
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Investigation creation timestamp"
        }
      },
      required: [:investigation_id, :status, :created_at],
      example: %{
        "investigation_id" => "550e8400-e29b-41d4-a716-446655440000",
        "status" => "running",
        "created_at" => "2025-12-26T12:00:00Z"
      }
    })
  end

  defmodule InvestigationSummary do
    @moduledoc """
    Investigation summary with risk assessment.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationSummary",
      description: "Summary of investigation findings and risk assessment",
      type: :object,
      properties: %{
        recommendation: %Schema{
          type: :string,
          enum: ["go", "conditional_go", "caution", "no_go"],
          description: "Overall recommendation"
        },
        overall_risk: %Schema{
          type: :string,
          enum: ["minimal", "low", "medium", "high", "critical"],
          description: "Aggregated risk level"
        },
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Confidence score (0-1)"
        },
        findings_count: %Schema{
          type: :integer,
          minimum: 0,
          description: "Total number of findings"
        },
        critical_flags_count: %Schema{
          type: :integer,
          minimum: 0,
          description: "Number of critical/high-risk findings"
        },
        started_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Investigation start time"
        },
        completed_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Investigation completion time"
        },
        duration_seconds: %Schema{
          type: :integer,
          description: "Total investigation duration in seconds"
        }
      },
      required: [:recommendation, :overall_risk, :confidence, :findings_count]
    })
  end

  defmodule Finding do
    @moduledoc """
    Individual investigation finding.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationFinding",
      description: "A single finding from the investigation",
      type: :object,
      properties: %{
        id: %Schema{type: :string, description: "Finding unique identifier"},
        title: %Schema{type: :string, description: "Finding title"},
        description: %Schema{type: :string, description: "Detailed description"},
        category: %Schema{
          type: :string,
          enum: ["identity", "financial", "legal", "regulatory", "reputational", "operational"],
          description: "Finding category"
        },
        risk_level: %Schema{
          type: :string,
          enum: ["info", "low", "medium", "high", "critical"],
          description: "Risk level of this finding"
        },
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0,
          maximum: 1,
          description: "Confidence in this finding"
        },
        source: %Schema{type: :string, description: "Data source for this finding"},
        evidence: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Supporting evidence"
        },
        discovered_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "When this finding was discovered"
        }
      },
      required: [:id, :title, :category, :risk_level, :confidence]
    })
  end

  defmodule InvestigationRunningResponse do
    @moduledoc """
    Response for an investigation still in progress.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationRunningResponse",
      description: "Response when investigation is still running",
      type: :object,
      properties: %{
        investigation_id: %Schema{type: :string, format: :uuid},
        status: %Schema{type: :string, enum: ["running"]},
        message: %Schema{type: :string, description: "Status message"},
        progress: %Schema{
          type: :object,
          properties: %{
            phase: %Schema{type: :string, description: "Current phase"},
            percentage: %Schema{type: :integer, minimum: 0, maximum: 100}
          }
        }
      },
      required: [:investigation_id, :status, :message],
      example: %{
        "investigation_id" => "550e8400-e29b-41d4-a716-446655440000",
        "status" => "running",
        "message" => "Investigation in progress. Findings will be available upon completion.",
        "progress" => %{
          "phase" => "data_collection",
          "percentage" => 45
        }
      }
    })
  end

  defmodule InvestigationCompletedResponse do
    @moduledoc """
    Response for a completed investigation.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationCompletedResponse",
      description: "Response when investigation is completed with full results",
      type: :object,
      properties: %{
        investigation_id: %Schema{type: :string, format: :uuid},
        status: %Schema{type: :string, enum: ["completed"]},
        subject: %Schema{type: :string, description: "Investigation subject"},
        summary: InvestigationSummary,
        critical_flags: %Schema{
          type: :array,
          items: Finding,
          description: "High-risk or critical findings"
        },
        providers_used: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Data providers used in the investigation"
        }
      },
      required: [:investigation_id, :status, :summary],
      example: %{
        "investigation_id" => "550e8400-e29b-41d4-a716-446655440000",
        "status" => "completed",
        "subject" => "REDACTED s.r.o.",
        "summary" => %{
          "recommendation" => "conditional_go",
          "overall_risk" => "medium",
          "confidence" => 0.87,
          "findings_count" => 5,
          "critical_flags_count" => 1,
          "started_at" => "2025-12-26T12:00:00Z",
          "completed_at" => "2025-12-26T12:05:00Z",
          "duration_seconds" => 300
        },
        "critical_flags" => [
          %{
            "id" => "flag-123",
            "title" => "Outstanding Tax Liability",
            "category" => "financial",
            "risk_level" => "high",
            "confidence" => 0.95,
            "source" => "financial_registry"
          }
        ],
        "providers_used" => ["ares", "justice_portal", "isir"]
      }
    })
  end

  # ===========================================================================
  # Error Schemas
  # ===========================================================================

  defmodule InvestigationError do
    @moduledoc """
    Error response for investigation endpoints.
    """

    OpenApiSpex.schema(%{
      title: "InvestigationError",
      description: "Error response from investigation endpoints",
      type: :object,
      properties: %{
        error: %Schema{type: :string, description: "Error message"},
        code: %Schema{type: :string, description: "Error code"},
        details: %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional error details"
        }
      },
      required: [:error],
      example: %{
        "error" => "Investigation not found",
        "code" => "NOT_FOUND"
      }
    })
  end
end
