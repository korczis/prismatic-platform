defmodule PrismaticWeb.API.OrchestrationView do
  @moduledoc """
  JSON views for orchestration API.
  """

  use PrismaticWeb, :controller
  alias OpenApiSpex.Schema

  ## Session Schemas

  defmodule SessionResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "SessionResponse",
      description: "Orchestration session",
      type: :object,
      properties: %{
        session_id: %Schema{type: :string, description: "Session identifier"},
        identifier: %Schema{type: :string, description: "Target identifier"},
        identifier_type: %Schema{type: :string, description: "Identifier type"},
        status: %Schema{type: :string, description: "Session status"},
        priority: %Schema{type: :string, description: "Priority level"},
        created_at: %Schema{type: :string, format: :datetime, description: "Creation timestamp"},
        updated_at: %Schema{type: :string, format: :datetime, description: "Last update timestamp"}
      },
      required: [:session_id, :identifier, :identifier_type, :status],
      example: %{
        session_id: "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
        identifier: "example@email.com",
        identifier_type: "email",
        status: "initialized",
        priority: "high",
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
      description: "List of sessions",
      type: :array,
      items: SessionResponse
    })
  end

  ## Job Schemas

  defmodule JobResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "JobResponse",
      description: "Orchestration job",
      type: :object,
      properties: %{
        job_id: %Schema{type: :string, description: "Job identifier"},
        session_id: %Schema{type: :string, description: "Parent session ID"},
        status: %Schema{type: :string, description: "Job status"},
        phase: %Schema{type: :string, description: "Current execution phase"},
        created_at: %Schema{type: :string, format: :datetime, description: "Creation timestamp"}
      },
      required: [:job_id, :session_id, :status, :phase],
      example: %{
        job_id: "b2c3d4e5-f6a7-8901-bcde-f12345678901",
        session_id: "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
        status: "pending",
        phase: "init",
        created_at: "2025-11-16T10:35:00Z"
      }
    })
  end

  defmodule JobStatusResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "JobStatusResponse",
      description: "Detailed job status and progress",
      type: :object,
      properties: %{
        job_id: %Schema{type: :string, description: "Job identifier"},
        session_id: %Schema{type: :string, description: "Parent session ID"},
        status: %Schema{type: :string, description: "Job status"},
        phase: %Schema{type: :string, description: "Current phase"},
        completion_pct: %Schema{type: :integer, description: "Completion percentage (0-100)"},
        agents_active: %Schema{type: :array, items: %Schema{type: :string}, description: "Active agent IDs"},
        agents_completed: %Schema{type: :array, items: %Schema{type: :string}, description: "Completed agent IDs"},
        artifacts_collected: %Schema{type: :integer, description: "Number of artifacts collected"},
        error_message: %Schema{type: :string, description: "Error message if failed", nullable: true}
      },
      required: [:job_id, :session_id, :status, :phase, :completion_pct],
      example: %{
        job_id: "b2c3d4e5-f6a7-8901-bcde-f12345678901",
        session_id: "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
        status: "running",
        phase: "osint_collection",
        completion_pct: 35,
        agents_active: ["email-intelligence-specialist", "osint-engines-specialist"],
        agents_completed: [],
        artifacts_collected: 12,
        error_message: nil
      }
    })
  end

  ## Artifact Schemas

  defmodule ArtifactResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ArtifactResponse",
      description: "Job artifact (OSINT data, analysis, evidence)",
      type: :object,
      properties: %{
        artifact_id: %Schema{type: :string, description: "Artifact identifier"},
        job_id: %Schema{type: :string, description: "Parent job ID"},
        type: %Schema{type: :string, description: "Artifact type"},
        agent_id: %Schema{type: :string, description: "Agent that produced artifact"},
        confidence: %Schema{type: :number, format: :float, description: "Confidence score (0.0-1.0)"},
        data: %Schema{type: :object, description: "Artifact data"},
        created_at: %Schema{type: :string, format: :datetime, description: "Creation timestamp"}
      },
      required: [:artifact_id, :job_id, :type, :agent_id, :confidence, :data],
      example: %{
        artifact_id: "c3d4e5f6-a7b8-9012-cdef-123456789012",
        job_id: "b2c3d4e5-f6a7-8901-bcde-f12345678901",
        type: "osint_data",
        agent_id: "email-intelligence-specialist",
        confidence: 0.87,
        data: %{
          domain_info: %{registrar: "Example Registrar"},
          email_breaches: ["LinkedIn 2021", "Adobe 2013"]
        },
        created_at: "2025-11-16T10:40:00Z"
      }
    })
  end

  defmodule ArtifactListResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ArtifactListResponse",
      description: "List of artifacts",
      type: :array,
      items: ArtifactResponse
    })
  end

  ## Report Schemas

  defmodule ReportResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ReportResponse",
      description: "Final synthesized report",
      type: :object,
      properties: %{
        report_id: %Schema{type: :string, description: "Report identifier"},
        job_id: %Schema{type: :string, description: "Parent job ID"},
        summary: %Schema{type: :string, description: "Executive summary"},
        sources: %Schema{type: :array, items: %Schema{type: :object}, description: "Data sources"},
        risk_assessment: %Schema{type: :object, description: "Risk assessment"},
        evidence: %Schema{type: :array, items: %Schema{type: :object}, description: "Evidence items"},
        recommendations: %Schema{type: :array, items: %Schema{type: :object}, description: "Recommendations"},
        confidence_score: %Schema{type: :number, format: :float, description: "Overall confidence (0.0-1.0)"},
        generated_at: %Schema{type: :string, format: :datetime, description: "Generation timestamp"}
      },
      required: [:report_id, :job_id, :summary, :confidence_score],
      example: %{
        report_id: "d4e5f6a7-b8c9-0123-def1-234567890123",
        job_id: "b2c3d4e5-f6a7-8901-bcde-f12345678901",
        summary: "Comprehensive OSINT investigation completed. Found 3 email breaches, 2 social profiles.",
        sources: [
          %{type: "haveibeenpwned", url: "https://...", timestamp: "2025-11-16T10:40:00Z"}
        ],
        risk_assessment: %{
          level: "medium",
          score: 0.65,
          factors: ["Email exposed in 3 breaches", "Domain registration recent"]
        },
        evidence: [
          %{type: "breach", source: "LinkedIn 2021", severity: "high"}
        ],
        recommendations: [
          %{priority: "high", action: "Enable multi-factor authentication"}
        ],
        confidence_score: 0.85,
        generated_at: "2025-11-16T10:45:00Z"
      }
    })
  end

  ## Error Schemas

  defmodule ErrorResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response",
      type: :object,
      properties: %{
        message: %Schema{type: :string, description: "Error message"},
        errors: %Schema{type: :object, description: "Validation errors", nullable: true}
      },
      required: [:message],
      example: %{
        message: "Session not found"
      }
    })
  end

  ## View Functions

  def render("session.json", %{session: session}) do
    session
  end

  def render("sessions.json", %{sessions: sessions}) do
    sessions
  end

  def render("job.json", %{job: job}) do
    job
  end

  def render("job_status.json", %{status: status}) do
    status
  end

  def render("artifacts.json", %{artifacts: artifacts}) do
    artifacts
  end

  def render("report.json", %{report: report}) do
    report
  end

  def render("error.json", %{message: message}) do
    %{message: message}
  end

  def render("error.json", %{message: message, errors: errors}) do
    %{message: message, errors: errors}
  end
end
