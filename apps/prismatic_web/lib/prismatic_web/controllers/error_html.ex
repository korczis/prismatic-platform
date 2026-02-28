defmodule PrismaticWeb.ErrorHTML do
  @moduledoc """
  This module is invoked by your endpoint in case of errors on HTML requests.

  Provides custom Flowbite-styled error pages for enhanced user experience.
  See config/config.exs.
  """
  use PrismaticWeb, :html

  # Custom error pages with Flowbite design system
  # Located in lib/prismatic_web/controllers/error_html/
  #   * 404.html.heex - Page not found (Flowbite-styled)
  #   * 500.html.heex - Internal server error (Flowbite-styled)
  embed_templates "error_html/*"
end
