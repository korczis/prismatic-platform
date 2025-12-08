defmodule PrismaticWeb.API.ErrorJSON do
  @moduledoc """
  JSON rendering for API errors.
  """

  @doc """
  Renders error responses for different error types.

  Supports:
  - Changeset errors with validation details
  - Custom error messages
  """
  @spec error(term()) :: term()
  def error(%{changeset: changeset}) do
    %{
      errors: translate_errors(changeset)
    }
  end

  @spec error(term()) :: term()
  def error(%{message: message}) do
    %{error: message}
  end

  @doc """
  Renders HTTP error responses.

  Supports:
  - 404 not found
  - 401 unauthorized
  - 403 forbidden
  """
  @spec render(term(), term()) :: term()
  def render("404.json", _assigns) do
    %{error: "Resource not found"}
  end

  @spec render(term(), term()) :: term()
  def render("401.json", _assigns) do
    %{error: "Unauthorized"}
  end

  @spec render(term(), term()) :: term()
  def render("403.json", _assigns) do
    %{error: "Forbidden"}
  end

  @spec render(term(), term()) :: term()
  def render("400.json", _assigns) do
    %{error: "Bad Request"}
  end

  @spec render(term(), term()) :: term()
  def render("422.json", _assigns) do
    %{error: "Unprocessable Entity"}
  end

  @spec render(term(), term()) :: term()
  def render("429.json", _assigns) do
    %{error: "Too Many Requests"}
  end

  @spec render(term(), term()) :: term()
  def render("500.json", _assigns) do
    %{error: "Internal Server Error"}
  end

  # Private helper functions

  defp translate_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, &translate_error/1)
  end

  defp translate_error({msg, opts}) do
    Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
      opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
    end)
  end
end
