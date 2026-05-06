# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.ErrorHTML do
  @moduledoc """
  Renders error pages for the IR/PVM web interface.
  """
  use PrismaticIrPvmWebWeb, :html

  # If you want to customize your error pages,
  # uncomment the embed_templates/1 call below
  # and add pages to the error directory:
  #
  #   * lib/prismatic_ir_pvm_web_web/controllers/error_html/404.html.heex
  #   * lib/prismatic_ir_pvm_web_web/controllers/error_html/500.html.heex
  #
  # embed_templates "error_html/*"

  # The default is to render a plain text page based on
  # the template name. For example, "404.html" becomes
  # "Not Found".
  @doc """
  Renders an error page as plain text derived from the HTTP status template.
  """
  @spec render(term(), term()) :: term()
  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end
end
