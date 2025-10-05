defmodule PrismaticWeb.API.ErrorJSON do
  @moduledoc """
  JSON rendering for API errors.
  """

  @doc """
  Renders changeset errors.
  """
  def error(%{changeset: changeset}) do
    %{
      errors: translate_errors(changeset)
    }
  end

  @doc """
  Renders a custom error message.
  """
  def error(%{message: message}) do
    %{error: message}
  end

  @doc """
  Renders 404 not found.
  """
  def render("404.json", _assigns) do
    %{error: "Resource not found"}
  end

  @doc """
  Renders 401 unauthorized.
  """
  def render("401.json", _assigns) do
    %{error: "Unauthorized"}
  end

  @doc """
  Renders 403 forbidden.
  """
  def render("403.json", _assigns) do
    %{error: "Forbidden"}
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
