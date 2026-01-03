defmodule PrismaticWeb.API.SessionController do
  @moduledoc """
  API session controller for guest user management.
  Provides session management with guest user support.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.Controller

  alias OpenApiSpex.Operation
  alias PrismaticWeb.Accounts

  require Logger

  @doc """
  Get current session information.
  Returns current user and session status.
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(%{assigns: %{current_user: current_user, guest?: guest_flag}} = conn, _params) do
    Logger.info("API session check for user: #{current_user.email}")

    render(conn, :show, %{
      user: current_user,
      guest: guest_flag,
      session_active: not guest_flag
    })
  end

  @doc """
  Create a guest session.
  Explicitly assigns guest user to the session.
  """
  @spec create_guest(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_guest(conn, _params) do
    Logger.info("API guest session creation requested")

    # Get the guest user from the database
    guest_user =
      case Accounts.get_user_by_email("guest@prismatic.local") do
        nil ->
          Logger.warning("Guest user not found in database - using fallback")

          %PrismaticWeb.Accounts.User{
            id: "00000000-0000-0000-0000-000000000001",
            email: "guest@prismatic.local",
            hashed_password: nil
          }

        user ->
          user
      end

    # Update connection assigns
    conn =
      conn
      |> assign(:current_user, guest_user)
      |> assign(:guest?, true)

    render(conn, :guest_created, %{
      user: guest_user,
      guest: true,
      message: "Guest session created successfully"
    })
  end

  @doc """
  Destroy current session.
  Clears session data and returns to guest state.
  """
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, _params) do
    Logger.info("API session destruction requested")

    # Clear any authentication tokens from session
    conn =
      conn
      |> clear_session()
      |> configure_session(renew: true)

    render(conn, :destroyed, %{
      message: "Session destroyed successfully",
      guest: true
    })
  end

  # OpenApiSpex Operations

  def open_api_operation(action) do
    apply(__MODULE__, :"#{action}_operation", [])
  end

  def show_operation do
    %Operation{
      tags: ["Session"],
      summary: "Get current session",
      description: "Retrieve current user session information including guest status",
      operationId: "getSession",
      responses: %{
        200 => {
          "Current session information",
          "application/json",
          PrismaticWeb.Schemas.SessionSchemas.SessionResponse
        }
      },
      security: [%{"ApiToken" => ["read"]}, %{"SessionCookie" => []}]
    }
  end

  def create_guest_operation do
    %Operation{
      tags: ["Session"],
      summary: "Create guest session",
      description: "Create a new guest user session for unauthenticated access",
      operationId: "createGuestSession",
      responses: %{
        200 => {
          "Guest session created successfully",
          "application/json",
          PrismaticWeb.Schemas.SessionSchemas.GuestSessionResponse
        }
      },
      security: []
    }
  end

  def delete_operation do
    %Operation{
      tags: ["Session"],
      summary: "Destroy session",
      description: "Destroy current session and return to guest state",
      operationId: "destroySession",
      responses: %{
        200 => {
          "Session destroyed successfully",
          "application/json",
          PrismaticWeb.Schemas.SessionSchemas.SessionDestroyedResponse
        }
      },
      security: [%{"ApiToken" => ["read"]}, %{"SessionCookie" => []}]
    }
  end
end
