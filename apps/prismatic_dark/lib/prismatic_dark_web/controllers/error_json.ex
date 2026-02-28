defmodule PrismaticDarkWeb.ErrorJSON do
  @moduledoc """
  Error JSON responses for PrismaticDark educational API.

  **EDUCATIONAL PURPOSE ONLY**

  All error responses maintain educational context and provide
  helpful guidance while preserving ethical constraints.
  """

  @doc """
  Renders error responses with educational context.

  Handles standard Phoenix error templates and custom error formats.
  """
  def render("404.json", _assigns) do
    %{
      error: "not_found",
      message: "The requested resource could not be found in the educational simulation",
      educational_context: true,
      system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
    }
  end

  def render("500.json", _assigns) do
    %{
      error: "internal_server_error",
      message: "An internal error occurred in the educational simulation",
      educational_context: true,
      system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
    }
  end

  def render("error.json", %{reason: reason}) do
    %{
      error: reason,
      educational_context: true,
      system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
    }
  end

  def render(_template, _assigns) do
    %{
      error: "unknown_error",
      educational_context: true
    }
  end
end
