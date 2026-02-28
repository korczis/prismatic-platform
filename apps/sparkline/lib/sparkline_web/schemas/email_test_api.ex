defmodule SparklineWeb.Schemas.EmailTestApi do
  @moduledoc """
  OpenAPI schemas for email testing endpoint
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule TestEmailRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "TestEmailRequest",
      description: "Request to send a test email",
      type: :object,
      properties: %{
        email: %Schema{
          type: :string,
          format: :email,
          description: "Recipient email address",
          example: "test@example.com"
        }
      },
      required: [:email],
      example: %{
        "email" => "test@example.com"
      }
    })
  end

  defmodule TestEmailResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "TestEmailResponse",
      description: "Test email sent successfully",
      type: :object,
      properties: %{
        success: %Schema{
          type: :boolean,
          description: "Whether email was sent successfully",
          example: true
        },
        message: %Schema{
          type: :string,
          description: "Success message",
          example: "Test email sent successfully"
        },
        email: %Schema{
          type: :string,
          format: :email,
          description: "Email address where test was sent",
          example: "test@example.com"
        },
        note: %Schema{
          type: :string,
          description: "Additional information about sandbox domain requirements",
          example:
            "If using sandbox domain, ensure 'test@example.com' is in Authorized Recipients"
        }
      },
      required: [:success, :message, :email],
      example: %{
        "success" => true,
        "message" => "Test email sent successfully",
        "email" => "test@example.com",
        "note" =>
          "If using sandbox domain, ensure 'test@example.com' is in Authorized Recipients (Mailgun Dashboard → Sending → Authorized Recipients)"
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "EmailTestErrorResponse",
      description: "Email test error response",
      type: :object,
      properties: %{
        error: %Schema{
          type: :object,
          properties: %{
            code: %Schema{
              type: :string,
              description: "Error code",
              example: "email_delivery_failed"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              example: "Failed to send email"
            },
            details: %Schema{
              type: :string,
              description: "Detailed error information",
              example: "SMTP connection timeout"
            }
          },
          required: [:code, :message]
        }
      },
      required: [:error],
      example: %{
        "error" => %{
          "code" => "email_delivery_failed",
          "message" => "Failed to send email",
          "details" => "Recipient not in Authorized Recipients list"
        }
      }
    })
  end
end
