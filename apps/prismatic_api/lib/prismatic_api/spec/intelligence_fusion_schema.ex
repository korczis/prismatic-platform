defmodule PrismaticApi.Spec.IntelligenceFusionSchema do
  @moduledoc """
  Enhanced OpenAPI schema definitions for Intelligence Fusion endpoints.

  Provides detailed schema definitions, error responses, and interactive examples
  specifically for the Intelligence Fusion API endpoints to enhance the SwaggerUI
  documentation experience.
  """

  alias OpenApiSpex.Schema

  @doc """
  Entity schema for starting intelligence sessions.
  """
  def entity_schema do
    %Schema{
      type: :object,
      title: "Intelligence Entity",
      description: "Entity to investigate in the intelligence fusion workflow",
      properties: %{
        "type" => %Schema{
          type: :string,
          enum: ["company", "person", "domain"],
          description: "Type of entity to investigate",
          example: "company"
        },
        "identifier" => %Schema{
          type: :string,
          description: "Entity identifier (company name, person name, or domain)",
          example: "Navigara s.r.o.",
          minLength: 1,
          maxLength: 500
        }
      },
      required: ["type", "identifier"],
      example: %{
        "type" => "company",
        "identifier" => "Navigara s.r.o."
      }
    }
  end

  @doc """
  Session state schema for session status responses.
  """
  def session_state_schema do
    %Schema{
      type: :object,
      title: "Intelligence Session State",
      description: "Complete state of an intelligence fusion session",
      properties: %{
        "session_id" => %Schema{
          type: :string,
          format: "uuid",
          description: "Unique session identifier",
          example: "550e8400-e29b-41d4-a716-446655440000"
        },
        "entity" => entity_schema(),
        "status" => %Schema{
          type: :string,
          enum: [
            "initializing",
            "osint_running",
            "dd_processing",
            "academy_generating",
            "complete"
          ],
          description: "Current workflow phase",
          example: "osint_running"
        },
        "osint_results" => %Schema{
          type: :object,
          additionalProperties: true,
          description: "OSINT tool execution results keyed by tool name",
          example: %{
            "czech-ares" => %{
              "status" => "complete",
              "findings" => ["Company registered", "Active status"]
            }
          }
        },
        "dd_entity_id" => %Schema{
          type: :string,
          format: "uuid",
          nullable: true,
          description: "DD entity UUID if created",
          example: "660e8400-e29b-41d4-a716-446655440001"
        },
        "academy_cases" => %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Generated Academy learning case IDs",
          example: ["case-osint-analysis-123", "case-entity-investigation-456"]
        },
        "evidence_chain" => %Schema{
          type: :array,
          items: evidence_event_schema(),
          description: "Complete event history with provenance",
          example: [
            %{
              "event_type" => "phase_started",
              "phase" => "osint_running",
              "timestamp" => "2026-02-27T10:30:00Z",
              "metadata" => %{}
            }
          ]
        },
        "started_at" => %Schema{
          type: :string,
          format: "date-time",
          description: "Session start timestamp",
          example: "2026-02-27T10:00:00Z"
        },
        "updated_at" => %Schema{
          type: :string,
          format: "date-time",
          description: "Last update timestamp",
          example: "2026-02-27T10:30:00Z"
        }
      },
      required: ["session_id", "entity", "status", "started_at", "updated_at"],
      example: %{
        "session_id" => "550e8400-e29b-41d4-a716-446655440000",
        "entity" => %{
          "type" => "company",
          "identifier" => "Navigara s.r.o."
        },
        "status" => "osint_running",
        "osint_results" => %{
          "czech-ares" => %{
            "status" => "complete",
            "findings" => ["Company registered", "Active status"]
          }
        },
        "dd_entity_id" => nil,
        "academy_cases" => [],
        "evidence_chain" => [
          %{
            "event_type" => "phase_started",
            "phase" => "osint_running",
            "timestamp" => "2026-02-27T10:30:00Z"
          }
        ],
        "started_at" => "2026-02-27T10:00:00Z",
        "updated_at" => "2026-02-27T10:30:00Z"
      }
    }
  end

  @doc """
  Session summary schema for list operations.
  """
  def session_summary_schema do
    %Schema{
      type: :object,
      title: "Intelligence Session Summary",
      description: "Summary information for session listings",
      properties: %{
        "session_id" => %Schema{
          type: :string,
          format: "uuid",
          description: "Unique session identifier"
        },
        "entity" => entity_schema(),
        "status" => %Schema{
          type: :string,
          enum: [
            "initializing",
            "osint_running",
            "dd_processing",
            "academy_generating",
            "complete"
          ],
          description: "Current workflow phase"
        },
        "started_at" => %Schema{
          type: :string,
          format: "date-time",
          description: "Session start timestamp"
        },
        "updated_at" => %Schema{
          type: :string,
          format: "date-time",
          description: "Last update timestamp"
        }
      },
      required: ["session_id", "entity", "status", "started_at", "updated_at"],
      example: %{
        "session_id" => "550e8400-e29b-41d4-a716-446655440000",
        "entity" => %{"type" => "company", "identifier" => "Navigara s.r.o."},
        "status" => "complete",
        "started_at" => "2026-02-27T09:00:00Z",
        "updated_at" => "2026-02-27T10:45:00Z"
      }
    }
  end

  @doc """
  Statistics schema for system metrics.
  """
  def statistics_schema do
    %Schema{
      type: :object,
      title: "Intelligence Fusion Statistics",
      description: "System-wide statistics and metrics",
      properties: %{
        "active_sessions" => %Schema{
          type: :integer,
          description: "Number of currently active sessions",
          example: 5,
          minimum: 0
        },
        "total_sessions" => %Schema{
          type: :integer,
          description: "Total sessions started (lifetime)",
          example: 250,
          minimum: 0
        },
        "sessions_by_status" => %Schema{
          type: :object,
          description: "Count of sessions in each phase",
          properties: %{
            "initializing" => %Schema{type: :integer, minimum: 0},
            "osint_running" => %Schema{type: :integer, minimum: 0},
            "dd_processing" => %Schema{type: :integer, minimum: 0},
            "academy_generating" => %Schema{type: :integer, minimum: 0},
            "complete" => %Schema{type: :integer, minimum: 0}
          },
          example: %{
            "initializing" => 1,
            "osint_running" => 2,
            "dd_processing" => 1,
            "academy_generating" => 1,
            "complete" => 200
          }
        },
        "sessions_by_entity_type" => %Schema{
          type: :object,
          description: "Count of sessions by entity type",
          properties: %{
            "company" => %Schema{type: :integer, minimum: 0},
            "person" => %Schema{type: :integer, minimum: 0},
            "domain" => %Schema{type: :integer, minimum: 0}
          },
          example: %{
            "company" => 180,
            "person" => 60,
            "domain" => 10
          }
        },
        "average_completion_time" => %Schema{
          type: :number,
          description: "Average time to complete workflow (milliseconds)",
          example: 45_000.5,
          minimum: 0
        },
        "success_rate" => %Schema{
          type: :number,
          description: "Percentage of sessions completing successfully",
          example: 95.5,
          minimum: 0,
          maximum: 100
        }
      },
      required: ["active_sessions", "total_sessions", "sessions_by_status", "success_rate"],
      example: %{
        "active_sessions" => 5,
        "total_sessions" => 250,
        "sessions_by_status" => %{
          "initializing" => 1,
          "osint_running" => 2,
          "dd_processing" => 1,
          "academy_generating" => 1,
          "complete" => 200
        },
        "sessions_by_entity_type" => %{
          "company" => 180,
          "person" => 60,
          "domain" => 10
        },
        "average_completion_time" => 45_000.5,
        "success_rate" => 95.5
      }
    }
  end

  @doc """
  Enhanced error response schema with Intelligence Fusion specific error codes.
  """
  def intelligence_fusion_error_schema do
    %Schema{
      type: :object,
      title: "Intelligence Fusion Error Response",
      description: "Error response with Intelligence Fusion specific codes and details",
      properties: %{
        "ok" => %Schema{type: :boolean, enum: [false]},
        "error" => %Schema{type: :string, description: "Error message"},
        "code" => %Schema{
          type: :string,
          enum: [
            "INVALID_ENTITY",
            "SESSION_NOT_FOUND",
            "INVALID_SESSION_STATE",
            "WORKFLOW_ERROR",
            "OSINT_FAILURE",
            "DD_INTEGRATION_ERROR",
            "ACADEMY_GENERATION_ERROR",
            "TIMEOUT_ERROR",
            "RESOURCE_LIMIT_EXCEEDED"
          ],
          description: "Specific error code for Intelligence Fusion operations"
        },
        "details" => %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional error context and debugging information"
        }
      },
      required: ["ok", "error", "code"],
      examples: %{
        "invalid_entity" => %{
          summary: "Invalid Entity Error",
          value: %{
            "ok" => false,
            "error" => "Entity must contain :type and :identifier fields",
            "code" => "INVALID_ENTITY",
            "details" => %{
              "received" => %{"name" => "test"},
              "required_fields" => ["type", "identifier"]
            }
          }
        },
        "session_not_found" => %{
          summary: "Session Not Found",
          value: %{
            "ok" => false,
            "error" => "Session not found",
            "code" => "SESSION_NOT_FOUND",
            "details" => %{
              "session_id" => "invalid-session-id"
            }
          }
        },
        "workflow_error" => %{
          summary: "Workflow Phase Error",
          value: %{
            "ok" => false,
            "error" => "Cannot advance from current phase",
            "code" => "INVALID_SESSION_STATE",
            "details" => %{
              "current_phase" => "complete",
              "requested_action" => "trigger_next_phase"
            }
          }
        }
      }
    }
  end

  @doc """
  Session ID parameter schema for path/query parameters.
  """
  def session_id_parameter_schema do
    %Schema{
      type: :string,
      format: "uuid",
      description: "UUID identifying the intelligence session",
      example: "550e8400-e29b-41d4-a716-446655440000",
      pattern: "^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"
    }
  end

  # Private helper schemas

  defp evidence_event_schema do
    %Schema{
      type: :object,
      title: "Evidence Event",
      description: "Individual event in the evidence chain",
      properties: %{
        "event_type" => %Schema{
          type: :string,
          description: "Type of event",
          example: "phase_started"
        },
        "phase" => %Schema{
          type: :string,
          description: "Workflow phase",
          example: "osint_running"
        },
        "timestamp" => %Schema{
          type: :string,
          format: "date-time",
          description: "Event timestamp",
          example: "2026-02-27T10:30:00Z"
        },
        "metadata" => %Schema{
          type: :object,
          additionalProperties: true,
          description: "Additional event metadata"
        }
      },
      required: ["event_type", "timestamp"]
    }
  end
end
