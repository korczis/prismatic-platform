defmodule AppIdeWeb.ErrorHTML do
  @moduledoc """
  Error page rendering for AppIde.
  """

  use AppIdeWeb, :html

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end
end
