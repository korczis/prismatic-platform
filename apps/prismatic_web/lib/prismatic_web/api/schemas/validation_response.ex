defmodule PrismaticWeb.API.Schemas.ValidationResponse do
  @moduledoc """
  OpenApiSpex schema for validation submission response.

  Returns a session_id that can be used to query validation status and results.

  ## Example

      {
        "session_id": "val-1728000000000-1",
        "status": "queued",
        "message": "Validation request accepted and queued for processing"
      }
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "ValidationResponse",
    description: "Response after submitting a validation request",
    type: :object,
    properties: %{
      session_id: %Schema{
        type: :string,
        description: "Unique session identifier for tracking the validation",
        example: "val-1728000000000-1"
      },
      status: %Schema{
        type: :string,
        description: "Initial status of the validation",
        enum: ["queued", "processing", "completed", "failed"],
        example: "queued"
      },
      message: %Schema{
        type: :string,
        description: "Human-readable status message",
        example: "Validation request accepted and queued for processing"
      }
    },
    required: [:session_id, :status],
    example: %{
      "session_id" => "val-1728000000000-1",
      "status" => "queued",
      "message" => "Validation request accepted and queued for processing"
    }
  })
end
