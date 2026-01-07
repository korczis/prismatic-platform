defmodule SparklineWeb.Schemas.AuthApi do
  @moduledoc """
  OpenAPI schemas for Authentication API

  Defines strict request/response schemas for all authentication endpoints.
  Used for OpenAPI documentation and request/response validation in Swagger UI.

  ## Design Principles

  - Explicit and strict validation
  - Clear field descriptions for non-developers
  - Rich examples for manual testing
  - Complete documentation of all authentication fields
  - Reusable schema components
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  # =============================
  # Request Schemas
  # =============================

  defmodule RegisterRequest do
    @moduledoc """
    Request schema for user registration.

    Creates a new user account with optional workspace initialization.
    """

    OpenApiSpex.schema(%{
      title: "RegisterRequest",
      description: "User registration request",
      type: :object,
      required: [:user],
      properties: %{
        user: %Schema{
          type: :object,
          description: "User registration information",
          required: [:email, :password],
          properties: %{
            email: %Schema{
              type: :string,
              format: :email,
              description: "Valid email address for the account",
              example: "user@example.com"
            },
            password: %Schema{
              type: :string,
              format: :password,
              minLength: 8,
              description: "Strong password (minimum 8 characters)",
              example: "SecurePass123!"
            }
          }
        }
      },
      example: %{
        user: %{
          email: "john.doe@example.com",
          password: "MySecurePassword123!"
        }
      }
    })
  end

  defmodule LoginRequest do
    @moduledoc """
    Request schema for user authentication.

    Authenticates a user with email and password.
    """

    OpenApiSpex.schema(%{
      title: "LoginRequest",
      description: "User login request",
      type: :object,
      required: [:email, :password],
      properties: %{
        email: %Schema{
          type: :string,
          format: :email,
          description: "Registered email address",
          example: "user@example.com"
        },
        password: %Schema{
          type: :string,
          format: :password,
          description: "Account password",
          example: "SecurePass123!"
        }
      },
      example: %{
        email: "john.doe@example.com",
        password: "MySecurePassword123!"
      }
    })
  end

  defmodule LogoutRequest do
    @moduledoc """
    Request schema for user logout.

    Empty request body - auth token is passed via header.
    """

    OpenApiSpex.schema(%{
      title: "LogoutRequest",
      description: "User logout request (empty body, uses auth token)",
      type: :object,
      properties: %{}
    })
  end

  defmodule RefreshRequest do
    @moduledoc """
    Request schema for token refresh.

    Exchanges a refresh token for a new access token.
    """

    OpenApiSpex.schema(%{
      title: "RefreshRequest",
      description: "Token refresh request",
      type: :object,
      required: [:refresh_token],
      properties: %{
        refresh_token: %Schema{
          type: :string,
          description: "Valid refresh token from login or previous refresh",
          example: "***REMOVED***"
        }
      },
      example: %{
        refresh_token:
          "***REMOVED***"
      }
    })
  end

  defmodule ForgotPasswordRequest do
    @moduledoc """
    Request schema for password reset initiation.

    Sends password reset instructions to the provided email.
    """

    OpenApiSpex.schema(%{
      title: "ForgotPasswordRequest",
      description: "Password reset initiation request",
      type: :object,
      required: [:email],
      properties: %{
        email: %Schema{
          type: :string,
          format: :email,
          description: "Email address to send reset instructions",
          example: "user@example.com"
        }
      },
      example: %{
        email: "john.doe@example.com"
      }
    })
  end

  defmodule ResetPasswordRequest do
    @moduledoc """
    Request schema for password reset completion.

    Sets a new password using a valid reset token.
    """

    OpenApiSpex.schema(%{
      title: "ResetPasswordRequest",
      description: "Password reset completion request",
      type: :object,
      required: [:token, :password],
      properties: %{
        token: %Schema{
          type: :string,
          description: "Password reset token from email",
          example: "reset_token_123abc"
        },
        password: %Schema{
          type: :string,
          format: :password,
          minLength: 8,
          description: "New password (minimum 8 characters)",
          example: "NewSecurePass456!"
        }
      },
      example: %{
        token: "reset_token_abc123def456",
        password: "MyNewSecurePassword456!"
      }
    })
  end

  defmodule RequestConfirmationRequest do
    @moduledoc """
    Request schema for requesting email confirmation instructions.

    Sends confirmation email to the provided address.
    """

    OpenApiSpex.schema(%{
      title: "RequestConfirmationRequest",
      description: "Request email confirmation instructions",
      type: :object,
      required: [:email],
      properties: %{
        email: %Schema{
          type: :string,
          format: :email,
          description: "Email address to send confirmation to",
          example: "user@example.com"
        }
      },
      example: %{
        email: "john.doe@example.com"
      }
    })
  end

  # =============================
  # Response Schemas
  # =============================

  defmodule RegisterResponse do
    @moduledoc """
    Response schema for successful registration.

    Contains new user data, workspace, and authentication tokens.
    """

    OpenApiSpex.schema(%{
      title: "RegisterResponse",
      description: "Successful registration response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user, :workspace, :tokens],
          properties: %{
            user: SparklineWeb.Schemas.AuthApi.UserData,
            workspace: SparklineWeb.Schemas.AuthApi.WorkspaceData,
            tokens: SparklineWeb.Schemas.AuthApi.TokenData
          }
        }
      },
      example: %{
        data: %{
          user: %{
            id: "user_123",
            email: "john.doe@example.com",
            confirmed_at: nil,
            created_at: "2025-01-01T12:00:00Z"
          },
          workspace: %{
            id: "ws_456",
            name: "john.doe@example.com's Workspace",
            slug: "john-doe-workspace",
            subscription_plan: "free",
            trial_ends_at: "2025-01-15T12:00:00Z"
          },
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

  defmodule LoginResponse do
    @moduledoc """
    Response schema for successful login.

    Contains user data and authentication tokens.
    """

    OpenApiSpex.schema(%{
      title: "LoginResponse",
      description: "Successful login response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user, :tokens],
          properties: %{
            user: SparklineWeb.Schemas.AuthApi.UserData,
            tokens: SparklineWeb.Schemas.AuthApi.TokenData
          }
        }
      },
      example: %{
        data: %{
          user: %{
            id: "user_123",
            email: "john.doe@example.com",
            confirmed_at: "2024-12-01T10:00:00Z",
            created_at: "2024-12-01T10:00:00Z"
          },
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

  defmodule RefreshResponse do
    @moduledoc """
    Response schema for successful token refresh.

    Contains new access and refresh tokens (token rotation).
    """

    OpenApiSpex.schema(%{
      title: "RefreshResponse",
      description: "Successful token refresh response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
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
              description: "New JWT refresh token (token rotation)",
              example: "***REMOVED***"
            },
            token_type: %Schema{
              type: :string,
              description: "Token type (always Bearer)",
              example: "Bearer"
            },
            expires_in: %Schema{
              type: :integer,
              description: "Token expiration time in seconds",
              example: 900
            }
          }
        }
      },
      example: %{
        data: %{
          access_token: "***REMOVED***.newtoken.signature",
          refresh_token: "***REMOVED***.newrefresh.signature",
          token_type: "Bearer",
          expires_in: 900
        }
      }
    })
  end

  defmodule LogoutResponse do
    @moduledoc """
    Response schema for successful logout.

    Simple confirmation message.
    """

    OpenApiSpex.schema(%{
      title: "LogoutResponse",
      description: "Successful logout response",
      type: :object,
      required: [:message],
      properties: %{
        message: %Schema{
          type: :string,
          description: "Logout confirmation message",
          example: "Successfully logged out"
        }
      },
      example: %{
        message: "Successfully logged out"
      }
    })
  end

  defmodule UserResponse do
    @moduledoc """
    Response schema for current user profile.

    Contains detailed user information and associated workspaces.
    """

    OpenApiSpex.schema(%{
      title: "UserResponse",
      description: "Current user profile response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user, :workspaces],
          properties: %{
            user: SparklineWeb.Schemas.AuthApi.UserDataDetailed,
            workspaces: %Schema{
              type: :array,
              description: "User's associated workspaces",
              items: WorkspaceWithRole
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
              subscription_plan: "pro",
              trial_ends_at: nil
            },
            %{
              id: "ws_789",
              name: "Shared Team",
              slug: "shared-team",
              role: "member",
              subscription_plan: "team",
              trial_ends_at: nil
            }
          ]
        }
      }
    })
  end

  defmodule MessageResponse do
    @moduledoc """
    Generic message response schema.

    Used for simple confirmation messages.
    """

    OpenApiSpex.schema(%{
      title: "MessageResponse",
      description: "Generic message response",
      type: :object,
      required: [:message],
      properties: %{
        message: %Schema{
          type: :string,
          description: "Response message",
          example: "Operation completed successfully"
        }
      }
    })
  end

  # =============================
  # Shared Component Schemas
  # =============================

  defmodule UserData do
    @moduledoc """
    Basic user data schema component.

    Reusable user information structure.
    """

    OpenApiSpex.schema(%{
      title: "UserData",
      description: "Basic user information",
      type: :object,
      required: [:id, :email, :created_at],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique user identifier",
          example: "user_123"
        },
        email: %Schema{
          type: :string,
          format: :email,
          description: "User's email address",
          example: "user@example.com"
        },
        confirmed_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Email confirmation timestamp (null if unconfirmed)",
          example: "2024-12-01T10:00:00Z"
        },
        created_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Account creation timestamp",
          example: "2024-12-01T10:00:00Z"
        }
      }
    })
  end

  defmodule UserDataDetailed do
    @moduledoc """
    Detailed user data schema component.

    Extended user information with activity metrics.
    """

    OpenApiSpex.schema(%{
      title: "UserDataDetailed",
      description: "Detailed user information",
      type: :object,
      required: [:id, :email, :created_at, :updated_at],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique user identifier",
          example: "user_123"
        },
        email: %Schema{
          type: :string,
          format: :email,
          description: "User's email address",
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
          minimum: 0,
          description: "Total number of sign-ins",
          example: 42
        },
        last_sign_in_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Most recent sign-in timestamp",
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
          description: "Last profile update timestamp",
          example: "2025-01-01T09:30:00Z"
        }
      }
    })
  end

  defmodule WorkspaceData do
    @moduledoc """
    Workspace data schema component.

    Workspace information structure.
    """

    OpenApiSpex.schema(%{
      title: "WorkspaceData",
      description: "Workspace information",
      type: :object,
      required: [:id, :name, :slug, :subscription_plan],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique workspace identifier",
          example: "ws_456"
        },
        name: %Schema{
          type: :string,
          description: "Workspace display name",
          example: "My Workspace"
        },
        slug: %Schema{
          type: :string,
          description: "URL-safe workspace identifier",
          example: "my-workspace"
        },
        subscription_plan: %Schema{
          type: :string,
          enum: ["free", "pro", "team", "enterprise"],
          description: "Current subscription plan",
          example: "free"
        },
        trial_ends_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Trial expiration timestamp (null if not on trial)",
          example: "2025-01-15T12:00:00Z"
        }
      }
    })
  end

  defmodule WorkspaceWithRole do
    @moduledoc """
    Workspace with user role schema component.

    Workspace information with user's role.
    """

    OpenApiSpex.schema(%{
      title: "WorkspaceWithRole",
      description: "Workspace with user role",
      type: :object,
      required: [:id, :name, :slug, :role, :subscription_plan],
      properties: %{
        id: %Schema{
          type: :string,
          description: "Unique workspace identifier",
          example: "ws_456"
        },
        name: %Schema{
          type: :string,
          description: "Workspace display name",
          example: "My Workspace"
        },
        slug: %Schema{
          type: :string,
          description: "URL-safe workspace identifier",
          example: "my-workspace"
        },
        role: %Schema{
          type: :string,
          enum: ["owner", "admin", "member", "viewer"],
          description: "User's role in the workspace",
          example: "owner"
        },
        subscription_plan: %Schema{
          type: :string,
          enum: ["free", "pro", "team", "enterprise"],
          description: "Current subscription plan",
          example: "free"
        },
        trial_ends_at: %Schema{
          type: :string,
          format: :"date-time",
          nullable: true,
          description: "Trial expiration timestamp",
          example: nil
        }
      }
    })
  end

  defmodule TokenData do
    @moduledoc """
    Authentication tokens schema component.

    JWT token information structure.
    """

    OpenApiSpex.schema(%{
      title: "TokenData",
      description: "Authentication token information",
      type: :object,
      required: [:access_token, :refresh_token, :token_type, :expires_in],
      properties: %{
        access_token: %Schema{
          type: :string,
          description: "JWT access token for API authentication",
          example: "***REMOVED***"
        },
        refresh_token: %Schema{
          type: :string,
          description: "JWT refresh token for obtaining new access tokens",
          example: "***REMOVED***"
        },
        token_type: %Schema{
          type: :string,
          description: "Token type (always Bearer)",
          example: "Bearer"
        },
        expires_in: %Schema{
          type: :integer,
          minimum: 0,
          description: "Access token expiration time in seconds",
          example: 900
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc """
    Error response schema for failed authentication requests.
    """

    OpenApiSpex.schema(%{
      title: "AuthErrorResponse",
      description: "Error response for failed authentication requests",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:code, :message],
          properties: %{
            code: %Schema{
              type: :string,
              description: "Machine-readable error code",
              enum: [
                "invalid_credentials",
                "account_locked",
                "unauthorized",
                "validation_error",
                "not_found",
                "email_taken",
                "weak_password",
                "invalid_token",
                "expired_token"
              ],
              example: "invalid_credentials"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message",
              example: "Invalid email or password"
            },
            details: %Schema{
              type: :string,
              description: "Additional details about the error",
              nullable: true,
              example: "Please check your credentials and try again"
            },
            field_errors: %Schema{
              type: :object,
              description: "Field-specific validation errors",
              nullable: true,
              additionalProperties: %Schema{
                type: :array,
                items: %Schema{type: :string}
              },
              example: %{
                "email" => ["is invalid"],
                "password" => ["is too short"]
              }
            }
          }
        }
      },
      example: %{
        error: %{
          code: "invalid_credentials",
          message: "Invalid email or password",
          details: "Please check your credentials and try again"
        }
      }
    })
  end

  defmodule AccountLockedResponse do
    @moduledoc """
    Response schema for locked account error.
    """

    OpenApiSpex.schema(%{
      title: "AccountLockedResponse",
      description: "Account locked due to security reasons",
      type: :object,
      required: [:error],
      properties: %{
        error: %Schema{
          type: :object,
          required: [:code, :message],
          properties: %{
            code: %Schema{
              type: :string,
              enum: ["account_locked"],
              example: "account_locked"
            },
            message: %Schema{
              type: :string,
              description: "Account lock message",
              example: "Account is locked due to too many failed attempts"
            },
            locked_until: %Schema{
              type: :string,
              format: :"date-time",
              nullable: true,
              description: "Account unlock timestamp",
              example: "2025-01-01T13:00:00Z"
            },
            attempts_remaining: %Schema{
              type: :integer,
              nullable: true,
              description: "Remaining attempts before lock",
              example: 0
            }
          }
        }
      },
      example: %{
        error: %{
          code: "account_locked",
          message: "Account is locked due to too many failed attempts",
          locked_until: "2025-01-01T13:00:00Z"
        }
      }
    })
  end

  defmodule ForgotPasswordRequest do
    @moduledoc """
    Request schema for password reset email request.
    """

    OpenApiSpex.schema(%{
      title: "ForgotPasswordRequest",
      description: "Password reset email request",
      type: :object,
      required: [:email],
      properties: %{
        email: %Schema{
          type: :string,
          format: :email,
          description: "Email address associated with the account",
          example: "user@example.com"
        }
      },
      example: %{
        email: "john.doe@example.com"
      }
    })
  end

  defmodule ResetPasswordRequest do
    @moduledoc """
    Request schema for password reset with token.
    """

    OpenApiSpex.schema(%{
      title: "ResetPasswordRequest",
      description: "Password reset with token",
      type: :object,
      required: [:token, :password, :password_confirmation],
      properties: %{
        token: %Schema{
          type: :string,
          description: "Password reset token from email",
          example: "reset_token_abc123"
        },
        password: %Schema{
          type: :string,
          format: :password,
          minLength: 8,
          description: "New password (minimum 8 characters)",
          example: "NewSecurePass123!"
        },
        password_confirmation: %Schema{
          type: :string,
          format: :password,
          description: "Password confirmation (must match password)",
          example: "NewSecurePass123!"
        }
      },
      example: %{
        token: "reset_token_abc123",
        password: "NewSecurePass123!",
        password_confirmation: "NewSecurePass123!"
      }
    })
  end

  defmodule RegisterResponse do
    @moduledoc """
    Response schema for successful registration.
    Contains user data, workspace info, and authentication tokens.
    """

    OpenApiSpex.schema(%{
      title: "RegisterResponse",
      description: "Successful registration response",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:user, :workspace, :tokens],
          properties: %{
            user: SparklineWeb.Schemas.AuthApi.UserData,
            workspace: SparklineWeb.Schemas.AuthApi.WorkspaceData,
            tokens: SparklineWeb.Schemas.AuthApi.TokenData
          }
        }
      },
      example: %{
        data: %{
          user: %{
            id: "user_123",
            email: "john.doe@example.com",
            confirmed_at: nil,
            created_at: "2025-01-01T12:00:00Z"
          },
          workspace: %{
            id: "ws_456",
            name: "john.doe@example.com's Workspace",
            slug: "john-doe-workspace",
            subscription_plan: "free",
            trial_ends_at: "2025-01-15T12:00:00Z"
          },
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

  defmodule LogoutResponse do
    @moduledoc """
    Response schema for successful logout.
    """

    OpenApiSpex.schema(%{
      title: "LogoutResponse",
      description: "Successful logout response",
      type: :object,
      required: [:message],
      properties: %{
        message: %Schema{
          type: :string,
          description: "Logout confirmation message",
          example: "Successfully logged out"
        }
      },
      example: %{
        message: "Successfully logged out"
      }
    })
  end

  defmodule AccountLockedResponse do
    @moduledoc """
    Response schema for account locked due to too many attempts.
    """

    OpenApiSpex.schema(%{
      title: "AccountLockedResponse",
      description: "Account temporarily locked",
      type: :object,
      required: [:error, :locked_until, :attempts_remaining],
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Account temporarily locked due to too many failed login attempts"
        },
        locked_until: %Schema{
          type: :string,
          format: :"date-time",
          description: "When the account will be unlocked",
          example: "2025-01-01T13:00:00Z"
        },
        attempts_remaining: %Schema{
          type: :integer,
          description: "Number of attempts before permanent lock",
          example: 0
        }
      },
      example: %{
        error: "Account temporarily locked due to too many failed login attempts",
        locked_until: "2025-01-01T13:00:00Z",
        attempts_remaining: 0
      }
    })
  end
end
