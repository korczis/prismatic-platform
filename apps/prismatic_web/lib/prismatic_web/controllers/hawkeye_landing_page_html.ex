defmodule PrismaticWeb.HawkeyeLandingPageHTML do
  @moduledoc """
  HTML templates for the unified Hawkeye landing page.

  See `PrismaticWeb.HawkeyeLandingPageController` for the architectural context
  (standalone Hawkeye endpoint retirement → single PrismaticWeb endpoint).
  """
  use PrismaticWeb, :html

  embed_templates("hawkeye_landing_page_html/*")
end
