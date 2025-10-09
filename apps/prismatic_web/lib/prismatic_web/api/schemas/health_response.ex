defmodule PrismaticWeb.API.Schemas.HealthResponse do
  @moduledoc """
  OpenApiSpex schema for health check response.

  Returns the health status of the validation orchestrator and all adapters.

  ## Example

      {
        "status": "healthy",
        "active_sessions": 5,
        "total_sessions": 142,
        "adapter_states": {
          "prolog": "initialized",
          "lean": "initialized",
          "nabla": "initialized"
        }
      }
  """

  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "HealthResponse",
    description: "Health status of the validation orchestrator",
    type: :object,
    properties: %{
      status: %Schema{
        type: :string,
        description: "Overall health status",
        enum: ["healthy", "degraded", "unhealthy"],
        example: "healthy"
      },
      active_sessions: %Schema{
        type: :integer,
        description: "Number of currently active validation sessions",
        example: 5
      },
      total_sessions: %Schema{
        type: :integer,
        description: "Total number of sessions processed",
        example: 142
      },
      adapter_states: %Schema{
        type: :object,
        description: "Status of each validation adapter",
        properties: %{
          prolog: %Schema{
            type: :string,
            description: "Prolog adapter state",
            example: "initialized"
          },
          lean: %Schema{
            type: :string,
            description: "Lean4 adapter state",
            example: "initialized"
          },
          nabla: %Schema{
            type: :string,
            description: "Nabla adapter state",
            example: "initialized"
          }
        }
      }
    },
    required: [:status, :active_sessions, :total_sessions, :adapter_states],
    example: %{
      "status" => "healthy",
      "active_sessions" => 5,
      "total_sessions" => 142,
      "adapter_states" => %{
        "prolog" => "initialized",
        "lean" => "initialized",
        "nabla" => "initialized"
      }
    }
  })
end
