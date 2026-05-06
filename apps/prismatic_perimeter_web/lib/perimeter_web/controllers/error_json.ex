defmodule PrismaticPerimeterWeb.ErrorJSON do
  @moduledoc """
  Error JSON rendering for Perimeter API.
  """

  @doc false
  @spec render(String.t(), map()) :: map()
  def render("404.json", _assigns) do
    %{error: "Not found"}
  end

  def render("500.json", _assigns) do
    %{error: "Internal server error"}
  end

  def render(template, _assigns) do
    %{error: Phoenix.Controller.status_message_from_template(template)}
  end
end
