defmodule SparklineWeb.Schemas.Dev do
  @moduledoc """
  OpenAPI schemas for development/staging endpoints.
  """

  defmodule CreditGrantRequest do
    @moduledoc """
    Request schema for granting test credits.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "CreditGrantRequest",
      description: "Request to grant test credits to a workspace",
      type: :object,
      required: [:amount],
      properties: %{
        amount: %Schema{
          type: :integer,
          minimum: 1,
          maximum: 10_000,
          description: "Number of credits to grant (1-10000)",
          example: 100
        },
        note: %Schema{
          type: :string,
          description: "Optional note describing the reason for the grant",
          example: "Testing vision analysis workflow",
          maxLength: 500
        }
      },
      example: %{
        "amount" => 100,
        "note" => "Test credits for Swagger UI testing"
      }
    })
  end

  defmodule CreditGrantResponse do
    @moduledoc """
    Response schema for successful credit grant.
    """
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "CreditGrantResponse",
      description: "Response after successfully granting credits",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            granted: %Schema{
              type: :integer,
              description: "Number of credits granted",
              example: 100
            },
            balance: %Schema{
              type: :integer,
              description: "New total credit balance",
              example: 150
            },
            workspace_id: %Schema{
              type: :string,
              format: :uuid,
              description: "ID of the workspace that received credits",
              example: "550e8400-e29b-41d4-a716-446655440000"
            },
            message: %Schema{
              type: :string,
              description: "Success message",
              example: "Test credits granted successfully"
            }
          },
          required: [:granted, :balance, :workspace_id, :message]
        }
      },
      required: [:data],
      example: %{
        "data" => %{
          "granted" => 100,
          "balance" => 150,
          "workspace_id" => "550e8400-e29b-41d4-a716-446655440000",
          "message" => "Test credits granted successfully"
        }
      }
    })
  end
end
