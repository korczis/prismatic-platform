defmodule SparklineWeb.Schemas.UserApi do
  @moduledoc """
  OpenAPI schemas for User Management API

  Defines request/response schemas for user profile operations.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # =============================
  # Request Schemas
  # =============================

  defmodule UpdateProfileRequest do
    @moduledoc """
    Request schema for profile update.
    """

    OpenApiSpex.schema(%{
      title: "UpdateProfileRequest",
      description: "User profile update request",
      type: :object,
      required: [:user],
      properties: %{
        user: %Schema{
          type: :object,
          description: "Profile fields to update",
          properties: %{
            email: %Schema{
              type: :string,
              format: :email,
              description: "New email address",
              example: "newemail@example.com"
            }
          }
        }
      },
      example: %{
        user: %{
          email: "newemail@example.com"
        }
      }
    })
  end

  defmodule ChangePasswordRequest do
    @moduledoc """
    Request schema for password change.
    """

    OpenApiSpex.schema(%{
      title: "ChangePasswordRequest",
      description: "Password change request",
      type: :object,
      required: [:current_password, :new_password],
      properties: %{
        current_password: %Schema{
          type: :string,
          format: :password,
          description: "Current password for verification",
          example: "CurrentPass123!"
        },
        new_password: %Schema{
          type: :string,
          format: :password,
          minLength: 8,
          description: "New password (minimum 8 characters)",
          example: "NewSecurePass456!"
        }
      },
      example: %{
        current_password: "CurrentPass123!",
        new_password: "NewSecurePass456!"
      }
    })
  end

  defmodule DeleteAccountRequest do
    @moduledoc """
    Request schema for account deletion.
    """

    OpenApiSpex.schema(%{
      title: "DeleteAccountRequest",
      description: "Account deletion request",
      type: :object,
      required: [:password],
      properties: %{
        password: %Schema{
          type: :string,
          format: :password,
          description: "Password confirmation for account deletion",
          example: "MyPassword123!"
        }
      },
      example: %{
        password: "MyPassword123!"
      }
    })
  end

  # =============================
  # Response Schemas
  # =============================

  defmodule UserProfileResponse do
    @moduledoc """
    Response schema for user profile.
    """

    OpenApiSpex.schema(%{
      title: "UserProfileResponse",
      description: "User profile with workspaces",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user, :workspaces],
          properties: %{
            user: SparklineWeb.Schemas.UserApi.UserDetails,
            workspaces: %Schema{
              type: :array,
              description: "User's workspaces",
              items: SparklineWeb.Schemas.UserApi.WorkspaceWithRole
            }
          }
        }
      },
      example: %{
        data: %{
          user: %{
            id: "user_123",
            email: "john.doe@example.com",
            confirmed_at: "2024-12-01T10:00:00Z",
            sign_in_count: 42,
            last_sign_in_at: "2025-01-01T09:30:00Z",
            created_at: "2024-12-01T10:00:00Z",
            updated_at: "2025-01-01T09:30:00Z"
          },
          workspaces: [
            %{
              id: "ws_456",
              name: "Main Workspace",
              slug: "main-workspace",
              role: "owner",
              subscription_plan: "pro"
            }
          ]
        }
      }
    })
  end

  defmodule UpdateProfileResponse do
    @moduledoc """
    Response schema for profile update.
    """

    OpenApiSpex.schema(%{
      title: "UpdateProfileResponse",
      description: "Updated user profile",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user],
          properties: %{
            user: UserDetails
          }
        }
      },
      example: %{
        data: %{
          user: %{
            id: "user_123",
            email: "newemail@example.com",
            confirmed_at: "2024-12-01T10:00:00Z",
            sign_in_count: 42,
            last_sign_in_at: "2025-01-01T09:30:00Z",
            created_at: "2024-12-01T10:00:00Z",
            updated_at: "2025-01-01T10:00:00Z"
          }
        }
      }
    })
  end

  defmodule PasswordChangedResponse do
    @moduledoc """
    Response schema for successful password change.
    """

    OpenApiSpex.schema(%{
      title: "PasswordChangedResponse",
      description: "Password changed with new tokens",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:message, :tokens],
          properties: %{
            message: %Schema{
              type: :string,
              description: "Success message",
              example: "Password changed successfully"
            },
            tokens: %Schema{
              type: :object,
              required: [:access_token, :refresh_token, :token_type, :expires_in],
              properties: %{
                access_token: %Schema{
                  type: :string,
                  description: "New JWT access token",
                  example: "***REMOVED***"
                },
                refresh_token: %Schema{
                  type: :string,
                  description: "New JWT refresh token",
                  example: "***REMOVED***"
                },
                token_type: %Schema{
                  type: :string,
                  description: "Token type",
                  example: "Bearer"
                },
                expires_in: %Schema{
                  type: :integer,
                  description: "Token expiration in seconds",
                  example: 900
                }
              }
            }
          }
        }
      },
      example: %{
        data: %{
          message: "Password changed successfully",
          tokens: %{
            access_token: "***REMOVED***",
            refresh_token: "***REMOVED***",
            token_type: "Bearer",
            expires_in: 900
          }
        }
      }
    })
  end

  # =============================
  # Shared Components
  # =============================

  defmodule UserDetails do
    @moduledoc """
    Detailed user information component.
    """

    OpenApiSpex.schema(%{
      title: "UserDetails",
      description: "Detailed user information",
      type: :object,
      required: [:id, :email, :created_at, :updated_at],
      properties: %{
        id: %Schema{
          type: :string,
          description: "User ID",
          example: "user_123"
        },
        email: %Schema{
          type: :string,
          format: :email,
          description: "Email address",
          example: "user@example.com"
        },
        confirmed_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Email confirmation timestamp",
          example: "2024-12-01T10:00:00Z"
        },
        sign_in_count: %Schema{
          type: :integer,
          description: "Number of sign-ins",
          example: 42
        },
        last_sign_in_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Last sign-in timestamp",
          example: "2025-01-01T09:30:00Z"
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Account creation timestamp",
          example: "2024-12-01T10:00:00Z"
        },
        updated_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Last update timestamp",
          example: "2025-01-01T09:30:00Z"
        }
      }
    })
  end

  defmodule WorkspaceWithRole do
    @moduledoc """
    Workspace with user role component.
    """

    OpenApiSpex.schema(%{
      title: "WorkspaceWithRole",
      description: "Workspace with user's role",
      type: :object,
      required: [:id, :name, :slug, :role, :subscription_plan],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Workspace ID",
          example: "ws_456"
        },
        name: %Schema{
          type: :string,
          description: "Workspace name",
          example: "My Workspace"
        },
        slug: %Schema{
          type: :string,
          description: "URL slug",
          example: "my-workspace"
        },
        role: %Schema{
          type: :string,
          enum: ["owner", "admin", "member", "viewer"],
          description: "User's role",
          example: "owner"
        },
        subscription_plan: %Schema{
          type: :string,
          enum: ["free", "pro", "team", "enterprise"],
          description: "Subscription plan",
          example: "pro"
        }
      }
    })
  end

  defmodule MessageResponse do
    @moduledoc """
    Simple message response for user operations.
    """

    OpenApiSpex.schema(%{
      title: "UserMessageResponse",
      description: "Simple message response",
      type: :object,
      required: [:message],
      properties: %{
        message: %Schema{
          type: :string,
          description: "Response message",
          example: "Operation completed successfully"
        }
      },
      example: %{
        message: "Profile updated successfully"
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Error response for user operations.
    """

    OpenApiSpex.schema(%{
      title: "UserErrorResponse",
      description: "Error response for user operations",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "An error occurred processing your request"
        },
        details: %Schema{
          type: :object,
          description: "Additional error details",
          additionalProperties: true,
          nullable: true
        }
      },
      example: %{
        error: "Validation failed",
        details: %{
          field: "email",
          message: "Email is already taken"
        }
      }
    })
  end
end
