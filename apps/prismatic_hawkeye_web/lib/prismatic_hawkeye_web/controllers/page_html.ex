defmodule PrismaticHawkeyeWeb.PageHTML do
  @moduledoc """
  HTML rendering module for Hawkeye landing pages.

  Uses embedded templates with plain HTML.
  """

  use PrismaticHawkeyeWeb, :html

  embed_templates("page_html/*")
end
