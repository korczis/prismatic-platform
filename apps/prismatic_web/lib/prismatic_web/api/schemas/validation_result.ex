defmodule PrismaticWeb.API.Schemas.ValidationResult do
  @moduledoc """
  OpenApiSpex schema for validation result.

  Contains the complete validation results from all three adapters with
  weighted confidence scores and detailed metadata.

  ## Example

      {
        "session_id": "val-1728000000000-1",
        "status": "completed",
        "overall_confidence": 0.92,
        "individual_results": {
          "prolog": {
            "status": "validated",
            "confidence": 1.0,
            "details": {
              "validated_query": true,
              "proof_tree_depth": 2
            }
          },
          "lean": {
            "status": "validated",
            "confidence": 1.0,
            "details": {
              "theorem_valid": true,
              "proof_valid": true
            }
          },
          "nabla": {
            "status": "validated",
            "confidence": 0.95,
            "details": {
              "epistemic_valid": true,
              "belief_justified": true,
              "evidence_quality": "high"
            }
          }
        },
        "metadata": {
          "investigation_id": "inv-123",
          "validation_type": "tri_modal",
          "execution_time_ms": 150,
          "timestamp": "2025-10-09T12:00:00.000000Z"
        }
      }
  """

  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "ValidationResult",
    description: "Complete validation results from tri-modal validation",
    type: :object,
    properties: %{
      session_id: %Schema{
        type: :string,
        description: "Session identifier",
        example: "val-1728000000000-1"
      },
      status: %Schema{
        type: :string,
        description: "Overall validation status",
        enum: ["completed", "failed", "timeout"],
        example: "completed"
      },
      overall_confidence: %Schema{
        type: :number,
        format: :float,
        minimum: 0.0,
        maximum: 1.0,
        description: "Weighted confidence score across all adapters",
        example: 0.92
      },
      individual_results: %Schema{
        type: :object,
        description: "Results from individual validation adapters",
        properties: %{
          prolog: %Schema{
            type: :object,
            nullable: true,
            description: "Prolog adapter results",
            properties: %{
              status: %Schema{type: :string, example: "validated"},
              confidence: %Schema{type: :number, format: :float, example: 1.0},
              details: %Schema{type: :object, example: %{"validated_query" => true}},
              execution_time_ms: %Schema{type: :integer, example: 45}
            }
          },
          lean: %Schema{
            type: :object,
            nullable: true,
            description: "Lean4 adapter results",
            properties: %{
              status: %Schema{type: :string, example: "validated"},
              confidence: %Schema{type: :number, format: :float, example: 1.0},
              details: %Schema{type: :object, example: %{"theorem_valid" => true}},
              execution_time_ms: %Schema{type: :integer, example: 60}
            }
          },
          nabla: %Schema{
            type: :object,
            nullable: true,
            description: "Nabla adapter results",
            properties: %{
              status: %Schema{type: :string, example: "validated"},
              confidence: %Schema{type: :number, format: :float, example: 0.95},
              details: %Schema{type: :object, example: %{"epistemic_valid" => true}},
              execution_time_ms: %Schema{type: :integer, example: 40}
            }
          }
        }
      },
      metadata: %Schema{
        type: :object,
        description: "Validation metadata",
        properties: %{
          investigation_id: %Schema{type: :string, example: "inv-123"},
          validation_type: %Schema{type: :string, example: "tri_modal"},
          execution_time_ms: %Schema{type: :integer, example: 150},
          timestamp: %Schema{
            type: :string,
            format: :"date-time",
            example: "2025-10-09T12:00:00.000000Z"
          }
        }
      }
    },
    required: [:session_id, :status, :overall_confidence, :individual_results, :metadata],
    example: %{
      "session_id" => "val-1728000000000-1",
      "status" => "completed",
      "overall_confidence" => 0.92,
      "individual_results" => %{
        "prolog" => %{
          "status" => "validated",
          "confidence" => 1.0,
          "details" => %{"validated_query" => true, "proof_tree_depth" => 2},
          "execution_time_ms" => 45
        },
        "lean" => %{
          "status" => "validated",
          "confidence" => 1.0,
          "details" => %{"theorem_valid" => true, "proof_valid" => true},
          "execution_time_ms" => 60
        },
        "nabla" => %{
          "status" => "validated",
          "confidence" => 0.95,
          "details" => %{"epistemic_valid" => true, "belief_justified" => true},
          "execution_time_ms" => 40
        }
      },
      "metadata" => %{
        "investigation_id" => "inv-123",
        "validation_type" => "tri_modal",
        "execution_time_ms" => 150,
        "timestamp" => "2025-10-09T12:00:00.000000Z"
      }
    }
  })
end
