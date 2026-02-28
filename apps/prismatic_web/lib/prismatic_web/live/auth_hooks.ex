defmodule PrismaticWeb.AuthHooks do
  @moduledoc """
  LiveView authentication hooks for loading the current user from session.

  These hooks should be called with `on_mount` in LiveView modules that need
  authentication.

  ## Usage

      defmodule MyLive do
        use PrismaticWeb, :live_view

        # Require authentication - redirect to login if not authenticated
        on_mount {PrismaticWeb.AuthHooks, :require_authenticated_user}

        # Or just load the user (optional authentication)
        on_mount {PrismaticWeb.AuthHooks, :mount_current_user}
      end
  """

  import Phoenix.Component
  import Phoenix.LiveView

  alias PrismaticWeb.Accounts

  @doc """
  LiveView on_mount hook with multiple patterns.

  ## Patterns

  - `:mount_current_user` - Loads the current user from the session token. If no token exists, assigns `current_user` to `nil` but continues.
  - `:require_authenticated_user` - Requires an authenticated user. If no user is found, redirects to `/login`.
  - `:redirect_if_authenticated` - Redirects authenticated users away from auth pages. Useful for login/register pages where authenticated users shouldn't be.
  """
  def on_mount(mode, params, session, socket)

  @spec on_mount(term(), term(), term(), term()) :: term()
  def on_mount(:mount_current_user, _params, session, socket) do
    socket =
      case session["user_token"] do
        nil ->
          assign(socket, :current_user, nil)

        token ->
          case Accounts.get_user_by_session_token(token) do
            nil ->
              assign(socket, :current_user, nil)

            user ->
              assign(socket, :current_user, user)
          end
      end

    {:cont, socket}
  end

  @spec on_mount(term(), term(), term(), term()) :: term()
  def on_mount(:require_authenticated_user, params, session, socket) do
    case on_mount(:mount_current_user, params, session, socket) do
      {:cont, socket} ->
        if Map.get(socket.assigns, :current_user) do
          {:cont, socket}
        else
          {:halt, redirect(socket, to: "/login")}
        end

      result ->
        result
    end
  end

  @spec on_mount(term(), term(), term(), term()) :: term()
  def on_mount(:redirect_if_authenticated, params, session, socket) do
    case on_mount(:mount_current_user, params, session, socket) do
      {:cont, socket} ->
        if Map.get(socket.assigns, :current_user) do
          {:halt, redirect(socket, to: "/dashboard")}
        else
          {:cont, socket}
        end

      result ->
        result
    end
  end
end
