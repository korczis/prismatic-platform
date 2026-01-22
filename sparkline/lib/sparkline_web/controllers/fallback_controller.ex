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
  require Logger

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

  def call(conn, {:error, :registration_not_allowed}) do
    render_error(
      conn,
      403,
      "registration_not_allowed",
      "Registration is restricted on this environment. Only @futuretics.com email addresses are allowed."
    )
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
    render_error(
      conn,
      400,
      "no_workspace_specified",
      "No workspace specified. Please provide X-Workspace-ID header or workspace_id in request."
    )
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

  # DodoClient error patterns with map structure
  # Pattern: {:error, %{code: "api_error", message: "..."}}
  def call(conn, {:error, %{code: code, message: message, details: details}}) do
    status = map_error_code_to_status(code)
    render_error(conn, status, code, message, details)
  end

  def call(conn, {:error, %{code: code, message: message}}) do
    status = map_error_code_to_status(code)
    render_error(conn, status, code, message)
  end

  # DodoClient specific error atoms
  def call(conn, {:error, :missing_checkout_url}) do
    render_error(
      conn,
      502,
      "upstream_error",
      "Payment provider returned incomplete response (missing checkout URL)"
    )
  end

  def call(conn, {:error, :payment_not_found}) do
    render_error(conn, 404, "payment_not_found", "Payment not found")
  end

  def call(conn, {:error, :webhook_secret_missing}) do
    render_error(conn, 500, "configuration_error", "Webhook secret not configured")
  end

  # Req library transport errors (network issues, timeouts, etc.)
  def call(conn, {:error, %Req.TransportError{reason: reason}}) do
    message =
      case reason do
        :timeout -> "Request to payment provider timed out"
        :econnrefused -> "Could not connect to payment provider"
        :nxdomain -> "Payment provider domain could not be resolved"
        _ -> "Network error connecting to payment provider: #{inspect(reason)}"
      end

    render_error(conn, 502, "upstream_network_error", message)
  end

  # Req library HTTP response errors
  def call(conn, {:error, %Req.Response{status: status, body: body}}) do
    # Map upstream HTTP status to our status
    our_status =
      case status do
        # Upstream server error -> Bad Gateway
        s when s >= 500 -> 502
        # Rate limit
        s when s == 429 -> 429
        # Pass through client errors
        s when s >= 400 -> s
        # Unexpected status
        _ -> 502
      end

    # Try to extract error message from body
    message =
      case body do
        body when is_binary(body) ->
          body

        body when is_map(body) ->
          cond do
            is_binary(Map.get(body, "message")) -> body["message"]
            is_binary(Map.get(body, "error")) -> body["error"]
            true -> "Upstream service returned error status #{status}"
          end

        _ ->
          "Upstream service returned error status #{status}"
      end

    render_error(conn, our_status, "upstream_http_error", message)
  end

  # Database transaction errors
  def call(conn, {:error, {:transaction_failed, reason}}) do
    render_error(
      conn,
      422,
      "transaction_failed",
      "Database transaction failed: #{inspect(reason)}"
    )
  end

  def call(conn, {:error, {:database_error, reason}}) do
    render_error(conn, 422, "database_error", "Database operation failed: #{inspect(reason)}")
  end

  # Credit operation errors
  def call(conn, {:error, :insufficient_credits}) do
    render_error(conn, 422, "insufficient_credits", "Insufficient credits")
  end

  def call(conn, {:error, :credit_failed}) do
    render_error(conn, 422, "credit_failed", "Credit operation failed")
  end

  # ENGINE v1.6.2 P0 FIX: Add handler for validation_failed errors
  def call(conn, {:error, :validation_failed, message}) do
    render_error(conn, 422, "validation_failed", message)
  end

  # Generic error handler for atoms
  def call(conn, {:error, reason}) when is_atom(reason) do
    render_error(conn, 422, to_string(reason), "An error occurred")
  end

  # Handler for error tuples (e.g., Erlang errors)
  def call(conn, {:error, reason}) when is_tuple(reason) do
    # Convert tuple to a safe string representation
    Logger.error("Error tuple encountered: #{inspect(reason)}")

    message =
      case reason do
        {code, _detail} when is_integer(code) ->
          "System error (code: #{code})"

        _ ->
          "System error occurred"
      end

    render_error(conn, 500, "system_error", message)
  end

  # Handler for binary errors
  def call(conn, {:error, reason}) when is_binary(reason) do
    render_error(conn, 500, "error", reason)
  end

  # Catch-all for any unhandled error patterns
  def call(conn, error) do
    Logger.error("Unhandled error pattern in FallbackController", error: inspect(error))
    render_error(conn, 500, "internal_error", "An unexpected error occurred")
  end

  # Map DodoClient error codes to appropriate HTTP status codes
  defp map_error_code_to_status(code) do
    case code do
      # Validation errors
      "validation_error" ->
        422

      "invalid_metadata" ->
        422

      "api_error" ->
        # DodoClient uses "api_error" for various validation/deserialization errors
        422

      # Configuration errors
      "misconfigured_dodo_api_key" ->
        500

      "configuration_error" ->
        500

      # Authentication/Authorization
      "unauthorized" ->
        401

      "forbidden" ->
        403

      "invalid_token" ->
        401

      # Not found
      "not_found" ->
        404

      "payment_not_found" ->
        404

      # Upstream errors
      "upstream_error" ->
        502

      "parse_error" ->
        502

      # Client errors
      "bad_request" ->
        400

      "conflict" ->
        409

      "rate_limit" ->
        429

      # Default to 502 for unknown API errors (likely upstream issues)
      _ ->
        502
    end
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
