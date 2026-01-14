defmodule SparklineWeb.ErrorJSON do
  @moduledoc """
  This module is invoked by your endpoint in case of errors on JSON requests.

  Provides canonical error format for consistency across all API endpoints.
  """

  # Handle parse errors specifically
  def render("400.json", %{reason: %Plug.Parsers.ParseError{}}) do
    %{
      error: %{
        code: "invalid_json",
        message: "Malformed JSON request body"
      }
    }
  end

  # Handle general 400 errors with canonical format
  def render("400.json", _assigns) do
    %{
      error: %{
        code: "bad_request",
        message: "Bad Request"
      }
    }
  end

  def render("401.json", _assigns) do
    %{
      error: %{
        code: "unauthorized",
        message: "Authentication required"
      }
    }
  end

  def render("403.json", _assigns) do
    %{
      error: %{
        code: "forbidden",
        message: "Access denied"
      }
    }
  end

  def render("404.json", _assigns) do
    %{
      error: %{
        code: "not_found",
        message: "Resource not found"
      }
    }
  end

  def render("422.json", _assigns) do
    %{
      error: %{
        code: "validation_error",
        message: "Validation failed"
      }
    }
  end

  def render("423.json", _assigns) do
    %{
      error: %{
        code: "account_locked",
        message: "Account is locked due to too many failed attempts"
      }
    }
  end

  def render("500.json", _assigns) do
    %{
      error: %{
        code: "internal_server_error",
        message: "Internal server error"
      }
    }
  end

  # Default handler for other status codes
  def render(template, _assigns) do
    status_message = Phoenix.Controller.status_message_from_template(template)

    code =
      template |> String.replace(".json", "") |> String.downcase() |> String.replace(" ", "_")

    %{
      error: %{
        code: code,
        message: status_message
      }
    }
  end
end
