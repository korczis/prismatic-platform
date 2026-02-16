defmodule AppAiDriftWeb.ErrorJSON do
  @moduledoc """
  Unified error JSON response module for AI Drift Web API.

  Provides consistent error rendering for all controllers via two interfaces:
  - `render_error/2` for FallbackController (generic error reasons)
  - `render_error/3` for controllers with rich error context
  """

  import Plug.Conn

  @type_status_map %{
    validation_error: :unprocessable_entity,
    db_unavailable: :service_unavailable,
    internal_error: :internal_server_error,
    not_found: :not_found,
    unauthorized: :unauthorized,
    forbidden: :forbidden,
    bad_request: :bad_request,
    conflict: :conflict,
    timeout: :gateway_timeout
  }

  @doc """
  Renders an error response from a generic error reason.

  Used by FallbackController for catch-all error handling.
  """
  @spec render_error(Plug.Conn.t(), term()) :: Plug.Conn.t()
  def render_error(conn, reason) do
    {status, code, message} = classify_error(reason)

    conn
    |> put_status(status)
    |> Phoenix.Controller.json(%{
      error: %{
        code: code,
        message: message
      }
    })
  end

  @doc """
  Renders an error response with rich context.

  Used by controllers that provide operation details and context maps.
  """
  @spec render_error(Plug.Conn.t(), atom(), map()) :: Plug.Conn.t()
  def render_error(conn, error_type, context) when is_atom(error_type) and is_map(context) do
    status = Map.get(@type_status_map, error_type, :internal_server_error)
    code = Atom.to_string(error_type)
    message = error_message(error_type)

    body = %{
      error: %{
        code: code,
        message: message,
        details: sanitize_context(context)
      }
    }

    conn
    |> put_status(status)
    |> Phoenix.Controller.json(body)
  end

  @doc """
  Maps an error reason to a response tuple of `{status, code, message}`.
  """
  @spec map_error_to_response(term()) :: {atom(), String.t(), String.t()}
  def map_error_to_response(reason) do
    classify_error(reason)
  end

  @doc """
  Maps an error type and context to a response map.
  """
  @spec map_error_to_response(atom(), map()) :: map()
  def map_error_to_response(error_type, context) when is_atom(error_type) do
    status = Map.get(@type_status_map, error_type, :internal_server_error)

    %{
      status: status,
      code: Atom.to_string(error_type),
      message: error_message(error_type),
      details: sanitize_context(context)
    }
  end

  @doc """
  Standard Phoenix error template rendering.
  """
  @spec render(String.t(), map()) :: map()
  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end

  # Private helpers

  defp classify_error(:not_found), do: {:not_found, "not_found", "Resource not found"}

  defp classify_error(:unauthorized),
    do: {:unauthorized, "unauthorized", "Authentication required"}

  defp classify_error(:forbidden), do: {:forbidden, "forbidden", "Access denied"}

  defp classify_error({:validation_error, _details}),
    do: {:unprocessable_entity, "validation_error", "Validation failed"}

  defp classify_error({:database_error, _details}),
    do: {:service_unavailable, "db_unavailable", "Database temporarily unavailable"}

  defp classify_error(_reason),
    do: {:internal_server_error, "internal_error", "An internal error occurred"}

  defp error_message(:validation_error), do: "Validation failed"
  defp error_message(:db_unavailable), do: "Database temporarily unavailable"
  defp error_message(:internal_error), do: "An internal error occurred"
  defp error_message(:not_found), do: "Resource not found"
  defp error_message(:unauthorized), do: "Authentication required"
  defp error_message(:forbidden), do: "Access denied"
  defp error_message(:bad_request), do: "Bad request"
  defp error_message(:conflict), do: "Resource conflict"
  defp error_message(:timeout), do: "Request timed out"
  defp error_message(other), do: "Error: #{other}"

  defp sanitize_context(context) do
    context
    |> Map.drop([:password, :secret, :token, :api_key])
    |> Map.new(fn {k, v} -> {to_string(k), sanitize_value(v)} end)
  end

  defp sanitize_value(v) when is_binary(v), do: v
  defp sanitize_value(v) when is_number(v), do: v
  defp sanitize_value(v) when is_boolean(v), do: v
  defp sanitize_value(v) when is_atom(v), do: Atom.to_string(v)
  defp sanitize_value(v) when is_list(v), do: Enum.map(v, &sanitize_value/1)
  defp sanitize_value(v) when is_map(v), do: sanitize_context(v)
  defp sanitize_value(v), do: inspect(v)
end
