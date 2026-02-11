defmodule AppIdeWeb.ErrorJSON do
  @moduledoc """
  JSON error responses for AppIde API endpoints.
  """

  @spec render(String.t(), map()) :: map()
  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end
end
