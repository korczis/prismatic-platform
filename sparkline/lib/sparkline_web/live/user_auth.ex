defmodule SparklineWeb.UserAuth do
  @moduledoc """
  LiveView authentication hooks and helpers.

  Provides on_mount hooks for requiring authentication and
  helper functions for managing user sessions in LiveView.
  """

  import Phoenix.Component
  import Phoenix.LiveView
  alias Sparkline.Auth

  @doc """
  Assigns current_user to socket based on user_token in session.
  Does not require authentication - used for pages that can be viewed
  by both authenticated and anonymous users.
  """
  def on_mount(:mount_current_user, _params, session, socket) do
    {:cont, mount_current_user(socket, session)}
  end

  # Ensures user is authenticated. Redirects to login page if not.
  # Used for pages that require authentication.
  def on_mount(:ensure_authenticated, _params, session, socket) do
    socket = mount_current_user(socket, session)

    if socket.assigns.current_user do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "You must be logged in to access this page")
        |> redirect(to: "/auth/log-in")

      {:halt, socket}
    end
  end

  defp mount_current_user(socket, session) do
    case session do
      %{"user_token" => user_token} ->
        assign_new(socket, :current_user, fn ->
          Auth.get_user_by_session_token(user_token)
        end)

      %{} ->
        assign_new(socket, :current_user, fn -> nil end)
    end
  end
end
