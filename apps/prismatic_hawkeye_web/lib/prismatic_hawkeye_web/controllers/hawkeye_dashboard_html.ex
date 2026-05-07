defmodule PrismaticHawkeyeWeb.HawkeyeDashboardHTML do
  @moduledoc """
  HTML rendering module for Hawkeye dashboard pages.

  Uses embedded templates with plain HTML.
  No LiveView components - only standard HTML.
  """

  use PrismaticHawkeyeWeb, :html

  embed_templates("hawkeye_dashboard_html/*")
end
