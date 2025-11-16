defmodule PrismaticWeb.API.OrchestrationView do
  @moduledoc """
  JSON views for Orchestration API responses.

  Provides OpenAPI schema definitions and JSON serialization for all
  orchestration API endpoints.
  """

  alias OpenApiSpex.Schema

  ## Response Schemas

  defmodule SessionResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "SessionResponse",
      description: "Investigation session details",
      type: :object,
      required: [:session_id, :identifier, :identifier_type, :status, :created_at],
      properties: %{
        session_id: %Schema{type: :string, format: :uuid, description: "Unique session identifier"},
        identifier: %Schema{type: :string, description: "Target identifier (email, IČO, etc.)"},
        identifier_type: %Schema{
          type: :string,
          enum: ["email", "ico", "domain", "ip", "phone", "person"],
          description: "Type of identifier"
        },
        status: %Schema{
          type: :string,
          enum: ["initialized", "running", "completed", "archived"],
          description: "Session status"
        },
        priority: %Schema{
          type: :string,
          enum: ["low", "normal", "high", "urgent"],
          description: "Investigation priority"
        },
        metadata: %Schema{type: :object, description: "Additional session metadata"},
        created_at: %Schema{type: :string, format: :"date-time", description: "Session creation timestamp"},
        updated_at: %Schema{type: :string, format: :"date-time", description: "Last update timestamp"}
      },
      example: %{
        session_id: "550e8400-e29b-41d4-a716-446655440000",
        identifier: "jan.novak@example.com",
        identifier_type: "email",
        status: "initialized",
        priority: "high",
        metadata: %{origin: "chatgpt", api_version: "v1"},
        created_at: "2025-11-16T10:30:00Z",
        updated_at: "2025-11-16T10:30:00Z"
      }
    })
  end

  defmodule SessionListResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "SessionListResponse",
      description: "List of investigation sessions",
      type: :object,
      required: [:sessions, :total_count],
      properties: %{
        sessions: %Schema{
          type: :array,
          items: SessionResponse,
          description: "Array of session objects"
        },
        total_count: %Schema{type: :integer, description: "Total number of sessions"},
        page: %Schema{type: :integer, description: "Current page number"},
        page_size: %Schema{type: :integer, description: "Results per page"}
      },
      example: %{
        sessions: [
          %{
            session_id: "550e8400-e29b-41d4-a716-446655440000",
            identifier: "jan.novak@example.com",
            identifier_type: "email",
            status: "running",
            priority: "high",
            created_at: "2025-11-16T10:30:00Z"
          }
        ],
        total_count: 1,
        page: 1,
        page_size: 100
      }
    })
  end

  defmodule JobResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "JobResponse",
      description: "Orchestration job details",
      type: :object,
      required: [:job_id, :session_id, :status, :phase, :created_at],
      properties: %{
        job_id: %Schema{type: :string, format: :uuid, description: "Unique job identifier"},
        session_id: %Schema{type: :string, format: :uuid, description: "Parent session ID"},
        status: %Schema{
          type: :string,
          enum: [
            "pending",
            "initializing",
            "osint_collection",
            "ir_analysis",
            "validation",
            "synthesis",
            "completed",
            "failed",
            "cancelled"
          ],
          description: "Current job status"
        },
        phase: %Schema{type: :string, description: "Current execution phase"},
        progress: %Schema{
          type: :object,
          properties: %{
            completion_pct: %Schema{type: :integer, description: "Completion percentage (0-100)"},
            agents_active: %Schema{
              type: :array,
              items: %Schema{type: :string},
              description: "Currently active agents"
            },
            artifacts_collected: %Schema{type: :integer, description: "Number of artifacts collected"}
          },
          description: "Job progress details"
        },
        created_at: %Schema{type: :string, format: :"date-time", description: "Job creation timestamp"},
        updated_at: %Schema{type: :string, format: :"date-time", description: "Last update timestamp"}
      },
      example: %{
        job_id: "660e8400-e29b-41d4-a716-446655440001",
        session_id: "550e8400-e29b-41d4-a716-446655440000",
        status: "osint_collection",
        phase: "osint_collection",
        progress: %{
          completion_pct: 35,
          agents_active: ["email-intelligence-specialist", "osint-engines-specialist"],
          artifacts_collected: 12
        },
        created_at: "2025-11-16T10:31:00Z",
        updated_at: "2025-11-16T10:32:30Z"
      }
    })
  end

  defmodule JobStatusResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "JobStatusResponse",
      description: "Detailed job status with real-time progress",
      type: :object,
      required: [:job_id, :status, :phase, :completion_pct],
      properties: %{
        job_id: %Schema{type: :string, format: :uuid, description: "Job identifier"},
        status: %Schema{type: :string, description: "Current status"},
        phase: %Schema{type: :string, description: "Current phase"},
        completion_pct: %Schema{type: :integer, description: "Completion percentage"},
        agents_active: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Active agent IDs"
        },
        artifacts_collected: %Schema{type: :integer, description: "Artifacts collected"},
        estimated_completion: %Schema{
          type: :string,
          format: :"date-time",
          description: "Estimated completion time"
        },
        error_message: %Schema{type: :string, description: "Error message if failed"}
      },
      example: %{
        job_id: "660e8400-e29b-41d4-a716-446655440001",
        status: "ir_analysis",
        phase: "ir_analysis",
        completion_pct: 65,
        agents_active: ["risk-intelligence-commander"],
        artifacts_collected: 28,
        estimated_completion: "2025-11-16T10:45:00Z"
      }
    })
  end

  defmodule ArtifactResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ArtifactResponse",
      description: "Investigation artifact (agent output)",
      type: :object,
      required: [:artifact_id, :job_id, :agent_id, :type, :confidence],
      properties: %{
        artifact_id: %Schema{type: :string, format: :uuid, description: "Artifact identifier"},
        job_id: %Schema{type: :string, format: :uuid, description: "Parent job ID"},
        agent_id: %Schema{type: :string, description: "Agent that produced artifact"},
        type: %Schema{
          type: :string,
          enum: ["osint_data", "analysis", "evidence", "metadata"],
          description: "Artifact type"
        },
        data: %Schema{type: :object, description: "Artifact data payload"},
        confidence: %Schema{type: :number, format: :float, description: "Confidence score (0.0-1.0)"},
        timestamp: %Schema{type: :string, format: :"date-time", description: "Creation timestamp"}
      },
      example: %{
        artifact_id: "770e8400-e29b-41d4-a716-446655440002",
        job_id: "660e8400-e29b-41d4-a716-446655440001",
        agent_id: "email-intelligence-specialist",
        type: "osint_data",
        data: %{
          email_breaches: ["LinkedIn 2021", "Adobe 2013"],
          reputation_score: 0.72,
          whois_data: %{registrar: "GoDaddy", created: "2018-03-15"}
        },
        confidence: 0.87,
        timestamp: "2025-11-16T10:32:45Z"
      }
    })
  end

  defmodule ArtifactListResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ArtifactListResponse",
      description: "List of job artifacts",
      type: :object,
      required: [:artifacts, :total_count],
      properties: %{
        artifacts: %Schema{
          type: :array,
          items: ArtifactResponse,
          description: "Array of artifact objects"
        },
        total_count: %Schema{type: :integer, description: "Total artifact count"}
      },
      example: %{
        artifacts: [
          %{
            artifact_id: "770e8400-e29b-41d4-a716-446655440002",
            agent_id: "email-intelligence-specialist",
            type: "osint_data",
            confidence: 0.87
          }
        ],
        total_count: 12
      }
    })
  end

  defmodule ReportResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ReportResponse",
      description: "Final synthesized investigation report",
      type: :object,
      required: [:report_id, :job_id, :summary, :confidence_score],
      properties: %{
        report_id: %Schema{type: :string, format: :uuid, description: "Report identifier"},
        job_id: %Schema{type: :string, format: :uuid, description: "Parent job ID"},
        summary: %Schema{type: :string, description: "Executive summary"},
        sources: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              url: %Schema{type: :string},
              timestamp: %Schema{type: :string}
            }
          },
          description: "Data sources used"
        },
        risk_assessment: %Schema{
          type: :object,
          properties: %{
            level: %Schema{type: :string, enum: ["low", "medium", "high", "critical"]},
            factors: %Schema{type: :array, items: %Schema{type: :string}},
            score: %Schema{type: :number, format: :float}
          },
          description: "Risk assessment details"
        },
        evidence: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              source: %Schema{type: :string},
              severity: %Schema{type: :string}
            }
          },
          description: "Evidence collected"
        },
        recommendations: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              priority: %Schema{type: :string},
              action: %Schema{type: :string}
            }
          },
          description: "Recommended actions"
        },
        confidence_score: %Schema{
          type: :number,
          format: :float,
          description: "Overall confidence (0.0-1.0)"
        },
        generated_at: %Schema{type: :string, format: :"date-time", description: "Report generation time"}
      },
      example: %{
        report_id: "880e8400-e29b-41d4-a716-446655440003",
        job_id: "660e8400-e29b-41d4-a716-446655440001",
        summary:
          "Comprehensive OSINT investigation for jan.novak@example.com. Found 3 breaches, 2 social profiles, medium risk level.",
        sources: [
          %{type: "haveibeenpwned", url: "https://haveibeenpwned.com", timestamp: "2025-11-16T10:32:00Z"},
          %{type: "whois", url: "https://whois.com", timestamp: "2025-11-16T10:33:00Z"}
        ],
        risk_assessment: %{
          level: "medium",
          factors: ["Email exposed in 3 breaches", "Domain registration recent"],
          score: 0.65
        },
        evidence: [
          %{type: "breach", source: "LinkedIn 2021", severity: "high"},
          %{type: "domain", source: "WHOIS", severity: "medium"}
        ],
        recommendations: [
          %{priority: "high", action: "Enable multi-factor authentication"},
          %{priority: "medium", action: "Monitor email for suspicious activity"}
        ],
        confidence_score: 0.85,
        generated_at: "2025-11-16T10:40:00Z"
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response object",
      type: :object,
      required: [:error, :message],
      properties: %{
        error: %Schema{type: :string, description: "Error type"},
        message: %Schema{type: :string, description: "Human-readable error message"},
        details: %Schema{type: :object, description: "Additional error details"},
        request_id: %Schema{type: :string, description: "Request identifier for debugging"}
      },
      example: %{
        error: "not_found",
        message: "Session not found",
        request_id: "req_123456789"
      }
    })
  end

  ## View Functions

  @spec render(term(), term()) :: term()
  def render("session.json", %{session: session}) do
    %{
      session_id: session.session_id,
      identifier: session.identifier,
      identifier_type: session.identifier_type,
      status: session.status,
      priority: session.priority || "normal",
      metadata: session.metadata || %{},
      created_at: format_datetime(session.created_at),
      updated_at: format_datetime(session.updated_at)
    }
  end

  @spec render(term(), term()) :: term()
  def render("sessions.json", %{sessions: sessions}) do
    %{
      sessions: Enum.map(sessions, &render("session.json", %{session: &1})),
      total_count: length(sessions)
    }
  end

  @spec render(term(), term()) :: term()
  def render("job.json", %{job: job}) do
    %{
      job_id: job.job_id,
      session_id: job.session_id,
      status: job.status,
      phase: job.phase || "init",
      progress: job.progress || %{completion_pct: 0},
      created_at: format_datetime(job.created_at),
      updated_at: format_datetime(job.updated_at)
    }
  end

  @spec render(term(), term()) :: term()
  def render("job_status.json", %{status: status}) do
    %{
      job_id: status.job_id,
      status: status.status,
      phase: status.phase,
      completion_pct: status.completion_pct || 0,
      agents_active: status.agents_active || [],
      artifacts_collected: status.artifacts_collected || 0,
      estimated_completion: status.estimated_completion,
      error_message: status.error_message
    }
  end

  @spec render(term(), term()) :: term()
  def render("artifacts.json", %{artifacts: artifacts}) do
    %{
      artifacts:
        Enum.map(artifacts, fn artifact ->
          %{
            artifact_id: artifact.artifact_id,
            job_id: artifact.job_id,
            agent_id: artifact.agent_id,
            type: artifact.type,
            data: artifact.data || %{},
            confidence: artifact.confidence || 0.0,
            timestamp: format_datetime(artifact.timestamp)
          }
        end),
      total_count: length(artifacts)
    }
  end

  @spec render(term(), term()) :: term()
  def render("report.json", %{report: report}) do
    %{
      report_id: report.report_id,
      job_id: report.job_id,
      summary: report.summary,
      sources: report.sources || [],
      risk_assessment: report.risk_assessment || %{},
      evidence: report.evidence || [],
      recommendations: report.recommendations || [],
      confidence_score: report.confidence_score || 0.0,
      generated_at: format_datetime(report.generated_at)
    }
  end

  @spec render(term(), term(), term()) :: term()
  def render("error.json", %{error: error, message: message}) do
    %{
      error: error,
      message: message
    }
  end

  ## Private Helpers

  defp format_datetime(nil), do: nil

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp format_datetime(%NaiveDateTime{} = ndt) do
    NaiveDateTime.to_iso8601(ndt) <> "Z"
  end

  defp format_datetime(dt) when is_binary(dt), do: dt
end
