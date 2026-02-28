defmodule PrismaticWeb.Schemas.SessionSchemas do
  @moduledoc """
  OpenApiSpex schemas for session API endpoints.
  """

  alias OpenApiSpex.Schema

  defmodule UserSchema do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "User",
      description: "User information",
      type: :object,
      properties: %{
        id: %Schema{type: :string, description: "User UUID", example: "00000000-0000-0000-0000-000000000001"},
        email: %Schema{type: :string, description: "User email", example: "guest@prismatic.local"},
        confirmed_at: %Schema{type: :string, format: :"date-time", description: "Account confirmation timestamp"},
        guest: %Schema{type: :boolean, description: "Whether this is a guest user", example: true}
      },
      required: [:id, :email, :guest]
    })
  end

  defmodule SessionResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Session Response",
      description: "Current session information",
      type: :object,
      properties: %{
        user: UserSchema,
        guest: %Schema{type: :boolean, description: "Whether this is a guest session", example: true},
        session_active: %Schema{
          type: :boolean,
          description: "Whether there is an active authenticated session",
          example: false
        },
        timestamp: %Schema{type: :string, format: :"date-time", description: "Response timestamp"}
      },
      required: [:user, :guest, :session_active, :timestamp]
    })
  end

  defmodule GuestSessionResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Guest Session Response",
      description: "Response after creating a guest session",
      type: :object,
      properties: %{
        user: UserSchema,
        guest: %Schema{type: :boolean, description: "Always true for guest sessions", example: true},
        message: %Schema{type: :string, description: "Success message", example: "Guest session created successfully"},
        timestamp: %Schema{type: :string, format: :"date-time", description: "Response timestamp"}
      },
      required: [:user, :guest, :message, :timestamp]
    })
  end

  defmodule SessionDestroyedResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Session Destroyed Response",
      description: "Response after destroying a session",
      type: :object,
      properties: %{
        message: %Schema{type: :string, description: "Success message", example: "Session destroyed successfully"},
        guest: %Schema{type: :boolean, description: "Guest status after session destruction", example: true},
        session_active: %Schema{type: :boolean, description: "Always false after session destruction", example: false},
        timestamp: %Schema{type: :string, format: :"date-time", description: "Response timestamp"}
      },
      required: [:message, :guest, :session_active, :timestamp]
    })
  end
end
