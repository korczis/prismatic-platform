defmodule SparklineWeb.Api.V1.UserController do
  @moduledoc """
  User profile management API endpoints.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  # OpenAPI schema modules - referenced via string refs in OpenAPI specs, not as module aliases
  # These aliases ensure proper module compilation order for OpenAPI documentation
  # alias SparklineWeb.Schemas.UserApi.UpdateProfileRequest
  # alias SparklineWeb.Schemas.UserApi.UpdateProfileResponse
  # alias SparklineWeb.Schemas.UserApi.PasswordChangedResponse
  # alias SparklineWeb.Schemas.UserApi.UserProfileResponse
  # alias SparklineWeb.Schemas.UserApi.ChangePasswordRequest
  # alias SparklineWeb.Schemas.UserApi.DeleteAccountRequest
  # alias SparklineWeb.Schemas.AuthApi.ErrorResponse
  # alias SparklineWeb.Schemas.AuthApi.MessageResponse

  action_fallback SparklineWeb.FallbackController

  operation(:me,
    summary: "Get current user profile",
    description: "Retrieve the authenticated user's profile",
    responses: %{
      200 =>
        {"User profile", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/UserProfileResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["User Management"]
  )

  @doc """
  Get current user profile.
  GET /api/v1/me
  """
  def me(conn, _params) do
    user = Guardian.Plug.current_resource(conn)

    conn
    |> put_status(:ok)
    |> render(:me, %{user: user})
  end

  operation(:update,
    summary: "Update user profile",
    description: "Update the authenticated user's profile information",
    request_body:
      {"Profile update data", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/UpdateProfileRequest"}},
    responses: %{
      200 =>
        {"Profile updated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/UpdateProfileResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}},
      422 =>
        {"Validation failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["User Management"]
  )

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

  operation(:change_password,
    summary: "Change password",
    description: "Change the authenticated user's password",
    request_body:
      {"Password change data", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/ChangePasswordRequest"}},
    responses: %{
      200 =>
        {"Password changed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/PasswordChangedResponse"}},
      401 =>
        {"Invalid current password", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}},
      422 =>
        {"Validation failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["User Management"]
  )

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

  operation(:delete,
    summary: "Delete user account",
    description: "Permanently delete the authenticated user's account",
    request_body:
      {"Account deletion confirmation", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/DeleteAccountRequest"}},
    responses: %{
      200 =>
        {"Account deleted", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/MessageResponse"}},
      401 =>
        {"Invalid password", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["User Management"]
  )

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
      |> JsonUtils.safe_json(%{message: "Account deleted successfully"})
    else
      {:error, :unauthorized}
    end
  end
end
