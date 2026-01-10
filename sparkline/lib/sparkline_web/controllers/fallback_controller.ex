defmodule SparklineWeb.FallbackController do
  @moduledoc """
  Fallback controller for handling errors in API responses.

  Provides canonical error format for all API errors:
  ```json
  {
    "error": {
      "code": "error_code",
      "message": "Human readable message",
      "details": {...}  // optional
    }
  }
  ```
  """

  use Phoenix.Controller, formats: [:json]
  alias SparklineWeb.JsonUtils

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    errors = changeset_errors(changeset)
    # Get specific error message if it exists
    message =
      case errors do
        %{email: ["has already been taken"]} -> "Email has already been taken"
        _ -> "Validation failed"
      end

    render_error(conn, 422, "validation_error", message, errors)
  end

  def call(conn, {:error, :not_found}) do
    render_error(conn, 404, "not_found", "Resource not found")
  end

  def call(conn, {:error, :unauthorized}) do
    render_error(conn, 401, "unauthorized", "Authentication required")
  end

  def call(conn, {:error, :forbidden}) do
    render_error(conn, 403, "forbidden", "You don't have permission to access this resource")
  end

  def call(conn, {:error, :bad_request}) do
    render_error(conn, 400, "bad_request", "Invalid request")
  end

  def call(conn, {:error, :bad_request, message}) do
    render_error(conn, 400, "bad_request", message)
  end

  def call(conn, {:error, :unprocessable_entity, message}) do
    render_error(conn, 422, "validation_error", message)
  end

  def call(conn, {:error, :invalid_credentials}) do
    render_error(conn, 401, "invalid_credentials", "Invalid email or password")
  end

  def call(conn, {:error, :invalid_token}) do
    render_error(conn, 401, "invalid_token", "Invalid or expired token")
  end

  def call(conn, {:error, :account_locked}) do
    render_error(conn, 423, "account_locked", "Account is locked due to too many failed attempts")
  end

  def call(conn, {:error, :unconfirmed_account}) do
    render_error(
      conn,
      403,
      "email_not_confirmed",
      "Please confirm your email address before logging in"
    )
  end

  def call(conn, {:error, :not_implemented}) do
    render_error(conn, 501, "not_implemented", "This feature is not yet implemented")
  end

  def call(conn, {:error, {:validation_error, details}}) do
    render_error(conn, 422, "validation_error", "Validation failed", details)
  end

  def call(conn, {:error, :workspace_not_found}) do
    render_error(conn, 404, "workspace_not_found", "Workspace not found")
  end

  def call(conn, {:error, :no_workspace_specified}) do
    render_error(conn, 400, "no_workspace_specified", "No workspace specified. Please provide X-Workspace-ID header or workspace_id in request.")
  end

  # Three-tuple error format for custom JWT endpoint errors
  def call(conn, {:error, :not_found, message}) do
    render_error(conn, 404, "not_found", message)
  end

  def call(conn, {:error, :forbidden, message}) do
    render_error(conn, 403, "forbidden", message)
  end

  def call(conn, {:error, :conflict, message}) do
    render_error(conn, 409, "conflict", message)
  end

  # Generic error handler
  def call(conn, {:error, reason}) when is_atom(reason) do
    render_error(conn, 500, to_string(reason), "An error occurred")
  end

  defp render_error(conn, status, code, message, details \\ nil) do
    error_response = %{
      error: %{
        code: code,
        message: message
      }
    }

    # Add details only if present
    error_response =
      if details do
        put_in(error_response, [:error, :details], details)
      else
        error_response
      end

    conn
    |> put_status(status)
    |> JsonUtils.safe_json(error_response)
  end

  defp changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        value_string =
          case value do
            v when is_atom(v) -> Atom.to_string(v)
            v when is_binary(v) -> v
            v -> inspect(v)
          end

        String.replace(acc, "%{#{key}}", value_string)
      end)
    end)
  end
end
