defmodule SparklineWeb.Schemas.SparklineApiKey do
  @moduledoc """
  OpenAPI schemas for simplified API key provisioning endpoint.
  """

  defmodule ProvisionRequest do
    @moduledoc """
    Optional request body for API key provisioning.
    Can include workspace_id if not provided via header.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "SparklineApiKeyProvisionRequest",
      description: "Optional request body for API key provisioning",
      type: :object,
      additionalProperties: false,
      properties: %{
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Workspace ID (optional if provided via X-Workspace-ID header)",
          nullable: true
        }
      },
      example: %{}
    })
  end

  defmodule ProvisionExistsResponse do
    @moduledoc """
    Response when API key already exists for the workspace.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "SparklineApiKeyExistsResponse",
      description: "Response indicating API key already exists",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:has_key],
          properties: %{
            has_key: %Schema{
              type: :boolean,
              description: "Indicates whether an API key exists",
              example: true
            }
          }
        }
      },
      example: %{
        "data" => %{
          "has_key" => true
        }
      }
    })
  end

  defmodule ProvisionCreatedResponse do
    @moduledoc """
    Response when a new API key is created.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "SparklineApiKeyCreatedResponse",
      description: "Response containing newly created API key",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:key],
          properties: %{
            key: %Schema{
              type: :string,
              description: "The API key secret (only shown once)",
              example: "***REMOVED***",
              format: :password
            }
          }
        }
      },
      example: %{
        "data" => %{
          "key" => "***REMOVED***"
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Error response for API key provisioning.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "SparklineApiKeyErrorResponse",
      description: "Error response",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:message],
          properties: %{
            message: %Schema{
              type: :string,
              description: "Error message"
            },
            details: %Schema{
              type: :object,
              description: "Additional error details",
              additionalProperties: true
            }
          }
        }
      },
      example: %{
        "error" => %{
          "message" =>
            "No workspace specified. Please provide X-Workspace-ID header or workspace_id in request."
        }
      }
    })
  end
end
