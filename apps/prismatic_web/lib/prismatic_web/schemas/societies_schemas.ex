defmodule PrismaticWeb.Schemas.SocietiesSchemas do
  @moduledoc """
  OpenAPI schemas for Societies API endpoints.

  Defines request and response schemas for all society-related API operations
  including societies, members, tasks, and runtime management.
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  defmodule Society do
    @moduledoc "Society schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "Society",
      description: "An agent society for coordinated multi-agent operations",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Unique society identifier"},
        name: %Schema{type: :string, description: "Society name"},
        type: %Schema{type: :string, enum: ["osint", "threat", "compliance", "custom"], description: "Society type"},
        status: %Schema{
          type: :string,
          enum: ["created", "active", "idle", "paused", "archived"],
          description: "Society status"
        },
        description: %Schema{type: :string, description: "Society description", nullable: true},
        goals: %Schema{type: :array, items: %Schema{type: :string}, description: "Society goals"},
        capabilities: %Schema{type: :array, items: %Schema{type: :string}, description: "Society capabilities"},
        configuration: %Schema{type: :object, description: "Society configuration"},
        metadata: %Schema{type: :object, description: "Society metadata"},
        total_tasks: %Schema{type: :integer, description: "Total number of tasks"},
        completed_tasks: %Schema{type: :integer, description: "Number of completed tasks"},
        failed_tasks: %Schema{type: :integer, description: "Number of failed tasks"},
        avg_completion_time_ms: %Schema{
          type: :number,
          description: "Average task completion time in milliseconds",
          nullable: true
        },
        last_active_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Last activity timestamp",
          nullable: true
        },
        inserted_at: %Schema{type: :string, format: :"date-time", description: "Creation timestamp"},
        updated_at: %Schema{type: :string, format: :"date-time", description: "Last update timestamp"}
      },
      required: [:id, :name, :type, :status],
      example: %{
        id: "01234567-89ab-cdef-0123-456789abcdef",
        name: "OSINT Alpha Team",
        type: "osint",
        status: "active",
        description: "Primary OSINT investigation unit",
        goals: ["Gather intelligence", "Analyze threats", "Generate reports"],
        capabilities: ["osint", "analysis", "reporting"],
        configuration: %{},
        metadata: %{},
        total_tasks: 15,
        completed_tasks: 12,
        failed_tasks: 1,
        avg_completion_time_ms: 3_600_000,
        last_active_at: "2024-01-01T12:00:00Z",
        inserted_at: "2024-01-01T10:00:00Z",
        updated_at: "2024-01-01T12:00:00Z"
      }
    })
  end

  defmodule SocietyMember do
    @moduledoc "Society member schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "SocietyMember",
      description: "An agent member of a society",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Unique member identifier"},
        society_id: %Schema{type: :string, format: :uuid, description: "Society identifier"},
        agent_id: %Schema{type: :string, description: "Agent identifier"},
        role: %Schema{
          type: :string,
          enum: ["leader", "specialist", "worker", "advisor", "observer"],
          description: "Member role"
        },
        status: %Schema{
          type: :string,
          enum: ["active", "inactive", "busy", "unavailable"],
          description: "Member status"
        },
        capabilities: %Schema{type: :array, items: %Schema{type: :string}, description: "Member capabilities"},
        configuration: %Schema{type: :object, description: "Member configuration"},
        tasks_completed: %Schema{type: :integer, description: "Number of completed tasks"},
        tasks_failed: %Schema{type: :integer, description: "Number of failed tasks"},
        contribution_score: %Schema{type: :number, description: "Contribution score (0.0-1.0)", nullable: true},
        joined_at: %Schema{type: :string, format: :"date-time", description: "Join timestamp"},
        last_active_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Last activity timestamp",
          nullable: true
        },
        inserted_at: %Schema{type: :string, format: :"date-time", description: "Creation timestamp"},
        updated_at: %Schema{type: :string, format: :"date-time", description: "Last update timestamp"}
      },
      required: [:id, :society_id, :agent_id, :role, :status],
      example: %{
        id: "01234567-89ab-cdef-0123-456789abcdef",
        society_id: "01234567-89ab-cdef-0123-456789abcdef",
        agent_id: "osint-analyst-001",
        role: "specialist",
        status: "active",
        capabilities: ["osint", "analysis"],
        configuration: %{},
        tasks_completed: 5,
        tasks_failed: 0,
        contribution_score: 0.85,
        joined_at: "2024-01-01T10:00:00Z",
        last_active_at: "2024-01-01T12:00:00Z",
        inserted_at: "2024-01-01T10:00:00Z",
        updated_at: "2024-01-01T12:00:00Z"
      }
    })
  end

  defmodule SocietyTask do
    @moduledoc "Society task schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "SocietyTask",
      description: "A task assigned to a society",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Unique task identifier"},
        society_id: %Schema{type: :string, format: :uuid, description: "Society identifier"},
        title: %Schema{type: :string, description: "Task title"},
        description: %Schema{type: :string, description: "Task description", nullable: true},
        status: %Schema{
          type: :string,
          enum: ["pending", "planning", "in_progress", "review", "completed", "failed", "cancelled"],
          description: "Task status"
        },
        priority: %Schema{type: :string, enum: ["critical", "high", "normal", "low"], description: "Task priority"},
        requirements: %Schema{type: :object, description: "Task requirements"},
        plan: %Schema{type: :object, description: "Execution plan", nullable: true},
        result: %Schema{type: :object, description: "Task result", nullable: true},
        assigned_members: %Schema{type: :array, items: %Schema{type: :string}, description: "Assigned member IDs"},
        dependencies: %Schema{
          type: :array,
          items: %Schema{type: :string, format: :uuid},
          description: "Task dependencies"
        },
        progress_percentage: %Schema{type: :integer, minimum: 0, maximum: 100, description: "Progress percentage"},
        estimated_duration_ms: %Schema{
          type: :integer,
          description: "Estimated duration in milliseconds",
          nullable: true
        },
        actual_duration_ms: %Schema{type: :integer, description: "Actual duration in milliseconds", nullable: true},
        started_at: %Schema{type: :string, format: :"date-time", description: "Start timestamp", nullable: true},
        completed_at: %Schema{type: :string, format: :"date-time", description: "Completion timestamp", nullable: true},
        inserted_at: %Schema{type: :string, format: :"date-time", description: "Creation timestamp"},
        updated_at: %Schema{type: :string, format: :"date-time", description: "Last update timestamp"}
      },
      required: [:id, :society_id, :title, :status, :priority],
      example: %{
        id: "01234567-89ab-cdef-0123-456789abcdef",
        society_id: "01234567-89ab-cdef-0123-456789abcdef",
        title: "Corporate Intelligence Investigation",
        description: "Comprehensive investigation of target corporation",
        status: "in_progress",
        priority: "high",
        requirements: %{
          type: "investigation",
          target: "Acme Corp",
          scope: ["financial", "legal"]
        },
        plan: %{
          phases: ["analysis", "collection", "synthesis"],
          estimated_hours: 8
        },
        result: nil,
        assigned_members: ["osint-analyst-001", "data-collector-001"],
        dependencies: [],
        progress_percentage: 45,
        estimated_duration_ms: 28_800_000,
        actual_duration_ms: nil,
        started_at: "2024-01-01T10:00:00Z",
        completed_at: nil,
        inserted_at: "2024-01-01T09:00:00Z",
        updated_at: "2024-01-01T11:00:00Z"
      }
    })
  end

  defmodule CreateSocietyRequest do
    @moduledoc "Create society request schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "CreateSocietyRequest",
      description: "Request body for creating a new society",
      type: :object,
      properties: %{
        society: %Schema{
          type: :object,
          properties: %{
            name: %Schema{type: :string, description: "Society name"},
            type: %Schema{type: :string, enum: ["osint", "threat", "compliance", "custom"], description: "Society type"},
            description: %Schema{type: :string, description: "Society description", nullable: true},
            goals: %Schema{type: :array, items: %Schema{type: :string}, description: "Society goals"},
            capabilities: %Schema{type: :array, items: %Schema{type: :string}, description: "Society capabilities"}
          },
          required: [:name, :type]
        }
      },
      required: [:society],
      example: %{
        society: %{
          name: "OSINT Alpha Team",
          type: "osint",
          description: "Primary OSINT investigation unit",
          goals: ["Gather intelligence", "Analyze threats"],
          capabilities: ["osint", "analysis", "reporting"]
        }
      }
    })
  end

  defmodule UpdateSocietyRequest do
    @moduledoc "Update society request schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "UpdateSocietyRequest",
      description: "Request body for updating a society",
      type: :object,
      properties: %{
        society: %Schema{
          type: :object,
          properties: %{
            name: %Schema{type: :string, description: "Society name"},
            description: %Schema{type: :string, description: "Society description", nullable: true},
            status: %Schema{
              type: :string,
              enum: ["created", "active", "idle", "paused", "archived"],
              description: "Society status"
            },
            goals: %Schema{type: :array, items: %Schema{type: :string}, description: "Society goals"},
            capabilities: %Schema{type: :array, items: %Schema{type: :string}, description: "Society capabilities"},
            configuration: %Schema{type: :object, description: "Society configuration"},
            metadata: %Schema{type: :object, description: "Society metadata"}
          }
        }
      },
      required: [:society]
    })
  end

  defmodule AddMemberRequest do
    @moduledoc "Add member request schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "AddMemberRequest",
      description: "Request body for adding a member to a society",
      type: :object,
      properties: %{
        agent_id: %Schema{type: :string, description: "Agent identifier"},
        role: %Schema{
          type: :string,
          enum: ["leader", "specialist", "worker", "advisor", "observer"],
          description: "Member role"
        }
      },
      required: [:agent_id, :role],
      example: %{
        agent_id: "osint-analyst-001",
        role: "specialist"
      }
    })
  end

  defmodule StartInvestigationRequest do
    @moduledoc "Start investigation request schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "StartInvestigationRequest",
      description: "Request body for starting an investigation",
      type: :object,
      properties: %{
        topic: %Schema{type: :string, description: "Investigation topic"},
        target: %Schema{type: :string, description: "Investigation target", nullable: true},
        scope: %Schema{type: :array, items: %Schema{type: :string}, description: "Investigation scope"},
        priority: %Schema{
          type: :string,
          enum: ["critical", "high", "normal", "low"],
          description: "Investigation priority"
        },
        deadline: %Schema{type: :string, format: :"date-time", description: "Investigation deadline", nullable: true}
      },
      required: [:topic],
      example: %{
        topic: "Corporate Intelligence Gathering",
        target: "Acme Corporation",
        scope: ["financial", "legal", "operational"],
        priority: "high",
        deadline: "2024-01-07T12:00:00Z"
      }
    })
  end

  defmodule SocietiesResponse do
    @moduledoc "Societies list response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "SocietiesResponse",
      description: "Response containing a list of societies",
      type: :object,
      properties: %{
        data: %Schema{type: :array, items: Society, description: "List of societies"},
        stats: %Schema{type: :object, description: "Society statistics"},
        count: %Schema{type: :integer, description: "Number of societies returned"}
      },
      required: [:data, :count]
    })
  end

  defmodule SocietyResponse do
    @moduledoc "Single society response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "SocietyResponse",
      description: "Response containing a single society",
      type: :object,
      properties: %{
        data: Society,
        stats: %Schema{type: :object, description: "Society statistics", nullable: true}
      },
      required: [:data]
    })
  end

  defmodule MembersResponse do
    @moduledoc "Society members response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "MembersResponse",
      description: "Response containing society members",
      type: :object,
      properties: %{
        data: %Schema{type: :array, items: SocietyMember, description: "List of society members"},
        count: %Schema{type: :integer, description: "Number of members returned"}
      },
      required: [:data, :count]
    })
  end

  defmodule MemberResponse do
    @moduledoc "Single member response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "MemberResponse",
      description: "Response containing a single society member",
      type: :object,
      properties: %{
        data: SocietyMember
      },
      required: [:data]
    })
  end

  defmodule TasksResponse do
    @moduledoc "Society tasks response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "TasksResponse",
      description: "Response containing society tasks",
      type: :object,
      properties: %{
        data: %Schema{type: :array, items: SocietyTask, description: "List of society tasks"},
        count: %Schema{type: :integer, description: "Number of tasks returned"}
      },
      required: [:data, :count]
    })
  end

  defmodule InvestigationResponse do
    @moduledoc "Investigation response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "InvestigationResponse",
      description: "Response containing investigation details",
      type: :object,
      properties: %{
        data: SocietyTask
      },
      required: [:data]
    })
  end

  defmodule RuntimeResponse do
    @moduledoc "Runtime status response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "RuntimeResponse",
      description: "Response containing society runtime status",
      type: :object,
      properties: %{
        society_id: %Schema{type: :string, format: :uuid, description: "Society identifier"},
        status: %Schema{type: :string, enum: ["running", "stopped"], description: "Runtime status"},
        pid: %Schema{type: :string, description: "Process identifier", nullable: true},
        started_at: %Schema{type: :string, format: :"date-time", description: "Start timestamp", nullable: true},
        stopped_at: %Schema{type: :string, format: :"date-time", description: "Stop timestamp", nullable: true}
      },
      required: [:society_id, :status],
      example: %{
        society_id: "01234567-89ab-cdef-0123-456789abcdef",
        status: "running",
        pid: "#PID<0.123.0>",
        started_at: "2024-01-01T12:00:00Z"
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc "Error response schema"

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "Error response",
      type: :object,
      properties: %{
        error: %Schema{type: :string, description: "Error message"},
        details: %Schema{type: :object, description: "Error details", nullable: true}
      },
      required: [:error],
      example: %{
        error: "Validation failed",
        details: %{
          name: ["can't be blank"],
          type: ["is invalid"]
        }
      }
    })
  end
end
