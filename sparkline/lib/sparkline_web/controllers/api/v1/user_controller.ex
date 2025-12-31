defmodule SparklineWeb.Api.V1.UserController do
  @moduledoc """
  User profile management API endpoints.
  """
  use SparklineWeb, :controller

  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  action_fallback SparklineWeb.FallbackController

  @doc """
  Get current user profile.
  GET /api/v1/me
  """
  def me(conn, _params) do
    user = Guardian.Plug.current_resource(conn)
    workspaces = Workspace.list_user_workspaces(user)

    conn
    |> put_status(:ok)
    |> render(:me, %{user: user, workspaces: workspaces})
  end

  @doc """
  Update user profile.
  PUT /api/v1/me
  """
  def update(conn, %{"user" => user_params}) do
    user = Guardian.Plug.current_resource(conn)

    # Only allow updating certain fields
    allowed_params = Map.take(user_params, ["email"])

    with {:ok, updated_user} <- Auth.update_user(user, allowed_params) do
      conn
      |> put_status(:ok)
      |> render(:update, %{user: updated_user})
    end
  end

  @doc """
  Change password.
  PUT /api/v1/me/password
  """
  def change_password(conn, %{"current_password" => current, "new_password" => new_password}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, updated_user} <-
           Auth.update_user_password(user, current, %{password: new_password}) do
      # Generate new tokens
      {:ok, access_token, refresh_token} = Guardian.generate_tokens(updated_user)

      conn
      |> put_status(:ok)
      |> render(:password_changed, %{
        access_token: access_token,
        refresh_token: refresh_token
      })
    end
  end

  @doc """
  Delete user account.
  DELETE /api/v1/me
  """
  def delete(conn, %{"password" => password}) do
    user = Guardian.Plug.current_resource(conn)

    if Auth.User.valid_password?(user, password) do
      # TODO: Implement soft delete and cleanup
      # For now, just mark as deleted
      {:ok, _} = Auth.delete_user(user)

      conn
      |> put_status(:ok)
      |> json(%{message: "Account deleted successfully"})
    else
      {:error, :unauthorized}
    end
  end
end
