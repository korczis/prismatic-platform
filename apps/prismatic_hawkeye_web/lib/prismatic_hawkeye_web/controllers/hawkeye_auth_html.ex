defmodule PrismaticHawkeyeWeb.HawkeyeAuthHTML do
  @moduledoc """
  HTML rendering module for Hawkeye authentication pages.

  Uses embedded templates with plain Phoenix HTML forms.
  No LiveView components - only standard HTML forms with CSRF protection.
  """

  use PrismaticHawkeyeWeb, :html

  embed_templates("hawkeye_auth_html/*")
end
