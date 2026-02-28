defmodule SparklineWeb.Schemas.DevApi do
  @moduledoc """
  OpenAPI schemas for Development API endpoints.

  These schemas are used ONLY in development environments for testing
  authentication flows through Swagger UI.

  ## Security Note

  These schemas document DEV-ONLY endpoints that are completely removed
  from production builds through compile-time configuration.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # =============================
  # Response Schemas
  # =============================

  defmodule ConfirmationTokenResponse do
    @moduledoc """
    Response containing an email confirmation token for development testing.
    """

    OpenApiSpex.schema(%{
      title: "DevConfirmationTokenResponse",
      description: "Development confirmation token response",
      type: :object,
      required: [:confirmation_token, :expires_at],
      properties: %{
        confirmation_token: %Schema{
          type: :string,
          description: "Base64url-encoded confirmation token",
          example: "***REMOVED***"
        },
        expires_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Token expiration timestamp (ISO 8601)",
          example: "2024-01-15T10:00:00Z"
        },
        message: %Schema{
          type: :string,
          description: "Informational message about the token",
          example: "New confirmation token generated"
        },
        confirmation_url: %Schema{
          type: :string,
          description: "Full URL to use for email confirmation",
          example:
            "http://localhost:4000/api/v1/auth/confirm?token=***REMOVED***"
        }
      },
      example: %{
        confirmation_token: "***REMOVED***",
        expires_at: "2024-01-15T10:00:00Z",
        message: "New confirmation token generated",
        confirmation_url:
          "http://localhost:4000/api/v1/auth/confirm?token=***REMOVED***"
      }
    })
  end

  defmodule ResetTokenResponse do
    @moduledoc """
    Response containing a password reset token for development testing.
    """

    OpenApiSpex.schema(%{
      title: "DevResetTokenResponse",
      description: "Development password reset token response",
      type: :object,
      required: [:reset_token, :expires_at],
      properties: %{
        reset_token: %Schema{
          type: :string,
          description: "Base64url-encoded password reset token",
          example: "***REMOVED***"
        },
        expires_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Token expiration timestamp (ISO 8601)",
          example: "2024-01-09T10:00:00Z"
        },
        message: %Schema{
          type: :string,
          description: "Informational message about the token",
          example: "Password reset token generated"
        },
        reset_url: %Schema{
          type: :string,
          description: "Full URL to use for password reset",
          example:
            "http://localhost:4000/api/v1/auth/reset_password?token=***REMOVED***"
        }
      },
      example: %{
        reset_token: "***REMOVED***",
        expires_at: "2024-01-09T10:00:00Z",
        message: "Password reset token generated",
        reset_url:
          "http://localhost:4000/api/v1/auth/reset_password?token=***REMOVED***"
      }
    })
  end

  defmodule JwtTokenResponse do
    @moduledoc """
    Response containing a JWT token for staging API testing.
    """

    OpenApiSpex.schema(%{
      title: "DevJwtTokenResponse",
      description: "Development JWT token response for staging testing",
      type: :object,
      required: [:jwt_token, :user, :message],
      properties: %{
        jwt_token: %Schema{
          type: :string,
          description: "JWT Bearer token for authorization",
          example: "***REMOVED***"
        },
        user: %Schema{
          type: :object,
          description: "Test user information",
          properties: %{
            id: %Schema{type: :integer, example: 123},
            email: %Schema{type: :string, example: "staging-test@futuretics.com"},
            workspace_id: %Schema{type: :string, example: "staging-test-workspace"}
          }
        },
        message: %Schema{
          type: :string,
          description: "Informational message",
          example: "Test JWT token generated for staging"
        },
        test_command: %Schema{
          type: :string,
          description: "Example curl command for testing",
          example:
            "curl -H 'Authorization: Bearer eyJ...' https://api.viral.expert/api/v1/analyze_jwt"
        }
      },
      example: %{
        jwt_token:
          "***REMOVED***.eyJhdWQiOiJzcGFya2xpbmUiLCJleHAiOjE3MzgwNzY5NDUsImlhdCI6MTczNzk5MDU0NSwiaXNzIjoic3BhcmtsaW5lIiwianRpIjoiODc0ZjRjNTEtNTgwYy00NzI3LWJhNjktMDVkZmRmZmNlMGE5IiwibmJmIjoxNzM3OTkwNTQ0LCJzdWIiOiIxMjMifQ...",
        user: %{
          id: 123,
          email: "staging-test@futuretics.com",
          workspace_id: "staging-test-workspace"
        },
        message: "Test JWT token generated for staging",
        test_command:
          "curl -H 'Authorization: Bearer eyJ...' https://api.viral.expert/api/v1/analyze_jwt"
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Error response for development endpoints.
    """

    OpenApiSpex.schema(%{
      title: "DevErrorResponse",
      description: "Development API error response",
      type: :object,
      required: [:error, :message],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error code",
          enum: ["not_found", "already_confirmed", "token_generation_failed", "not_available"],
          example: "not_found"
        },
        message: %Schema{
          type: :string,
          description: "Human-readable error message",
          example: "No user found with email: test@example.com"
        }
      },
      example: %{
        error: "not_found",
        message: "No user found with email: test@example.com"
      }
    })
  end

  defmodule UserListResponse do
    @moduledoc """
    Response containing list of development test users.
    """

    OpenApiSpex.schema(%{
      title: "DevUserListResponse",
      description: "List of test users in development environment",
      type: :object,
      required: [:users],
      properties: %{
        users: %Schema{
          type: :array,
          description: "List of test user accounts",
          items: %Schema{
            type: :object,
            properties: %{
              email: %Schema{type: :string, example: "test@example.com"},
              confirmed: %Schema{type: :boolean, example: true},
              created_at: %Schema{
                type: :string,
                format: :"date-time",
                example: "2024-01-08T10:00:00Z"
              }
            }
          }
        },
        count: %Schema{
          type: :integer,
          description: "Total number of test users",
          example: 5
        }
      },
      example: %{
        users: [
          %{
            email: "test@example.com",
            confirmed: false,
            created_at: "2024-01-08T09:00:00Z"
          },
          %{
            email: "admin@test.com",
            confirmed: true,
            created_at: "2024-01-07T15:30:00Z"
          }
        ],
        count: 2
      }
    })
  end
end
