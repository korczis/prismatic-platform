defmodule SparklineWeb.AuthErrorHandler do
  @moduledoc """
  Error handler for authentication failures.

  Returns canonical error format consistent with FallbackController:
  ```json
  {
    "error": {
      "code": "unauthorized",
      "message": "Authentication required"
    }
  }
  ```
  """
  import Plug.Conn
  alias SparklineWeb.JsonUtils

  @behaviour Guardian.Plug.ErrorHandler

  @impl Guardian.Plug.ErrorHandler
  def auth_error(conn, {type, _reason}, _opts) do
    # Map Guardian error types to canonical error codes
    {error_code, error_message} =
      case type do
        :unauthenticated -> {"unauthorized", "Authentication required"}
        :invalid_token -> {"invalid_token", "Invalid or expired token"}
        :no_resource_found -> {"unauthorized", "Authentication required"}
        _ -> {"unauthorized", "Authentication required"}
      end

    # Use canonical error format consistent with FallbackController
    error_response = %{
      error: %{
        code: error_code,
        message: error_message
      }
    }

    conn
    |> put_status(401)
    |> JsonUtils.safe_json(error_response)
  end
end
