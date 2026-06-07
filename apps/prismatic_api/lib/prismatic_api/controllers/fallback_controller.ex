defmodule PrismaticApi.Controllers.FallbackController do
  @moduledoc """
  Fallback controller for consistent error responses across the API.

  Handles all error tuples from controllers and converts them to
  appropriate HTTP responses with consistent JSON structure.

  ## Response Format

  All error responses follow the format:

      %{
        ok: false,
        error: "Human readable error message",
        code: "MACHINE_READABLE_CODE"
      }

  ## Status Code Mapping

  | Error                      | HTTP Status | Code                    |
  |---------------------------|-------------|-------------------------|
  | `:not_found`              | 404         | `NOT_FOUND`             |
  | `:unauthorized`           | 401         | `UNAUTHORIZED`          |
  | `:forbidden`              | 403         | `FORBIDDEN`             |
  | `:invalid_token`          | 401         | `INVALID_TOKEN`         |
  | `:token_expired`          | 401         | `TOKEN_EXPIRED`         |
  | `:token_revoked`          | 401         | `TOKEN_REVOKED`         |
  | `:rate_limited`           | 429         | `RATE_LIMITED`          |
  | `:validation_error`       | 422         | `VALIDATION_ERROR`      |
  | `:bad_request`            | 400         | `BAD_REQUEST`           |
  | Binary reason             | 422         | `UNPROCESSABLE_ENTITY`  |
  | Other                     | 500         | `INTERNAL_ERROR`        |
  """

  use Phoenix.Controller, formats: [:json]

  import Plug.Conn

  require Logger

  @spec call(Plug.Conn.t(), term()) :: Plug.Conn.t()

  # Not Found (404)
  def call(conn, {:error, :not_found}) do
    conn
    |> assign(:api_error, :not_found)
    |> put_status(404)
    |> json(%{ok: false, error: "Not found", code: "NOT_FOUND"})
  end

  def call(conn, {:error, :endpoint_not_found}) do
    conn
    |> assign(:api_error, :endpoint_not_found)
    |> put_status(404)
    |> json(%{ok: false, error: "Endpoint not found", code: "ENDPOINT_NOT_FOUND"})
  end

  # Unauthorized (401)
  def call(conn, {:error, :unauthorized}) do
    conn
    |> assign(:api_error, :unauthorized)
    |> put_status(401)
    |> json(%{ok: false, error: "Unauthorized", code: "UNAUTHORIZED"})
  end

  def call(conn, {:error, :invalid_token}) do
    conn
    |> assign(:api_error, :invalid_token)
    |> put_status(401)
    |> json(%{ok: false, error: "Invalid or malformed token", code: "INVALID_TOKEN"})
  end

  def call(conn, {:error, :token_expired}) do
    conn
    |> assign(:api_error, :token_expired)
    |> put_status(401)
    |> json(%{ok: false, error: "Token has expired", code: "TOKEN_EXPIRED"})
  end

  def call(conn, {:error, :token_revoked}) do
    conn
    |> assign(:api_error, :token_revoked)
    |> put_status(401)
    |> json(%{ok: false, error: "Token has been revoked", code: "TOKEN_REVOKED"})
  end

  def call(conn, {:error, :missing_token}) do
    conn
    |> assign(:api_error, :missing_token)
    |> put_status(401)
    |> json(%{
      ok: false,
      error: "Missing Authorization header",
      code: "MISSING_TOKEN",
      hint: "Include 'Authorization: Bearer <token>' header"
    })
  end

  # Forbidden (403)
  def call(conn, {:error, :forbidden}) do
    conn
    |> assign(:api_error, :forbidden)
    |> put_status(403)
    |> json(%{ok: false, error: "Forbidden", code: "FORBIDDEN"})
  end

  def call(conn, {:error, :insufficient_scope}) do
    conn
    |> assign(:api_error, :insufficient_scope)
    |> put_status(403)
    |> json(%{
      ok: false,
      error: "Insufficient permissions for this operation",
      code: "INSUFFICIENT_SCOPE"
    })
  end

  # Rate Limited (429)
  def call(conn, {:error, :rate_limited}) do
    conn
    |> assign(:api_error, :rate_limited)
    |> put_status(429)
    |> json(%{
      ok: false,
      error: "Rate limit exceeded",
      code: "RATE_LIMITED",
      hint: "Please slow down and retry after a short delay"
    })
  end

  # Bad Request (400)
  def call(conn, {:error, :bad_request}) do
    conn
    |> assign(:api_error, :bad_request)
    |> put_status(400)
    |> json(%{ok: false, error: "Bad request", code: "BAD_REQUEST"})
  end

  def call(conn, {:error, :invalid_params, details}) when is_map(details) do
    conn
    |> assign(:api_error, :invalid_params)
    |> put_status(400)
    |> json(%{
      ok: false,
      error: "Invalid parameters",
      code: "INVALID_PARAMS",
      details: details
    })
  end

  # Validation Error (422)
  def call(conn, {:error, :validation_error}) do
    conn
    |> assign(:api_error, :validation_error)
    |> put_status(422)
    |> json(%{ok: false, error: "Validation failed", code: "VALIDATION_ERROR"})
  end

  def call(conn, {:error, :validation_error, details}) when is_map(details) do
    conn
    |> assign(:api_error, :validation_error)
    |> put_status(422)
    |> json(%{
      ok: false,
      error: "Validation failed",
      code: "VALIDATION_ERROR",
      details: details
    })
  end

  def call(conn, {:error, reason}) when is_binary(reason) do
    conn
    |> assign(:api_error, reason)
    |> put_status(422)
    |> json(%{ok: false, error: reason, code: "UNPROCESSABLE_ENTITY"})
  end

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    errors = format_changeset_errors(changeset)

    conn
    |> assign(:api_error, :validation_error)
    |> put_status(422)
    |> json(%{
      ok: false,
      error: "Validation failed",
      code: "VALIDATION_ERROR",
      details: errors
    })
  end

  # Catch-all for unknown errors (500)
  def call(conn, {:error, reason}) do
    Logger.error("Unhandled API error: #{inspect(reason)}")

    conn
    |> assign(:api_error, reason)
    |> put_status(500)
    |> json(%{ok: false, error: "Internal server error", code: "INTERNAL_ERROR"})
  end

  # Handle malformed error tuples (1-tuple without reason)
  def call(conn, {:error}) do
    Logger.warning("Malformed error tuple received: {:error}")

    conn
    |> assign(:api_error, :malformed_error)
    |> put_status(500)
    |> json(%{ok: false, error: "Internal server error", code: "INTERNAL_ERROR"})
  end

  # Handle completely unknown error formats
  def call(conn, error) do
    Logger.error("Unknown error format: #{inspect(error)}")

    conn
    |> assign(:api_error, :unknown_error)
    |> put_status(500)
    |> json(%{ok: false, error: "Internal server error", code: "INTERNAL_ERROR"})
  end

  # Format Ecto changeset errors into a map
  @spec format_changeset_errors(Ecto.Changeset.t()) :: map()
  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(safe_key_atom(key), key) |> to_string()
      end)
    end)
  end

  # Sentinel-atom fallback: if the interpolation key never existed as an atom
  # (developer typo or custom validator), return a sentinel so Keyword.get/3
  # falls through to the default (the raw key string) instead of raising
  # ArgumentError at the request boundary (#1425, ZERO).
  #
  # Exposed (`@doc false`) so AtomSafetyRegressionTest can exercise the
  # sentinel fallback at runtime instead of asserting on source text.
  @doc false
  def safe_key_atom(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> :__missing_interpolation_key__
  end
end
